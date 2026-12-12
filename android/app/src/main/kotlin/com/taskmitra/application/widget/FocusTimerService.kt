package com.taskmitra.application.widget

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.work.ExistingWorkPolicy
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.Worker
import androidx.work.WorkerParameters
import com.taskmitra.application.R
import java.util.concurrent.TimeUnit

data class FocusTimerSnapshot(
    val kind: Int, // 0=focus, 1=shortBreak, 2=longBreak, 3=stopwatch
    val status: Int, // 0=idle, 1=running, 2=paused, 3=finished
    val endsAtMs: Long?,
    val startedAtMs: Long?,
    val pausedRemainingSec: Int,
    val taskId: String?,
    val completedCycles: Int
) {
    val kindLabel: String
        get() = when (kind) {
            1 -> "Short break"
            2 -> "Long break"
            3 -> "Stopwatch"
            else -> "Focus"
        }

    val defaultSeconds: Int
        get() = when (kind) {
            1 -> 5 * 60
            2 -> 15 * 60
            3 -> 0
            else -> 25 * 60
        }

    fun currentDisplaySeconds(nowMs: Long = System.currentTimeMillis()): Int {
        if (kind == 3) {
            return if (status == 1 && startedAtMs != null) {
                ((nowMs - startedAtMs) / 1000L).toInt().coerceIn(0, 86400)
            } else {
                pausedRemainingSec
            }
        }
        return if (status == 1 && endsAtMs != null) {
            ((endsAtMs - nowMs) / 1000L).toInt().coerceIn(0, defaultSeconds)
        } else {
            pausedRemainingSec
        }
    }
}

object FocusTimerService {
    private const val FLUTTER_PREFS = "FlutterSharedPreferences"
    private const val K_KIND = "flutter.focus_kind"
    private const val K_STATUS = "flutter.focus_status"
    private const val K_ENDS_AT = "flutter.focus_ends_at"
    private const val K_STARTED_AT = "flutter.focus_started_at"
    private const val K_PAUSED_REM = "flutter.focus_paused_remaining"
    private const val K_TASK_ID = "flutter.focus_task_id"
    private const val K_CYCLES = "flutter.focus_cycles"

    private const val CHANNEL_ID = "taskmitra_focus_timer"
    private const val NOTIF_ID = 4201
    private const val FINISH_WORK_NAME = "taskmitra_focus_finish"

    const val ACTION_SYNC_FROM_APP = "com.taskmitra.application.widget.FOCUS_SYNC_FROM_APP"

    fun readSnapshot(context: Context): FocusTimerSnapshot {
        val prefs = context.getSharedPreferences(FLUTTER_PREFS, Context.MODE_PRIVATE)
        val kind = readLongCompat(prefs, K_KIND, 0L).toInt().coerceIn(0, 3)
        var status = readLongCompat(prefs, K_STATUS, 0L).toInt().coerceIn(0, 3)
        val endsAt = if (prefs.contains(K_ENDS_AT)) readLongCompat(prefs, K_ENDS_AT, 0L) else null
        val startedAt = if (prefs.contains(K_STARTED_AT)) readLongCompat(prefs, K_STARTED_AT, 0L) else null
        val defaultSec = when (kind) {
            1 -> 5 * 60
            2 -> 15 * 60
            3 -> 0
            else -> 25 * 60
        }
        val pausedRem = readLongCompat(prefs, K_PAUSED_REM, defaultSec.toLong()).toInt()
        val taskId = prefs.getString(K_TASK_ID, null)
        val cycles = readLongCompat(prefs, K_CYCLES, 0L).toInt().coerceIn(0, 3)

        if (status == 1 && kind != 3 && endsAt != null && endsAt <= System.currentTimeMillis()) {
            status = 3
        }

        return FocusTimerSnapshot(kind, status, endsAt, startedAt, pausedRem, taskId, cycles)
    }

    fun dispatch(context: Context, action: String, taskId: String? = null) {
        val appContext = context.applicationContext
        ensureChannel(appContext)
        when (action) {
            WidgetActionReceiver.ACTION_FOCUS_START_TASK -> startTaskFocus(appContext, taskId)
            WidgetActionReceiver.ACTION_FOCUS_START_PAUSE -> toggleStartPause(appContext)
            WidgetActionReceiver.ACTION_FOCUS_RESET -> resetTimer(appContext)
            WidgetActionReceiver.ACTION_FOCUS_SKIP -> skipPhase(appContext)
            ACTION_SYNC_FROM_APP -> syncFromApp(appContext)
        }
    }

