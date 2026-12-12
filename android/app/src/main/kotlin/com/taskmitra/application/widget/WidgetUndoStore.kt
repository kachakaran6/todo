package com.taskmitra.application.widget

import android.content.Context

/**
 * Tracks 5-second optimistic "Undo" state for completed tasks on widgets.
 */
object WidgetUndoStore {
    private const val PREFS = "taskmitra_widget_undo"
    const val UNDO_WINDOW_MS = 5000L

    fun markPendingUndo(context: Context, taskId: String, nowMillis: Long = System.currentTimeMillis()) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .putLong(taskId, nowMillis + UNDO_WINDOW_MS)
            .apply()
    }

    fun clearPendingUndo(context: Context, taskId: String) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .remove(taskId)
            .apply()
    }

    fun getActiveUndoIds(context: Context, nowMillis: Long = System.currentTimeMillis()): Set<String> {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val all = prefs.all
        if (all.isEmpty()) return emptySet()
        val active = HashSet<String>()
        var editor: android.content.SharedPreferences.Editor? = null
        for ((key, value) in all) {
            val expiresAt = (value as? Long) ?: 0L
            if (expiresAt > nowMillis) {
                active.add(key)
            } else {
                if (editor == null) editor = prefs.edit()
                editor.remove(key)
            }
        }
        editor?.apply()
        return active
    }

    fun pruneExpired(context: Context, nowMillis: Long = System.currentTimeMillis()): Boolean {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val all = prefs.all
        if (all.isEmpty()) return false
        var removed = false
        val editor = prefs.edit()
        for ((key, value) in all) {
            val expiresAt = (value as? Long) ?: 0L
            if (expiresAt <= nowMillis) {
                editor.remove(key)
                removed = true
            }
        }
        if (removed) editor.apply()
        return removed
    }
}
