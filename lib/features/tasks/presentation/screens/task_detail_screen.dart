import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../data/local/database.dart';
import '../../../../ui/ui.dart';
import '../../../matrix/domain/matrix_classifier.dart';
import '../../../projects/application/projects_provider.dart';
import '../../application/tasks_provider.dart';
import '../../data/task_repository.dart';
import '../../domain/task_entity.dart';
import '../../domain/task_priority.dart';

class TaskDetailScreen extends ConsumerStatefulWidget {
  const TaskDetailScreen({super.key, required this.taskId});

  final String taskId;

  @override
  ConsumerState<TaskDetailScreen> createState() => _TaskDetailScreenState();
}

class _TaskDetailScreenState extends ConsumerState<TaskDetailScreen> {
  final _titleController = TextEditingController();
  final _notesController = TextEditingController();
  final _subtaskController = TextEditingController();

  Timer? _saveDebounce;
  bool _initializedFromTask = false;
  String _lastSavedTitle = '';
  String _lastSavedNotes = '';
  late final TaskRepository _taskRepo;

  @override
  void initState() {
    super.initState();
    _taskRepo = ref.read(taskRepositoryProvider);
  }

  @override
  void dispose() {
    _saveDebounce?.cancel();
    _flushPendingEdits();
    _titleController.dispose();
    _notesController.dispose();
    _subtaskController.dispose();
    super.dispose();
  }

  void _syncControllers(TaskEntity task) {
    if (!_initializedFromTask) {
      _titleController.text = task.title;
      _notesController.text = task.notes ?? '';
      _lastSavedTitle = task.title;
      _lastSavedNotes = task.notes ?? '';
      _initializedFromTask = true;
    }
  }

