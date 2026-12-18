package com.taskmitra.application

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.os.PowerManager
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import androidx.core.app.NotificationCompat
import java.io.File
import java.io.RandomAccessFile
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.sqrt

/**
 * Foreground service for continuous, chunked, crash-safe meeting audio recording.
 * Records 16kHz 16-bit mono PCM WAV in sequential chunks (default 30s) with no arbitrary duration limit.
 */
class MitraRecordingService : Service() {

    companion object {
        const val ACTION_START = "com.taskmitra.application.mitra.START"
        const val ACTION_PAUSE = "com.taskmitra.application.mitra.PAUSE"
        const val ACTION_RESUME = "com.taskmitra.application.mitra.RESUME"
        const val ACTION_STOP = "com.taskmitra.application.mitra.STOP"

        const val EXTRA_MEETING_ID = "meetingId"
        const val EXTRA_OUTPUT_DIR = "outputDir"
        const val EXTRA_CHUNK_SECONDS = "chunkSeconds"
        const val EXTRA_MEETING_TITLE = "meetingTitle"
        const val EXTRA_LANGUAGE = "language"

        private const val CHANNEL_ID = "mitra_recording_channel"
        private const val NOTIFICATION_ID = 4108
        private const val SAMPLE_RATE = 16000
        private const val CHANNELS = 1
        private const val BITS_PER_SAMPLE = 16

        @Volatile
        var isServiceRunning: Boolean = false
            private set

        @Volatile
        var currentMeetingId: String? = null
            private set

        @Volatile
        var eventListener: ((Map<String, Any?>) -> Unit)? = null
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private val isRecording = AtomicBoolean(false)
    private val isPaused = AtomicBoolean(false)

    private var audioRecord: AudioRecord? = null
    private var recordingThread: Thread? = null
    private var wakeLock: PowerManager.WakeLock? = null
    private var speechRecognizer: SpeechRecognizer? = null
    private var sttActive = AtomicBoolean(false)
    @Volatile
    private var sttPipeOut: ParcelFileDescriptor.AutoCloseOutputStream? = null
    private var sttPipeRead: ParcelFileDescriptor? = null
    private var sttUsePipe: Boolean = Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU
    private var sttAudioRetryCount: Int = 0
    private var sttLanguageTag: String = "en-IN"
    private var lastPartialText: String = ""

    private var meetingId: String = ""
    private var meetingTitle: String = "Mitra Meeting"
    private var outputDirPath: String = ""
    private var chunkDurationSeconds: Int = 30

    private var totalRecordedSamples: Long = 0L
    private var currentChunkSequence: Int = 1

    override fun onCreate() {
        super.onCreate()
        createNotificationChannel()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_START -> {
                val mId = intent.getStringExtra(EXTRA_MEETING_ID) ?: return START_NOT_STICKY
                val dir = intent.getStringExtra(EXTRA_OUTPUT_DIR) ?: return START_NOT_STICKY
                val title = intent.getStringExtra(EXTRA_MEETING_TITLE) ?: "Mitra Meeting"
                val chunkSec = intent.getIntExtra(EXTRA_CHUNK_SECONDS, 30).coerceIn(10, 120)
                val lang = intent.getStringExtra(EXTRA_LANGUAGE) ?: "en-IN"
                startRecordingSession(mId, title, dir, chunkSec, lang)
            }
            ACTION_PAUSE -> pauseRecording()
            ACTION_RESUME -> resumeRecording()
            ACTION_STOP -> stopRecordingSession()
        }
        return START_STICKY
    }

