package com.taskmitra.application.widget

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel

/**
 * Coordinates two-way sync between native Android widgets and the Flutter app.
 */
object WidgetSyncBridge {
    const val METHOD_CHANNEL = "com.taskmitra.application/widget_sync"
    const val EVENT_CHANNEL = "com.taskmitra.application/widget_sync_events"

    @Volatile
    private var eventSink: EventChannel.EventSink? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    private val providerClassNames = listOf(
        "com.taskmitra.application.QuickAddWidgetProvider",
        "com.taskmitra.application.TodayWidgetProvider",
        "com.taskmitra.application.InboxWidgetProvider",
        "com.taskmitra.application.FocusWidgetProvider",
        "com.taskmitra.application.widget.PrioritiesWidgetProvider",
        "com.taskmitra.application.widget.NextTaskWidgetProvider",
        "com.taskmitra.application.widget.ProjectListWidgetProvider",
        "com.taskmitra.application.widget.UpcomingWidgetProvider",
        "com.taskmitra.application.widget.ProgressWidgetProvider"
    )

    fun setEventSink(sink: EventChannel.EventSink?) {
        eventSink = sink
    }

    fun notifyFlutterDataChanged(source: String = "widget") {
        val sink = eventSink ?: return
        mainHandler.post {
            try {
                sink.success(mapOf("type" to "db_changed", "source" to source, "ts" to System.currentTimeMillis()))
            } catch (_: Exception) {
            }
        }
    }

    fun notifyFlutterFocusChanged(source: String = "widget") {
        val sink = eventSink ?: return
        mainHandler.post {
            try {
                sink.success(mapOf("type" to "focus_changed", "source" to source, "ts" to System.currentTimeMillis()))
            } catch (_: Exception) {
            }
        }
    }

    /**
     * Refreshes all placed TaskMitra widgets and invalidates RemoteViewsService list caches.
     */
    fun refreshAllWidgets(context: Context, listViewIds: IntArray = defaultListViewIds(context)) {
        val appContext = context.applicationContext
        val manager = AppWidgetManager.getInstance(appContext)

        for (className in providerClassNames) {
            val component = ComponentName(appContext, className)
            val ids = try {
                manager.getAppWidgetIds(component)
            } catch (_: Exception) {
                IntArray(0)
            }
            if (ids.isEmpty()) continue

            // Notify list adapters first so RemoteViewsFactory reloads from orbit_todo.db
            for (viewId in listViewIds) {
                if (viewId != 0) {
                    try {
                        manager.notifyAppWidgetViewDataChanged(ids, viewId)
                    } catch (_: Exception) {
                    }
                }
            }

            val updateIntent = Intent(AppWidgetManager.ACTION_APPWIDGET_UPDATE).apply {
                this.component = component
                putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
            }
            try {
                appContext.sendBroadcast(updateIntent)
            } catch (_: Exception) {
            }
        }
    }

    private fun defaultListViewIds(context: Context): IntArray {
        val res = context.resources
        val pkg = context.packageName
        return listOf("widget_list_view", "widget_upcoming_list_view")
            .map { res.getIdentifier(it, "id", pkg) }
            .filter { it != 0 }
            .toIntArray()
    }
}
