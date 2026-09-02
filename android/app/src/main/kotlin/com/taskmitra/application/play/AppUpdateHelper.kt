package com.taskmitra.application.play

import android.app.Activity
import android.util.Log
import android.view.View
import androidx.activity.ComponentActivity
import androidx.activity.result.ActivityResultLauncher
import androidx.activity.result.IntentSenderRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.lifecycle.DefaultLifecycleObserver
import androidx.lifecycle.LifecycleOwner
import com.google.android.material.snackbar.Snackbar
import com.google.android.play.core.appupdate.AppUpdateInfo
import com.google.android.play.core.appupdate.AppUpdateManager
import com.google.android.play.core.appupdate.AppUpdateManagerFactory
import com.google.android.play.core.appupdate.AppUpdateOptions
import com.google.android.play.core.install.InstallState
import com.google.android.play.core.install.InstallStateUpdatedListener
import com.google.android.play.core.install.model.ActivityResult
import com.google.android.play.core.install.model.AppUpdateType
import com.google.android.play.core.install.model.InstallStatus
import com.google.android.play.core.install.model.UpdateAvailability
import kotlinx.coroutines.tasks.await
import java.lang.ref.WeakReference

/**
 * Production-grade helper for Google Play's native In-App Update (Flexible Flow).
 *
 * Encapsulates the complete Flexible update lifecycle using official Play Core KTX libraries
 * and Android's modern [ActivityResultLauncher] contract. Fully lifecycle-aware to prevent leaks,
 * automatically resumes stalled downloads, and presents Play's standard native completion prompt.
 *
 * ### Key Features:
 * - **100% Native Play UI**: Uses Play Store's native bottom sheet and completion snackbar. Zero custom dialogs.
 * - **Modern Activity Result API**: Uses `ActivityResultContracts.StartIntentSenderForResult()`.
 * - **Lifecycle Safe**: Implements [DefaultLifecycleObserver] and holds [WeakReference] to the Activity.
 * - **Resumes In-Progress Updates**: Automatically restarts stalled downloads on `onResume()`.
 * - **Coroutines & Task Support**: Offers both coroutine suspend extensions and reactive task callbacks.
 *
 * ### Usage in Activity:
 * ```kotlin
 * class MainActivity : ComponentActivity() {
 *     private lateinit var updateHelper: AppUpdateHelper
 *
 *     override fun onCreate(savedInstanceState: Bundle?) {
 *         super.onCreate(savedInstanceState)
 *         // Must be instantiated during onCreate() before Activity is STARTED
 *         updateHelper = AppUpdateHelper(this)
 *         updateHelper.checkForUpdate()
 *     }
 * }
 * ```
 */
