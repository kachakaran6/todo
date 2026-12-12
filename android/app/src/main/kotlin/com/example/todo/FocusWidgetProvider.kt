package com.taskmitra.application

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.os.Build
import android.os.Bundle
import android.os.SystemClock
import android.util.SizeF
import android.view.View
import android.widget.RemoteViews
import com.taskmitra.application.widget.FocusTimerService
import com.taskmitra.application.widget.FocusTimerSnapshot
import com.taskmitra.application.widget.WidgetActionReceiver
import com.taskmitra.application.widget.WidgetConfigStore
import com.taskmitra.application.widget.WidgetDbHelper
import com.taskmitra.application.widget.WidgetPalette
import com.taskmitra.application.widget.WidgetPendingIntents
import com.taskmitra.application.widget.WidgetThemeTokens
import com.taskmitra.application.widget.WidgetUiHelper

class FocusWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (appWidgetId in appWidgetIds) {
            updateWidget(context, appWidgetManager, appWidgetId)
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle
    ) {
        updateWidget(context, appWidgetManager, appWidgetId, newOptions)
    }

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        for (id in appWidgetIds) {
            WidgetConfigStore.delete(context, id)
        }
    }

    companion object {
        fun updateWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int,
            optionsOverride: Bundle? = null
        ) {
            val config = WidgetConfigStore.load(context, appWidgetId)
            val palette = WidgetThemeTokens.resolve(context, config)
            val snap = FocusTimerService.readSnapshot(context)
            val db = WidgetDbHelper.forContext(context)
            val taskTitle = snap.taskId?.let { db.getTaskById(it)?.title }
                ?: db.getNextTask()?.title
                ?: "Free focus"

            val options = optionsOverride ?: appWidgetManager.getAppWidgetOptions(appWidgetId)
            val minWidthDp = WidgetUiHelper.getMinWidthDp(options)

            val compact = buildViews(context, appWidgetId, R.layout.widget_focus_2x2, palette, snap, taskTitle)
            val wide = buildViews(context, appWidgetId, R.layout.widget_focus_4x2, palette, snap, taskTitle)

            val views = WidgetUiHelper.buildResponsiveViews(
                sizes = mapOf(
                    SizeF(110f, 110f) to compact,
                    SizeF(220f, 110f) to wide
                ),
                fallbackProvider = {
                    if (minWidthDp in 1..190) compact else wide
                }
            )
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }

        private fun buildViews(
            context: Context,
            appWidgetId: Int,
            layoutId: Int,
            palette: WidgetPalette,
            snap: FocusTimerSnapshot,
            taskTitle: String
        ): RemoteViews {
            val views = RemoteViews(context.packageName, layoutId)
            WidgetUiHelper.setImageTintAndAlpha(views, R.id.widget_bg_tint, palette.background)
            WidgetUiHelper.setImageTintOpaque(views, R.id.widget_focus_play_bg, palette.primary)
            WidgetUiHelper.setImageTintOpaque(views, R.id.widget_focus_play_btn, palette.onPrimary)
            WidgetUiHelper.setImageTintOpaque(views, R.id.widget_focus_reset_btn, palette.mutedForeground)
            WidgetUiHelper.setImageTintOpaque(views, R.id.widget_focus_skip_btn, palette.mutedForeground)

            views.setTextViewText(R.id.widget_focus_mode, snap.kindLabel)
            views.setTextColor(R.id.widget_focus_mode, palette.primary)
            views.setTextViewText(R.id.widget_focus_cycles, "${snap.completedCycles + 1}/4")
            views.setTextColor(R.id.widget_focus_cycles, palette.mutedForeground)
            views.setTextViewText(R.id.widget_focus_task, taskTitle)
            views.setTextColor(R.id.widget_focus_task, palette.foreground)

            val isRunning = snap.status == 1
            views.setImageViewResource(
                R.id.widget_focus_play_btn,
                if (isRunning) R.drawable.ic_widget_pause else R.drawable.ic_widget_play
            )

            val nowMs = System.currentTimeMillis()
            val canLiveChronometer = isRunning &&
                (snap.kind == 3 || Build.VERSION.SDK_INT >= Build.VERSION_CODES.N)

            if (canLiveChronometer) {
                val baseElapsed = if (snap.kind == 3 && snap.startedAtMs != null) {
                    SystemClock.elapsedRealtime() - (nowMs - snap.startedAtMs).coerceAtLeast(0L)
                } else {
                    val remMs = ((snap.endsAtMs ?: nowMs) - nowMs).coerceAtLeast(0L)
                    SystemClock.elapsedRealtime() + remMs
                }
                views.setViewVisibility(R.id.widget_focus_chronometer, View.VISIBLE)
                views.setViewVisibility(R.id.widget_focus_static_time, View.GONE)
                views.setTextColor(R.id.widget_focus_chronometer, palette.foreground)
                views.setChronometer(R.id.widget_focus_chronometer, baseElapsed, null, true)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                    views.setChronometerCountDown(R.id.widget_focus_chronometer, snap.kind != 3)
                }
            } else {
                views.setViewVisibility(R.id.widget_focus_chronometer, View.GONE)
                views.setViewVisibility(R.id.widget_focus_static_time, View.VISIBLE)
                views.setChronometer(R.id.widget_focus_chronometer, SystemClock.elapsedRealtime(), null, false)
                val sec = snap.currentDisplaySeconds(nowMs)
                val mm = sec / 60
                val ss = sec % 60
                views.setTextViewText(R.id.widget_focus_static_time, String.format("%02d:%02d", mm, ss))
                views.setTextColor(R.id.widget_focus_static_time, palette.foreground)
            }

            // Deep link to Focus screen
            views.setOnClickPendingIntent(
                R.id.widget_focus_timer_tap,
                WidgetPendingIntents.deepLinkActivity(context, appWidgetId * 100 + 10, "orbit://app/focus")
            )

            // Controls
            views.setOnClickPendingIntent(
                R.id.widget_focus_play_btn,
                WidgetPendingIntents.broadcast(
                    context, appWidgetId * 100 + 11, WidgetActionReceiver.ACTION_FOCUS_START_PAUSE, appWidgetId
                )
            )
            views.setOnClickPendingIntent(
                R.id.widget_focus_reset_btn,
                WidgetPendingIntents.broadcast(
                    context, appWidgetId * 100 + 12, WidgetActionReceiver.ACTION_FOCUS_RESET, appWidgetId
                )
            )
            views.setOnClickPendingIntent(
                R.id.widget_focus_skip_btn,
                WidgetPendingIntents.broadcast(
                    context, appWidgetId * 100 + 13, WidgetActionReceiver.ACTION_FOCUS_SKIP, appWidgetId
                )
            )

            return views
        }
    }
}
