package com.taskmitra.application

import android.Manifest
import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import android.net.Uri
import android.os.Build
import kotlin.concurrent.thread
import kotlin.math.PI
import kotlin.math.sin
import kotlin.random.Random
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import com.taskmitra.application.widget.WidgetRefreshWorker
import com.taskmitra.application.widget.WidgetSyncBridge
import com.taskmitra.application.widget.WidgetUndoStore

class MainActivity : FlutterActivity() {
    private val channelName = "com.taskmitra.application/ecosystem"
    private val mitraMethodChannel = "com.taskmitra.application/mitra_audio"
    private val mitraEventChannel = "com.taskmitra.application/mitra_audio_events"
    private val focusAudioChannel = "com.taskmitra.application/focus_audio"

    @Volatile
    private var focusAudioRunning = false
    private var focusAudioThread: Thread? = null
    private var focusAudioTrack: AudioTrack? = null

    private val micPermissionReqCode = 4109
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var mitraEventSink: EventChannel.EventSink? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        WidgetRefreshWorker.ensureScheduled(this)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, WidgetSyncBridge.METHOD_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "notifyDataChanged" -> {
                        WidgetUndoStore.pruneExpired(this)
                        WidgetSyncBridge.refreshAllWidgets(this)
                        result.success(true)
                    }
                    "syncFocusService" -> {
                        com.taskmitra.application.widget.FocusTimerService.dispatch(
                            this,
                            com.taskmitra.application.widget.FocusTimerService.ACTION_SYNC_FROM_APP
                        )
                        WidgetSyncBridge.refreshAllWidgets(this)
                        result.success(true)
                    }
                    "openAppSettings" -> {
                        val intent = Intent(android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                            data = Uri.fromParts("package", packageName, null)
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(intent)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, WidgetSyncBridge.EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    WidgetSyncBridge.setEventSink(events)
                }

                override fun onCancel(arguments: Any?) {
                    WidgetSyncBridge.setEventSink(null)
                }
            })

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getAppMetadata" -> {
                        try {
                            val pkgInfo = getPackageInfoCompat()
                            val versionName = pkgInfo.versionName ?: "1.0.0"
                            val buildNumber = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                                pkgInfo.longVersionCode.toString()
                            } else {
                                @Suppress("DEPRECATION")
                                pkgInfo.versionCode.toString()
                            }
                            val appName = applicationInfo.loadLabel(packageManager).toString()
                            result.success(
                                mapOf(
                                    "versionName" to versionName,
                                    "buildNumber" to buildNumber,
                                    "packageName" to packageName,
                                    "appName" to appName,
                                )
                            )
                        } catch (e: Exception) {
                            result.error("METADATA_ERROR", e.message, null)
                        }
                    }

                    "shareApp" -> {
                        val text = call.argument<String>("text")
                        val subject = call.argument<String>("subject")
                        if (text.isNullOrBlank()) {
                            result.error("INVALID_ARGS", "Share text is required", null)
                            return@setMethodCallHandler
                        }
                        try {
                            val sendIntent = Intent(Intent.ACTION_SEND).apply {
                                type = "text/plain"
                                putExtra(Intent.EXTRA_TEXT, text)
                                if (!subject.isNullOrBlank()) {
                                    putExtra(Intent.EXTRA_SUBJECT, subject)
                                }
                            }
                            val chooser = Intent.createChooser(sendIntent, "Share $subject")
                            startActivity(chooser)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("SHARE_ERROR", e.message, null)
                        }
                    }

                    "openUrl" -> {
                        val url = call.argument<String>("url")
                        if (url.isNullOrBlank()) {
                            result.error("INVALID_ARGS", "URL is required", null)
                            return@setMethodCallHandler
                        }
                        try {
                            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("OPEN_URL_ERROR", e.message, null)
                        }
                    }

                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, mitraEventChannel)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    mitraEventSink = events
                    MitraRecordingService.eventListener = { payload ->
                        mitraEventSink?.success(payload)
                    }
                }

                override fun onCancel(arguments: Any?) {
                    mitraEventSink = null
                    MitraRecordingService.eventListener = null
                }
            })

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, mitraMethodChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "hasMicPermission" -> {
                        val granted = ContextCompat.checkSelfPermission(
                            this,
                            Manifest.permission.RECORD_AUDIO
                        ) == PackageManager.PERMISSION_GRANTED
                        result.success(granted)
                    }

                    "requestMicPermission" -> {
                        val micGranted = ContextCompat.checkSelfPermission(
                            this,
                            Manifest.permission.RECORD_AUDIO
                        ) == PackageManager.PERMISSION_GRANTED
                        if (micGranted) {
                            result.success(true)
                            return@setMethodCallHandler
                        }
                        pendingPermissionResult?.success(false)
                        pendingPermissionResult = result
                        val perms = mutableListOf(Manifest.permission.RECORD_AUDIO)
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            perms.add(Manifest.permission.POST_NOTIFICATIONS)
                        }
                        ActivityCompat.requestPermissions(
                            this,
                            perms.toTypedArray(),
                            micPermissionReqCode
                        )
                    }

                    "startRecording" -> {
                        val micGranted = ContextCompat.checkSelfPermission(
                            this,
                            Manifest.permission.RECORD_AUDIO
                        ) == PackageManager.PERMISSION_GRANTED
                        if (!micGranted) {
                            result.error("PERMISSION_DENIED", "Microphone permission is required", null)
                            return@setMethodCallHandler
                        }
                        val meetingId = call.argument<String>("meetingId")
                        val outputDir = call.argument<String>("outputDir")
                        val title = call.argument<String>("title") ?: "Mitra Meeting"
                        val chunkSeconds = call.argument<Int>("chunkSeconds") ?: 30
                        val language = call.argument<String>("language") ?: "en-IN"
                        if (meetingId.isNullOrBlank() || outputDir.isNullOrBlank()) {
                            result.error("INVALID_ARGS", "meetingId and outputDir are required", null)
                            return@setMethodCallHandler
                        }
                        val intent = Intent(this, MitraRecordingService::class.java).apply {
                            action = MitraRecordingService.ACTION_START
                            putExtra(MitraRecordingService.EXTRA_MEETING_ID, meetingId)
                            putExtra(MitraRecordingService.EXTRA_OUTPUT_DIR, outputDir)
                            putExtra(MitraRecordingService.EXTRA_MEETING_TITLE, title)
                            putExtra(MitraRecordingService.EXTRA_CHUNK_SECONDS, chunkSeconds)
                            putExtra(MitraRecordingService.EXTRA_LANGUAGE, language)
                        }
                        ContextCompat.startForegroundService(this, intent)
                        result.success(true)
                    }

                    "pauseRecording" -> {
                        val intent = Intent(this, MitraRecordingService::class.java).apply {
                            action = MitraRecordingService.ACTION_PAUSE
                        }
                        startService(intent)
                        result.success(true)
                    }

                    "resumeRecording" -> {
                        val intent = Intent(this, MitraRecordingService::class.java).apply {
                            action = MitraRecordingService.ACTION_RESUME
                        }
                        startService(intent)
                        result.success(true)
                    }

                    "stopRecording" -> {
                        val intent = Intent(this, MitraRecordingService::class.java).apply {
                            action = MitraRecordingService.ACTION_STOP
                        }
                        startService(intent)
                        result.success(true)
                    }

                    "getStatus" -> {
                        result.success(
                            mapOf(
                                "isRecording" to MitraRecordingService.isServiceRunning,
                                "meetingId" to MitraRecordingService.currentMeetingId
                            )
                        )
                    }

                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, focusAudioChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "startSound" -> {
                        val sound = call.argument<String>("sound") ?: "Rain"
                        startFocusAmbientSound(sound)
                        result.success(true)
                    }
                    "stopSound" -> {
                        stopFocusAmbientSound()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun startFocusAmbientSound(sound: String) {
        stopFocusAmbientSound()
        val sampleRate = 22050
        val minBuf = AudioTrack.getMinBufferSize(
            sampleRate,
            AudioFormat.CHANNEL_OUT_MONO,
            AudioFormat.ENCODING_PCM_16BIT
        ).coerceAtLeast(4096)

        val track = AudioTrack.Builder()
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                    .build()
            )
            .setAudioFormat(
                AudioFormat.Builder()
                    .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                    .setSampleRate(sampleRate)
                    .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                    .build()
            )
            .setBufferSizeInBytes(minBuf)
            .setTransferMode(AudioTrack.MODE_STREAM)
            .build()

        focusAudioTrack = track
        focusAudioRunning = true
        track.play()

        focusAudioThread = thread(isDaemon = true, name = "focus-ambient-audio") {
            val buf = ShortArray(minBuf / 2)
            var b0 = 0.0
            var b1 = 0.0
            var b2 = 0.0
            var sampleIndex = 0L
            val rng = Random(42)
            while (focusAudioRunning) {
                for (i in buf.indices) {
                    val white = rng.nextDouble(-1.0, 1.0)
                    val sample = when (sound) {
                        "Clock" -> {
                            val posInSec = (sampleIndex % sampleRate).toInt()
                            if (posInSec < 180) {
                                val env = 1.0 - (posInSec / 180.0)
                                sin(2.0 * PI * 900.0 * posInSec / sampleRate) * env * 0.25
                            } else {
                                0.0
                            }
                        }
                        "Cafe" -> {
                            b0 = 0.98 * b0 + white * 0.02
                            b1 = 0.92 * b1 + b0 * 0.08
                            b1 * 0.65
                        }
                        "Forest" -> {
                            b0 = 0.996 * b0 + white * 0.04
                            val swell = 0.6 + 0.4 * sin(2.0 * PI * 0.12 * sampleIndex / sampleRate)
                            b0 * swell * 0.35
                        }
                        else -> { // Rain
                            b0 = 0.997 * b0 + white * 0.029
                            b1 = 0.985 * b1 + white * 0.032
                            b2 = 0.950 * b2 + white * 0.048
                            (b0 + b1 + b2) * 0.14
                        }
                    }
                    buf[i] = (sample.coerceIn(-1.0, 1.0) * Short.MAX_VALUE).toInt().toShort()
                    sampleIndex++
                }
                if (focusAudioRunning) {
                    track.write(buf, 0, buf.size)
                }
            }
        }
    }

    private fun stopFocusAmbientSound() {
        focusAudioRunning = false
        try {
            focusAudioThread?.join(200)
        } catch (_: InterruptedException) {}
        focusAudioThread = null
        try {
            focusAudioTrack?.pause()
            focusAudioTrack?.flush()
            focusAudioTrack?.release()
        } catch (_: Exception) {}
        focusAudioTrack = null
    }

    override fun onDestroy() {
        stopFocusAmbientSound()
        super.onDestroy()
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == micPermissionReqCode) {
            val idx = permissions.indexOf(Manifest.permission.RECORD_AUDIO)
            val granted = idx >= 0 && grantResults.getOrNull(idx) == PackageManager.PERMISSION_GRANTED
            pendingPermissionResult?.success(granted)
            pendingPermissionResult = null
        }
    }

    private fun getPackageInfoCompat(): PackageInfo {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            packageManager.getPackageInfo(
                packageName,
                PackageManager.PackageInfoFlags.of(0)
            )
        } else {
            @Suppress("DEPRECATION")
            packageManager.getPackageInfo(packageName, 0)
        }
    }
}