    private fun startTaskFocus(context: Context, taskId: String?) {
        val now = System.currentTimeMillis()
        val plannedSec = 25 * 60
        val current = readSnapshot(context)
        val updated = current.copy(
            kind = 0,
            status = 1,
            endsAtMs = now + plannedSec * 1000L,
            startedAtMs = now,
            pausedRemainingSec = plannedSec,
            taskId = taskId ?: current.taskId
        )
        writeSnapshot(context, updated)
        applyRunningState(context, updated, broadcastToFlutter = true)
    }

    private fun toggleStartPause(context: Context) {
        val now = System.currentTimeMillis()
        val current = readSnapshot(context)
        if (current.status == 1) {
            val rem = current.currentDisplaySeconds(now)
            val updated = current.copy(
                status = 2,
                pausedRemainingSec = rem,
                endsAtMs = null,
                startedAtMs = null
            )
            writeSnapshot(context, updated)
            cancelFinishWork(context)
            cancelNotification(context)
            notifyAll(context, "widget_focus_pause")
        } else {
            val rem = if (current.status == 3 || (current.kind != 3 && current.pausedRemainingSec <= 0)) {
                current.defaultSeconds
            } else {
                current.pausedRemainingSec
            }
            val endsAt = if (current.kind == 3) null else now + rem * 1000L
            val startedAt = if (current.kind == 3) now - rem * 1000L else now
            val updated = current.copy(
                status = 1,
                pausedRemainingSec = rem,
                endsAtMs = endsAt,
                startedAtMs = startedAt
            )
            writeSnapshot(context, updated)
            applyRunningState(context, updated, broadcastToFlutter = true)
        }
    }

    private fun resetTimer(context: Context) {
        val current = readSnapshot(context)
        val updated = current.copy(
            status = 0,
            pausedRemainingSec = current.defaultSeconds,
            endsAtMs = null,
            startedAtMs = null
        )
        writeSnapshot(context, updated)
        cancelFinishWork(context)
        cancelNotification(context)
        notifyAll(context, "widget_focus_reset")
    }

    private fun skipPhase(context: Context) {
        val current = readSnapshot(context)
        val nextKind: Int
        val nextCycles: Int
        if (current.kind == 0) {
            nextCycles = (current.completedCycles + 1) % 4
            nextKind = if (nextCycles == 0) 2 else 1
        } else {
            nextCycles = current.completedCycles
            nextKind = 0
        }
        val nextDefault = when (nextKind) {
            1 -> 5 * 60
            2 -> 15 * 60
            else -> 25 * 60
        }
        val updated = current.copy(
            kind = nextKind,
            status = 0,
            pausedRemainingSec = nextDefault,
            endsAtMs = null,
            startedAtMs = null,
            completedCycles = nextCycles
        )
        writeSnapshot(context, updated)
        cancelFinishWork(context)
        cancelNotification(context)
        notifyAll(context, "widget_focus_skip")
    }

    private fun syncFromApp(context: Context) {
        val current = readSnapshot(context)
        if (current.status == 1) {
            applyRunningState(context, current, broadcastToFlutter = false)
        } else {
            cancelFinishWork(context)
            cancelNotification(context)
        }
    }

    private fun applyRunningState(
        context: Context,
        snap: FocusTimerSnapshot,
        broadcastToFlutter: Boolean
    ) {
        postNotification(context, snap)
        if (snap.kind != 3 && snap.endsAtMs != null) {
            val delayMs = (snap.endsAtMs - System.currentTimeMillis()).coerceAtLeast(500L)
            val req = OneTimeWorkRequestBuilder<FocusFinishWorker>()
                .setInitialDelay(delayMs, TimeUnit.MILLISECONDS)
                .build()
            WorkManager.getInstance(context).enqueueUniqueWork(
                FINISH_WORK_NAME,
                ExistingWorkPolicy.REPLACE,
                req
            )
        }
        if (broadcastToFlutter) {
            notifyAll(context, "widget_focus_start")
        }
    }

