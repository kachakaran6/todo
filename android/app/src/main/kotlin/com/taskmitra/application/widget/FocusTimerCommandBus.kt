package com.taskmitra.application.widget

import android.content.Context

/**
 * Dispatches Focus timer commands from widgets/notifications to FocusTimerService.
 * Full foreground-service implementation is wired in the Focus widget phase.
 */
object FocusTimerCommandBus {
    var handler: ((Context, String, String?) -> Unit)? = null

    fun handleAction(context: Context, action: String, taskId: String?) {
        handler?.invoke(context, action, taskId)
    }
}
