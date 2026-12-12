package com.taskmitra.application.widget

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.os.Bundle
import android.util.SizeF
import android.view.View
import android.widget.RemoteViews
import com.taskmitra.application.QuickAddWidgetProvider
import com.taskmitra.application.R

class NextTaskWidgetProvider : AppWidgetProvider() {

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
            val task = WidgetDbHelper.forContext(context).getNextTask()
            val options = optionsOverride ?: appWidgetManager.getAppWidgetOptions(appWidgetId)
            val minHeightDp = WidgetUiHelper.getMinHeightDp(options)

            val compact = buildViews(context, appWidgetId, R.layout.widget_next_task_2x1, palette, task, hasMeta = false)
            val tall = buildViews(context, appWidgetId, R.layout.widget_next_task_2x2, palette, task, hasMeta = true)

            val views = WidgetUiHelper.buildResponsiveViews(
                sizes = mapOf(
                    SizeF(110f, 50f) to compact,
                    SizeF(110f, 110f) to tall
                ),
                fallbackProvider = {
                    if (minHeightDp in 1..95) compact else tall
                }
            )
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }

        private fun buildViews(
            context: Context,
            appWidgetId: Int,
            layoutId: Int,
            palette: WidgetPalette,
            task: WidgetTask?,
            hasMeta: Boolean
        ): RemoteViews {
            val views = RemoteViews(context.packageName, layoutId)
            WidgetUiHelper.setImageTintAndAlpha(views, R.id.widget_bg_tint, palette.background)
            views.setTextColor(R.id.widget_next_label, palette.primary)

            if (task == null) {
                WidgetUiHelper.setImageTintOpaque(views, R.id.widget_next_priority_bar, palette.border)
                views.setTextViewText(R.id.widget_next_title, "All caught up")
                views.setTextColor(R.id.widget_next_title, palette.mutedForeground)
                if (hasMeta) views.setViewVisibility(R.id.widget_next_meta, View.GONE)
                views.setViewVisibility(R.id.widget_next_done_btn, View.GONE)
                views.setViewVisibility(R.id.widget_next_snooze_btn, View.GONE)
                views.setViewVisibility(R.id.widget_next_focus_btn, View.GONE)
                views.setOnClickPendingIntent(
                    R.id.widget_next_body,
                    QuickAddWidgetProvider.dialogIntent(context, appWidgetId * 100 + 20)
                )
            } else {
                WidgetUiHelper.setImageTintOpaque(views, R.id.widget_next_priority_bar, palette.priorityColor(task.priority))
                views.setTextViewText(R.id.widget_next_title, task.title)
                views.setTextColor(R.id.widget_next_title, palette.foreground)

                if (hasMeta) {
                    val parts = mutableListOf<String>()
                    if (task.isOverdue) parts.add("Overdue")
                    if (!task.dueTime.isNullOrBlank()) parts.add(task.dueTime)
                    if (!task.projectName.isNullOrBlank()) parts.add(task.projectName)
                    if (parts.isNotEmpty()) {
                        views.setViewVisibility(R.id.widget_next_meta, View.VISIBLE)
                        views.setTextViewText(R.id.widget_next_meta, parts.joinToString(" · "))
                        views.setTextColor(
                            R.id.widget_next_meta,
                            if (task.isOverdue) palette.destructive else palette.mutedForeground
                        )
                    } else {
                        views.setViewVisibility(R.id.widget_next_meta, View.GONE)
                    }
                }

                views.setViewVisibility(R.id.widget_next_done_btn, View.VISIBLE)
                views.setViewVisibility(R.id.widget_next_snooze_btn, View.VISIBLE)
                views.setViewVisibility(R.id.widget_next_focus_btn, View.VISIBLE)
                WidgetUiHelper.setImageTintOpaque(views, R.id.widget_next_done_btn, palette.success)
                WidgetUiHelper.setImageTintOpaque(views, R.id.widget_next_snooze_btn, palette.mutedForeground)
                WidgetUiHelper.setImageTintOpaque(views, R.id.widget_next_focus_btn, palette.primary)

                views.setOnClickPendingIntent(
                    R.id.widget_next_body,
                    WidgetPendingIntents.deepLinkActivity(context, appWidgetId * 100 + 21, "orbit://app/task/${task.id}")
                )
                views.setOnClickPendingIntent(
                    R.id.widget_next_done_btn,
                    WidgetPendingIntents.broadcast(
                        context, appWidgetId * 100 + 22, WidgetActionReceiver.ACTION_TOGGLE_COMPLETE, appWidgetId, task.id
                    )
                )
                views.setOnClickPendingIntent(
                    R.id.widget_next_snooze_btn,
                    WidgetPendingIntents.broadcast(
                        context, appWidgetId * 100 + 23, WidgetActionReceiver.ACTION_SNOOZE_TOMORROW, appWidgetId, task.id
                    )
                )
                views.setOnClickPendingIntent(
                    R.id.widget_next_focus_btn,
                    WidgetPendingIntents.broadcast(
                        context, appWidgetId * 100 + 24, WidgetActionReceiver.ACTION_FOCUS_START_TASK, appWidgetId, task.id
                    )
                )
            }
            return views
        }
    }
}
