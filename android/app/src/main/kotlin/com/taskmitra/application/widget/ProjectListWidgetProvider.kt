package com.taskmitra.application.widget

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.os.Bundle

class ProjectListWidgetProvider : AppWidgetProvider() {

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
            val config = WidgetConfigStore.load(context, appWidgetId)
            val db = WidgetDbHelper.forContext(context)
            val project = config.projectId?.let { db.getProject(it) }
            val title = project?.name ?: "Project"
            val openCount = project?.openCount ?: 0
            val deepLink = if (project != null) "orbit://app/projects/${project.id}" else "orbit://app/projects"

            TaskListWidgetRenderer.updateListWidget(
                context = context,
                appWidgetManager = appWidgetManager,
                appWidgetId = appWidgetId,
                mode = TaskListRemoteViewsService.MODE_PROJECT,
                title = title,
                subtitle = "Project",
                openCount = openCount,
                emptyText = if (project == null) "Tap settings to pick a project" else "No open tasks",
                headerDeepLink = deepLink,
                defaultDueToday = false,
                defaultProjectId = project?.id,
                optionsOverride = optionsOverride
            )
        }
    }
}
