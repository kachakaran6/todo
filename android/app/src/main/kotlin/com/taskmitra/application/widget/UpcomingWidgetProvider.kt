package com.taskmitra.application.widget

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.os.Bundle

class UpcomingWidgetProvider : AppWidgetProvider() {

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
            WidgetUndoStore.pruneExpired(context)
            val groups = WidgetDbHelper.forContext(context).getUpcoming7Days()
            val openCount = groups.sumOf { it.tasks.size }

            TaskListWidgetRenderer.updateListWidget(
                context = context,
                appWidgetManager = appWidgetManager,
                appWidgetId = appWidgetId,
                mode = TaskListRemoteViewsService.MODE_UPCOMING,
                title = "Upcoming",
                subtitle = "Next 7 days",
                openCount = openCount,
                emptyText = "Nothing scheduled for 7 days",
                headerDeepLink = "orbit://app/upcoming",
                defaultDueToday = true,
                optionsOverride = optionsOverride
            )
        }
    }
}
