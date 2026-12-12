package com.taskmitra.application.widget

import android.content.Context

/**
 * Dispatches Focus timer commands from widgets/notifications to FocusTimerService.
 */
object FocusTimerCommandBus {
    fun handleAction(context: Context, action: String, taskId: String?) {
        FocusTimerService.dispatch(context, action, taskId)
    }
}