    private fun startRecordingSession(
        mId: String,
        title: String,
        dirPath: String,
        chunkSec: Int,
        languageTag: String
    ) {
        if (isRecording.get()) {
            emitEvent(mapOf(
                "type" to "state",
                "meetingId" to meetingId,
                "state" to if (isPaused.get()) "paused" else "recording",
                "elapsedSeconds" to (totalRecordedSamples / SAMPLE_RATE).toInt()
            ))
            return
        }

        meetingId = mId
        meetingTitle = title
        outputDirPath = dirPath
        chunkDurationSeconds = chunkSec
        sttLanguageTag = languageTag
        sttUsePipe = Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU
        sttAudioRetryCount = 0
        lastPartialText = ""
        totalRecordedSamples = 0L
        currentChunkSequence = 1
        isPaused.set(false)
        isRecording.set(true)
        isServiceRunning = true
        currentMeetingId = mId

        File(dirPath).mkdirs()

        val notification = buildNotification("Listening • 00:00", paused = false)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(
                    NOTIFICATION_ID,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE
                )
            } else {
                startForeground(NOTIFICATION_ID, notification)
            }
        } catch (e: Exception) {
            isRecording.set(false)
            isServiceRunning = false
            currentMeetingId = null
            emitEvent(mapOf(
                "type" to "error",
                "meetingId" to meetingId,
                "message" to "Could not start foreground recording: ${e.message ?: "permission/service error"}"
            ))
            stopSelf()
            return
        }

        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        wakeLock = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "TaskMitra:MitraRecording").apply {
            acquire(6 * 60 * 60 * 1000L) // Up to 6h safety timeout
        }

        val minBuf = AudioRecord.getMinBufferSize(
            SAMPLE_RATE,
            AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT
        ).coerceAtLeast(SAMPLE_RATE * 2 / 4)

        val recorder = createAudioRecord(minBuf * 2)
        if (recorder == null) {
            emitEvent(mapOf(
                "type" to "error",
                "meetingId" to meetingId,
                "message" to "Failed to initialize microphone AudioRecord."
            ))
            stopRecordingSession()
            return
        }

        try {
            audioRecord = recorder
            recorder.startRecording()
        } catch (e: Exception) {
            try { recorder.release() } catch (_: Exception) {}
            audioRecord = null
            emitEvent(mapOf(
                "type" to "error",
                "meetingId" to meetingId,
                "message" to "Failed to start microphone recording: ${e.message ?: "AudioRecord error"}"
            ))
            stopRecordingSession()
            return
        }

        emitEvent(mapOf(
            "type" to "state",
            "meetingId" to meetingId,
            "state" to "recording",
            "elapsedSeconds" to 0
        ))

        recordingThread = Thread({
            runRecordingLoop(recorder, minBuf)
        }, "MitraAudioRecorderThread").apply { start() }

        startLiveSpeechRecognizer()
    }

    private fun createAudioRecord(bufferSizeInBytes: Int): AudioRecord? {
        val sources = intArrayOf(
            MediaRecorder.AudioSource.MIC,
            MediaRecorder.AudioSource.VOICE_RECOGNITION,
            MediaRecorder.AudioSource.DEFAULT
        )
        for (source in sources) {
            try {
                val candidate = AudioRecord(
                    source,
                    SAMPLE_RATE,
                    AudioFormat.CHANNEL_IN_MONO,
                    AudioFormat.ENCODING_PCM_16BIT,
                    bufferSizeInBytes
                )
                if (candidate.state == AudioRecord.STATE_INITIALIZED) {
                    return candidate
                }
                candidate.release()
            } catch (_: Exception) {
            }
        }
        return null
    }

    private fun runRecordingLoop(recorder: AudioRecord, bufferBytes: Int) {
        val buffer = ByteArray(bufferBytes)
        val samplesPerChunk = SAMPLE_RATE.toLong() * chunkDurationSeconds.toLong()

        var chunkFile: File? = null
        var chunkRaf: RandomAccessFile? = null
        var chunkSamples: Long = 0L
        var chunkStartSec = 0
        var lastUiTickMs = 0L

        fun openNextChunk() {
            val fileName = "chunk_${currentChunkSequence.toString().padStart(4, '0')}.wav"
            val file = File(outputDirPath, fileName)
            val raf = RandomAccessFile(file, "rw")
            raf.setLength(0L)
            writeWavHeader(raf, 0L)
            chunkFile = file
            chunkRaf = raf
            chunkSamples = 0L
            chunkStartSec = (totalRecordedSamples / SAMPLE_RATE).toInt()
        }

        fun closeCurrentChunk() {
            val raf = chunkRaf ?: return
            val file = chunkFile ?: return
            try {
                val dataBytes = chunkSamples * 2L
                updateWavHeader(raf, dataBytes)
                raf.close()
                if (chunkSamples > 0L) {
                    val durationSec = (chunkSamples / SAMPLE_RATE).toInt().coerceAtLeast(1)
                    val endSec = chunkStartSec + durationSec
                    emitEvent(mapOf(
                        "type" to "chunk_ready",
                        "meetingId" to meetingId,
                        "sequenceNumber" to currentChunkSequence,
                        "filePath" to file.absolutePath,
                        "startOffsetSeconds" to chunkStartSec,
                        "endOffsetSeconds" to endSec,
                        "durationSeconds" to durationSec
                    ))
                    currentChunkSequence += 1
                } else {
                    file.delete()
                }
            } catch (_: Exception) {
            } finally {
                chunkRaf = null
                chunkFile = null
                chunkSamples = 0L
            }
        }

        try {
            openNextChunk()
            while (isRecording.get()) {
                if (isPaused.get()) {
                    Thread.sleep(100)
                    continue
                }

                val read = recorder.read(buffer, 0, buffer.size)
                if (read > 0) {
                    chunkRaf?.write(buffer, 0, read)
                    try {
                        sttPipeOut?.write(buffer, 0, read)
                    } catch (_: Exception) {
                        try { sttPipeOut?.close() } catch (_: Exception) {}
                        sttPipeOut = null
                    }
                    val samplesRead = (read / 2).toLong()
                    chunkSamples += samplesRead
                    totalRecordedSamples += samplesRead

                    val nowMs = System.currentTimeMillis()
                    if (nowMs - lastUiTickMs >= 150) {
                        lastUiTickMs = nowMs
                        val amp = computeNormalizedRms(buffer, read)
                        val elapsedSec = (totalRecordedSamples / SAMPLE_RATE).toInt()
                        emitEvent(mapOf(
                            "type" to "telemetry",
                            "meetingId" to meetingId,
                            "amplitude" to amp,
                            "elapsedSeconds" to elapsedSec
                        ))
                        updateNotification(elapsedSec, paused = false)
                    }

                    if (chunkSamples >= samplesPerChunk) {
                        closeCurrentChunk()
                        if (isRecording.get()) {
                            openNextChunk()
                        }
                    }
                }
            }
        } catch (e: Exception) {
            emitEvent(mapOf(
                "type" to "error",
                "meetingId" to meetingId,
                "message" to (e.message ?: "Recording loop interrupted")
            ))
        } finally {
            closeCurrentChunk()
        }
    }

    private fun pauseRecording() {
        if (!isRecording.get() || isPaused.get()) return
        isPaused.set(true)
        stopLiveSpeechRecognizer()
        val elapsedSec = (totalRecordedSamples / SAMPLE_RATE).toInt()
        updateNotification(elapsedSec, paused = true)
        emitEvent(mapOf(
            "type" to "state",
            "meetingId" to meetingId,
            "state" to "paused",
            "elapsedSeconds" to elapsedSec
        ))
    }

    private fun resumeRecording() {
        if (!isRecording.get() || !isPaused.get()) return
        isPaused.set(false)
        startLiveSpeechRecognizer()
        val elapsedSec = (totalRecordedSamples / SAMPLE_RATE).toInt()
        updateNotification(elapsedSec, paused = false)
        emitEvent(mapOf(
            "type" to "state",
            "meetingId" to meetingId,
            "state" to "recording",
            "elapsedSeconds" to elapsedSec
        ))
    }

    private fun stopRecordingSession() {
        if (!isRecording.getAndSet(false)) {
            stopSelf()
            return
        }
        isPaused.set(false)
        stopLiveSpeechRecognizer()
        try {
            audioRecord?.stop()
            audioRecord?.release()
        } catch (_: Exception) {
        }
        audioRecord = null

        try {
            recordingThread?.join(1500)
        } catch (_: Exception) {
        }
        recordingThread = null

        try {
            if (wakeLock?.isHeld == true) {
                wakeLock?.release()
            }
        } catch (_: Exception) {
        }
        wakeLock = null

        val elapsedSec = (totalRecordedSamples / SAMPLE_RATE).toInt()
        isServiceRunning = false
        currentMeetingId = null

        emitEvent(mapOf(
            "type" to "state",
            "meetingId" to meetingId,
            "state" to "stopped",
            "elapsedSeconds" to elapsedSec
        ))

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
        stopSelf()
    }

    override fun onDestroy() {
        stopRecordingSession()
        super.onDestroy()
    }

    private fun emitEvent(payload: Map<String, Any?>) {
        mainHandler.post {
            eventListener?.invoke(payload)
        }
    }

    private fun startLiveSpeechRecognizer() {
        mainHandler.post {
            if (!isRecording.get() || isPaused.get()) return@post
            if (!SpeechRecognizer.isRecognitionAvailable(this)) {
                emitEvent(mapOf(
                    "type" to "stt_status",
                    "meetingId" to meetingId,
                    "status" to "Audio saved offline (no device SpeechRecognizer)"
                ))
                return@post
            }
            try {
                speechRecognizer?.destroy()
                val sr = SpeechRecognizer.createSpeechRecognizer(this)
                speechRecognizer = sr
                sttActive.set(true)
                sr.setRecognitionListener(object : RecognitionListener {
                    override fun onReadyForSpeech(params: Bundle?) {
                        emitEvent(mapOf(
                            "type" to "stt_status",
                            "meetingId" to meetingId,
                            "status" to "Live Speech-to-Text active"
                        ))
                    }
                    override fun onBeginningOfSpeech() {}
                    override fun onRmsChanged(rmsdB: Float) {}
                    override fun onBufferReceived(buffer: ByteArray?) {}
                    override fun onEndOfSpeech() {}
                    override fun onEvent(eventType: Int, params: Bundle?) {}

                    override fun onPartialResults(partialResults: Bundle?) {
                        val matches = partialResults?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                        val text = matches?.firstOrNull()?.trim() ?: return
                        if (text.isNotEmpty()) {
                            lastPartialText = text
                            val elapsedSec = (totalRecordedSamples / SAMPLE_RATE).toInt()
                            emitEvent(mapOf(
                                "type" to "partial_transcript",
                                "meetingId" to meetingId,
                                "text" to text,
                                "elapsedSeconds" to elapsedSec
                            ))
                        }
                    }

                    override fun onResults(results: Bundle?) {
                        closeSttPipe()
                        sttAudioRetryCount = 0
                        val matches = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                        val text = matches?.firstOrNull()?.trim()
                        val finalText = if (!text.isNullOrEmpty()) text else lastPartialText
                        lastPartialText = ""
                        if (finalText.isNotEmpty()) {
                            val elapsedSec = (totalRecordedSamples / SAMPLE_RATE).toInt()
                            emitEvent(mapOf(
                                "type" to "transcript",
                                "meetingId" to meetingId,
                                "text" to finalText,
                                "elapsedSeconds" to elapsedSec
                            ))
                        }
                        scheduleNextListen(150L)
                    }

                    override fun onError(error: Int) {
                        closeSttPipe()
                        if (!isRecording.get() || isPaused.get()) return

                        if (error == SpeechRecognizer.ERROR_NO_MATCH ||
                            error == SpeechRecognizer.ERROR_SPEECH_TIMEOUT) {
                            flushPendingPartialTranscript()
                            scheduleNextListen(150L)
                            return
                        }

                        if (error == SpeechRecognizer.ERROR_LANGUAGE_NOT_SUPPORTED ||
                            error == SpeechRecognizer.ERROR_LANGUAGE_UNAVAILABLE) {
                            sttLanguageTag = ""
                            scheduleNextListen(200L)
                            return
                        }

                        if (error == SpeechRecognizer.ERROR_AUDIO ||
                            error == SpeechRecognizer.ERROR_CLIENT ||
                            error == SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS) {
                            // On Android 13+, AudioRecord holds the mic so direct mic STT conflicts;
                            // retry pipe briefly before falling back to offline chunk recording.
                            if (sttAudioRetryCount < 2) {
                                sttAudioRetryCount++
                                scheduleNextListen(600L)
                                return
                            }
                            emitEvent(mapOf(
                                "type" to "stt_status",
                                "meetingId" to meetingId,
                                "status" to "Audio saved offline (live STT unavailable on this device)"
                            ))
                            return
                        }

                        val delay = if (error == SpeechRecognizer.ERROR_RECOGNIZER_BUSY) 500L else 250L
                        scheduleNextListen(delay)
                    }
                })
                beginListeningInternal()
            } catch (e: Exception) {
                emitEvent(mapOf(
                    "type" to "stt_status",
                    "meetingId" to meetingId,
                    "status" to "Audio saved offline (${e.message ?: "STT unavailable"})"
                ))
            }
        }
    }

    private fun flushPendingPartialTranscript() {
        val pending = lastPartialText.trim()
        lastPartialText = ""
        if (pending.isNotEmpty()) {
            val elapsedSec = (totalRecordedSamples / SAMPLE_RATE).toInt()
            emitEvent(mapOf(
                "type" to "transcript",
                "meetingId" to meetingId,
                "text" to pending,
                "elapsedSeconds" to elapsedSec
            ))
        }
    }

    private fun closeSttPipe() {
        try { sttPipeOut?.close() } catch (_: Exception) {}
        sttPipeOut = null
        try { sttPipeRead?.close() } catch (_: Exception) {}
        sttPipeRead = null
    }

    private fun beginListeningInternal() {
        val sr = speechRecognizer ?: return
        if (!isRecording.get() || isPaused.get() || !sttActive.get()) return
        closeSttPipe()
        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            if (sttLanguageTag.isNotBlank()) {
                putExtra(RecognizerIntent.EXTRA_LANGUAGE, sttLanguageTag)
            }
            putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
            putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_COMPLETE_SILENCE_LENGTH_MILLIS, 2500L)
            putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_POSSIBLY_COMPLETE_SILENCE_LENGTH_MILLIS, 2000L)
            if (sttUsePipe && Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                try {
                    val pipe = ParcelFileDescriptor.createPipe()
                    sttPipeOut = ParcelFileDescriptor.AutoCloseOutputStream(pipe[1])
                    sttPipeRead = pipe[0]
                    putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE, pipe[0])
                    putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_CHANNEL_COUNT, 1)
                    putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_ENCODING, AudioFormat.ENCODING_PCM_16BIT)
                    putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_SAMPLING_RATE, SAMPLE_RATE)
                } catch (_: Exception) {
                    sttUsePipe = false
                }
            }
        }
        try {
            sr.startListening(intent)
        } catch (_: Exception) {
        } finally {
            // Remote RecognitionService now owns the duplicated Binder FD; close our local read end.
            try { sttPipeRead?.close() } catch (_: Exception) {}
            sttPipeRead = null
        }
    }

    private fun scheduleNextListen(delayMs: Long) {
        if (!isRecording.get() || isPaused.get() || !sttActive.get()) return
        mainHandler.postDelayed({
            beginListeningInternal()
        }, delayMs)
    }

    private fun stopLiveSpeechRecognizer() {
        sttActive.set(false)
        closeSttPipe()
        mainHandler.post {
            flushPendingPartialTranscript()
            try {
                speechRecognizer?.cancel()
                speechRecognizer?.destroy()
            } catch (_: Exception) {}
            speechRecognizer = null
        }
    }

    private fun computeNormalizedRms(bytes: ByteArray, length: Int): Double {
        var sumSq = 0.0
        var count = 0
        var i = 0
        while (i + 1 < length) {
            val sample = ((bytes[i + 1].toInt() shl 8) or (bytes[i].toInt() and 0xFF)).toShort()
            val norm = sample / 32768.0
            sumSq += norm * norm
            count++
            i += 2
        }
        if (count == 0) return 0.0
        val rms = sqrt(sumSq / count)
        return (rms * 3.5).coerceIn(0.0, 1.0)
    }

    private fun writeWavHeader(raf: RandomAccessFile, dataLength: Long) {
        val byteRate = SAMPLE_RATE * CHANNELS * BITS_PER_SAMPLE / 8
        val header = ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN)
        header.put("RIFF".toByteArray(Charsets.US_ASCII))
        header.putInt((36 + dataLength).toInt())
        header.put("WAVE".toByteArray(Charsets.US_ASCII))
        header.put("fmt ".toByteArray(Charsets.US_ASCII))
        header.putInt(16) // PCM chunk size
        header.putShort(1.toShort()) // PCM format
        header.putShort(CHANNELS.toShort())
        header.putInt(SAMPLE_RATE)
        header.putInt(byteRate)
        header.putShort((CHANNELS * BITS_PER_SAMPLE / 8).toShort())
        header.putShort(BITS_PER_SAMPLE.toShort())
        header.put("data".toByteArray(Charsets.US_ASCII))
        header.putInt(dataLength.toInt())
        raf.seek(0)
        raf.write(header.array())
    }

    private fun updateWavHeader(raf: RandomAccessFile, dataLength: Long) {
        raf.seek(4)
        raf.write(ByteBuffer.allocate(4).order(ByteOrder.LITTLE_ENDIAN).putInt((36 + dataLength).toInt()).array())
        raf.seek(40)
        raf.write(ByteBuffer.allocate(4).order(ByteOrder.LITTLE_ENDIAN).putInt(dataLength.toInt()).array())
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Mitra Intelligence Recording",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Shows active meeting recording status"
                setShowBadge(false)
            }
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.createNotificationChannel(channel)
        }
    }

    private fun updateNotification(elapsedSec: Int, paused: Boolean) {
        try {
            val h = elapsedSec / 3600
            val m = (elapsedSec % 3600) / 60
            val s = elapsedSec % 60
            val timeText = if (h > 0) {
                String.format(java.util.Locale.US, "%02d:%02d:%02d", h, m, s)
            } else {
                String.format(java.util.Locale.US, "%02d:%02d", m, s)
            }
            val statusText = if (paused) "Paused • $timeText" else "Recording • $timeText"
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.notify(NOTIFICATION_ID, buildNotification(statusText, paused))
        } catch (_: Exception) {
        }
    }

    private fun buildNotification(statusText: String, paused: Boolean): Notification {
        val openIntent = packageManager.getLaunchIntentForPackage(packageName)
        val openPending = PendingIntent.getActivity(
            this,
            0,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val toggleIntent = Intent(this, MitraRecordingService::class.java).apply {
            action = if (paused) ACTION_RESUME else ACTION_PAUSE
        }
        val togglePending = PendingIntent.getService(
            this,
            1,
            toggleIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val stopIntent = Intent(this, MitraRecordingService::class.java).apply {
            action = ACTION_STOP
        }
        val stopPending = PendingIntent.getService(
            this,
            2,
            stopIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("Mitra Intelligence • $meetingTitle")
            .setContentText(statusText)
            .setSmallIcon(android.R.drawable.ic_btn_speak_now)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(openPending)
            .addAction(
                0,
                if (paused) "Resume" else "Pause",
                togglePending
            )
            .addAction(0, "End Meeting", stopPending)
            .build()
    }
}