  void _scheduleAutosave() {
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(milliseconds: 400), _flushPendingEdits);
  }

  Future<void> _flushPendingEdits() async {
    if (!_initializedFromTask) return;
    final title = _titleController.text.trim();
    final notes = _notesController.text.trim();
    if (title.isEmpty) return;
    if (title == _lastSavedTitle && notes == _lastSavedNotes) return;

    _lastSavedTitle = title;
    _lastSavedNotes = notes;
    await _taskRepo.updateTask(
      id: widget.taskId,
      title: title,
      notes: notes,
    );
  }

  Color _priorityColor(TmColors tm, TaskPriority p) => switch (p) {
        TaskPriority.urgent || TaskPriority.high => tm.destructive,
        TaskPriority.medium => tm.warning,
        TaskPriority.low => tm.info,
        TaskPriority.none => tm.mutedFg,
      };

  String _formatDate(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  Future<void> _pickDueDate(TaskEntity task) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: task.dueDate ?? today,
      firstDate: today.subtract(const Duration(days: 365)),
      lastDate: today.add(const Duration(days: 365 * 5)),
    );
    if (picked != null && mounted) {
      await ref
          .read(taskRepositoryProvider)
          .updateTask(id: task.id, dueDate: picked);
      ref.invalidate(singleTaskProvider(widget.taskId));
    }
  }

  Future<void> _pickDueTime(TaskEntity task) async {
    final initial = TimeOfDay.now();
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
    );
    if (picked != null && mounted) {
      final hhmm =
          '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
      await ref
          .read(taskRepositoryProvider)
          .updateTask(id: task.id, dueTime: hhmm);
    }
  }

  Future<void> _pickProject(TaskEntity task) async {
    final projects = ref.read(projectsProvider).valueOrNull ?? const [];
    final tm = context.tm;
    final cs = context.cs;
    final picked = await showTmSheet<String>(
      context: context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TmListRow(
            title: 'Inbox',
            leading: Icon(Icons.inbox_rounded, color: tm.mutedFg),
            trailing: task.projectId == null
                ? Icon(Icons.check_rounded, color: cs.primary)
                : null,
            onTap: () => Navigator.of(ctx).pop('__inbox__'),
          ),
          for (final p in projects.where((p) => !p.isArchived))
            TmListRow(
              title: p.name,
              leading: Icon(Icons.folder_rounded, color: cs.primary),
              trailing: task.projectId == p.id
                  ? Icon(Icons.check_rounded, color: cs.primary)
                  : null,
              onTap: () => Navigator.of(ctx).pop(p.id),
            ),
        ],
      ),
    );
    if (picked != null && mounted) {
      await ref.read(taskRepositoryProvider).updateTask(
            id: task.id,
            projectId: picked == '__inbox__' ? null : picked,
            clearProject: picked == '__inbox__',
          );
    }
  }

  Future<void> _pickAssignee(TaskEntity task) async {
    final controller = TextEditingController(text: task.assignee ?? '');
    final existingTasks = ref.read(allActiveTasksProvider).valueOrNull ?? const [];
    final recentAssignees = existingTasks
        .map((t) => t.assignee)
        .whereType<String>()
        .where((a) => a.trim().isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    final result = await showDialog<String?>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Assign task'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: controller,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                hintText: 'Person name (e.g. Alex)',
                prefixIcon: Icon(Icons.person_outline_rounded),
              ),
              onSubmitted: (v) => Navigator.of(ctx).pop(v.trim()),
            ),
            if (recentAssignees.isNotEmpty) ...[
              const SizedBox(height: AppTokens.s3),
              Wrap(
                spacing: AppTokens.s2,
                runSpacing: AppTokens.s2,
                children: [
                  for (final name in recentAssignees.take(6))
                    ActionChip(
                      label: Text(name),
                      onPressed: () => Navigator.of(ctx).pop(name),
                    ),
                ],
              ),
            ],
          ],
        ),
        actions: [
          if (task.hasAssignee)
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(''),
              child: const Text('Unassign'),
            ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result != null && mounted) {
      await ref.read(taskRepositoryProvider).updateTask(
            id: task.id,
            assignee: result.isEmpty ? null : result,
            clearAssignee: result.isEmpty,
          );
    }
  }

  Future<void> _moveToQuadrant(TaskEntity task) async {
    final tm = context.tm;
    final cs = context.cs;
    final tt = context.tt;
    final repo = ref.read(taskRepositoryProvider);
    final current = classifyTask(task);

    await showTmSheet<void>(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(
          AppTokens.s4,
          0,
          AppTokens.s4,
          AppTokens.s4,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Move to quadrant', style: tt.headlineMedium),
            const SizedBox(height: AppTokens.s2),
            TmListRow(
              title: 'Do first',
              subtitle: 'Urgent and important',
              leading: _Dot(color: tm.q1),
              trailing: current == MatrixBucket.doFirst
                  ? Icon(Icons.check_rounded, color: cs.primary)
                  : null,
              onTap: () async {
                Navigator.of(ctx).pop();
                await repo.updateTask(
                  id: task.id,
                  urgentOverride: true,
                  importantOverride: true,
                );
                if (mounted) {
                  showTmSnack(context, 'Moved to Do first');
                }
              },
            ),
            TmListRow(
              title: 'Schedule',
              subtitle: 'Important, not urgent',
              leading: _Dot(color: tm.q2),
              trailing: current == MatrixBucket.schedule
                  ? Icon(Icons.check_rounded, color: cs.primary)
                  : null,
              onTap: () async {
                Navigator.of(ctx).pop();
                await repo.updateTask(
                  id: task.id,
                  urgentOverride: false,
                  importantOverride: true,
                );
                if (mounted) {
                  showTmSnack(context, 'Moved to Schedule');
                }
              },
            ),
            TmListRow(
              title: 'Delegate',
              subtitle: 'Urgent, not important',
              leading: _Dot(color: tm.q3),
              trailing: current == MatrixBucket.delegate
                  ? Icon(Icons.check_rounded, color: cs.primary)
                  : null,
              onTap: () async {
                Navigator.of(ctx).pop();
                await repo.updateTask(
                  id: task.id,
                  urgentOverride: true,
                  importantOverride: false,
                );
                if (mounted) {
                  showTmSnack(context, 'Moved to Delegate');
                }
              },
            ),
            TmListRow(
              title: 'Someday',
              subtitle: 'Not urgent, not important',
              leading: _Dot(color: tm.q4),
              trailing: current == MatrixBucket.someday
                  ? Icon(Icons.check_rounded, color: cs.primary)
                  : null,
              onTap: () async {
                Navigator.of(ctx).pop();
                await repo.updateTask(
                  id: task.id,
                  urgentOverride: false,
                  importantOverride: false,
                );
                if (mounted) {
                  showTmSnack(context, 'Moved to Someday');
                }
              },
            ),
            TmListRow(
              title: 'Reset to smart sort',
              leading: Icon(Icons.auto_awesome_rounded, color: tm.mutedFg),
              onTap: () async {
                Navigator.of(ctx).pop();
                await repo.updateTask(id: task.id, clearOverrides: true);
                if (mounted) {
                  showTmSnack(context, 'Reset to smart sort');
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteTask(TaskEntity task) async {
    final repo = ref.read(taskRepositoryProvider);
    await repo.softDeleteTask(task.id);
    if (!mounted) return;
    context.pop();
    showTmSnack(
      context,
      'Task deleted',
      actionLabel: 'Undo',
      onAction: () => repo.restoreTask(task.id),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tm = context.tm;
    final cs = context.cs;
    final tt = context.tt;
    final taskAsync = ref.watch(singleTaskProvider(widget.taskId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Task details'),
        actions: [
          taskAsync.maybeWhen(
            data: (task) => task == null
                ? const SizedBox.shrink()
                : PopupMenuButton<String>(
                    tooltip: 'More options',
                    icon: const Icon(Icons.more_horiz_rounded),
                    onSelected: (v) {
                      if (v == 'delete') _deleteTask(task);
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: 'delete',
                        child: Text(
                          'Delete task',
                          style: tt.bodyMedium?.copyWith(color: tm.destructive),
                        ),
                      ),
                    ],
                  ),
            orElse: () => const SizedBox.shrink(),
          ),
        ],
      ),
      body: taskAsync.when(
        loading: () => const TmSkeletonList(count: 4),
        error: (_, _) => TmErrorState(
          message: 'Couldn\'t load task. Try again.',
          onRetry: () => ref.invalidate(singleTaskProvider(widget.taskId)),
        ),
        data: (task) {
          if (task == null) {
            return const TmEmptyState(
              icon: Icons.task_alt_rounded,
              title: 'Task not found',
            );
          }

          _syncControllers(task);
          final repo = ref.read(taskRepositoryProvider);

          final priorityIndex = switch (task.priority) {
            TaskPriority.low => 1,
            TaskPriority.medium => 2,
            TaskPriority.high || TaskPriority.urgent => 3,
            _ => 0,
          };

          return ListView(
            padding: const EdgeInsets.all(AppTokens.s4),
            children: [
              // 1. Inline editable title + check circle
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    button: true,
                    checked: task.isCompleted,
                    label:
                        task.isCompleted ? 'Mark incomplete' : 'Mark complete',
                    child: InkWell(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        repo.toggleTaskCompleted(
                          task.id,
                          completed: !task.isCompleted,
                        );
                      },
                      borderRadius: BorderRadius.circular(AppTokens.rPill),
                      child: SizedBox(
                        width: AppTokens.minTouch,
                        height: AppTokens.minTouch,
                        child: Center(
                          child: Container(
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: task.isCompleted
                                  ? tm.success
                                  : cs.surface.withValues(alpha: 0),
                              border: Border.all(
                                color: task.isCompleted
                                    ? tm.success
                                    : _priorityColor(tm, task.priority),
                                width: 2,
                              ),
                            ),
                            child: task.isCompleted
                                ? Icon(
                                    Icons.check_rounded,
                                    size: 16,
                                    color: cs.onPrimary,
                                  )
                                : null,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppTokens.s2),
                  Expanded(
                    child: TextField(
                      controller: _titleController,
                      maxLines: null,
                      textCapitalization: TextCapitalization.sentences,
                      style: tt.headlineMedium?.copyWith(
                        decoration: task.isCompleted
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                      decoration: const InputDecoration(
                        hintText: 'Task title',
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        filled: false,
                        contentPadding: EdgeInsets.symmetric(
                          vertical: AppTokens.s2,
                        ),
                      ),
                      onChanged: (_) => _scheduleAutosave(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppTokens.s3),

              // 2. Primary action row
              Row(
                children: [
                  Expanded(
                    child: TmButton(
                      label: 'Start focus',
                      icon: Icons.play_arrow_rounded,
                      onPressed: () {
                        context.go('/pomodoro?taskId=${task.id}');
                      },
                    ),
                  ),
                  const SizedBox(width: AppTokens.s2),
                  Expanded(
                    child: TmButton(
                      label: 'Move to quadrant',
                      icon: Icons.grid_view_rounded,
                      variant: TmButtonVariant.secondary,
                      onPressed: () => _moveToQuadrant(task),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppTokens.s4),

              // 3. One grouped card: Due, Priority, Project
              TmCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    TmListRow(
                      title: 'Due',
                      leading: Icon(Icons.calendar_today_rounded,
                          size: 20, color: tm.mutedFg),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            task.dueDate != null
                                ? '${_formatDate(task.dueDate!)}${task.dueTime != null ? ' · ${task.dueTime}' : ''}'
                                : 'No due date',
                            style: tt.bodyMedium?.copyWith(
                              color: task.isOverdue
                                  ? tm.destructive
                                  : tm.mutedFg,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          if (task.dueDate != null) ...[
                            const SizedBox(width: AppTokens.s1),
                            IconButton(
                              tooltip: 'Set time',
                              icon: Icon(Icons.schedule_rounded,
                                  size: 18, color: tm.mutedFg),
                              onPressed: () => _pickDueTime(task),
                            ),
                            IconButton(
                              tooltip: 'Clear due date',
                              icon: Icon(Icons.close_rounded,
                                  size: 18, color: tm.mutedFg),
                              onPressed: () => repo.updateTask(
                                id: task.id,
                                clearDueDate: true,
                                clearDueTime: true,
                              ),
                            ),
                          ],
                        ],
                      ),
                      onTap: () => _pickDueDate(task),
                    ),
                    const Divider(),
                    Padding(
                      padding: const EdgeInsets.all(AppTokens.s3),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Priority',
                            style: tt.labelMedium?.copyWith(color: tm.mutedFg),
                          ),
                          const SizedBox(height: AppTokens.s2),
                          TmSegmented<int>(
                            scrollable: false,
                            selected: priorityIndex,
                            onChanged: (idx) async {
                              final p = switch (idx) {
                                1 => TaskPriority.low,
                                2 => TaskPriority.medium,
                                3 => TaskPriority.high,
                                _ => TaskPriority.none,
                              };
                              await repo.updateTask(id: task.id, priority: p);
                              ref.invalidate(singleTaskProvider(widget.taskId));
                            },
                            items: const [
                              TmSegmentItem(value: 0, label: 'None'),
                              TmSegmentItem(value: 1, label: 'Low'),
                              TmSegmentItem(value: 2, label: 'Med'),
                              TmSegmentItem(value: 3, label: 'High'),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const Divider(),
                    TmListRow(
                      title: 'Project',
                      leading: Icon(Icons.folder_outlined,
                          size: 20, color: tm.mutedFg),
                      trailing: Text(
                        task.projectName ?? 'Inbox',
                        style: tt.bodyMedium?.copyWith(color: tm.mutedFg),
                      ),
                      showChevron: true,
                      onTap: () => _pickProject(task),
                    ),
                    const Divider(),
                    TmListRow(
                      title: 'Assigned to',
                      leading: Icon(Icons.person_outline_rounded,
                          size: 20, color: tm.mutedFg),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            task.hasAssignee ? task.assignee! : 'Unassigned',
                            style: tt.bodyMedium?.copyWith(
                              color: task.hasAssignee ? tm.foreground : tm.mutedFg,
                            ),
                          ),
                          if (task.hasAssignee) ...[
                            const SizedBox(width: AppTokens.s1),
                            IconButton(
                              tooltip: 'Clear assignee',
                              icon: Icon(Icons.close_rounded,
                                  size: 18, color: tm.mutedFg),
                              onPressed: () => repo.updateTask(
                                id: task.id,
                                clearAssignee: true,
                              ),
                            ),
                          ],
                        ],
                      ),
                      showChevron: !task.hasAssignee,
                      onTap: () => _pickAssignee(task),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppTokens.s4),

              // 4. Notes (auto-growing)
              const TmSectionHeader(
                title: 'Notes',
                padding: EdgeInsets.only(bottom: AppTokens.s2),
              ),
              TextField(
                controller: _notesController,
                maxLines: null,
                minLines: 2,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: 'Add notes',
                ),
                onChanged: (_) => _scheduleAutosave(),
              ),
              const SizedBox(height: AppTokens.s4),

              // 5. Subtasks (inline add + reorder + progress)
              TmSectionHeader(
                title: 'Subtasks',
                padding: const EdgeInsets.only(bottom: AppTokens.s2),
                trailing: task.hasSubtasks
                    ? TmBadge(
                        label:
                            '${task.completedSubtaskCount} of ${task.subtaskCount}',
                      )
                    : null,
              ),
              if (task.subtasks.isNotEmpty)
                ReorderableListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  buildDefaultDragHandles: true,
                  itemCount: task.subtasks.length,
                  onReorder: (oldIdx, newIdx) {
                    final list = List<Subtask>.from(task.subtasks);
                    if (newIdx > oldIdx) newIdx -= 1;
                    final item = list.removeAt(oldIdx);
                    list.insert(newIdx, item);
                    repo.reorderSubtasks(list.map((s) => s.id).toList());
                  },
                  itemBuilder: (ctx, i) {
                    final st = task.subtasks[i];
                    return ListTile(
                      key: ValueKey(st.id),
                      contentPadding: EdgeInsets.zero,
                      leading: Checkbox(
                        value: st.isCompleted,
                        onChanged: (v) => repo.toggleSubtask(
                          st.id,
                          completed: v ?? false,
                        ),
                      ),
                      title: Text(
                        st.title,
                        style: tt.bodyMedium?.copyWith(
                          decoration: st.isCompleted
                              ? TextDecoration.lineThrough
                              : null,
                          color: st.isCompleted ? tm.mutedFg : tm.foreground,
                        ),
                      ),
                      trailing: IconButton(
                        tooltip: 'Delete subtask',
                        icon: Icon(Icons.close_rounded,
                            size: 18, color: tm.mutedFg),
                        onPressed: () => repo.deleteSubtask(st.id),
                      ),
                    );
                  },
                ),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _subtaskController,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        hintText: 'Add subtask',
                      ),
                      onSubmitted: (val) async {
                        if (val.trim().isNotEmpty) {
                          await repo.addSubtask(task.id, val.trim());
                          _subtaskController.clear();
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: AppTokens.s2),
                  IconButton(
                    tooltip: 'Add subtask',
                    icon: Icon(Icons.add_rounded, color: cs.primary),
                    onPressed: () async {
                      final val = _subtaskController.text.trim();
                      if (val.isNotEmpty) {
                        await repo.addSubtask(task.id, val);
                        _subtaskController.clear();
                      }
                    },
                  ),
                ],
              ),
              const SizedBox(height: AppTokens.s6),

              // 6. Created footer
              Center(
                child: Text(
                  'Created ${_formatDate(task.createdAt)}',
                  style: tt.bodySmall?.copyWith(
                    color: tm.mutedFg,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(height: AppTokens.s4),
              SizedBox(height: MediaQuery.paddingOf(context).bottom),
            ],
          );
        },
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}