class AppUpdateHelper(
    activity: ComponentActivity,
    private val appUpdateManager: AppUpdateManager = AppUpdateManagerFactory.create(activity.applicationContext)
) : DefaultLifecycleObserver {

    private val activityRef: WeakReference<ComponentActivity> = WeakReference(activity)
    private var updateLauncher: ActivityResultLauncher<IntentSenderRequest>? = null
    private var isListenerRegistered: Boolean = false

    companion object {
        private const val TAG = "AppUpdateHelper"
    }

    /**
     * Listener monitoring background download progress and completion.
     */
    private val installStateUpdatedListener = InstallStateUpdatedListener { state: InstallState ->
        when (state.installStatus()) {
            InstallStatus.DOWNLOADED -> {
                Log.i(TAG, "Flexible update downloaded. Prompting user to restart.")
                popupSnackbarForCompleteUpdate()
            }
            InstallStatus.DOWNLOADING -> {
                val bytesDownloaded = state.bytesDownloaded()
                val totalBytes = state.totalBytesToDownload()
                if (totalBytes > 0) {
                    val percent = (bytesDownloaded * 100 / totalBytes).toInt()
                    Log.d(TAG, "Downloading update: $percent% ($bytesDownloaded/$totalBytes bytes)")
                }
            }
            InstallStatus.FAILED -> {
                // Fail silently per requirement — do not crash or block the user
                Log.w(TAG, "Flexible update failed with error code: ${state.installErrorCode()}")
            }
            InstallStatus.CANCELED -> {
                Log.d(TAG, "Flexible update was canceled by user or system.")
            }
            InstallStatus.INSTALLING -> {
                Log.d(TAG, "Flexible update is currently installing.")
            }
            InstallStatus.INSTALLED -> {
                Log.i(TAG, "Flexible update successfully installed.")
                unregisterListener()
            }
            else -> {
                Log.d(TAG, "InstallState status: ${state.installStatus()}")
            }
        }
    }

    init {
        // Register the Activity Result Launcher before the activity transitions to STARTED state
        updateLauncher = activity.registerForActivityResult(
            ActivityResultContracts.StartIntentSenderForResult()
        ) { result ->
            handleUpdateFlowResult(result.resultCode)
        }

        // Automatically bind to the Activity's lifecycle
        activity.lifecycle.addObserver(this)
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Lifecycle Management
    // ─────────────────────────────────────────────────────────────────────────

    override fun onStart(owner: LifecycleOwner) {
        registerListener()
    }

    override fun onResume(owner: LifecycleOwner) {
        registerListener()
        resumeInProgressUpdateOrDownloaded()
    }

    override fun onPause(owner: LifecycleOwner) {
        // Kept registered in onPause to continue tracking active background download
    }

    override fun onStop(owner: LifecycleOwner) {
        unregisterListener()
    }

    override fun onDestroy(owner: LifecycleOwner) {
        unregisterListener()
        owner.lifecycle.removeObserver(this)
        updateLauncher = null
        activityRef.clear()
    }

    /**
     * Registers the [InstallStateUpdatedListener] if not already registered.
     */
    private fun registerListener() {
        if (!isListenerRegistered) {
            try {
                appUpdateManager.registerListener(installStateUpdatedListener)
                isListenerRegistered = true
                Log.d(TAG, "InstallStateUpdatedListener registered.")
            } catch (e: Exception) {
                Log.w(TAG, "Failed to register InstallStateUpdatedListener: ${e.message}")
            }
        }
    }

    /**
     * Unregisters the [InstallStateUpdatedListener] to prevent leaks.
     */
    private fun unregisterListener() {
        if (isListenerRegistered) {
            try {
                appUpdateManager.unregisterListener(installStateUpdatedListener)
                isListenerRegistered = false
                Log.d(TAG, "InstallStateUpdatedListener unregistered.")
            } catch (e: Exception) {
                Log.w(TAG, "Failed to unregister InstallStateUpdatedListener: ${e.message}")
            }
        }
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Update Flow & Checks
    // ─────────────────────────────────────────────────────────────────────────

    /**
     * Queries Google Play to check if a Flexible update is available.
     *
     * Should be called from `onCreate()` or a user-initiated "Check for Updates" action.
     *
     * @param onUpdateAvailable Optional callback invoked when a flexible update is found.
     * @param onNoUpdateAvailable Optional callback invoked when the app is up to date.
     * @param onError Optional callback invoked if query fails (e.g. sideloaded / debug build).
     */
    fun checkForUpdate(
        onUpdateAvailable: ((AppUpdateInfo) -> Unit)? = null,
        onNoUpdateAvailable: (() -> Unit)? = null,
        onError: ((Exception) -> Unit)? = null
    ) {
        val activity = activityRef.get()
        if (activity == null || activity.isFinishing || activity.isDestroyed) {
            Log.w(TAG, "checkForUpdate aborted: Activity is null, finishing, or destroyed.")
            return
        }

        appUpdateManager.appUpdateInfo
            .addOnSuccessListener { appUpdateInfo ->
                val currentActivity = activityRef.get()
                if (currentActivity == null || currentActivity.isFinishing || currentActivity.isDestroyed) {
                    return@addOnSuccessListener
                }

                val availability = appUpdateInfo.updateAvailability()
                val isFlexibleAllowed = appUpdateInfo.isUpdateTypeAllowed(AppUpdateType.FLEXIBLE)

                Log.d(TAG, "checkForUpdate: availability=$availability, flexibleAllowed=$isFlexibleAllowed, status=${appUpdateInfo.installStatus()}")

                when {
                    // Update is already downloaded to device disk; prompt restart
                    appUpdateInfo.installStatus() == InstallStatus.DOWNLOADED -> {
                        Log.i(TAG, "Update already downloaded. Displaying restart prompt.")
                        popupSnackbarForCompleteUpdate()
                    }

                    // Flexible update was previously started and is downloading in background
                    availability == UpdateAvailability.DEVELOPER_TRIGGERED_UPDATE_IN_PROGRESS -> {
                        Log.i(TAG, "Update already in progress. Resuming flexible flow.")
                        resumeInProgressUpdate(appUpdateInfo)
                    }

                    // An update is available on Play Store and flexible type is permitted
                    availability == UpdateAvailability.UPDATE_AVAILABLE && isFlexibleAllowed -> {
                        Log.i(TAG, "Flexible update available. Initiating Play Store update flow.")
                        onUpdateAvailable?.invoke(appUpdateInfo)
                        startFlexibleUpdate(appUpdateInfo)
                    }

                    else -> {
                        Log.d(TAG, "No eligible flexible update available at this time.")
                        onNoUpdateAvailable?.invoke()
                    }
                }
            }
            .addOnFailureListener { exception ->
                // Expected in sideloaded dev builds, offline mode, or emulator lacking Play Store
                Log.w(TAG, "Failed to check for in-app update: ${exception.message}")
                onError?.invoke(exception)
            }
    }

    /**
     * Checks if an update is already downloaded or in progress, called on `onResume()`.
     */
    private fun resumeInProgressUpdateOrDownloaded() {
        val activity = activityRef.get()
        if (activity == null || activity.isFinishing || activity.isDestroyed) return

        appUpdateManager.appUpdateInfo
            .addOnSuccessListener { appUpdateInfo ->
                if (appUpdateInfo.installStatus() == InstallStatus.DOWNLOADED) {
                    popupSnackbarForCompleteUpdate()
                } else if (appUpdateInfo.updateAvailability() == UpdateAvailability.DEVELOPER_TRIGGERED_UPDATE_IN_PROGRESS) {
                    resumeInProgressUpdate(appUpdateInfo)
                }
            }
            .addOnFailureListener { e ->
                Log.d(TAG, "resumeInProgressUpdateOrDownloaded check failed: ${e.message}")
            }
    }

    /**
     * Starts the flexible update flow using Play Store's native bottom sheet.
     */
    private fun startFlexibleUpdate(appUpdateInfo: AppUpdateInfo) {
        val activity = activityRef.get() ?: return
        if (activity.isFinishing || activity.isDestroyed) return

        val launcher = updateLauncher ?: run {
            Log.e(TAG, "Cannot start update flow: ActivityResultLauncher is null.")
            return
        }

        try {
            registerListener()
            val options = AppUpdateOptions.newBuilder(AppUpdateType.FLEXIBLE).build()
            appUpdateManager.startUpdateFlowForResult(appUpdateInfo, launcher, options)
        } catch (e: Exception) {
            Log.e(TAG, "Exception starting Play Store update flow: ${e.message}", e)
        }
    }

    /**
     * Resumes an in-progress flexible update.
     */
    private fun resumeInProgressUpdate(appUpdateInfo: AppUpdateInfo) {
        val activity = activityRef.get() ?: return
        if (activity.isFinishing || activity.isDestroyed) return

        val launcher = updateLauncher ?: return
        try {
            registerListener()
            val options = AppUpdateOptions.newBuilder(AppUpdateType.FLEXIBLE).build()
            appUpdateManager.startUpdateFlowForResult(appUpdateInfo, launcher, options)
        } catch (e: Exception) {
            Log.e(TAG, "Failed to resume in-progress update flow: ${e.message}", e)
        }
    }

    /**
     * Displays Google Play Core's standard completion prompt (Snackbar with RESTART action).
     *
     * Clicking "RESTART" calls [AppUpdateManager.completeUpdate], triggering an immediate
     * native app restart to apply the downloaded update.
     */
    fun popupSnackbarForCompleteUpdate(message: String = "An update has just been downloaded.") {
        val activity = activityRef.get() ?: return
        if (activity.isFinishing || activity.isDestroyed) return

        val rootView: View = activity.findViewById(android.R.id.content) ?: run {
            Log.w(TAG, "Cannot find android.R.id.content view to anchor Snackbar.")
            return
        }

        Snackbar.make(rootView, message, Snackbar.LENGTH_INDEFINITE).apply {
            setAction("RESTART") {
                Log.i(TAG, "User accepted restart. Calling completeUpdate().")
                appUpdateManager.completeUpdate()
            }
            show()
        }
    }

    /**
     * Processes result codes returned from Play Store's update flow sheet.
     */
    private fun handleUpdateFlowResult(resultCode: Int) {
        when (resultCode) {
            Activity.RESULT_OK -> {
                Log.i(TAG, "In-app update accepted: Download started in background.")
            }
            Activity.RESULT_CANCELED -> {
                Log.w(TAG, "In-app update canceled: User dismissed the Play Store update sheet.")
            }
            ActivityResult.RESULT_IN_APP_UPDATE_FAILED -> {
                Log.e(TAG, "In-app update failed: Play Store encountered an internal error.")
            }
            else -> {
                Log.d(TAG, "In-app update flow completed with unrecognized resultCode: $resultCode")
            }
        }
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Coroutine Extensions
    // ─────────────────────────────────────────────────────────────────────────

    /**
     * Asynchronously checks update info using Kotlin Coroutines.
     *
     * @return [AppUpdateInfo] if the query succeeds, or `null` if it fails.
     */
    suspend fun getAppUpdateInfoOrNull(): AppUpdateInfo? = runCatching {
        appUpdateManager.appUpdateInfo.await()
    }.getOrNull()
}
