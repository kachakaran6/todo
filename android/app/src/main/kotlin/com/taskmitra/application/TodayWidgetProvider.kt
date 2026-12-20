package com.taskmitra.application

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.os.Bundle
import com.taskmitra.application.widget.TaskListRemoteViewsService
import com.taskmitra.application.widget.TaskListWidgetRenderer
import com.taskmitra.application.widget.WidgetConfigStore
import com.taskmitra.application.widget.WidgetDbHelper
import com.taskmitra.application.widget.WidgetUndoStore
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class TodayWidgetProvider : AppWidgetProvider() {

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
            val db = WidgetDbHelper.forContext(context)
            val openCount = db.getTodayTasks(includeCompleted = false).size
            val dateLabel = SimpleDateFormat("EEE, MMM d", Locale.getDefault()).format(Date())

            TaskListWidgetRenderer.updateListWidget(
                context = context,
                appWidgetManager = appWidgetManager,
                appWidgetId = appWidgetId,
                mode = TaskListRemoteViewsService.MODE_TODAY,
                title = "Today",
                subtitle = dateLabel,
                openCount = openCount,
                emptyText = "Today is clear",
                headerDeepLink = "orbit://app/today",
                defaultDueToday = true,
                optionsOverride = optionsOverride
            )
        }
    }
}
