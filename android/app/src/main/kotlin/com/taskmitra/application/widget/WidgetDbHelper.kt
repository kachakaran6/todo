package com.taskmitra.application.widget

import android.content.ContentValues
import android.content.Context
import android.database.sqlite.SQLiteDatabase
import java.io.File
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale
import java.util.UUID

/**
 * Single-source-of-truth SQLite helper reading/writing Drift's `orbit_todo.db` in WAL mode.
 * Safe for concurrent access from native widget actions while the Flutter app is running or killed.
 */
class WidgetDbHelper(private val dbFile: File) {

    companion object {
        private const val DB_NAME = "orbit_todo.db"

        fun defaultDbFile(context: Context): File {
            val appFlutterDir = File(context.filesDir.parentFile, "app_flutter")
            return File(appFlutterDir, DB_NAME)
        }

        fun forContext(context: Context): WidgetDbHelper =
            WidgetDbHelper(defaultDbFile(context))
    }

    private fun openReadOnly(): SQLiteDatabase? {
        if (!dbFile.exists()) return null
        return try {
            SQLiteDatabase.openDatabase(
                dbFile.absolutePath,
                null,
                SQLiteDatabase.OPEN_READONLY
            ).apply {
                rawQuery("PRAGMA busy_timeout = 5000", null).close()
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun openReadWrite(): SQLiteDatabase? {
        if (!dbFile.exists()) return null
        return try {
            SQLiteDatabase.openDatabase(
                dbFile.absolutePath,
                null,
                SQLiteDatabase.OPEN_READWRITE
            ).apply {
                enableWriteAheadLogging()
                execSQL("PRAGMA foreign_keys = ON")
                rawQuery("PRAGMA busy_timeout = 5000", null).close()
            }
        } catch (_: Exception) {
            null
        }
    }

    fun startOfDayEpochSec(nowMillis: Long = System.currentTimeMillis()): Long {
        val cal = Calendar.getInstance().apply {
            timeInMillis = nowMillis
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        return cal.timeInMillis / 1000L
    }

    fun tomorrowStartEpochSec(nowMillis: Long = System.currentTimeMillis()): Long {
        val cal = Calendar.getInstance().apply {
            timeInMillis = nowMillis
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
            add(Calendar.DAY_OF_YEAR, 1)
        }
        return cal.timeInMillis / 1000L
    }

    private fun currentHHmm(nowMillis: Long): String {
        return SimpleDateFormat("HH:mm", Locale.US).format(Date(nowMillis))
    }

    private fun normalizeEpochSec(raw: Long?): Long? {
        if (raw == null) return null
        return if (raw > 100_000_000_000L) raw / 1000L else raw
    }

    private fun isTaskOverdue(
        dueEpochSec: Long?,
        dueTime: String?,
        isCompleted: Boolean,
        todayStartSec: Long,
        tomorrowStartSec: Long,
        nowHHmm: String
    ): Boolean {
        if (isCompleted || dueEpochSec == null) return false
        if (dueEpochSec < todayStartSec) return true
        if (dueEpochSec < tomorrowStartSec && !dueTime.isNullOrBlank()) {
            return dueTime < nowHHmm
        }
        return false
    }

    fun getTodayTasks(
        includeCompleted: Boolean = false,
        pendingUndoIds: Set<String> = emptySet(),
        nowMillis: Long = System.currentTimeMillis()
    ): List<WidgetTask> {
        val db = openReadOnly() ?: return emptyList()
        val todayStart = startOfDayEpochSec(nowMillis)
        val tomorrowStart = tomorrowStartEpochSec(nowMillis)
        val nowHHmm = currentHHmm(nowMillis)

        return db.use { database ->
            val completedFilter = if (includeCompleted) {
                "(t.is_completed = 0 OR (t.is_completed = 1 AND t.completed_at >= ?))"
            } else {
                "t.is_completed = 0"
            }

            val sql = """
                SELECT t.id, t.title, t.is_completed, t.due_date, t.due_time, t.priority,
                       t.project_id, p.name AS project_name, p.color_hex AS project_color,
                       t.urgent_override, t.important_override
                FROM tasks t
                LEFT JOIN projects p ON t.project_id = p.id
                WHERE t.is_archived = 0 AND t.is_deleted = 0
                  AND t.due_date IS NOT NULL AND t.due_date < ?
                  AND $completedFilter
                ORDER BY t.is_completed ASC, t.priority DESC, t.due_date ASC, t.due_time ASC
            """.trimIndent()

            val args = if (includeCompleted) {
                arrayOf(tomorrowStart.toString(), todayStart.toString())
            } else {
                arrayOf(tomorrowStart.toString())
            }

            val raw = readTasksFromCursor(database, sql, args, todayStart, tomorrowStart, nowHHmm, pendingUndoIds)
            if (pendingUndoIds.isEmpty()) {
                raw
            } else {
                val existingIds = raw.map { it.id }.toSet()
                val missingUndoIds = pendingUndoIds.filter { it !in existingIds }
                val undoTasks = if (missingUndoIds.isNotEmpty()) {
                    getTasksByIds(database, missingUndoIds, todayStart, tomorrowStart, nowHHmm, pendingUndoIds)
                        .filter { it.dueDateEpochSec != null && it.dueDateEpochSec < tomorrowStart }
                } else {
                    emptyList()
                }
                (raw + undoTasks).sortedWith(
                    compareBy<WidgetTask>({ it.isCompleted && !it.isPendingUndo }, { !it.isOverdue }, { -it.priority }, { it.dueDateEpochSec ?: Long.MAX_VALUE })
                )
            }
        }
    }

    fun getInboxTasks(
        includeCompleted: Boolean = false,
        pendingUndoIds: Set<String> = emptySet(),
        nowMillis: Long = System.currentTimeMillis()
    ): List<WidgetTask> {
        val db = openReadOnly() ?: return emptyList()
        val todayStart = startOfDayEpochSec(nowMillis)
        val tomorrowStart = tomorrowStartEpochSec(nowMillis)
        val nowHHmm = currentHHmm(nowMillis)

        return db.use { database ->
            val completedClause = if (includeCompleted) "" else "AND t.is_completed = 0"
            val sql = """
                SELECT t.id, t.title, t.is_completed, t.due_date, t.due_time, t.priority,
                       t.project_id, NULL AS project_name, NULL AS project_color,
                       t.urgent_override, t.important_override
                FROM tasks t
                WHERE t.is_archived = 0 AND t.is_deleted = 0
                  AND t.project_id IS NULL
                  $completedClause
                ORDER BY t.is_completed ASC, t.sort_order ASC, t.created_at ASC
            """.trimIndent()

            val raw = readTasksFromCursor(database, sql, emptyArray(), todayStart, tomorrowStart, nowHHmm, pendingUndoIds)
            if (pendingUndoIds.isEmpty()) return@use raw
            val existingIds = raw.map { it.id }.toSet()
            val missing = pendingUndoIds.filter { it !in existingIds }
            val undoTasks = if (missing.isNotEmpty()) {
                getTasksByIds(database, missing, todayStart, tomorrowStart, nowHHmm, pendingUndoIds)
                    .filter { it.projectId == null }
            } else emptyList()
            raw + undoTasks
        }
    }

    fun getProjectTasks(
        projectId: String,
        includeCompleted: Boolean = false,
        pendingUndoIds: Set<String> = emptySet(),
        nowMillis: Long = System.currentTimeMillis()
    ): List<WidgetTask> {
        val db = openReadOnly() ?: return emptyList()
        val todayStart = startOfDayEpochSec(nowMillis)
        val tomorrowStart = tomorrowStartEpochSec(nowMillis)
        val nowHHmm = currentHHmm(nowMillis)

        return db.use { database ->
            val completedClause = if (includeCompleted) "" else "AND t.is_completed = 0"
            val sql = """
                SELECT t.id, t.title, t.is_completed, t.due_date, t.due_time, t.priority,
                       t.project_id, p.name AS project_name, p.color_hex AS project_color,
                       t.urgent_override, t.important_override
                FROM tasks t
                LEFT JOIN projects p ON t.project_id = p.id
                WHERE t.is_archived = 0 AND t.is_deleted = 0
                  AND t.project_id = ?
                  $completedClause
                ORDER BY t.is_completed ASC, t.sort_order ASC, t.created_at ASC
            """.trimIndent()

            val raw = readTasksFromCursor(database, sql, arrayOf(projectId), todayStart, tomorrowStart, nowHHmm, pendingUndoIds)
            if (pendingUndoIds.isEmpty()) return@use raw
            val existingIds = raw.map { it.id }.toSet()
            val missing = pendingUndoIds.filter { it !in existingIds }
            val undoTasks = if (missing.isNotEmpty()) {
                getTasksByIds(database, missing, todayStart, tomorrowStart, nowHHmm, pendingUndoIds)
                    .filter { it.projectId == projectId }
            } else emptyList()
            raw + undoTasks
        }
    }

    fun getProjects(): List<WidgetProject> {
        val db = openReadOnly() ?: return emptyList()
        return db.use { database ->
            val list = mutableListOf<WidgetProject>()
            val sql = """
                SELECT p.id, p.name, p.color_hex,
                       (SELECT COUNT(*) FROM tasks t
                        WHERE t.project_id = p.id AND t.is_deleted = 0 AND t.is_archived = 0 AND t.is_completed = 0) AS open_count
                FROM projects p
                WHERE p.is_archived = 0
                ORDER BY p.sort_order ASC, p.created_at ASC
            """.trimIndent()
            database.rawQuery(sql, null).use { cursor ->
                while (cursor.moveToNext()) {
                    list.add(
                        WidgetProject(
                            id = cursor.getString(0),
                            name = cursor.getString(1),
                            colorHex = cursor.getString(2) ?: "#4F46E5",
                            openCount = cursor.getInt(3)
                        )
                    )
                }
            }
            list
        }
    }

    fun getProject(projectId: String): WidgetProject? {
        return getProjects().firstOrNull { it.id == projectId }
    }

    fun getTaskById(taskId: String, nowMillis: Long = System.currentTimeMillis()): WidgetTask? {
        val db = openReadOnly() ?: return null
        val todayStart = startOfDayEpochSec(nowMillis)
        val tomorrowStart = tomorrowStartEpochSec(nowMillis)
        val nowHHmm = currentHHmm(nowMillis)
        return db.use { database ->
            getTasksByIds(database, listOf(taskId), todayStart, tomorrowStart, nowHHmm, emptySet()).firstOrNull()
        }
    }

    fun getNextTask(nowMillis: Long = System.currentTimeMillis()): WidgetTask? {
        val db = openReadOnly() ?: return null
        val todayStart = startOfDayEpochSec(nowMillis)
        val tomorrowStart = tomorrowStartEpochSec(nowMillis)
        val nowHHmm = currentHHmm(nowMillis)
        return db.use { database ->
            val sql = """
                SELECT t.id, t.title, t.is_completed, t.due_date, t.due_time, t.priority,
                       t.project_id, p.name AS project_name, p.color_hex AS project_color,
                       t.urgent_override, t.important_override
                FROM tasks t
                LEFT JOIN projects p ON t.project_id = p.id
                WHERE t.is_archived = 0 AND t.is_deleted = 0 AND t.is_completed = 0
                ORDER BY
                    CASE WHEN t.due_date IS NOT NULL AND t.due_date < ? THEN 0 ELSE 1 END ASC,
                    t.priority DESC,
                    CASE WHEN t.due_date IS NULL THEN 1 ELSE 0 END ASC,
                    t.due_date ASC,
                    t.created_at ASC
                LIMIT 1
            """.trimIndent()
            readTasksFromCursor(database, sql, arrayOf(tomorrowStart.toString()), todayStart, tomorrowStart, nowHHmm, emptySet()).firstOrNull()
        }
    }

    fun getMatrixSummary(nowMillis: Long = System.currentTimeMillis()): MatrixSummary {
        val db = openReadOnly() ?: return MatrixSummary(emptyList(), emptyList(), emptyList(), emptyList())
        val todayStart = startOfDayEpochSec(nowMillis)
        val tomorrowStart = tomorrowStartEpochSec(nowMillis)
        val nowHHmm = currentHHmm(nowMillis)
        return db.use { database ->
            val sql = """
                SELECT t.id, t.title, t.is_completed, t.due_date, t.due_time, t.priority,
                       t.project_id, p.name AS project_name, p.color_hex AS project_color,
                       t.urgent_override, t.important_override
                FROM tasks t
                LEFT JOIN projects p ON t.project_id = p.id
                WHERE t.is_archived = 0 AND t.is_deleted = 0 AND t.is_completed = 0
                ORDER BY t.priority DESC, t.due_date ASC, t.created_at ASC
            """.trimIndent()
            val all = readTasksFromCursor(database, sql, emptyArray(), todayStart, tomorrowStart, nowHHmm, emptySet())
            val doFirst = mutableListOf<WidgetTask>()
            val schedule = mutableListOf<WidgetTask>()
            val delegate = mutableListOf<WidgetTask>()
            val someday = mutableListOf<WidgetTask>()

            for (task in all) {
                val dueOrOverdue = task.dueDateEpochSec != null && task.dueDateEpochSec < tomorrowStart
                val urgent = task.urgentOverride ?: dueOrOverdue
                val important = task.importantOverride ?: (task.priority in 2..4)
                when {
                    urgent && important -> doFirst.add(task)
                    !urgent && important -> schedule.add(task)
                    urgent && !important -> delegate.add(task)
                    else -> someday.add(task)
                }
            }
            MatrixSummary(doFirst, schedule, delegate, someday)
        }
    }

    fun getUpcoming7Days(nowMillis: Long = System.currentTimeMillis()): List<UpcomingDayGroup> {
        val db = openReadOnly() ?: return emptyList()
        val todayStart = startOfDayEpochSec(nowMillis)
        val end7Days = todayStart + 7L * 86400L
        val tomorrowStart = tomorrowStartEpochSec(nowMillis)
        val nowHHmm = currentHHmm(nowMillis)

        return db.use { database ->
            val sql = """
                SELECT t.id, t.title, t.is_completed, t.due_date, t.due_time, t.priority,
                       t.project_id, p.name AS project_name, p.color_hex AS project_color,
                       t.urgent_override, t.important_override
                FROM tasks t
                LEFT JOIN projects p ON t.project_id = p.id
                WHERE t.is_archived = 0 AND t.is_deleted = 0 AND t.is_completed = 0
                  AND t.due_date IS NOT NULL AND t.due_date >= ? AND t.due_date < ?
                ORDER BY t.due_date ASC, t.priority DESC, t.due_time ASC
            """.trimIndent()
            val tasks = readTasksFromCursor(
                database, sql,
                arrayOf(todayStart.toString(), end7Days.toString()),
                todayStart, tomorrowStart, nowHHmm, emptySet()
            )
            val dayFmt = SimpleDateFormat("EEE, MMM d", Locale.getDefault())
            val groups = mutableListOf<UpcomingDayGroup>()
            for (offset in 0 until 7) {
                val dStart = todayStart + offset * 86400L
                val dEnd = dStart + 86400L
                val dayTasks = tasks.filter {
                    val d = it.dueDateEpochSec ?: 0L
                    d >= dStart && d < dEnd
                }
                val label = when (offset) {
                    0 -> "Today"
                    1 -> "Tomorrow"
                    else -> dayFmt.format(Date(dStart * 1000L))
                }
                if (dayTasks.isNotEmpty()) {
                    groups.add(UpcomingDayGroup(dStart, label, dayTasks))
                }
            }
            groups
        }
    }

    fun getProgressStats(nowMillis: Long = System.currentTimeMillis()): ProgressStats {
        val db = openReadOnly() ?: return ProgressStats(0, 0, 0)
        val todayStart = startOfDayEpochSec(nowMillis)
        val tomorrowStart = tomorrowStartEpochSec(nowMillis)

        return db.use { database ->
            var completedToday = 0
            database.rawQuery(
                "SELECT COUNT(*) FROM tasks WHERE is_deleted = 0 AND is_completed = 1 AND completed_at >= ? AND completed_at < ?",
                arrayOf(todayStart.toString(), tomorrowStart.toString())
            ).use { c ->
                if (c.moveToFirst()) completedToday = c.getInt(0)
            }

            var openDueToday = 0
            database.rawQuery(
                "SELECT COUNT(*) FROM tasks WHERE is_deleted = 0 AND is_archived = 0 AND is_completed = 0 AND due_date IS NOT NULL AND due_date < ?",
                arrayOf(tomorrowStart.toString())
            ).use { c ->
                if (c.moveToFirst()) openDueToday = c.getInt(0)
            }

            val totalToday = completedToday + openDueToday

            // Streak: count consecutive days with >= 1 completed task (starting today, or yesterday if 0 today)
            val completedDays = HashSet<Long>()
            val thirtyDaysAgo = todayStart - 60L * 86400L
            database.rawQuery(
                "SELECT completed_at FROM tasks WHERE is_deleted = 0 AND is_completed = 1 AND completed_at >= ?",
                arrayOf(thirtyDaysAgo.toString())
            ).use { c ->
                while (c.moveToNext()) {
                    val ts = normalizeEpochSec(c.getLong(0)) ?: continue
                    val dayCal = Calendar.getInstance().apply {
                        timeInMillis = ts * 1000L
                        set(Calendar.HOUR_OF_DAY, 0)
                        set(Calendar.MINUTE, 0)
                        set(Calendar.SECOND, 0)
                        set(Calendar.MILLISECOND, 0)
                    }
                    completedDays.add(dayCal.timeInMillis / 1000L)
                }
            }

            var streak = 0
            val checkCal = Calendar.getInstance().apply {
                timeInMillis = todayStart * 1000L
            }
            if (!completedDays.contains(todayStart)) {
                checkCal.add(Calendar.DAY_OF_YEAR, -1)
            }
            while (completedDays.contains(checkCal.timeInMillis / 1000L)) {
                streak++
                checkCal.add(Calendar.DAY_OF_YEAR, -1)
            }

            ProgressStats(completedToday, totalToday, streak)
        }
    }

    // ──────────────────────────────────────────────────────────────────────────
    // Mutations
    // ──────────────────────────────────────────────────────────────────────────

    fun insertTask(
        title: String,
        dueDateEpochSec: Long? = null,
        dueTime: String? = null,
        priority: Int = 0,
        projectId: String? = null,
        nowMillis: Long = System.currentTimeMillis()
    ): String? {
        val trimmed = title.trim()
        if (trimmed.isEmpty()) return null
        val db = openReadWrite() ?: return null
        val nowSec = nowMillis / 1000L
        val id = UUID.randomUUID().toString()

        return db.use { database ->
            database.beginTransaction()
            try {
                val values = ContentValues().apply {
                    put("id", id)
                    put("title", trimmed)
                    put("is_completed", 0)
                    if (dueDateEpochSec != null) put("due_date", dueDateEpochSec)
                    if (!dueTime.isNullOrBlank()) put("due_time", dueTime)
                    put("priority", priority.coerceIn(0, 4))
                    if (!projectId.isNullOrBlank()) put("project_id", projectId)
                    put("sort_order", 0)
                    put("focus_sessions", 0)
                    put("is_archived", 0)
                    put("is_deleted", 0)
                    put("created_at", nowSec)
                    put("updated_at", nowSec)
                }
                database.insertOrThrow("tasks", null, values)
                database.setTransactionSuccessful()
                id
            } finally {
                database.endTransaction()
            }
        }
    }

    fun setTaskCompleted(
        taskId: String,
        completed: Boolean,
        nowMillis: Long = System.currentTimeMillis()
    ): Boolean {
        val db = openReadWrite() ?: return false
        val nowSec = nowMillis / 1000L
        return db.use { database ->
            database.beginTransaction()
            try {
                val values = ContentValues().apply {
                    put("is_completed", if (completed) 1 else 0)
                    if (completed) {
                        put("completed_at", nowSec)
                    } else {
                        putNull("completed_at")
                    }
                    put("updated_at", nowSec)
                }
                val rows = database.update("tasks", values, "id = ?", arrayOf(taskId))
                database.setTransactionSuccessful()
                rows > 0
            } finally {
                database.endTransaction()
            }
        }
    }

    fun snoozeTaskToTomorrow(
        taskId: String,
        nowMillis: Long = System.currentTimeMillis()
    ): Boolean {
        val db = openReadWrite() ?: return false
        val nowSec = nowMillis / 1000L
        val tomorrowSec = tomorrowStartEpochSec(nowMillis)
        return db.use { database ->
            database.beginTransaction()
            try {
                val values = ContentValues().apply {
                    put("due_date", tomorrowSec)
                    put("updated_at", nowSec)
                }
                val rows = database.update("tasks", values, "id = ?", arrayOf(taskId))
                database.setTransactionSuccessful()
                rows > 0
            } finally {
                database.endTransaction()
            }
        }
    }

    fun softDeleteTask(
        taskId: String,
        nowMillis: Long = System.currentTimeMillis()
    ): Boolean {
        val db = openReadWrite() ?: return false
        val nowSec = nowMillis / 1000L
        return db.use { database ->
            database.beginTransaction()
            try {
                val values = ContentValues().apply {
                    put("is_deleted", 1)
                    put("updated_at", nowSec)
                }
                val rows = database.update("tasks", values, "id = ?", arrayOf(taskId))
                database.setTransactionSuccessful()
                rows > 0
            } finally {
                database.endTransaction()
            }
        }
    }

    fun cycleTaskPriority(
        taskId: String,
        nowMillis: Long = System.currentTimeMillis()
    ): Int? {
        val db = openReadWrite() ?: return null
        val nowSec = nowMillis / 1000L
        return db.use { database ->
            database.beginTransaction()
            try {
                var current = 0
                database.rawQuery("SELECT priority FROM tasks WHERE id = ?", arrayOf(taskId)).use { c ->
                    if (!c.moveToFirst()) return@use null
                    current = c.getInt(0)
                }
                val next = (current + 1) % 5
                val values = ContentValues().apply {
                    put("priority", next)
                    put("updated_at", nowSec)
                }
                database.update("tasks", values, "id = ?", arrayOf(taskId))
                database.setTransactionSuccessful()
                next
            } finally {
                database.endTransaction()
            }
        }
    }

    private fun getTasksByIds(
        database: SQLiteDatabase,
        ids: List<String>,
        todayStart: Long,
        tomorrowStart: Long,
        nowHHmm: String,
        pendingUndoIds: Set<String>
    ): List<WidgetTask> {
        if (ids.isEmpty()) return emptyList()
        val placeholders = ids.joinToString(",") { "?" }
        val sql = """
            SELECT t.id, t.title, t.is_completed, t.due_date, t.due_time, t.priority,
                   t.project_id, p.name AS project_name, p.color_hex AS project_color,
                   t.urgent_override, t.important_override
            FROM tasks t
            LEFT JOIN projects p ON t.project_id = p.id
            WHERE t.id IN ($placeholders) AND t.is_deleted = 0 AND t.is_archived = 0
        """.trimIndent()
        return readTasksFromCursor(database, sql, ids.toTypedArray(), todayStart, tomorrowStart, nowHHmm, pendingUndoIds)
    }

    private fun readTasksFromCursor(
        database: SQLiteDatabase,
        sql: String,
        args: Array<String>,
        todayStart: Long,
        tomorrowStart: Long,
        nowHHmm: String,
        pendingUndoIds: Set<String>
    ): List<WidgetTask> {
        val list = mutableListOf<WidgetTask>()
        database.rawQuery(sql, args).use { cursor ->
            while (cursor.moveToNext()) {
                val id = cursor.getString(0)
                val title = cursor.getString(1)
                val isCompleted = cursor.getInt(2) == 1
                val dueDate = if (cursor.isNull(3)) null else normalizeEpochSec(cursor.getLong(3))
                val dueTime = if (cursor.isNull(4)) null else cursor.getString(4)
                val priority = cursor.getInt(5)
                val projectId = if (cursor.isNull(6)) null else cursor.getString(6)
                val projectName = if (cursor.isNull(7)) null else cursor.getString(7)
                val projectColor = if (cursor.isNull(8)) null else cursor.getString(8)
                val urgentOverride = if (cursor.isNull(9)) null else cursor.getInt(9) == 1
                val importantOverride = if (cursor.isNull(10)) null else cursor.getInt(10) == 1
                val overdue = isTaskOverdue(dueDate, dueTime, isCompleted, todayStart, tomorrowStart, nowHHmm)
                list.add(
                    WidgetTask(
                        id = id,
                        title = title,
                        isCompleted = isCompleted,
                        dueDateEpochSec = dueDate,
                        dueTime = dueTime,
                        priority = priority,
                        projectId = projectId,
                        projectName = projectName,
                        projectColorHex = projectColor,
                        urgentOverride = urgentOverride,
                        importantOverride = importantOverride,
                        isOverdue = overdue,
                        isPendingUndo = id in pendingUndoIds
                    )
                )
            }
        }
        return list
    }
}
