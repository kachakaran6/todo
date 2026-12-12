package com.taskmitra.application.widget

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.widget.RemoteViews
import com.taskmitra.application.R

class PrioritiesWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (appWidgetId in appWidgetIds) {
            updateWidget(context, appWidgetManager, appWidgetId)
        }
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
            appWidgetId: Int
        ) {
            val config = WidgetConfigStore.load(context, appWidgetId)
            val palette = WidgetThemeTokens.resolve(context, config)
            val summary = WidgetDbHelper.forContext(context).getMatrixSummary()

            val views = RemoteViews(context.packageName, R.layout.widget_priorities_2x2)
            WidgetUiHelper.setImageTintAndAlpha(views, R.id.widget_bg_tint, palette.background)
            views.setTextColor(R.id.widget_priorities_header, palette.foreground)
            views.setOnClickPendingIntent(
                R.id.widget_priorities_header,
                WidgetPendingIntents.deepLinkActivity(context, appWidgetId * 100 + 1, "orbit://app/matrix")
            )

            bindQuadrant(
                context, views, appWidgetId, 2,
                R.id.q_do_first, R.id.q_do_first_bg, R.id.q_do_first_title,
                R.id.q_do_first_count, R.id.q_do_first_preview,
                palette, palette.destructive, summary.doFirst, "orbit://app/matrix?quadrant=do_first"
            )
            bindQuadrant(
                context, views, appWidgetId, 3,
                R.id.q_schedule, R.id.q_schedule_bg, R.id.q_schedule_title,
                R.id.q_schedule_count, R.id.q_schedule_preview,
                palette, palette.info, summary.schedule, "orbit://app/matrix?quadrant=schedule"
            )
            bindQuadrant(
                context, views, appWidgetId, 4,
                R.id.q_delegate, R.id.q_delegate_bg, R.id.q_delegate_title,
                R.id.q_delegate_count, R.id.q_delegate_preview,
                palette, palette.warning, summary.delegate, "orbit://app/matrix?quadrant=delegate"
            )
            bindQuadrant(
                context, views, appWidgetId, 5,
                R.id.q_someday, R.id.q_someday_bg, R.id.q_someday_title,
                R.id.q_someday_count, R.id.q_someday_preview,
                palette, palette.mutedForeground, summary.someday, "orbit://app/matrix?quadrant=someday"
            )

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }

        private fun bindQuadrant(
            context: Context,
            views: RemoteViews,
            appWidgetId: Int,
            slot: Int,
            containerId: Int,
            bgId: Int,
            titleId: Int,
            countId: Int,
            previewId: Int,
            palette: WidgetPalette,
            accentColor: Int,
            tasks: List<WidgetTask>,
            deepLink: String
        ) {
            WidgetUiHelper.setImageTintOpaque(views, bgId, palette.card)
            views.setTextColor(titleId, accentColor)
            views.setTextViewText(countId, tasks.size.toString())
            views.setTextColor(countId, accentColor)

            val previewText = if (tasks.isEmpty()) {
                "Clear"
            } else {
                tasks.take(2).joinToString("\n") { "• ${it.title}" }
            }
            views.setTextViewText(previewId, previewText)
            views.setTextColor(previewId, if (tasks.isEmpty()) palette.mutedForeground else palette.foreground)

            views.setOnClickPendingIntent(
                containerId,
                WidgetPendingIntents.deepLinkActivity(context, appWidgetId * 100 + slot, deepLink)
            )
        }
    }
}
