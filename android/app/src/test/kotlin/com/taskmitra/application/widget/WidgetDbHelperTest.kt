package com.taskmitra.application.widget

import android.content.Context
import android.database.sqlite.SQLiteDatabase
import androidx.test.core.app.ApplicationProvider
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import java.io.File
import java.util.Calendar

@RunWith(RobolectricTestRunner::class)
class WidgetDbHelperTest {

    private lateinit var context: Context
    private lateinit var dbFile: File
    private lateinit var helper: WidgetDbHelper

    @Before
    fun setup() {
        context = ApplicationProvider.getApplicationContext()
        dbFile = File(context.cacheDir, "test_orbit_todo_${System.nanoTime()}.db")
        val db = SQLiteDatabase.openOrCreateDatabase(dbFile, null)
        db.enableWriteAheadLogging()
        db.execSQL(
            """
            CREATE TABLE projects (
                id TEXT PRIMARY KEY NOT NULL,
                name TEXT NOT NULL,
                color_hex TEXT NOT NULL DEFAULT '#4F46E5',
                icon TEXT NOT NULL DEFAULT 'list',
                sort_order INTEGER NOT NULL DEFAULT 0,
                is_archived INTEGER NOT NULL DEFAULT 0,
                created_at INTEGER NOT NULL DEFAULT 0,
                updated_at INTEGER NOT NULL DEFAULT 0
            )
            """.trimIndent()
        )
        db.execSQL(
            """
            CREATE TABLE tasks (
                id TEXT PRIMARY KEY NOT NULL,
                title TEXT NOT NULL,
                notes TEXT,
                is_completed INTEGER NOT NULL DEFAULT 0,
                completed_at INTEGER,
                due_date INTEGER,
                due_time TEXT,
                start_date INTEGER,
                priority INTEGER NOT NULL DEFAULT 0,
                project_id TEXT REFERENCES projects(id),
                estimated_minutes INTEGER,
                recurrence_rule TEXT,
                sort_order INTEGER NOT NULL DEFAULT 0,
                urgent_override INTEGER,
                important_override INTEGER,
                focus_sessions INTEGER NOT NULL DEFAULT 0,
                remind_at INTEGER,
                assignee TEXT,
                is_archived INTEGER NOT NULL DEFAULT 0,
                is_deleted INTEGER NOT NULL DEFAULT 0,
                created_at INTEGER NOT NULL DEFAULT 0,
                updated_at INTEGER NOT NULL DEFAULT 0
            )
            """.trimIndent()
        )
        db.execSQL("INSERT INTO projects (id, name, color_hex) VALUES ('p1', 'Work', '#6425D0')")
        db.close()
        helper = WidgetDbHelper(dbFile)
    }

    @After
    fun teardown() {
        dbFile.delete()
        File("${dbFile.absolutePath}-wal").delete()
        File("${dbFile.absolutePath}-shm").delete()
    }

    @Test
    fun insertCompleteUndoSnoozeDeleteAndCyclePriority() {
        val now = System.currentTimeMillis()
        val todaySec = helper.startOfDayEpochSec(now)

        val id = helper.insertTask(
            title = "Pay electricity bill",
            dueDateEpochSec = todaySec,
            dueTime = "09:00",
            priority = 2,
            projectId = null,
            nowMillis = now
        )
        assertNotNull(id)

        val today = helper.getTodayTasks(nowMillis = now)
        assertEquals(1, today.size)
        assertEquals("Pay electricity bill", today[0].title)
        assertEquals(2, today[0].priority)

        val inbox = helper.getInboxTasks(nowMillis = now)
        assertEquals(1, inbox.size)

        // Complete + Undo
        assertTrue(helper.setTaskCompleted(id!!, true, now))
        assertEquals(0, helper.getTodayTasks(nowMillis = now).size)
        assertEquals(1, helper.getTodayTasks(pendingUndoIds = setOf(id), nowMillis = now).size)

        assertTrue(helper.setTaskCompleted(id, false, now))
        assertEquals(1, helper.getTodayTasks(nowMillis = now).size)

        // Cycle priority 2 -> 3 -> 4 -> 0
        assertEquals(3, helper.cycleTaskPriority(id, now))
        assertEquals(4, helper.cycleTaskPriority(id, now))
        assertEquals(0, helper.cycleTaskPriority(id, now))

        // Snooze to tomorrow removes from today
        assertTrue(helper.snoozeTaskToTomorrow(id, now))
        assertEquals(0, helper.getTodayTasks(nowMillis = now).size)
        assertEquals(1, helper.getUpcoming7Days(nowMillis = now).sumOf { it.tasks.size })

        // Soft delete
        assertTrue(helper.softDeleteTask(id, now))
        assertEquals(0, helper.getInboxTasks(nowMillis = now).size)
    }

    @Test
    fun timedTaskFlipsToOverdueWhenTimePasses() {
        val cal = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, 14)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        val now1400 = cal.timeInMillis
        val todaySec = helper.startOfDayEpochSec(now1400)

        helper.insertTask("Morning standup", dueDateEpochSec = todaySec, dueTime = "10:00", nowMillis = now1400)
        helper.insertTask("Evening review", dueDateEpochSec = todaySec, dueTime = "18:00", nowMillis = now1400)

        val tasks = helper.getTodayTasks(nowMillis = now1400)
        assertEquals(2, tasks.size)
        val morning = tasks.first { it.title == "Morning standup" }
        val evening = tasks.first { it.title == "Evening review" }
        assertTrue(morning.isOverdue)
        assertFalse(evening.isOverdue)
    }

    @Test
    fun matrixAndProgressStatsWorkCorrectly() {
        val now = System.currentTimeMillis()
        val todaySec = helper.startOfDayEpochSec(now)
        val tomorrowSec = helper.tomorrowStartEpochSec(now)

        helper.insertTask("Urgent & Important", dueDateEpochSec = todaySec, priority = 3, nowMillis = now)
        helper.insertTask("Schedule me", dueDateEpochSec = tomorrowSec, priority = 3, nowMillis = now)
        helper.insertTask("Delegate me", dueDateEpochSec = todaySec, priority = 0, nowMillis = now)
        val doneId = helper.insertTask("Done today", dueDateEpochSec = todaySec, priority = 1, nowMillis = now)!!
        helper.setTaskCompleted(doneId, true, now)

        val matrix = helper.getMatrixSummary(now)
        assertEquals(1, matrix.doFirst.size)
        assertEquals(1, matrix.schedule.size)
        assertEquals(1, matrix.delegate.size)
        assertEquals(0, matrix.someday.size)

        val progress = helper.getProgressStats(now)
        assertEquals(1, progress.completedToday)
        assertEquals(3, progress.totalToday)
        assertEquals(1, progress.streakDays)
    }
}
