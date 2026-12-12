package com.taskmitra.application

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.util.SizeF
import android.widget.RemoteViews
import com.taskmitra.application.widget.QuickAddDialogActivity
import com.taskmitra.application.widget.WidgetConfigStore
import com.taskmitra.application.widget.WidgetThemeTokens
import com.taskmitra.application.widget.WidgetUiHelper

class QuickAddWidgetProvider : AppWidgetProvider() {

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
            val options = optionsOverride ?: appWidgetManager.getAppWidgetOptions(appWidgetId)
            val minWidthDp = WidgetUiHelper.getMinWidthDp(options)

            val small = build1x1(context, appWidgetId, palette)
            val wide = build4x1(context, appWidgetId, palette)

            val views = WidgetUiHelper.buildResponsiveViews(
                sizes = mapOf(
                    SizeF(50f, 50f) to small,
                    SizeF(180f, 50f) to wide
                ),
                fallbackProvider = {
                    if (minWidthDp in 1..130) small else wide
                }
            )
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }

        private fun build1x1(
            context: Context,
            appWidgetId: Int,
            palette: com.taskmitra.application.widget.WidgetPalette
        ): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.widget_quick_add_1x1)
            WidgetUiHelper.setImageTintOpaque(views, R.id.widget_bg_tint, palette.primary)
            WidgetUiHelper.setImageTintOpaque(views, R.id.widget_add_icon, palette.onPrimary)
            views.setOnClickPendingIntent(
                R.id.widget_quick_add_1x1_root,
                dialogIntent(context, appWidgetId * 10 + 1, startVoice = false)
            )
            return views
        }

        private fun build4x1(
            context: Context,
            appWidgetId: Int,
            palette: com.taskmitra.application.widget.WidgetPalette
        ): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.widget_quick_add_4x1)
            WidgetUiHelper.setImageTintAndAlpha(views, R.id.widget_bg_tint, palette.background)
            WidgetUiHelper.setImageTintOpaque(views, R.id.widget_add_badge_bg, palette.primary)
            WidgetUiHelper.setImageTintOpaque(views, R.id.widget_add_icon, palette.onPrimary)
            views.setTextColor(R.id.widget_quick_add_hint, palette.mutedForeground)
            WidgetUiHelper.setImageTintOpaque(views, R.id.widget_quick_add_mic, palette.primary)

            views.setOnClickPendingIntent(
                R.id.widget_quick_add_4x1_root,
                dialogIntent(context, appWidgetId * 10 + 2, startVoice = false)
            )
            views.setOnClickPendingIntent(
                R.id.widget_quick_add_mic,
                dialogIntent(context, appWidgetId * 10 + 3, startVoice = true)
            )
            return views
        }

        fun dialogIntent(
            context: Context,
            requestCode: Int,
            startVoice: Boolean = false,
            dueToday: Boolean = false,
            projectId: String? = null
        ): PendingIntent {
            val intent = Intent(context, QuickAddDialogActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra(QuickAddDialogActivity.EXTRA_START_VOICE, startVoice)
                putExtra(QuickAddDialogActivity.EXTRA_DEFAULT_DUE_TODAY, dueToday)
                if (projectId != null) {
                    putExtra(QuickAddDialogActivity.EXTRA_DEFAULT_PROJECT_ID, projectId)
                }
            }
            return PendingIntent.getActivity(
                context,
                requestCode,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        }
    }
}
