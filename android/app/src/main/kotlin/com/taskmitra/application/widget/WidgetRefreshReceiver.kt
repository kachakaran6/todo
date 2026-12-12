package com.taskmitra.application.widget

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Refreshes all widgets on boot, package update, date/midnight change,
 * time/timezone/locale change, and battery saver exit.
 */
class WidgetRefreshReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        WidgetRefreshWorker.ensureScheduled(context)
        WidgetUndoStore.pruneExpired(context)
        WidgetSyncBridge.refreshAllWidgets(context)
    }
}
