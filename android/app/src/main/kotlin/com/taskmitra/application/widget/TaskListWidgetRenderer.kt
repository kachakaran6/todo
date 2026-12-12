package com.taskmitra.application.widget

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.util.SizeF
import android.view.View
import android.widget.RemoteViews
import com.taskmitra.application.QuickAddWidgetProvider
import com.taskmitra.application.R

/**
 * Shared RemoteViews builder for scrollable list widgets (Today, Inbox, Project List).
 */
object TaskListWidgetRenderer {

    fun updateListWidget(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        mode: String,
        title: String,
        subtitle: String?,
        openCount: Int,
        emptyText: String,
        headerDeepLink: String,
        defaultDueToday: Boolean = false,
        defaultProjectId: String? = null,
        optionsOverride: Bundle? = null
    ) {
        val config = WidgetConfigStore.load(context, appWidgetId)
        val palette = WidgetThemeTokens.resolve(context, config)
        val editMode = WidgetConfigStore.isEditMode(context, appWidgetId)
        val options = optionsOverride ?: appWidgetManager.getAppWidgetOptions(appWidgetId)
        val minWidthDp = WidgetUiHelper.getMinWidthDp(options)

        val compact = buildViews(
            context, appWidgetId, mode, title, subtitle = null, openCount, emptyText,
            headerDeepLink, defaultDueToday, defaultProjectId, palette, editMode
        )
        val expanded = buildViews(
            context, appWidgetId, mode, title, subtitle, openCount, emptyText,
            headerDeepLink, defaultDueToday, defaultProjectId, palette, editMode
        )

        val views = WidgetUiHelper.buildResponsiveViews(
            sizes = mapOf(
                SizeF(110f, 110f) to compact,
                SizeF(220f, 110f) to expanded,
                SizeF(220f, 220f) to expanded
            ),
            fallbackProvider = {
                if (minWidthDp in 1..170) compact else expanded
            }
        )

        appWidgetManager.updateAppWidget(appWidgetId, views)
        appWidgetManager.notifyAppWidgetViewDataChanged(appWidgetId, R.id.widget_list_view)
    }

    private fun buildViews(
        context: Context,
        appWidgetId: Int,
        mode: String,
        title: String,
        subtitle: String?,
        openCount: Int,
        emptyText: String,
        headerDeepLink: String,
        defaultDueToday: Boolean,
        defaultProjectId: String?,
        palette: WidgetPalette,
        editMode: Boolean
    ): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_list_container)
        WidgetUiHelper.setImageTintAndAlpha(views, R.id.widget_bg_tint, palette.background)
        WidgetUiHelper.setImageTintOpaque(views, R.id.widget_header_divider, palette.border)

        views.setTextViewText(R.id.widget_header_title, title)
        views.setTextColor(R.id.widget_header_title, palette.foreground)
        views.setTextViewText(R.id.widget_header_count, openCount.toString())
        views.setTextColor(R.id.widget_header_count, palette.primary)

        if (!subtitle.isNullOrBlank()) {
            views.setViewVisibility(R.id.widget_header_subtitle, View.VISIBLE)
            views.setTextViewText(R.id.widget_header_subtitle, subtitle)
            views.setTextColor(R.id.widget_header_subtitle, palette.mutedForeground)
        } else {
            views.setViewVisibility(R.id.widget_header_subtitle, View.GONE)
        }

        views.setTextViewText(R.id.widget_empty_view, emptyText)
        views.setTextColor(R.id.widget_empty_view, palette.mutedForeground)

        // Header tap -> deep link
        views.setOnClickPendingIntent(
            R.id.widget_header_tap,
            WidgetPendingIntents.deepLinkActivity(context, appWidgetId * 100 + 1, headerDeepLink)
        )

        // Edit pencil -> toggle edit mode
        WidgetUiHelper.setImageTintOpaque(
            views,
            R.id.widget_edit_btn,
            if (editMode) palette.primary else palette.mutedForeground
        )
        views.setOnClickPendingIntent(
            R.id.widget_edit_btn,
            WidgetPendingIntents.broadcast(
                context,
                requestCode = appWidgetId * 100 + 2,
                action = WidgetActionReceiver.ACTION_TOGGLE_EDIT_MODE,
                appWidgetId = appWidgetId
            )
        )

        // Add button -> QuickAddDialogActivity
        WidgetUiHelper.setImageTintOpaque(views, R.id.widget_add_btn, palette.primary)
        views.setOnClickPendingIntent(
            R.id.widget_add_btn,
            QuickAddWidgetProvider.dialogIntent(
                context,
                requestCode = appWidgetId * 100 + 3,
                startVoice = false,
                dueToday = defaultDueToday,
                projectId = defaultProjectId
            )
        )

        // RemoteViewsService adapter
        val svcIntent = Intent(context, TaskListRemoteViewsService::class.java).apply {
            putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
            putExtra(TaskListRemoteViewsService.EXTRA_LIST_MODE, mode)
            if (defaultProjectId != null) {
                putExtra(TaskListRemoteViewsService.EXTRA_PROJECT_ID, defaultProjectId)
            }
            data = Uri.parse("taskmitra://widget/list/$mode/$appWidgetId")
        }
        @Suppress("DEPRECATION")
        views.setRemoteAdapter(R.id.widget_list_view, svcIntent)
        views.setEmptyView(R.id.widget_list_view, R.id.widget_empty_view)
        views.setPendingIntentTemplate(
            R.id.widget_list_view,
            WidgetPendingIntents.listTemplate(context, appWidgetId)
        )

        return views
    }
}
