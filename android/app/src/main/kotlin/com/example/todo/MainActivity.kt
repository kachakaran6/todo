package com.taskmitra.application

import android.Manifest
import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "com.taskmitra.application/ecosystem"
    private val mitraMethodChannel = "com.taskmitra.application/mitra_audio"
    private val mitraEventChannel = "com.taskmitra.application/mitra_audio_events"

    private val micPermissionReqCode = 4109
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var mitraEventSink: EventChannel.EventSink? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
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
