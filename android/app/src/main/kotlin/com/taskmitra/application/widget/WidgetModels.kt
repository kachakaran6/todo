package com.taskmitra.application.widget

data class WidgetTask(
    val id: String,
    val title: String,
    val isCompleted: Boolean,
    val dueDateEpochSec: Long?,
    val dueTime: String?,
    val priority: Int, // 0=none, 1=low, 2=medium, 3=high, 4=urgent
    val projectId: String?,
    val projectName: String?,
    val projectColorHex: String?,
    val urgentOverride: Boolean?,
    val importantOverride: Boolean?,
    val isOverdue: Boolean = false,
    val isPendingUndo: Boolean = false
)

data class WidgetProject(
    val id: String,
    val name: String,
    val colorHex: String,
    val openCount: Int
)

enum class MatrixBucket {
    DO_FIRST,
    SCHEDULE,
    DELEGATE,
    SOMEDAY
}

data class MatrixSummary(
    val doFirst: List<WidgetTask>,
    val schedule: List<WidgetTask>,
    val delegate: List<WidgetTask>,
    val someday: List<WidgetTask>
)

data class ProgressStats(
    val completedToday: Int,
    val totalToday: Int,
    val streakDays: Int
)

data class UpcomingDayGroup(
    val dayStartEpochSec: Long,
    val label: String,
    val tasks: List<WidgetTask>
)

enum class WidgetThemeChoice {
    APP_DEFAULT,
    LIGHT,
    DARK,
    MATERIAL_YOU
}

enum class WidgetDensity {
    COMFORTABLE,
    COMPACT
}

data class WidgetConfig(
    val appWidgetId: Int,
    val themeChoice: WidgetThemeChoice = WidgetThemeChoice.APP_DEFAULT,
    val backgroundOpacity: Int = 95, // 20..100
    val density: WidgetDensity = WidgetDensity.COMFORTABLE,
    val showCompleted: Boolean = false,
    val projectId: String? = null
)
