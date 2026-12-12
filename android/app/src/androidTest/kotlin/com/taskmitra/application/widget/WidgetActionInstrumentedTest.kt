package com.taskmitra.application.widget

import android.content.Context
import android.content.Intent
import android.database.sqlite.SQLiteDatabase
import androidx.test.core.app.ApplicationProvider
import androidx.test.ext.junit.runners.AndroidJUnit4
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class WidgetActionInstrumentedTest {

    private lateinit var context: Context

    @Before
    fun setup() {
        context = ApplicationProvider.getApplicationContext()
        val dbFile = WidgetDbHelper.defaultDbFile(context)
        dbFile.parentFile?.mkdirs()
        if (!dbFile.exists()) {
            SQLiteDatabase.openOrCreateDatabase(dbFile, null).use { db ->
                db.execSQL("PRAGMA journal_mode = WAL")
                db.execSQL(
                    """
                    CREATE TABLE IF NOT EXISTS projects (
                        id TEXT PRIMARY KEY NOT NULL,
                        name TEXT NOT NULL,
                        color_hex TEXT NOT NULL,
                        icon TEXT NOT NULL DEFAULT 'folder',
                        sort_order INTEGER NOT NULL DEFAULT 0,
                        is_archived INTEGER NOT NULL DEFAULT 0,
                        created_at INTEGER NOT NULL
                    )
                    """.trimIndent()
                )
                db.execSQL(
                    """
                    CREATE TABLE IF NOT EXISTS tasks (
                        id TEXT PRIMARY KEY NOT NULL,
                        title TEXT NOT NULL,
                        notes TEXT,
                        is_completed INTEGER NOT NULL DEFAULT 0,
                        completed_at INTEGER,
                        due_date INTEGER,
                        due_time TEXT,
                        priority INTEGER NOT NULL DEFAULT 0,
                        project_id TEXT REFERENCES projects(id) ON DELETE SET NULL,
                        parent_task_id TEXT,
                        sort_order INTEGER NOT NULL DEFAULT 0,
                        recurrence_rule TEXT,
                        estimated_minutes INTEGER,
                        focus_sessions INTEGER NOT NULL DEFAULT 0,
                        is_archived INTEGER NOT NULL DEFAULT 0,
                        is_deleted INTEGER NOT NULL DEFAULT 0,
                        urgent_override INTEGER,
                        important_override INTEGER,
                        created_at INTEGER NOT NULL,
                        updated_at INTEGER NOT NULL
                    )
                    """.trimIndent()
                )
            }
        }
    }

    @Test
    fun addCompleteUndoSnoozeDelete_viaReceiverWithoutAppRunning() {
        val db = WidgetDbHelper.forContext(context)
        val taskId = db.insertTask(
            title = "Instrumented widget task",
            dueDateEpochSec = db.startOfDayEpochSec(),
            priority = 3
        )
        assertNotNull(taskId)

        val receiver = WidgetActionReceiver()

        // Complete via WidgetActionReceiver
        receiver.onReceive(
            context,
            Intent(WidgetActionReceiver.ACTION_TOGGLE_COMPLETE).apply {
                putExtra(WidgetActionReceiver.EXTRA_TASK_ID, taskId)
            }
        )
        assertTrue(db.getTaskById(taskId!!)?.isCompleted == true)
        assertTrue(WidgetUndoStore.getActiveUndoIds(context).contains(taskId))

        // Undo via WidgetActionReceiver
        receiver.onReceive(
            context,
            Intent(WidgetActionReceiver.ACTION_UNDO_COMPLETE).apply {
                putExtra(WidgetActionReceiver.EXTRA_TASK_ID, taskId)
            }
        )
        assertFalse(db.getTaskById(taskId)?.isCompleted == true)
        assertFalse(WidgetUndoStore.getActiveUndoIds(context).contains(taskId))

        // Snooze to tomorrow
        receiver.onReceive(
            context,
            Intent(WidgetActionReceiver.ACTION_SNOOZE_TOMORROW).apply {
                putExtra(WidgetActionReceiver.EXTRA_TASK_ID, taskId)
            }
        )
        assertEquals(db.tomorrowStartEpochSec(), db.getTaskById(taskId)?.dueDateEpochSec)

        // Delete
        receiver.onReceive(
            context,
            Intent(WidgetActionReceiver.ACTION_DELETE_TASK).apply {
                putExtra(WidgetActionReceiver.EXTRA_TASK_ID, taskId)
            }
        )
        assertNull(db.getTaskById(taskId))
    }
}
