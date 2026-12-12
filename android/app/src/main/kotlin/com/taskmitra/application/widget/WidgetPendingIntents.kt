package com.taskmitra.application.widget

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build

object WidgetPendingIntents {

    fun broadcast(
        context: Context,
        requestCode: Int,
        action: String,
        appWidgetId: Int = 0,
        taskId: String? = null,
        extraUri: String? = null
    ): PendingIntent {
        val intent = Intent(context, WidgetActionReceiver::class.java).apply {
            this.action = action
            data = Uri.parse("taskmitra://widget/$action/$appWidgetId/${taskId ?: "none"}")
            putExtra(WidgetActionReceiver.EXTRA_APP_WIDGET_ID, appWidgetId)
            if (taskId != null) putExtra(WidgetActionReceiver.EXTRA_TASK_ID, taskId)
            if (extraUri != null) putExtra(WidgetActionReceiver.EXTRA_DEEP_LINK, extraUri)
        }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        return PendingIntent.getBroadcast(context, requestCode, intent, flags)
    }

    fun listTemplate(context: Context, appWidgetId: Int): PendingIntent {
        val intent = Intent(context, WidgetActionReceiver::class.java).apply {
            data = Uri.parse("taskmitra://widget/template/$appWidgetId")
            putExtra(WidgetActionReceiver.EXTRA_APP_WIDGET_ID, appWidgetId)
        }
        val mutability = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            PendingIntent.FLAG_MUTABLE
        } else {
            0
        }
        return PendingIntent.getBroadcast(
            context,
            appWidgetId * 100 + 99,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or mutability
        )
    }

    fun deepLinkActivity(context: Context, requestCode: Int, orbitUri: String): PendingIntent {
        val intent = Intent(Intent.ACTION_VIEW, Uri.parse(orbitUri)).apply {
            setPackage(context.packageName)
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        return PendingIntent.getActivity(context, requestCode, intent, flags)
    }
}
