package com.taskmitra.application.play

import android.app.Activity
import android.content.Context
import android.content.SharedPreferences
import android.util.Log
import com.google.android.play.core.review.ReviewInfo
import com.google.android.play.core.review.ReviewManager
import com.google.android.play.core.review.ReviewManagerFactory
import kotlinx.coroutines.tasks.await
import java.lang.ref.WeakReference
import java.util.concurrent.TimeUnit

/**
 * Production-grade helper for Google Play's native In-App Review.
 *
 * Encapsulates the complete In-App Review flow using the official Play Review KTX library.
 * Designed with strict adherence to Google Play policies:
 * - **100% Native Play UI**: Launches Play Store's own half-sheet dialog. Zero custom star ratings,
 *   dialogs, or pre-prompt "Enjoying the app?" screens (which violate Play policies).
 * - **Smart Session & Action Cooldown**: Protects user experience by gating requests behind genuine
 *   positive moments, a minimum threshold of completed actions, and a multi-day cooldown.
 * - **Defensive Lifecycle & Leak Free**: Holds a [WeakReference] to the [Activity] and gracefully
 *   verifies activity lifecycle state before showing UI.
 * - **Silent Failure**: Fails completely silently if network or Play Store quota limits are hit.
 *
 * ### Recommended Trigger Placement:
 * Call after a genuine moment of positive achievement:
 * - When completing a major task or clearing the Today queue
 * - After completing a Pomodoro focus session
 * - After creating or exporting a project
 *
 * ### Usage in Activity / Screen:
 * ```kotlin
 * class TaskActivity : ComponentActivity() {
 *     private lateinit var reviewHelper: InAppReviewHelper
 *
 *     override fun onCreate(savedInstanceState: Bundle?) {
 *         super.onCreate(savedInstanceState)
 *         reviewHelper = InAppReviewHelper(this)
 *     }
 *
 *     private fun onTaskCompletedSuccessfully() {
 *         // Call after genuine user milestone:
 *         reviewHelper.recordSuccessEventAndCheckReview()
 *     }
 * }
 * ```
 */
