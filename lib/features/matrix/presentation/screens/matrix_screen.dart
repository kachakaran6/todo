import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../ui/ui.dart';
import '../../../settings/application/preferences_provider.dart';
import '../../../tasks/application/tasks_provider.dart';
import '../../../tasks/domain/task_entity.dart';
import '../../../tasks/domain/task_priority.dart';
import '../../../tasks/presentation/widgets/task_quick_add.dart';
import '../../domain/matrix_classifier.dart';

class MatrixScreen extends ConsumerStatefulWidget {
  const MatrixScreen({super.key});

  @override
  ConsumerState<MatrixScreen> createState() => _MatrixScreenState();
}

class _MatrixScreenState extends ConsumerState<MatrixScreen> {
  int _selectedView = 0; // 0 = All, 1..4 = quadrants
  bool _smartSort = true;
  bool _showDone = false;

  Color _bucketColor(TmColors tm, MatrixBucket b) => switch (b) {
        MatrixBucket.doFirst => tm.q1,
        MatrixBucket.schedule => tm.q2,
        MatrixBucket.delegate => tm.q3,
        MatrixBucket.someday => tm.q4,
      };

  int _bucketToQuadrantNum(MatrixBucket b) => switch (b) {
        MatrixBucket.doFirst => 1,
        MatrixBucket.schedule => 2,
        MatrixBucket.delegate => 3,
        MatrixBucket.someday => 4,
      };

  Future<void> _moveTaskToBucket(TaskEntity task, MatrixBucket target) async {
    final repo = ref.read(taskRepositoryProvider);
    await repo.updateTask(
      id: task.id,
      urgentOverride: target.isUrgent,
      importantOverride: target.isImportant,
    );
    if (!mounted) return;
    showTmSnack(
      context,
      'Moved to ${target.title}',
      actionLabel: 'Undo',
      onAction: () => repo.updateTask(id: task.id, clearOverrides: true),
    );
  }

  Future<void> _toggleComplete(TaskEntity task) async {
    final repo = ref.read(taskRepositoryProvider);
    final next = !task.isCompleted;
    await repo.toggleTaskCompleted(task.id, completed: next);
    if (!mounted) return;
    showTmSnack(
      context,
      next ? 'Done' : 'Reopened',
      actionLabel: 'Undo',
      onAction: () => repo.toggleTaskCompleted(task.id, completed: !next),
    );
  }

