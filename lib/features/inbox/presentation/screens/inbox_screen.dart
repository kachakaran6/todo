import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../ui/ui.dart';
import '../../../projects/application/projects_provider.dart';
import '../../../settings/application/preferences_provider.dart';
import '../../../tasks/application/tasks_provider.dart';
import '../../../tasks/domain/task_entity.dart';
import '../../../tasks/domain/task_priority.dart';
import '../../../tasks/presentation/widgets/task_quick_add.dart';

enum _InboxFilter { all, today, upcoming }

class InboxScreen extends ConsumerStatefulWidget {
  const InboxScreen({super.key});

  @override
  ConsumerState<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends ConsumerState<InboxScreen> {
  bool _searching = false;
  String _searchQuery = '';
  final _searchController = TextEditingController();
  bool _showCompleted = false;
  _InboxFilter _filter = _InboxFilter.all;
  final Set<String> _selectedIds = {};

  bool get _isMultiSelect => _selectedIds.isNotEmpty;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  DateTime get _today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  Color? _priorityColor(TmColors tm, TaskPriority p) => switch (p) {
        TaskPriority.urgent || TaskPriority.high => tm.destructive,
        TaskPriority.medium => tm.warning,
        TaskPriority.low => tm.info,
        TaskPriority.none => null,
      };

  String? _formatDue(DateTime? due) {
    if (due == null) return null;
    final t = _today;
    final d = DateTime(due.year, due.month, due.day);
    final diff = d.difference(t).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Tomorrow';
    if (diff == -1) return 'Yesterday';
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
    return '${due.day} ${months[due.month - 1]}';
  }

  Future<void> _completeWithUndo(TaskEntity task) async {
    final nextState = !task.isCompleted;
    if (nextState) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Mark task as complete?'),
          content: Text(task.title),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Not yet'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Complete'),
            ),
          ],
        ),
      );
      if (confirm != true || !mounted) return;
    }

    final openBefore = ref.read(inboxTasksProvider).valueOrNull ?? const [];
    final isLastOpen =
        nextState && openBefore.where((t) => !t.isCompleted && t.id != task.id).isEmpty;
    final repo = ref.read(taskRepositoryProvider);
    await repo.toggleTaskCompleted(task.id, completed: nextState);
    if (!mounted) return;
    if (isLastOpen) {
      showTmConfetti(context);
    }
    showTmSnack(
      context,
      nextState ? (isLastOpen ? 'Inbox zero! Nice work.' : 'Done') : 'Reopened',
      actionLabel: 'Undo',
      onAction: () => repo.toggleTaskCompleted(task.id, completed: !nextState),
    );
  }

  Future<void> _deleteWithUndo(TaskEntity task) async {
    final repo = ref.read(taskRepositoryProvider);
    await repo.softDeleteTask(task.id);
    if (!mounted) return;
    showTmSnack(
      context,
      'Task deleted',
      actionLabel: 'Undo',
      onAction: () => repo.restoreTask(task.id),
    );
  }

  void _openQuickSort(TaskEntity task) {
    final repo = ref.read(taskRepositoryProvider);
    final projects = ref.read(projectsProvider).valueOrNull ?? const [];
    final tm = context.tm;
    final tt = context.tt;

    showTmSheet<void>(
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
            Text('Sort task', style: tt.headlineMedium),
            const SizedBox(height: AppTokens.s1),
            Text(
              task.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: tt.bodyMedium?.copyWith(color: tm.mutedFg),
            ),
            const SizedBox(height: AppTokens.s3),
            const TmSectionHeader(
              title: 'Schedule',
              padding: EdgeInsets.only(bottom: AppTokens.s2),
            ),
            Wrap(
              spacing: AppTokens.s2,
              runSpacing: AppTokens.s2,
              children: [
                TmChip(
                  label: 'Today',
                  icon: Icons.today_rounded,
                  onTap: () async {
                    Navigator.of(ctx).pop();
                    await repo.updateTask(id: task.id, dueDate: _today);
                  },
                ),
                TmChip(
                  label: 'Tomorrow',
                  icon: Icons.wb_sunny_outlined,
                  onTap: () async {
                    Navigator.of(ctx).pop();
                    await repo.updateTask(
                      id: task.id,
                      dueDate: _today.add(const Duration(days: 1)),
                    );
                  },
                ),
                TmChip(
                  label: 'Next week',
                  icon: Icons.date_range_rounded,
                  onTap: () async {
                    Navigator.of(ctx).pop();
                    final diff = (8 - _today.weekday) % 7;
                    await repo.updateTask(
                      id: task.id,
                      dueDate: _today.add(Duration(days: diff == 0 ? 7 : diff)),
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: AppTokens.s3),
            const TmSectionHeader(
              title: 'Priority',
              padding: EdgeInsets.only(bottom: AppTokens.s2),
            ),
            Wrap(
              spacing: AppTokens.s2,
              runSpacing: AppTokens.s2,
              children: [
                for (final p in [
                  TaskPriority.high,
                  TaskPriority.medium,
                  TaskPriority.low,
                ])
                  TmChip(
                    label: p.label,
                    icon: Icons.flag_rounded,
                    color: _priorityColor(tm, p),
                    selected: task.priority == p,
                    onTap: () async {
                      Navigator.of(ctx).pop();
                      await repo.updateTask(id: task.id, priority: p);
                    },
                  ),
              ],
            ),
            if (projects.where((p) => !p.isArchived).isNotEmpty) ...[
              const SizedBox(height: AppTokens.s3),
              const TmSectionHeader(
                title: 'Move to project',
                padding: EdgeInsets.only(bottom: AppTokens.s2),
              ),
              Wrap(
                spacing: AppTokens.s2,
                runSpacing: AppTokens.s2,
                children: [
                  for (final p in projects.where((p) => !p.isArchived))
                    TmChip(
                      label: p.name,
                      icon: Icons.folder_outlined,
                      onTap: () async {
                        Navigator.of(ctx).pop();
                        await repo.updateTask(id: task.id, projectId: p.id);
                        if (mounted) {
                          showTmSnack(
                            context,
                            'Moved to ${p.name}',
                            actionLabel: 'Undo',
                            onAction: () => repo.updateTask(
                              id: task.id,
                              clearProject: true,
                            ),
                          );
                        }
                      },
                    ),
                ],
              ),
            ],
            const SizedBox(height: AppTokens.s4),
          ],
        ),
      ),
    );
  }

  void _openTriageSheet(List<TaskEntity> openTasks) {
    if (openTasks.isEmpty) return;
    showTmSheet<void>(
      context: context,
      builder: (ctx) => _InboxTriageSheet(
        tasks: openTasks,
        today: _today,
        onComplete: _completeWithUndo,
        onDelete: _deleteWithUndo,
      ),
    );
  }

  Future<void> _runBulkAction(String action) async {
    final ids = _selectedIds.toList();
    if (ids.isEmpty) return;
    final repo = ref.read(taskRepositoryProvider);

    switch (action) {
      case 'today':
        for (final id in ids) {
          await repo.updateTask(id: id, dueDate: _today);
        }
      case 'high':
        for (final id in ids) {
          await repo.updateTask(id: id, priority: TaskPriority.high);
        }
      case 'delete':
        for (final id in ids) {
          await repo.softDeleteTask(id);
        }
        if (mounted) {
          showTmSnack(
            context,
            '${ids.length} tasks deleted',
            actionLabel: 'Undo',
            onAction: () async {
              for (final id in ids) {
                await repo.restoreTask(id);
              }
            },
          );
        }
      case 'project':
        final projects = ref.read(projectsProvider).valueOrNull ?? const [];
        if (!mounted || projects.isEmpty) return;
        final picked = await showTmSheet<String>(
          context: context,
          builder: (ctx) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final p in projects.where((p) => !p.isArchived))
                TmListRow(
                  title: p.name,
                  leading: Icon(Icons.folder_rounded, color: context.cs.primary),
                  onTap: () => Navigator.of(ctx).pop(p.id),
                ),
            ],
          ),
        );
        if (picked != null) {
          for (final id in ids) {
            await repo.updateTask(id: id, projectId: picked);
          }
        }
    }
    if (mounted) {
      setState(() => _selectedIds.clear());
    }
  }

  @override
  Widget build(BuildContext context) {
    final tm = context.tm;
    final cs = context.cs;
    final tt = context.tt;
    final density = ref.watch(
      preferencesNotifierProvider.select((p) => p.taskDensity),
    );
    final inboxAsync = ref.watch(inboxTasksProvider);
    final completedAsync =
        _showCompleted ? ref.watch(completedTasksProvider) : null;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            toolbarHeight: 60,
            titleSpacing: AppTokens.s4,
            title: _isMultiSelect
                ? Text('${_selectedIds.length} selected')
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Inbox'),
                      inboxAsync.maybeWhen(
                        data: (tasks) => tasks.isNotEmpty
                            ? Text(
                                '${tasks.length} to sort',
                                style: tt.bodySmall?.copyWith(
                                  color: tm.mutedFg,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              )
                            : const SizedBox.shrink(),
                        orElse: () => const SizedBox.shrink(),
                      ),
                    ],
                  ),
            leading: _isMultiSelect
                ? IconButton(
                    tooltip: 'Clear selection',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => setState(() => _selectedIds.clear()),
                  )
                : null,
            actions: [
              if (!_isMultiSelect) ...[
                IconButton(
                  tooltip: 'Search',
                  icon: Icon(
                    _searching ? Icons.close_rounded : Icons.search_rounded,
                  ),
                  onPressed: () {
                    setState(() {
                      _searching = !_searching;
                      if (!_searching) {
                        _searchQuery = '';
                        _searchController.clear();
                      }
                    });
                  },
                ),
                PopupMenuButton<String>(
                  tooltip: 'More options',
                  icon: const Icon(Icons.more_horiz_rounded),
                  onSelected: (value) {
                    switch (value) {
                      case 'triage':
                        final tasks = inboxAsync.valueOrNull ?? const [];
                        _openTriageSheet(tasks);
                      case 'today':
                        context.push('/today');
                      case 'completed':
                        setState(() => _showCompleted = !_showCompleted);
                      case 'all_tasks':
                        context.push('/tasks');
                      case 'completed_screen':
                        context.push('/completed');
                      case 'settings':
                        context.push('/settings');
                    }
                  },
                  itemBuilder: (ctx) => [
                    const PopupMenuItem(
                      value: 'triage',
                      child: Text('Sort inbox'),
                    ),
                    const PopupMenuItem(
                      value: 'today',
                      child: Text('Today'),
                    ),
                    const PopupMenuItem(
                      value: 'all_tasks',
                      child: Text('All tasks'),
                    ),
                    const PopupMenuItem(
                      value: 'completed_screen',
                      child: Text('Completed tasks'),
                    ),
                    PopupMenuItem(
                      value: 'completed',
                      child: Text(
                        _showCompleted ? 'Hide completed' : 'Show completed',
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'settings',
                      child: Text('Settings'),
                    ),
                  ],
                ),
              ],
            ],
          ),
          if (_searching)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppTokens.s4,
                  0,
                  AppTokens.s4,
                  AppTokens.s3,
                ),
                child: TextField(
                  controller: _searchController,
                  autofocus: true,
                  decoration: const InputDecoration(
                    hintText: 'Search tasks and notes',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                  onChanged: (v) =>
                      setState(() => _searchQuery = v.trim().toLowerCase()),
                ),
              ),
            ),
          if (_isMultiSelect)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppTokens.s4,
                  0,
                  AppTokens.s4,
                  AppTokens.s3,
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      TmChip(
                        label: 'Today',
                        icon: Icons.today_rounded,
                        onTap: () => _runBulkAction('today'),
                      ),
                      const SizedBox(width: AppTokens.s2),
                      TmChip(
                        label: 'High priority',
                        icon: Icons.flag_rounded,
                        onTap: () => _runBulkAction('high'),
                      ),
                      const SizedBox(width: AppTokens.s2),
                      TmChip(
                        label: 'Move to project',
                        icon: Icons.folder_outlined,
                        onTap: () => _runBulkAction('project'),
                      ),
                      const SizedBox(width: AppTokens.s2),
                      TmChip(
                        label: 'Delete',
                        icon: Icons.delete_outline_rounded,
                        color: tm.destructive,
                        onTap: () => _runBulkAction('delete'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          inboxAsync.when(
            loading: () => const SliverToBoxAdapter(child: TmSkeletonList()),
            error: (err, _) => SliverFillRemaining(
              child: TmErrorState(
                message: 'Couldn\'t load Inbox. Try again.',
                onRetry: () => ref.invalidate(inboxTasksProvider),
              ),
            ),
            data: (openTasks) {
              final completedList = _showCompleted
                  ? (completedAsync?.valueOrNull
                          ?.where((t) => t.projectId == null)
                          .toList() ??
                      const <TaskEntity>[])
                  : const <TaskEntity>[];

              final combined = [...openTasks, ...completedList];
              final dateFiltered = switch (_filter) {
                _InboxFilter.all => combined,
                _InboxFilter.today =>
                  combined.where((t) => t.isDueToday || t.isOverdue).toList(),
                _InboxFilter.upcoming => combined.where((t) {
                    if (t.dueDate == null) return false;
                    final d = DateTime(
                        t.dueDate!.year, t.dueDate!.month, t.dueDate!.day);
                    return d.isAfter(_today);
                  }).toList(),
              };
              final filtered = _searchQuery.isEmpty
                  ? dateFiltered
                  : dateFiltered.where((t) {
                      final inTitle =
                          t.title.toLowerCase().contains(_searchQuery);
                      final inNotes = (t.notes ?? '')
                          .toLowerCase()
                          .contains(_searchQuery);
                      return inTitle || inNotes;
                    }).toList();

              if (filtered.isEmpty) {
                return SliverFillRemaining(
                  hasScrollBody: false,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (_filter != _InboxFilter.all) ...[
                        Wrap(
                          spacing: AppTokens.s2,
                          children: [
                            TmChip(
                              label: 'All',
                              selected: _filter == _InboxFilter.all,
                              onTap: () =>
                                  setState(() => _filter = _InboxFilter.all),
                            ),
                            TmChip(
                              label: 'Today',
                              selected: _filter == _InboxFilter.today,
                              onTap: () =>
                                  setState(() => _filter = _InboxFilter.today),
                            ),
                            TmChip(
                              label: 'Upcoming',
                              selected: _filter == _InboxFilter.upcoming,
                              onTap: () => setState(
                                  () => _filter = _InboxFilter.upcoming),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppTokens.s4),
                      ],
                      TmEmptyState(
                        icon: Icons.inbox_rounded,
                        title: _searchQuery.isNotEmpty
                            ? 'No matching tasks'
                            : (_filter == _InboxFilter.all
                                ? 'Inbox zero. Nice work.'
                                : 'Nothing in ${_filter.name}'),
                        subtitle: _searchQuery.isNotEmpty
                            ? 'Try another search term.'
                            : 'Tap + below to add a task.',
                      ),
                    ],
                  ),
                );
              }

              return SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppTokens.s4,
                  AppTokens.s1,
                  AppTokens.s4,
                  AppTokens.s6,
                ),
                sliver: SliverList.separated(
                  itemCount: filtered.length + 1,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppTokens.s2),
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            TmChip(
                              label: 'All',
                              selected: _filter == _InboxFilter.all,
                              onTap: () =>
                                  setState(() => _filter = _InboxFilter.all),
                            ),
                            const SizedBox(width: AppTokens.s2),
                            TmChip(
                              label: 'Today',
                              selected: _filter == _InboxFilter.today,
                              onTap: () =>
                                  setState(() => _filter = _InboxFilter.today),
                            ),
                            const SizedBox(width: AppTokens.s2),
                            TmChip(
                              label: 'Upcoming',
                              selected: _filter == _InboxFilter.upcoming,
                              onTap: () => setState(
                                  () => _filter = _InboxFilter.upcoming),
                            ),
                            if (openTasks.isNotEmpty) ...[
                              const SizedBox(width: AppTokens.s2),
                              OutlinedButton.icon(
                                onPressed: () => _openTriageSheet(openTasks),
                                icon: const Icon(Icons.bolt_rounded, size: 18),
                                label: const Text('Sort inbox'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: tm.foreground,
                                  backgroundColor: tm.card,
                                  side: BorderSide(color: tm.border),
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius:
                                        BorderRadius.circular(AppTokens.rPill),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppTokens.s3,
                                    vertical: AppTokens.s2,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    }
                    final task = filtered[index - 1];
                    final isSelected = _selectedIds.contains(task.id);
                    return Dismissible(
                      key: ValueKey(task.id),
                      background: Container(
                        alignment: Alignment.centerLeft,
                        padding: const EdgeInsets.only(left: AppTokens.s4),
                        decoration: BoxDecoration(
                          color: tm.success.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(AppTokens.rCard),
                        ),
                        child: Icon(Icons.check_rounded, color: tm.success),
                      ),
                      secondaryBackground: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: AppTokens.s4),
                        decoration: BoxDecoration(
                          color: cs.primary.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(AppTokens.rCard),
                        ),
                        child: Icon(Icons.tune_rounded, color: cs.primary),
                      ),
                      confirmDismiss: (direction) async {
                        if (direction == DismissDirection.startToEnd) {
                          await _completeWithUndo(task);
                          return false;
                        } else {
                          _openQuickSort(task);
                          return false;
                        }
                      },
                      child: TmTaskRow(
                        title: task.title,
                        isCompleted: task.isCompleted,
                        density: density,
                        selected: isSelected,
                        dueLabel: _formatDue(task.dueDate),
                        isOverdue: task.isOverdue,
                        priorityLabel: task.priority == TaskPriority.none
                            ? null
                            : task.priority.label,
                        priorityColor: _priorityColor(tm, task.priority),
                        subtaskSummary: task.hasSubtasks
                            ? '${task.completedSubtaskCount} of ${task.subtaskCount}'
                            : null,
                        assigneeLabel: task.assignee,
                        onToggle: () => _completeWithUndo(task),
                        onLongPress: () {
                          HapticFeedback.mediumImpact();
                          setState(() {
                            if (isSelected) {
                              _selectedIds.remove(task.id);
                            } else {
                              _selectedIds.add(task.id);
                            }
                          });
                        },
                        onTap: () {
                          if (_isMultiSelect) {
                            setState(() {
                              if (isSelected) {
                                _selectedIds.remove(task.id);
                              } else {
                                _selectedIds.add(task.id);
                              }
                            });
                          } else {
                            context.push('/task/${task.id}');
                          }
                        },
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _InboxTriageSheet extends ConsumerStatefulWidget {
  const _InboxTriageSheet({
    required this.tasks,
    required this.today,
    required this.onComplete,
    required this.onDelete,
  });

  final List<TaskEntity> tasks;
  final DateTime today;
  final Future<void> Function(TaskEntity) onComplete;
  final Future<void> Function(TaskEntity) onDelete;

  @override
  ConsumerState<_InboxTriageSheet> createState() => _InboxTriageSheetState();
}

class _InboxTriageSheetState extends ConsumerState<_InboxTriageSheet> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final tm = context.tm;
    final cs = context.cs;
    final tt = context.tt;
    final repo = ref.read(taskRepositoryProvider);
    final projects = ref.watch(projectsProvider).valueOrNull ?? const [];

    if (_index >= widget.tasks.length) {
      return Padding(
        padding: const EdgeInsets.all(AppTokens.s6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check_circle_outline_rounded,
                size: 40, color: tm.success),
            const SizedBox(height: AppTokens.s3),
            Text('Inbox zero. Nice work.', style: tt.titleLarge),
            const SizedBox(height: AppTokens.s4),
            TmButton(
              label: 'Done',
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      );
    }

    final task = widget.tasks[_index];
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppTokens.s4,
        0,
        AppTokens.s4,
        AppTokens.s4,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text('Sort inbox', style: tt.headlineMedium),
              const Spacer(),
              TmBadge(label: '${_index + 1} of ${widget.tasks.length}'),
            ],
          ),
          const SizedBox(height: AppTokens.s4),
          TmCard(
            elevated: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(task.title, style: tt.titleLarge),
                if (task.hasNotes) ...[
                  const SizedBox(height: AppTokens.s2),
                  Text(
                    task.notes!,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: tt.bodyMedium?.copyWith(color: tm.mutedFg),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppTokens.s4),
          Wrap(
            spacing: AppTokens.s2,
            runSpacing: AppTokens.s2,
            children: [
              TmButton(
                label: 'Today',
                icon: Icons.today_rounded,
                variant: TmButtonVariant.secondary,
                onPressed: () async {
                  await repo.updateTask(id: task.id, dueDate: widget.today);
                  if (mounted) setState(() => _index++);
                },
              ),
              TmButton(
                label: 'Tomorrow',
                icon: Icons.wb_sunny_outlined,
                variant: TmButtonVariant.secondary,
                onPressed: () async {
                  await repo.updateTask(
                    id: task.id,
                    dueDate: widget.today.add(const Duration(days: 1)),
                  );
                  if (mounted) setState(() => _index++);
                },
              ),
              TmButton(
                label: 'Later',
                icon: Icons.schedule_rounded,
                variant: TmButtonVariant.secondary,
                onPressed: () async {
                  await repo.updateTask(
                    id: task.id,
                    urgentOverride: false,
                    importantOverride: false,
                  );
                  if (mounted) setState(() => _index++);
                },
              ),
              if (projects.where((p) => !p.isArchived).isNotEmpty)
                TmButton(
                  label: 'Project',
                  icon: Icons.folder_outlined,
                  variant: TmButtonVariant.secondary,
                  onPressed: () async {
                    final picked = await showModalBottomSheet<String>(
                      context: context,
                      useRootNavigator: true,
                      showDragHandle: true,
                      backgroundColor: tm.popover,
                      builder: (ctx) => Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final p in projects.where((p) => !p.isArchived))
                            TmListRow(
                              title: p.name,
                              leading: Icon(Icons.folder_rounded,
                                  color: cs.primary),
                              onTap: () => Navigator.of(ctx).pop(p.id),
                            ),
                        ],
                      ),
                    );
                    if (picked != null) {
                      await repo.updateTask(id: task.id, projectId: picked);
                      if (mounted) setState(() => _index++);
                    }
                  },
                ),
              TmButton(
                label: 'Delete',
                icon: Icons.delete_outline_rounded,
                variant: TmButtonVariant.destructive,
                onPressed: () async {
                  await widget.onDelete(task);
                  if (mounted) setState(() => _index++);
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}
