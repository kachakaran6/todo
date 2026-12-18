package com.taskmitra.application.widget

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.net.Uri

class WidgetActionReceiver : BroadcastReceiver() {

    companion object {
        const val ACTION_TOGGLE_COMPLETE = "com.taskmitra.application.widget.TOGGLE_COMPLETE"
        const val ACTION_UNDO_COMPLETE = "com.taskmitra.application.widget.UNDO_COMPLETE"
        const val ACTION_SNOOZE_TOMORROW = "com.taskmitra.application.widget.SNOOZE_TOMORROW"
        const val ACTION_DELETE_TASK = "com.taskmitra.application.widget.DELETE_TASK"
        const val ACTION_CYCLE_PRIORITY = "com.taskmitra.application.widget.CYCLE_PRIORITY"
        const val ACTION_TOGGLE_EDIT_MODE = "com.taskmitra.application.widget.TOGGLE_EDIT_MODE"
        const val ACTION_OPEN_DEEP_LINK = "com.taskmitra.application.widget.OPEN_DEEP_LINK"
        const val ACTION_FOCUS_START_PAUSE = "com.taskmitra.application.widget.FOCUS_START_PAUSE"
        const val ACTION_FOCUS_RESET = "com.taskmitra.application.widget.FOCUS_RESET"
        const val ACTION_FOCUS_SKIP = "com.taskmitra.application.widget.FOCUS_SKIP"
        const val ACTION_FOCUS_START_TASK = "com.taskmitra.application.widget.FOCUS_START_TASK"

        const val EXTRA_TASK_ID = "extra_task_id"
        const val EXTRA_APP_WIDGET_ID = "extra_app_widget_id"
        const val EXTRA_DEEP_LINK = "extra_deep_link"
    }

    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action ?: return
        val taskId = intent.getStringExtra(EXTRA_TASK_ID)
        val appWidgetId = intent.getIntExtra(EXTRA_APP_WIDGET_ID, 0)
        val db = WidgetDbHelper.forContext(context)

        when (action) {
            ACTION_TOGGLE_COMPLETE -> {
                if (taskId.isNullOrBlank()) return
                val existing = db.getTaskById(taskId) ?: return
                val targetCompleted = !existing.isCompleted
                if (db.setTaskCompleted(taskId, targetCompleted)) {
                    if (targetCompleted) {
                        WidgetUndoStore.markPendingUndo(context, taskId)
                        WidgetUndoWorker.schedule(context)
                    } else {
                        WidgetUndoStore.clearPendingUndo(context, taskId)
                    }
                    WidgetSyncBridge.refreshAllWidgets(context)
                    WidgetSyncBridge.notifyFlutterDataChanged("widget_complete")
                }
            }

            ACTION_UNDO_COMPLETE -> {
                if (taskId.isNullOrBlank()) return
                WidgetUndoStore.clearPendingUndo(context, taskId)
                if (db.setTaskCompleted(taskId, false)) {
                    WidgetSyncBridge.refreshAllWidgets(context)
                    WidgetSyncBridge.notifyFlutterDataChanged("widget_undo")
                }
            }

            ACTION_SNOOZE_TOMORROW -> {
                if (taskId.isNullOrBlank()) return
                if (db.snoozeTaskToTomorrow(taskId)) {
                    WidgetSyncBridge.refreshAllWidgets(context)
                    WidgetSyncBridge.notifyFlutterDataChanged("widget_snooze")
                }
            }

            ACTION_DELETE_TASK -> {
                if (taskId.isNullOrBlank()) return
                WidgetUndoStore.clearPendingUndo(context, taskId)
                if (db.softDeleteTask(taskId)) {
                    WidgetSyncBridge.refreshAllWidgets(context)
                    WidgetSyncBridge.notifyFlutterDataChanged("widget_delete")
                }
            }

            ACTION_CYCLE_PRIORITY -> {
                if (taskId.isNullOrBlank()) return
                if (db.cycleTaskPriority(taskId) != null) {
                    WidgetSyncBridge.refreshAllWidgets(context)
                    WidgetSyncBridge.notifyFlutterDataChanged("widget_priority")
                }
            }

            ACTION_TOGGLE_EDIT_MODE -> {
                if (appWidgetId != 0) {
                    WidgetConfigStore.toggleEditMode(context, appWidgetId)
                    WidgetSyncBridge.refreshAllWidgets(context)
                }
            }

            ACTION_OPEN_DEEP_LINK -> {
                val uriStr = intent.getStringExtra(EXTRA_DEEP_LINK)
                    ?: taskId?.let { "orbit://app/task/$it" }
                    ?: "orbit://app/today"
                val launch = Intent(Intent.ACTION_VIEW, Uri.parse(uriStr)).apply {
                    setPackage(context.packageName)
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                }
                if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                    val opts = android.app.ActivityOptions.makeBasic()
                        .setPendingIntentBackgroundActivityStartMode(
                            android.app.ActivityOptions.MODE_BACKGROUND_ACTIVITY_START_ALLOWED
                        )
                    context.startActivity(launch, opts.toBundle())
                } else {
                    context.startActivity(launch)
                }
            }

            ACTION_FOCUS_START_PAUSE,
            ACTION_FOCUS_RESET,
            ACTION_FOCUS_SKIP,
            ACTION_FOCUS_START_TASK -> {
                FocusTimerCommandBus.handleAction(context, action, taskId)
            }
        }
    }
}