  void _openInfoSheet() {
    final tm = context.tm;
    final tt = context.tt;

    showTmSheet<void>(
      context: context,
      builder: (ctx) => SingleChildScrollView(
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
            Text('Eisenhower Matrix', style: tt.headlineMedium),
            const SizedBox(height: AppTokens.s2),
            Text(
              'Sort tasks by urgency and importance.',
              style: tt.bodyMedium?.copyWith(color: tm.mutedFg),
            ),
            const SizedBox(height: AppTokens.s3),
            for (final b in MatrixBucket.values)
              Padding(
                padding: const EdgeInsets.only(bottom: AppTokens.s2),
                child: TmCard(
                  leadingStripeColor: _bucketColor(tm, b),
                  padding: const EdgeInsets.all(AppTokens.s3),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(b.title, style: tt.titleMedium),
                      const SizedBox(height: 2),
                      Text(
                        b.subtitle,
                        style: tt.bodySmall?.copyWith(color: tm.mutedFg),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: AppTokens.s2),
            TmCard(
              padding: const EdgeInsets.all(AppTokens.s3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.auto_awesome_rounded,
                      size: 18, color: context.cs.primary),
                  const SizedBox(width: AppTokens.s2),
                  Expanded(
                    child: Text(
                      'Smart sort puts tasks due today or overdue in Do first or Delegate.',
                      style: tt.bodySmall?.copyWith(color: tm.foreground),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tm = context.tm;
    final tasksAsync = ref.watch(allActiveTasksProvider);
    final density = ref.watch(
      preferencesNotifierProvider.select((p) => p.taskDensity),
    );

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            toolbarHeight: 60,
            titleSpacing: AppTokens.s4,
            title: const Text('Priorities'),
            actions: [
              IconButton(
                tooltip: 'Matrix info',
                icon: const Icon(Icons.info_outline_rounded),
                onPressed: _openInfoSheet,
              ),
              PopupMenuButton<String>(
                tooltip: 'More options',
                icon: const Icon(Icons.more_horiz_rounded),
                onSelected: (value) {
                  switch (value) {
                    case 'smart':
                      setState(() => _smartSort = !_smartSort);
                    case 'done':
                      setState(() => _showDone = !_showDone);
                    case 'settings':
                      context.push('/settings');
                  }
                },
                itemBuilder: (_) => [
                  CheckedPopupMenuItem(
                    value: 'smart',
                    checked: _smartSort,
                    child: const Text('Smart sort'),
                  ),
                  CheckedPopupMenuItem(
                    value: 'done',
                    checked: _showDone,
                    child: const Text('Show done'),
                  ),
                  const PopupMenuItem(
                    value: 'settings',
                    child: Text('Settings'),
                  ),
                ],
              ),
            ],
          ),
          tasksAsync.when(
            loading: () => const SliverToBoxAdapter(child: TmSkeletonList()),
            error: (_, _) => SliverFillRemaining(
              child: TmErrorState(
                message: 'Couldn\'t load Priorities. Try again.',
                onRetry: () => ref.invalidate(allActiveTasksProvider),
              ),
            ),
            data: (tasks) {
              final snap = buildMatrixSnapshot(
                tasks,
                smartSort: _smartSort,
                includeDone: _showDone,
              );

              return SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppTokens.s4,
                  AppTokens.s2,
                  AppTokens.s4,
                  AppTokens.s6,
                ),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    // Compact 1-row summary strip
                    _SummaryStrip(snap: snap),
                    const SizedBox(height: AppTokens.s3),
                    // Scrollable full-label segmented control
                    TmSegmented<int>(
                      selected: _selectedView,
                      onChanged: (v) => setState(() => _selectedView = v),
                      items: [
                        TmSegmentItem(
                          value: 0,
                          label: 'All',
                          count: snap.openCount,
                        ),
                        TmSegmentItem(
                          value: 1,
                          label: MatrixBucket.doFirst.title,
                          count: snap.doFirst.length,
                          dotColor: tm.q1,
                        ),
                        TmSegmentItem(
                          value: 2,
                          label: MatrixBucket.schedule.title,
                          count: snap.schedule.length,
                          dotColor: tm.q2,
                        ),
                        TmSegmentItem(
                          value: 3,
                          label: MatrixBucket.delegate.title,
                          count: snap.delegate.length,
                          dotColor: tm.q3,
                        ),
                        TmSegmentItem(
                          value: 4,
                          label: MatrixBucket.someday.title,
                          count: snap.someday.length,
                          dotColor: tm.q4,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppTokens.s4),
                    if (_selectedView == 0)
                      _buildGrid(snap)
                    else
                      _buildSingleBucket(
                        MatrixBucket.values[_selectedView - 1],
                        snap.bucket(MatrixBucket.values[_selectedView - 1]),
                        density,
                      ),
                  ]),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildGrid(MatrixSnapshot snap) {
    const buckets = MatrixBucket.values;
    return Column(
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _buildQuadrantCell(buckets[0], snap.doFirst)),
              const SizedBox(width: AppTokens.s3),
              Expanded(child: _buildQuadrantCell(buckets[1], snap.schedule)),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.s3),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _buildQuadrantCell(buckets[2], snap.delegate)),
              const SizedBox(width: AppTokens.s3),
              Expanded(child: _buildQuadrantCell(buckets[3], snap.someday)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildQuadrantCell(MatrixBucket bucket, List<TaskEntity> items) {
    final tm = context.tm;
    final tt = context.tt;
    final color = _bucketColor(tm, bucket);
    final preview = items.take(3).toList();
    final extra = items.length - preview.length;

    return DragTarget<TaskEntity>(
      onAcceptWithDetails: (details) => _moveTaskToBucket(details.data, bucket),
      builder: (context, candidates, _) {
        final isHovering = candidates.isNotEmpty;
        return ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 156),
          child: TmCard(
            elevated: isHovering,
            padding: const EdgeInsets.all(AppTokens.s3),
            onTap: () => setState(
              () => _selectedView = _bucketToQuadrantNum(bucket),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
              InkWell(
                onTap: () => setState(
                  () => _selectedView = _bucketToQuadrantNum(bucket),
                ),
                borderRadius: BorderRadius.circular(AppTokens.rSm),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppTokens.s1),
                  child: Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: AppTokens.s2),
                      Expanded(
                        child: Text(
                          bucket.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: tt.labelLarge,
                        ),
                      ),
                      TmBadge(label: '${items.length}'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppTokens.s2),
              if (items.isEmpty)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => showQuickAdd(
                      context,
                      initialQuadrant: _bucketToQuadrantNum(bucket),
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: color,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppTokens.s2,
                      ),
                    ),
                    child: const Text('+ Add'),
                  ),
                )
              else ...[
                for (final t in preview)
                  LongPressDraggable<TaskEntity>(
                    data: t,
                    feedback: Material(
                      color: Colors.transparent,
                      child: SizedBox(
                        width: 160,
                        child: TmCard(
                          elevated: true,
                          padding: const EdgeInsets.all(AppTokens.s2),
                          child: Text(
                            t.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: tt.bodyMedium,
                          ),
                        ),
                      ),
                    ),
                    child: InkWell(
                      onTap: () => context.push('/task/${t.id}'),
                      borderRadius: BorderRadius.circular(AppTokens.rSm),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppTokens.s1,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            InkWell(
                              onTap: () => _toggleComplete(t),
                              child: Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Icon(
                                  t.isCompleted
                                      ? Icons.check_circle_rounded
                                      : Icons.radio_button_unchecked_rounded,
                                  size: 16,
                                  color: t.isCompleted ? tm.success : color,
                                ),
                              ),
                            ),
                            const SizedBox(width: AppTokens.s2),
                            Expanded(
                              child: Text(
                                t.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                softWrap: true,
                                style: tt.bodyMedium?.copyWith(
                                  decoration: t.isCompleted
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                if (extra > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: AppTokens.s1),
                    child: Text(
                      '+$extra more',
                      style: tt.bodySmall?.copyWith(
                        color: tm.mutedFg,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  void _openQuadrantSheet(TaskEntity task, MatrixBucket current) {
    final tm = context.tm;
    final cs = context.cs;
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
            Text('Move to quadrant', style: tt.headlineMedium),
            const SizedBox(height: AppTokens.s2),
            for (final b in MatrixBucket.values)
              TmListRow(
                title: b.title,
                subtitle: b.subtitle,
                leading: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: _bucketColor(tm, b),
                    shape: BoxShape.circle,
                  ),
                ),
                trailing: current == b
                    ? Icon(Icons.check_rounded, color: cs.primary)
                    : null,
                onTap: () {
                  Navigator.of(ctx).pop();
                  _moveTaskToBucket(task, b);
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickPriorityForTask(TaskEntity task) async {
    final tm = context.tm;
    final repo = ref.read(taskRepositoryProvider);
    final picked = await showTmSheet<TaskPriority>(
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
            Text('Set priority', style: ctx.tt.headlineMedium),
            const SizedBox(height: AppTokens.s2),
            for (final p in [
              TaskPriority.high,
              TaskPriority.medium,
              TaskPriority.low,
            ])
              TmListRow(
                title: p.label,
                leading: Icon(
                  Icons.flag_rounded,
                  color: switch (p) {
                    TaskPriority.high || TaskPriority.urgent => tm.destructive,
                    TaskPriority.medium => tm.warning,
                    TaskPriority.low => tm.info,
                    TaskPriority.none => tm.mutedFg,
                  },
                ),
                onTap: () => Navigator.of(ctx).pop(p),
              ),
          ],
        ),
      ),
    );
    if (picked != null) {
      await repo.updateTask(id: task.id, priority: picked);
    }
  }

  Widget _buildSingleBucket(
    MatrixBucket bucket,
    List<TaskEntity> items,
    dynamic density,
  ) {
    final tm = context.tm;
    if (items.isEmpty) {
      return TmEmptyState(
        icon: Icons.grid_view_rounded,
        title: bucket == MatrixBucket.schedule
            ? 'Nothing scheduled yet'
            : 'No tasks in ${bucket.title}',
        subtitle: bucket.subtitle,
      );
    }

    return Column(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          Builder(
            builder: (context) {
              final item = items[i];
              final needsPriorityPrompt = item.priority == TaskPriority.none &&
                  (item.isOverdue || item.isDueToday);
              return TmTaskRow(
                key: ValueKey(item.id),
                title: item.title,
                isCompleted: item.isCompleted,
                density: density,
                dueLabel: item.isOverdue
                    ? 'Overdue'
                    : (item.isDueToday ? 'Due today' : null),
                isOverdue: item.isOverdue,
                priorityLabel: item.priority == TaskPriority.none
                    ? null
                    : item.priority.label,
                priorityColor: _bucketColor(tm, bucket),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (needsPriorityPrompt)
                      Padding(
                        padding: const EdgeInsets.only(right: AppTokens.s1),
                        child: ActionChip(
                          label: const Text('Set priority'),
                          avatar: Icon(
                            Icons.flag_outlined,
                            size: 14,
                            color: tm.warning,
                          ),
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _pickPriorityForTask(item),
                        ),
                      ),
                    IconButton(
                      tooltip: 'Move to quadrant',
                      icon: Icon(Icons.swap_horiz_rounded,
                          size: 18, color: tm.mutedFg),
                      onPressed: () => _openQuadrantSheet(item, bucket),
                    ),
                  ],
                ),
                onLongPress: () => _openQuadrantSheet(item, bucket),
                onToggle: () => _toggleComplete(item),
                onTap: () => context.push('/task/${item.id}'),
              );
            },
          ),
          if (i < items.length - 1) const SizedBox(height: AppTokens.s2),
        ],
      ],
    );
  }
}

class _SummaryStrip extends StatelessWidget {
  const _SummaryStrip({required this.snap});
  final MatrixSnapshot snap;

  @override
  Widget build(BuildContext context) {
    final tm = context.tm;
    final tt = context.tt;
    final total = snap.doFirst.length +
        snap.schedule.length +
        snap.delegate.length +
        snap.someday.length;

    return TmCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.s3,
        vertical: AppTokens.s2,
      ),
      child: Row(
        children: [
          Flexible(
            flex: 3,
            child: Text(
              '${snap.openCount} open · ${snap.doneTodayCount} done',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tt.labelLarge?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(width: AppTokens.s3),
          Expanded(
            flex: 2,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppTokens.rPill),
              child: SizedBox(
                height: 6,
                child: total == 0
                    ? ColoredBox(color: tm.muted)
                    : Row(
                        children: [
                          if (snap.doFirst.isNotEmpty)
                            Expanded(
                              flex: snap.doFirst.length,
                              child: ColoredBox(color: tm.q1),
                            ),
                          if (snap.schedule.isNotEmpty)
                            Expanded(
                              flex: snap.schedule.length,
                              child: ColoredBox(color: tm.q2),
                            ),
                          if (snap.delegate.isNotEmpty)
                            Expanded(
                              flex: snap.delegate.length,
                              child: ColoredBox(color: tm.q3),
                            ),
                          if (snap.someday.isNotEmpty)
                            Expanded(
                              flex: snap.someday.length,
                              child: ColoredBox(color: tm.q4),
                            ),
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
