package com.taskmitra.application.widget

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.os.Bundle
import android.util.SizeF
import android.widget.RemoteViews
import com.taskmitra.application.R

class ProgressWidgetProvider : AppWidgetProvider() {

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
            val stats = WidgetDbHelper.forContext(context).getProgressStats()
            val options = optionsOverride ?: appWidgetManager.getAppWidgetOptions(appWidgetId)
            val minWidthDp = WidgetUiHelper.getMinWidthDp(options)

            val small = build1x1(context, appWidgetId, palette, stats)
            val wide = build2x1(context, appWidgetId, palette, stats)

            val views = WidgetUiHelper.buildResponsiveViews(
                sizes = mapOf(
                    SizeF(50f, 50f) to small,
                    SizeF(110f, 50f) to wide
                ),
                fallbackProvider = {
                    if (minWidthDp in 1..100) small else wide
                }
            )
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }

        private fun build1x1(
            context: Context,
            appWidgetId: Int,
            palette: WidgetPalette,
            stats: ProgressStats
        ): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.widget_progress_1x1)
            WidgetUiHelper.setImageTintAndAlpha(views, R.id.widget_bg_tint, palette.background)
            views.setImageViewBitmap(R.id.widget_progress_ring, renderRingBitmap(context, stats, palette))
            views.setTextViewText(R.id.widget_progress_center, "${stats.completedToday}/${stats.totalToday}")
            views.setTextColor(R.id.widget_progress_center, palette.foreground)
            views.setOnClickPendingIntent(
                R.id.widget_progress_root,
                WidgetPendingIntents.deepLinkActivity(context, appWidgetId * 100 + 30, "orbit://app/today")
            )
            return views
        }

        private fun build2x1(
            context: Context,
            appWidgetId: Int,
            palette: WidgetPalette,
            stats: ProgressStats
        ): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.widget_progress_2x1)
            WidgetUiHelper.setImageTintAndAlpha(views, R.id.widget_bg_tint, palette.background)
            views.setImageViewBitmap(R.id.widget_progress_ring, renderRingBitmap(context, stats, palette))
            views.setTextViewText(R.id.widget_progress_center, "${stats.completedToday}/${stats.totalToday}")
            views.setTextColor(R.id.widget_progress_center, palette.foreground)

            views.setTextViewText(
                R.id.widget_progress_title,
                "${stats.completedToday} of ${stats.totalToday} done today"
            )
            views.setTextColor(R.id.widget_progress_title, palette.foreground)

            val streakLabel = if (stats.streakDays == 1) "1 day streak" else "${stats.streakDays} day streak"
            views.setTextViewText(R.id.widget_progress_streak, streakLabel)
            views.setTextColor(
                R.id.widget_progress_streak,
                if (stats.streakDays > 0) palette.primary else palette.mutedForeground
            )

            views.setOnClickPendingIntent(
                R.id.widget_progress_root,
                WidgetPendingIntents.deepLinkActivity(context, appWidgetId * 100 + 31, "orbit://app/today")
            )
            return views
        }

        private fun renderRingBitmap(
            context: Context,
            stats: ProgressStats,
            palette: WidgetPalette
        ): Bitmap {
            val density = context.resources.displayMetrics.density
            val sizePx = (56 * density).toInt().coerceAtLeast(96)
            val strokePx = 6f * density
            val pad = strokePx / 2f + 2f

            val bmp = Bitmap.createBitmap(sizePx, sizePx, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bmp)
            val rect = RectF(pad, pad, sizePx - pad, sizePx - pad)

            val trackPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeWidth = strokePx
                color = palette.border
            }
            canvas.drawArc(rect, 0f, 360f, false, trackPaint)

            val fraction = if (stats.totalToday > 0) {
                (stats.completedToday.toFloat() / stats.totalToday.toFloat()).coerceIn(0f, 1f)
            } else {
                0f
            }
            if (fraction > 0f) {
                val progressPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    style = Paint.Style.STROKE
                    strokeWidth = strokePx
                    strokeCap = Paint.Cap.ROUND
                    color = palette.primary
                }
                canvas.drawArc(rect, -90f, 360f * fraction, false, progressPaint)
            }
            return bmp
        }
    }
}
