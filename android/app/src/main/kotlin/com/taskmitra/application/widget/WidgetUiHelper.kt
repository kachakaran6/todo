package com.taskmitra.application.widget

import android.appwidget.AppWidgetManager
import android.content.Context
import android.graphics.Color
import android.os.Build
import android.os.Bundle
import android.util.SizeF
import android.widget.RemoteViews

/**
 * Shared helpers for rendering themed, responsive RemoteViews across all TaskMitra widgets.
 */
object WidgetUiHelper {

    fun setImageTintAndAlpha(views: RemoteViews, viewId: Int, argbColor: Int) {
        val opaque = argbColor or (0xFF shl 24)
        val alpha = Color.alpha(argbColor)
        views.setInt(viewId, "setColorFilter", opaque)
        views.setInt(viewId, "setImageAlpha", alpha)
    }

    fun setImageTintOpaque(views: RemoteViews, viewId: Int, rgbColor: Int) {
        views.setInt(viewId, "setColorFilter", rgbColor or (0xFF shl 24))
        views.setInt(viewId, "setImageAlpha", 255)
    }

    fun buildResponsiveViews(
        sizes: Map<SizeF, RemoteViews>,
        fallbackProvider: () -> RemoteViews
    ): RemoteViews {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            RemoteViews(sizes)
        } else {
            fallbackProvider()
        }
    }

    fun getMinWidthDp(options: Bundle?): Int {
        return options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0) ?: 0
    }

    fun getMinHeightDp(options: Bundle?): Int {
        return options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 0) ?: 0
    }
}