    fun onTimerCompleted(context: Context) {
        val appContext = context.applicationContext
        val current = readSnapshot(appContext)
        if (current.status != 1 && current.status != 3) return
        val nextCycles = if (current.kind == 0) (current.completedCycles + 1) % 4 else current.completedCycles
        val updated = current.copy(
            status = 3,
            pausedRemainingSec = 0,
            endsAtMs = null,
            startedAtMs = null,
            completedCycles = nextCycles
        )
        writeSnapshot(appContext, updated)
        cancelNotification(appContext)
        notifyAll(appContext, "widget_focus_finished")
    }

    private fun cancelFinishWork(context: Context) {
        WorkManager.getInstance(context).cancelUniqueWork(FINISH_WORK_NAME)
    }

    private fun writeSnapshot(context: Context, snap: FocusTimerSnapshot) {
        context.getSharedPreferences(FLUTTER_PREFS, Context.MODE_PRIVATE).edit().apply {
            putLong(K_KIND, snap.kind.toLong())
            putLong(K_STATUS, snap.status.toLong())
            putLong(K_PAUSED_REM, snap.pausedRemainingSec.toLong())
            putLong(K_CYCLES, snap.completedCycles.toLong())
            if (snap.endsAtMs != null) putLong(K_ENDS_AT, snap.endsAtMs) else remove(K_ENDS_AT)
            if (snap.startedAtMs != null) putLong(K_STARTED_AT, snap.startedAtMs) else remove(K_STARTED_AT)
            if (snap.taskId != null) putString(K_TASK_ID, snap.taskId) else remove(K_TASK_ID)
        }.apply()
    }

    private fun notifyAll(context: Context, source: String) {
        WidgetSyncBridge.refreshAllWidgets(context)
        WidgetSyncBridge.notifyFlutterFocusChanged(source)
    }

    private fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = context.getSystemService(NotificationManager::class.java)
            if (nm.getNotificationChannel(CHANNEL_ID) == null) {
                nm.createNotificationChannel(
                    NotificationChannel(
                        CHANNEL_ID,
                        "Focus Timer",
                        NotificationManager.IMPORTANCE_LOW
                    ).apply {
                        description = "Ongoing Pomodoro focus countdown"
                    }
                )
            }
        }
    }

    private fun postNotification(context: Context, snap: FocusTimerSnapshot) {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        try {
            nm.notify(NOTIF_ID, buildNotification(context, snap))
        } catch (_: SecurityException) {
        }
    }

    private fun cancelNotification(context: Context) {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.cancel(NOTIF_ID)
    }

    private fun buildNotification(context: Context, snap: FocusTimerSnapshot): Notification {
        val db = WidgetDbHelper.forContext(context)
        val taskTitle = snap.taskId?.let { db.getTaskById(it)?.title } ?: "Free focus"
        val openAppIntent = PendingIntent.getActivity(
            context,
            9001,
            Intent(Intent.ACTION_VIEW, Uri.parse("orbit://app/focus")).apply {
                setPackage(context.packageName)
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val pausePi = WidgetPendingIntents.broadcast(
            context, 9002, WidgetActionReceiver.ACTION_FOCUS_START_PAUSE
        )
        val resetPi = WidgetPendingIntents.broadcast(
            context, 9003, WidgetActionReceiver.ACTION_FOCUS_RESET
        )

        val builder = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.mipmap.launcher_icon)
            .setContentTitle("${snap.kindLabel} · $taskTitle")
            .setContentIntent(openAppIntent)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .addAction(R.drawable.ic_widget_pause, "Pause", pausePi)
            .addAction(R.drawable.ic_widget_reset, "Reset", resetPi)

        if (snap.kind != 3 && snap.endsAtMs != null) {
            builder.setWhen(snap.endsAtMs)
                .setUsesChronometer(true)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                builder.setChronometerCountDown(true)
            }
        } else if (snap.kind == 3 && snap.startedAtMs != null) {
            builder.setWhen(snap.startedAtMs)
                .setUsesChronometer(true)
        }
        return builder.build()
    }

    private fun readLongCompat(prefs: SharedPreferences, key: String, defaultVal: Long): Long {
        return try {
            prefs.getLong(key, defaultVal)
        } catch (_: ClassCastException) {
            try {
                prefs.getInt(key, defaultVal.toInt()).toLong()
            } catch (_: Exception) {
                defaultVal
            }
        }
    }
}

class FocusFinishWorker(
    appContext: Context,
    params: WorkerParameters
) : Worker(appContext, params) {
    override fun doWork(): Result {
        FocusTimerService.onTimerCompleted(applicationContext)
        return Result.success()
    }
}