class InAppReviewHelper(
    activity: Activity,
    private val reviewManager: ReviewManager = ReviewManagerFactory.create(activity.applicationContext)
) {

    private val activityRef: WeakReference<Activity> = WeakReference(activity)
    private val prefs: SharedPreferences = activity.applicationContext.getSharedPreferences(
        PREFS_NAME,
        Context.MODE_PRIVATE
    )

    companion object {
        private const val TAG = "InAppReviewHelper"
        private const val PREFS_NAME = "play_in_app_review_prefs"
        private const val KEY_LAST_REVIEW_TIMESTAMP = "key_last_review_timestamp"
        private const val KEY_SUCCESS_ACTION_COUNT = "key_success_action_count"

        /**
         * Minimum number of successful core user actions before triggering the review flow.
         */
        const val DEFAULT_MIN_SUCCESS_ACTIONS = 3

        /**
         * Minimum cooldown days between in-app review requests to avoid spamming the user.
         */
        const val DEFAULT_COOLDOWN_DAYS = 14

        /**
         * Session-level guard to guarantee review flow is requested at most ONCE per app process session.
         */
        @Volatile
        private var hasPromptedInCurrentSession = false
    }

    /**
     * Increments the internal successful action counter and checks if conditions are met
     * to trigger the native Google Play Review bottom sheet.
     *
     * Call this function directly after a core success moment (e.g., task completion,
     * Pomodoro session finished, project created).
     *
     * @param minActionsRequired Threshold of successful actions before prompting (default: 3).
     * @param cooldownDays Minimum days required since the last review prompt (default: 14).
     * @param onFlowComplete Callback invoked when the review flow finishes (success or silent fallback).
     */
    fun recordSuccessEventAndCheckReview(
        minActionsRequired: Int = DEFAULT_MIN_SUCCESS_ACTIONS,
        cooldownDays: Int = DEFAULT_COOLDOWN_DAYS,
        onFlowComplete: () -> Unit = {}
    ) {
        val currentCount = prefs.getInt(KEY_SUCCESS_ACTION_COUNT, 0) + 1
        prefs.edit().putInt(KEY_SUCCESS_ACTION_COUNT, currentCount).apply()
        Log.d(TAG, "Recorded user success event. Total count in cycle: $currentCount")

        if (isEligibleForReview(minActionsRequired, cooldownDays)) {
            tryRequestReview(force = false, onFlowComplete = onFlowComplete)
        } else {
            onFlowComplete()
        }
    }

    /**
     * Checks if the app is currently eligible to request a review based on cooldown rules.
     */
    fun isEligibleForReview(
        minActionsRequired: Int = DEFAULT_MIN_SUCCESS_ACTIONS,
        cooldownDays: Int = DEFAULT_COOLDOWN_DAYS
    ): Boolean {
        // Guard 1: Never trigger more than once in the same session
        if (hasPromptedInCurrentSession) {
            Log.d(TAG, "Review ineligible: Already prompted in current session.")
            return false
        }

        // Guard 2: Minimum actions threshold
        val actionCount = prefs.getInt(KEY_SUCCESS_ACTION_COUNT, 0)
        if (actionCount < minActionsRequired) {
            Log.d(TAG, "Review ineligible: Action count ($actionCount) < required ($minActionsRequired).")
            return false
        }

        // Guard 3: Cooldown period
        val lastTimestamp = prefs.getLong(KEY_LAST_REVIEW_TIMESTAMP, 0L)
        if (lastTimestamp > 0L) {
            val elapsedMillis = System.currentTimeMillis() - lastTimestamp
            val cooldownMillis = TimeUnit.DAYS.toMillis(cooldownDays.toLong())
            if (elapsedMillis < cooldownMillis) {
                val remainingDays = TimeUnit.MILLISECONDS.toDays(cooldownMillis - elapsedMillis)
                Log.d(TAG, "Review ineligible: Cooldown active ($remainingDays days remaining).")
                return false
            }
        }

        return true
    }

    /**
     * Initiates the native Google Play In-App Review flow.
     *
     * 1. Calls [ReviewManager.requestReviewFlow] to fetch [ReviewInfo].
     * 2. Calls [ReviewManager.launchReviewFlow] with the active [Activity].
     * 3. Upon completion, resets counters and updates the cooldown timestamp.
     *
     * Note: Google Play never confirms whether the user gave a rating, submitted a review,
     * or dismissed the dialog. The API callback always marks flow completion, and your app
     * should proceed with normal flow regardless.
     *
     * @param force If true, skips cooldown and action count checks (useful for explicit "Rate on Play Store" settings item).
     * @param onFlowComplete Invoked when the review flow completes or fails.
     */
    fun tryRequestReview(
        force: Boolean = false,
        onFlowComplete: () -> Unit = {}
    ) {
        val activity = activityRef.get()
        if (activity == null || activity.isFinishing || activity.isDestroyed) {
            Log.w(TAG, "tryRequestReview aborted: Activity is null, finishing, or destroyed.")
            onFlowComplete()
            return
        }

        if (!force && !isEligibleForReview()) {
            onFlowComplete()
            return
        }

        Log.i(TAG, "Requesting In-App Review flow from Google Play...")
        val request = reviewManager.requestReviewFlow()

        request.addOnCompleteListener { task ->
            if (task.isSuccessful) {
                val reviewInfo: ReviewInfo = task.result
                val currentActivity = activityRef.get()
                if (currentActivity == null || currentActivity.isFinishing || currentActivity.isDestroyed) {
                    Log.w(TAG, "Activity destroyed before review flow could launch.")
                    onFlowComplete()
                    return@addOnCompleteListener
                }

                Log.i(TAG, "Launching native Google Play review sheet...")
                val flow = reviewManager.launchReviewFlow(currentActivity, reviewInfo)
                flow.addOnCompleteListener { _ ->
                    // Google Play API behavior: Always proceed regardless of what user did
                    Log.i(TAG, "In-app review flow finished.")
                    markPromptSuccessful()
                    onFlowComplete()
                }
            } else {
                // Fail silently per requirement: Never show error toasts or custom fallback dialogs
                val exception = task.exception
                Log.w(TAG, "requestReviewFlow failed silently: ${exception?.message}")
                onFlowComplete()
            }
        }
    }

    /**
     * Updates timestamps and resets success action counters after a prompt attempt.
     */
    private fun markPromptSuccessful() {
        hasPromptedInCurrentSession = true
        prefs.edit()
            .putLong(KEY_LAST_REVIEW_TIMESTAMP, System.currentTimeMillis())
            .putInt(KEY_SUCCESS_ACTION_COUNT, 0)
            .apply()
        Log.d(TAG, "Cooldown timestamp updated and success action count reset.")
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Coroutine Suspend Extension
    // ─────────────────────────────────────────────────────────────────────────

    /**
     * Suspending coroutine version of the review request flow.
     *
     * @param force If true, bypasses cooldown checks.
     * @return `true` if review sheet was presented, `false` if skipped or failed silently.
     */
    suspend fun requestAndLaunchReview(force: Boolean = false): Boolean {
        val activity = activityRef.get() ?: return false
        if (activity.isFinishing || activity.isDestroyed) return false
        if (!force && !isEligibleForReview()) return false

        return try {
            val reviewInfo = reviewManager.requestReviewFlow().await()
            val currentActivity = activityRef.get() ?: return false
            if (currentActivity.isFinishing || currentActivity.isDestroyed) return false

            reviewManager.launchReviewFlow(currentActivity, reviewInfo).await()
            markPromptSuccessful()
            true
        } catch (e: Exception) {
            Log.w(TAG, "requestAndLaunchReview failed silently: ${e.message}")
            false
        }
    }
}
