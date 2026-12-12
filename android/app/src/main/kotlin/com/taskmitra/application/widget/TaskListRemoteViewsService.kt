package com.taskmitra.application.widget

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.graphics.Paint
import android.view.View
import android.widget.RemoteViews
import android.widget.RemoteViewsService
import com.taskmitra.application.R

class TaskListRemoteViewsService : RemoteViewsService() {

    companion object {
        const val EXTRA_LIST_MODE = "extra_list_mode"
        const val EXTRA_PROJECT_ID = "extra_project_id"
        const val MODE_TODAY = "today"
        const val MODE_INBOX = "inbox"
        const val MODE_PROJECT = "project"
        const val MODE_UPCOMING = "upcoming"
    }

    override fun onGetViewFactory(intent: Intent): RemoteViewsFactory {
        return TaskListRemoteViewsFactory(applicationContext, intent)
    }
}

private sealed class ListRowItem(val stableId: Long) {
    data class Section(val title: String, val isOverdue: Boolean) :
        ListRowItem(title.hashCode().toLong())

    data class Task(val task: WidgetTask) :
        ListRowItem(task.id.hashCode().toLong())
}

private class TaskListRemoteViewsFactory(
    private val context: Context,
    intent: Intent
) : RemoteViewsService.RemoteViewsFactory {

    private val appWidgetId: Int = intent.getIntExtra(
        AppWidgetManager.EXTRA_APPWIDGET_ID,
        AppWidgetManager.INVALID_APPWIDGET_ID
    )
    private val mode: String = intent.getStringExtra(TaskListRemoteViewsService.EXTRA_LIST_MODE)
        ?: TaskListRemoteViewsService.MODE_TODAY
    private val intentProjectId: String? = intent.getStringExtra(TaskListRemoteViewsService.EXTRA_PROJECT_ID)

    private var rows: List<ListRowItem> = emptyList()
    private var palette: WidgetPalette = WidgetThemeTokens.resolve(context)
    private var editMode: Boolean = false
    private var isCompact: Boolean = false

    override fun onCreate() {}

    override fun onDataSetChanged() {
        WidgetUndoStore.pruneExpired(context)
        val pendingUndoIds = WidgetUndoStore.getActiveUndoIds(context)
        val config = WidgetConfigStore.load(context, appWidgetId)
        palette = WidgetThemeTokens.resolve(context, config)
        editMode = WidgetConfigStore.isEditMode(context, appWidgetId)
        isCompact = config.density == WidgetDensity.COMPACT

        val db = WidgetDbHelper.forContext(context)
        val items = mutableListOf<ListRowItem>()

        when (mode) {
            TaskListRemoteViewsService.MODE_INBOX -> {
                val tasks = db.getInboxTasks(config.showCompleted, pendingUndoIds)
                tasks.forEach { items.add(ListRowItem.Task(it)) }
            }
            TaskListRemoteViewsService.MODE_PROJECT -> {
                val projectId = config.projectId ?: intentProjectId
                if (!projectId.isNullOrBlank()) {
                    val tasks = db.getProjectTasks(projectId, config.showCompleted, pendingUndoIds)
                    tasks.forEach { items.add(ListRowItem.Task(it)) }
                }
            }
            TaskListRemoteViewsService.MODE_UPCOMING -> {
                val groups = db.getUpcoming7Days()
                for (group in groups) {
                    items.add(ListRowItem.Section(group.label, isOverdue = false))
                    group.tasks.forEach { items.add(ListRowItem.Task(it)) }
                }
            }
            else -> {
                val tasks = db.getTodayTasks(config.showCompleted, pendingUndoIds)
                val overdue = tasks.filter { it.isOverdue }
                val today = tasks.filter { !it.isOverdue }
                if (overdue.isNotEmpty()) {
                    items.add(ListRowItem.Section("Overdue", isOverdue = true))
                    overdue.forEach { items.add(ListRowItem.Task(it)) }
                }
                if (today.isNotEmpty()) {
                    if (overdue.isNotEmpty()) {
                        items.add(ListRowItem.Section("Today", isOverdue = false))
                    }
                    today.forEach { items.add(ListRowItem.Task(it)) }
                }
            }
        }
        rows = items
    }

    override fun onDestroy() {
        rows = emptyList()
    }

    override fun getCount(): Int = rows.size

    override fun getViewAt(position: Int): RemoteViews {
        val item = rows.getOrNull(position)
            ?: return RemoteViews(context.packageName, R.layout.widget_list_section_header)

        return when (item) {
            is ListRowItem.Section -> {
                val views = RemoteViews(context.packageName, R.layout.widget_list_section_header)
                views.setTextViewText(R.id.widget_section_title, item.title)
                views.setTextColor(
                    R.id.widget_section_title,
                    if (item.isOverdue) palette.destructive else palette.mutedForeground
                )
                views
            }
            is ListRowItem.Task -> buildTaskRow(item.task)
        }
    }

    private fun buildTaskRow(task: WidgetTask): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_task_row)
        val densityPx = context.resources.displayMetrics.density
        val vPad = ((if (isCompact) 3 else 6) * densityPx).toInt()
        val hPad = (6 * densityPx).toInt()
        views.setViewPadding(R.id.widget_row_root, hPad, vPad, hPad, vPad)

        // Priority bar
        WidgetUiHelper.setImageTintOpaque(
            views,
            R.id.widget_row_priority_bar,
            palette.priorityColor(task.priority)
        )

        // Checkbox
        views.setImageViewResource(
            R.id.widget_row_checkbox,
            if (task.isCompleted) R.drawable.ic_widget_checkbox_checked
            else R.drawable.ic_widget_checkbox_unchecked
        )
        WidgetUiHelper.setImageTintOpaque(
            views,
            R.id.widget_row_checkbox,
            if (task.isCompleted) palette.primary else palette.mutedForeground
        )

        // Title + strikethrough
        views.setTextViewText(R.id.widget_row_title, task.title)
        views.setTextColor(
            R.id.widget_row_title,
            if (task.isCompleted) palette.mutedForeground else palette.foreground
        )
        val flags = if (task.isCompleted) {
            Paint.ANTI_ALIAS_FLAG or Paint.STRIKE_THRU_TEXT_FLAG
        } else {
            Paint.ANTI_ALIAS_FLAG
        }
        views.setInt(R.id.widget_row_title, "setPaintFlags", flags)

        // Meta line
        val metaParts = mutableListOf<String>()
        if (task.isOverdue) metaParts.add("Overdue")
        if (!task.dueTime.isNullOrBlank()) metaParts.add(task.dueTime)
        if (!task.projectName.isNullOrBlank() && mode != TaskListRemoteViewsService.MODE_PROJECT) {
            metaParts.add(task.projectName)
        }
        if (metaParts.isNotEmpty()) {
            views.setViewVisibility(R.id.widget_row_meta, View.VISIBLE)
            views.setTextViewText(R.id.widget_row_meta, metaParts.joinToString(" · "))
            views.setTextColor(
                R.id.widget_row_meta,
                if (task.isOverdue) palette.destructive else palette.mutedForeground
            )
        } else {
            views.setViewVisibility(R.id.widget_row_meta, View.GONE)
        }

        // Undo vs Edit actions
        if (task.isPendingUndo) {
            views.setViewVisibility(R.id.widget_row_undo, View.VISIBLE)
            views.setTextColor(R.id.widget_row_undo, palette.primary)
            views.setViewVisibility(R.id.widget_row_edit_actions, View.GONE)
            views.setOnClickFillInIntent(
                R.id.widget_row_undo,
                Intent().apply {
                    action = WidgetActionReceiver.ACTION_UNDO_COMPLETE
                    putExtra(WidgetActionReceiver.EXTRA_TASK_ID, task.id)
                }
            )
        } else {
            views.setViewVisibility(R.id.widget_row_undo, View.GONE)
            if (editMode) {
                views.setViewVisibility(R.id.widget_row_edit_actions, View.VISIBLE)
                WidgetUiHelper.setImageTintOpaque(views, R.id.widget_row_snooze_btn, palette.mutedForeground)
                WidgetUiHelper.setImageTintOpaque(views, R.id.widget_row_delete_btn, palette.destructive)
                views.setOnClickFillInIntent(
                    R.id.widget_row_snooze_btn,
                    Intent().apply {
                        action = WidgetActionReceiver.ACTION_SNOOZE_TOMORROW
                        putExtra(WidgetActionReceiver.EXTRA_TASK_ID, task.id)
                    }
                )
                views.setOnClickFillInIntent(
                    R.id.widget_row_delete_btn,
                    Intent().apply {
                        action = WidgetActionReceiver.ACTION_DELETE_TASK
                        putExtra(WidgetActionReceiver.EXTRA_TASK_ID, task.id)
                    }
                )
            } else {
                views.setViewVisibility(R.id.widget_row_edit_actions, View.GONE)
            }
        }

        // Row click -> task details deep link
        views.setOnClickFillInIntent(
            R.id.widget_row_body,
            Intent().apply {
                action = WidgetActionReceiver.ACTION_OPEN_DEEP_LINK
                putExtra(WidgetActionReceiver.EXTRA_TASK_ID, task.id)
                putExtra(WidgetActionReceiver.EXTRA_DEEP_LINK, "orbit://app/task/${task.id}")
            }
        )

        // Checkbox click -> toggle complete
        views.setOnClickFillInIntent(
            R.id.widget_row_checkbox,
            Intent().apply {
                action = WidgetActionReceiver.ACTION_TOGGLE_COMPLETE
                putExtra(WidgetActionReceiver.EXTRA_TASK_ID, task.id)
            }
        )

        return views
    }

    override fun getLoadingView(): RemoteViews? = null
    override fun getViewTypeCount(): Int = 2
    override fun getItemId(position: Int): Long = rows.getOrNull(position)?.stableId ?: position.toLong()
    override fun hasStableIds(): Boolean = true
}
