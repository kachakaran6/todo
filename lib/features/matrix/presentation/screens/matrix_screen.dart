import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:orbit_todo/core/constants/app_constants.dart';
import 'package:orbit_todo/core/widgets/orbit_checkbox.dart';
import 'package:orbit_todo/features/matrix/domain/matrix_quadrant.dart';
import 'package:orbit_todo/features/projects/application/projects_provider.dart';
import 'package:orbit_todo/features/tasks/application/tasks_provider.dart';
import 'package:orbit_todo/features/tasks/domain/task_entity.dart';
import 'package:orbit_todo/features/tasks/domain/task_priority.dart';
import 'package:orbit_todo/features/tasks/presentation/widgets/task_tile.dart';

/// Eisenhower Priority Matrix Screen.
/// Categorizes tasks into 4 productivity quadrants:
/// - Quadrant I: Urgent & Important (Red / Do First)
/// - Quadrant II: Not Urgent & Important (Amber / Schedule)
/// - Quadrant III: Urgent & Not Important (Blue / Delegate)
/// - Quadrant IV: Not Urgent & Not Important (Green / Backlog)
class MatrixScreen extends ConsumerStatefulWidget {
  const MatrixScreen({super.key});

  @override
  ConsumerState<MatrixScreen> createState() => _MatrixScreenState();
}

class _MatrixScreenState extends ConsumerState<MatrixScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  MatrixCategorizationMode _mode = MatrixCategorizationMode.smartEisenhower;
  bool _hideCompleted = true;
  MatrixQuadrantType? _hoveredQuadrant;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _moveTaskToQuadrant(
    TaskEntity task,
    MatrixQuadrantType target,
  ) async {
    final actions = ref.read(taskActionsProvider.notifier);
    final previousPriority = task.priority.value;
    final previousDueDate = task.dueDate;

    switch (target) {
      case MatrixQuadrantType.q1:
        await actions.updateTask(
          id: task.id,
          priority: TaskPriority.urgent.value,
          dueDate: task.dueDate ?? DateTime.now(),
        );
        break;
      case MatrixQuadrantType.q2:
        await actions.updateTask(
          id: task.id,
          priority: TaskPriority.high.value,
        );
        break;
      case MatrixQuadrantType.q3:
        await actions.updateTask(
          id: task.id,
          priority: TaskPriority.medium.value,
          dueDate: task.dueDate ?? DateTime.now(),
        );
        break;
      case MatrixQuadrantType.q4:
        await actions.updateTask(
          id: task.id,
          priority: TaskPriority.low.value,
        );
        break;
    }

    if (mounted) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Moved "${task.title}" to ${target.name}'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () {
              actions.updateTask(
                id: task.id,
                priority: previousPriority,
                dueDate: previousDueDate,
                clearDueDate: previousDueDate == null,
              );
            },
          ),
          duration: const Duration(seconds: 3),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _showAddQuadrantTask(
    BuildContext context,
    MatrixQuadrantType quadrant,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _AddMatrixTaskSheet(quadrant: quadrant),
    );
  }

  void _showMatrixGuide(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.75,
          maxChildSize: 0.9,
          minChildSize: 0.5,
          expand: false,
          builder: (context, scrollController) {
            return SingleChildScrollView(
              controller: scrollController,
              padding: const EdgeInsets.all(AppConstants.space4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: colorScheme.outlineVariant,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppConstants.space3),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: colorScheme.primaryContainer,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.lightbulb_outline_rounded,
                          color: colorScheme.primary,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: AppConstants.space3),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Eisenhower Priority Matrix',
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              'The science of Urgent vs Important',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppConstants.space3),
                  Text(
                    'The Eisenhower Matrix organizes tasks along two axes: Urgency (immediate action required) and Importance (long-term impact and value).',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppConstants.space3),
                  ...MatrixQuadrantType.values.map((q) {
                    final qColor = q.colorFor(theme.brightness);
                    return Container(
                      margin: const EdgeInsets.only(bottom: AppConstants.space3),
                      padding: const EdgeInsets.all(AppConstants.space3),
                      decoration: BoxDecoration(
                        color: qColor.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: qColor.withValues(alpha: 0.3),
                          width: 1.2,
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: qColor,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              q.icon,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: AppConstants.space3),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      'Quadrant ${q.id}: ${q.name}',
                                      style: theme.textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.bold,
                                        color: qColor,
                                      ),
                                    ),
                                    const Spacer(),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: qColor.withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        q.description,
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600,
                                          color: qColor,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  q.subtitle,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                  Container(
                    padding: const EdgeInsets.all(AppConstants.space3),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.auto_awesome_rounded,
                          color: colorScheme.primary,
                          size: 20,
                        ),
                        const SizedBox(width: AppConstants.space2),
                        Expanded(
                          child: Text(
                            'Smart Mode automatically classifies Overdue & Today tasks as Urgent, placing them into Q1 or Q3.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppConstants.space4),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Got it!'),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final tasksAsync = ref.watch(allActiveTasksProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Priority Matrix'),
            Text(
              _mode == MatrixCategorizationMode.smartEisenhower
                  ? 'Eisenhower 4-Quadrant Focus'
                  : 'Priority Level Sorting',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.info_outline_rounded),
            tooltip: 'Eisenhower Guide',
            onPressed: () => _showMatrixGuide(context),
          ),
          IconButton(
            icon: Icon(
              _hideCompleted
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
            ),
            tooltip: _hideCompleted
                ? 'Show completed tasks'
                : 'Hide completed tasks',
            onPressed: () {
              setState(() {
                _hideCompleted = !_hideCompleted;
              });
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    _hideCompleted
                        ? 'Completed tasks hidden'
                        : 'Showing completed tasks',
                  ),
                  duration: const Duration(seconds: 2),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
          ),
          PopupMenuButton<MatrixCategorizationMode>(
            icon: const Icon(Icons.tune_rounded),
            tooltip: 'Matrix Mode',
            initialValue: _mode,
            onSelected: (mode) {
              setState(() {
                _mode = mode;
              });
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Switched to ${mode.label}'),
                  duration: const Duration(seconds: 2),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: MatrixCategorizationMode.smartEisenhower,
                child: Row(
                  children: [
                    Icon(
                      Icons.auto_awesome_rounded,
                      size: 18,
                      color: _mode == MatrixCategorizationMode.smartEisenhower
                          ? colorScheme.primary
                          : colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: AppConstants.space2),
                    const Text('Smart Eisenhower'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: MatrixCategorizationMode.priorityLevels,
                child: Row(
                  children: [
                    Icon(
                      Icons.flag_rounded,
                      size: 18,
                      color: _mode == MatrixCategorizationMode.priorityLevels
                          ? colorScheme.primary
                          : colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: AppConstants.space2),
                    const Text('Priority Levels'),
                  ],
                ),
              ),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.timer_outlined),
            tooltip: 'Pomodoro Focus Timer',
            onPressed: () => context.push('/pomodoro'),
          ),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Settings',
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: tasksAsync.when(
        data: (allTasks) {
          final activeTasks = allTasks.where((t) => !t.isCompleted).toList();
          final completedTasks = allTasks.where((t) => t.isCompleted).toList();

          // Active tasks categorization
          final q1Active = activeTasks
              .where((t) =>
                  MatrixCategorizer.categorize(t, mode: _mode) ==
                  MatrixQuadrantType.q1)
              .toList();
          final q2Active = activeTasks
              .where((t) =>
                  MatrixCategorizer.categorize(t, mode: _mode) ==
                  MatrixQuadrantType.q2)
              .toList();
          final q3Active = activeTasks
              .where((t) =>
                  MatrixCategorizer.categorize(t, mode: _mode) ==
                  MatrixQuadrantType.q3)
              .toList();
          final q4Active = activeTasks
              .where((t) =>
                  MatrixCategorizer.categorize(t, mode: _mode) ==
                  MatrixQuadrantType.q4)
              .toList();

          // Completed tasks categorization
          final q1Completed = completedTasks
              .where((t) =>
                  MatrixCategorizer.categorize(t, mode: _mode) ==
                  MatrixQuadrantType.q1)
              .toList();
          final q2Completed = completedTasks
              .where((t) =>
                  MatrixCategorizer.categorize(t, mode: _mode) ==
                  MatrixQuadrantType.q2)
              .toList();
          final q3Completed = completedTasks
              .where((t) =>
                  MatrixCategorizer.categorize(t, mode: _mode) ==
                  MatrixQuadrantType.q3)
              .toList();
          final q4Completed = completedTasks
              .where((t) =>
                  MatrixCategorizer.categorize(t, mode: _mode) ==
                  MatrixQuadrantType.q4)
              .toList();

          // Map quadrant to tasks based on _hideCompleted
          List<TaskEntity> tasksFor(MatrixQuadrantType q) {
            final active = switch (q) {
              MatrixQuadrantType.q1 => q1Active,
              MatrixQuadrantType.q2 => q2Active,
              MatrixQuadrantType.q3 => q3Active,
              MatrixQuadrantType.q4 => q4Active,
            };
            if (_hideCompleted) return active;
            final completed = switch (q) {
              MatrixQuadrantType.q1 => q1Completed,
              MatrixQuadrantType.q2 => q2Completed,
              MatrixQuadrantType.q3 => q3Completed,
              MatrixQuadrantType.q4 => q4Completed,
            };
            return [...active, ...completed];
          }

          int completedCountFor(MatrixQuadrantType q) {
            return switch (q) {
              MatrixQuadrantType.q1 => q1Completed.length,
              MatrixQuadrantType.q2 => q2Completed.length,
              MatrixQuadrantType.q3 => q3Completed.length,
              MatrixQuadrantType.q4 => q4Completed.length,
            };
          }

          return Column(
            children: [
              // Hero Summary & Distribution Banner
              _HeroDistributionBanner(
                totalActive: activeTasks.length,
                totalCompleted: completedTasks.length,
                q1Count: q1Active.length,
                q2Count: q2Active.length,
                q3Count: q3Active.length,
                q4Count: q4Active.length,
                onQuadrantSelected: (index) {
                  _tabController.animateTo(index);
                },
              ),

              // View Switcher Bar (Grid vs Focus Tabs)
              Container(
                margin: const EdgeInsets.symmetric(
                  horizontal: AppConstants.space3,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest
                      .withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: TabBar(
                  controller: _tabController,
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  padding: const EdgeInsets.all(4),
                  indicatorSize: TabBarIndicatorSize.tab,
                  indicator: BoxDecoration(
                    color: colorScheme.surface,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.08),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  labelColor: colorScheme.primary,
                  unselectedLabelColor: colorScheme.onSurfaceVariant,
                  labelStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                  tabs: [
                    const Tab(
                      iconMargin: EdgeInsets.zero,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.grid_view_rounded, size: 16),
                          SizedBox(width: 4),
                          Text('2×2 Grid'),
                        ],
                      ),
                    ),
                    Tab(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: MatrixQuadrantType.q1.color,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text('Do First (${q1Active.length})'),
                        ],
                      ),
                    ),
                    Tab(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: MatrixQuadrantType.q2.color,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text('Schedule (${q2Active.length})'),
                        ],
                      ),
                    ),
                    Tab(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: MatrixQuadrantType.q3.color,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text('Delegate (${q3Active.length})'),
                        ],
                      ),
                    ),
                    Tab(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: MatrixQuadrantType.q4.color,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text('Backlog (${q4Active.length})'),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Tab Content Area
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    // Tab 0: 2x2 Grid View
                    LayoutBuilder(
                      builder: (context, constraints) {
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(
                            AppConstants.space3,
                            AppConstants.space3,
                            AppConstants.space3,
                            110,
                          ),
                          child: GridView.count(
                            crossAxisCount: 2,
                            crossAxisSpacing: AppConstants.space3,
                            mainAxisSpacing: AppConstants.space3,
                            childAspectRatio: 0.82,
                            children: MatrixQuadrantType.values.map((quadrant) {
                              return _QuadrantGridCard(
                                quadrant: quadrant,
                                tasks: tasksFor(quadrant),
                                completedCount: completedCountFor(quadrant),
                                isHovered: _hoveredQuadrant == quadrant,
                                onTaskTap: (taskId) =>
                                    context.push('/task/$taskId'),
                                onTaskComplete: (task) {
                                  ref
                                      .read(taskActionsProvider.notifier)
                                      .toggleCompleted(task.id,
                                          completed: !task.isCompleted);
                                },
                                onMoveToQuadrant: (task, target) =>
                                    _moveTaskToQuadrant(task, target),
                                onDeleteTask: (task) {
                                  ref
                                      .read(taskActionsProvider.notifier)
                                      .softDeleteTask(task.id);
                                },
                                onExpand: () {
                                  _tabController.animateTo(
                                    quadrant.index + 1,
                                  );
                                },
                                onAddTask: () =>
                                    _showAddQuadrantTask(context, quadrant),
                                onDragTargetHover: (isHovering) {
                                  setState(() {
                                    _hoveredQuadrant =
                                        isHovering ? quadrant : null;
                                  });
                                },
                              );
                            }).toList(),
                          ),
                        );
                      },
                    ),

                    // Tabs 1-4: Focus Quadrant Views
                    ...MatrixQuadrantType.values.map((quadrant) {
                      final tasks = tasksFor(quadrant);
                      final completedCount = completedCountFor(quadrant);
                      return _QuadrantFocusView(
                        quadrant: quadrant,
                        tasks: tasks,
                        completedCount: completedCount,
                        hideCompleted: _hideCompleted,
                        onTaskTap: (taskId) => context.push('/task/$taskId'),
                        onTaskComplete: (task) {
                          ref
                              .read(taskActionsProvider.notifier)
                              .toggleCompleted(task.id,
                                  completed: !task.isCompleted);
                        },
                        onTaskArchive: (task) {
                          ref
                              .read(taskActionsProvider.notifier)
                              .archiveTask(task.id);
                        },
                        onMoveToQuadrant: (task, target) =>
                            _moveTaskToQuadrant(task, target),
                        onAddTask: () =>
                            _showAddQuadrantTask(context, quadrant),
                      );
                    }),
                  ],
                ),
              ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error: $err')),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Hero Distribution Banner
// ─────────────────────────────────────────────────────────────────────────────

class _HeroDistributionBanner extends StatelessWidget {
  const _HeroDistributionBanner({
    required this.totalActive,
    required this.totalCompleted,
    required this.q1Count,
    required this.q2Count,
    required this.q3Count,
    required this.q4Count,
    required this.onQuadrantSelected,
  });

  final int totalActive;
  final int totalCompleted;
  final int q1Count;
  final int q2Count;
  final int q3Count;
  final int q4Count;
  final ValueChanged<int> onQuadrantSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final total = totalActive;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(
        AppConstants.space3,
        AppConstants.space2,
        AppConstants.space3,
        AppConstants.space1,
      ),
      padding: const EdgeInsets.all(AppConstants.space3),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: colorScheme.primaryContainer,
                radius: 18,
                child: Icon(
                  Icons.grid_view_rounded,
                  color: colorScheme.primary,
                  size: 18,
                ),
              ),
              const SizedBox(width: AppConstants.space3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Focus Grid Summary',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      '$totalActive active tasks sorted by urgency & impact',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (totalCompleted > 0)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '$totalCompleted done',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppConstants.space2),

          // Visual Segmented Distribution Bar
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: SizedBox(
              height: 6,
              child: total == 0
                  ? Container(color: colorScheme.outlineVariant)
                  : Row(
                      children: [
                        if (q1Count > 0)
                          Expanded(
                            flex: q1Count,
                            child: Container(color: MatrixQuadrantType.q1.color),
                          ),
                        if (q2Count > 0)
                          Expanded(
                            flex: q2Count,
                            child: Container(color: MatrixQuadrantType.q2.color),
                          ),
                        if (q3Count > 0)
                          Expanded(
                            flex: q3Count,
                            child: Container(color: MatrixQuadrantType.q3.color),
                          ),
                        if (q4Count > 0)
                          Expanded(
                            flex: q4Count,
                            child: Container(color: MatrixQuadrantType.q4.color),
                          ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: AppConstants.space2),

          // Interactive Stat Mini-Chips
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _StatMiniChip(
                label: 'Q1 Do First',
                count: q1Count,
                color: MatrixQuadrantType.q1.color,
                onTap: () => onQuadrantSelected(1),
              ),
              _StatMiniChip(
                label: 'Q2 Schedule',
                count: q2Count,
                color: MatrixQuadrantType.q2.color,
                onTap: () => onQuadrantSelected(2),
              ),
              _StatMiniChip(
                label: 'Q3 Delegate',
                count: q3Count,
                color: MatrixQuadrantType.q3.color,
                onTap: () => onQuadrantSelected(3),
              ),
              _StatMiniChip(
                label: 'Q4 Backlog',
                count: q4Count,
                color: MatrixQuadrantType.q4.color,
                onTap: () => onQuadrantSelected(4),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatMiniChip extends StatelessWidget {
  const _StatMiniChip({
    required this.label,
    required this.count,
    required this.color,
    required this.onTap,
  });

  final String label;
  final int count;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 4),
            Text(
              '$count',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 2x2 Grid Quadrant Card (with Drag & Drop Target)
// ─────────────────────────────────────────────────────────────────────────────

class _QuadrantGridCard extends StatelessWidget {
  const _QuadrantGridCard({
    required this.quadrant,
    required this.tasks,
    required this.completedCount,
    required this.isHovered,
    required this.onTaskTap,
    required this.onTaskComplete,
    required this.onMoveToQuadrant,
    required this.onDeleteTask,
    required this.onExpand,
    required this.onAddTask,
    required this.onDragTargetHover,
  });

  final MatrixQuadrantType quadrant;
  final List<TaskEntity> tasks;
  final int completedCount;
  final bool isHovered;
  final ValueChanged<String> onTaskTap;
  final ValueChanged<TaskEntity> onTaskComplete;
  final void Function(TaskEntity, MatrixQuadrantType) onMoveToQuadrant;
  final ValueChanged<TaskEntity> onDeleteTask;
  final VoidCallback onExpand;
  final VoidCallback onAddTask;
  final ValueChanged<bool> onDragTargetHover;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final badgeColor = quadrant.colorFor(theme.brightness);

    return DragTarget<TaskEntity>(
      onWillAcceptWithDetails: (details) {
        onDragTargetHover(true);
        return true;
      },
      onLeave: (_) => onDragTargetHover(false),
      onAcceptWithDetails: (details) {
        onDragTargetHover(false);
        onMoveToQuadrant(details.data, quadrant);
      },
      builder: (context, candidateData, rejectedData) {
        final isTargetActive = candidateData.isNotEmpty || isHovered;

        return AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            color: isTargetActive
                ? badgeColor.withValues(alpha: 0.1)
                : colorScheme.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isTargetActive
                  ? badgeColor
                  : badgeColor.withValues(alpha: 0.35),
              width: isTargetActive ? 2.0 : 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: badgeColor.withValues(alpha: isTargetActive ? 0.15 : 0.05),
                blurRadius: isTargetActive ? 12 : 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          padding: const EdgeInsets.all(AppConstants.space3),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Quadrant Header Row
              Row(
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: badgeColor,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text(
                        quadrant.id,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          quadrant.name,
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: badgeColor,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          quadrant.description,
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontSize: 9,
                            color: colorScheme.onSurfaceVariant
                                .withValues(alpha: 0.8),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(
                      color: badgeColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${tasks.length}',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: badgeColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),
                  IconButton(
                    icon: const Icon(Icons.open_in_full_rounded, size: 14),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    tooltip: 'Focus ${quadrant.name}',
                    color: colorScheme.onSurfaceVariant,
                    onPressed: onExpand,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Divider(height: 1),
              const SizedBox(height: 4),

              // Tasks List Area
              Expanded(
                child: tasks.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              quadrant.icon,
                              size: 24,
                              color: badgeColor.withValues(alpha: 0.35),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'No tasks here',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant
                                    .withValues(alpha: 0.5),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.separated(
                        physics: const BouncingScrollPhysics(),
                        itemCount: tasks.length,
                        separatorBuilder: (context, index) => const SizedBox(height: 3),
                        itemBuilder: (ctx, idx) {
                          final task = tasks[idx];
                          return _CompactMatrixTaskTile(
                            task: task,
                            accentColor: badgeColor,
                            onTap: () => onTaskTap(task.id),
                            onComplete: () => onTaskComplete(task),
                            onMoveToQuadrant: (target) =>
                                onMoveToQuadrant(task, target),
                            onDelete: () => onDeleteTask(task),
                          );
                        },
                      ),
              ),

              // Add Task Button
              InkWell(
                onTap: onAddTask,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  alignment: Alignment.center,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add_rounded, size: 15, color: badgeColor),
                      const SizedBox(width: 4),
                      Text(
                        'Add task',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: badgeColor,
                          fontWeight: FontWeight.w700,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Compact Matrix Task Tile (Used inside the 2x2 Grid Card)
// ─────────────────────────────────────────────────────────────────────────────

class _CompactMatrixTaskTile extends StatelessWidget {
  const _CompactMatrixTaskTile({
    required this.task,
    required this.accentColor,
    required this.onTap,
    required this.onComplete,
    required this.onMoveToQuadrant,
    required this.onDelete,
  });

  final TaskEntity task;
  final Color accentColor;
  final VoidCallback onTap;
  final VoidCallback onComplete;
  final ValueChanged<MatrixQuadrantType> onMoveToQuadrant;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    Widget tileContent = Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      decoration: BoxDecoration(
        color: task.isCompleted
            ? colorScheme.surfaceContainerHighest.withValues(alpha: 0.25)
            : colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          OrbitCheckbox(
            isChecked: task.isCompleted,
            size: 16,
            borderColor: accentColor,
            checkColor: accentColor,
            onChanged: (_) => onComplete(),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  task.title,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    decoration: task.isCompleted
                        ? TextDecoration.lineThrough
                        : null,
                    color: task.isCompleted
                        ? colorScheme.onSurfaceVariant.withValues(alpha: 0.6)
                        : colorScheme.onSurface,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (task.dueDate != null || task.projectName != null) ...[
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      if (task.isOverdue) ...[
                        const Icon(Icons.error_outline_rounded,
                            size: 10, color: Colors.red),
                        const SizedBox(width: 2),
                        const Text(
                          'Overdue',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                            color: Colors.red,
                          ),
                        ),
                      ] else if (task.isDueToday) ...[
                        const Icon(Icons.today_rounded,
                            size: 10, color: Colors.orange),
                        const SizedBox(width: 2),
                        const Text(
                          'Today',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                            color: Colors.orange,
                          ),
                        ),
                      ] else if (task.dueDate != null) ...[
                        Text(
                          DateFormat('MMM d').format(task.dueDate!),
                          style: TextStyle(
                            fontSize: 9,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                      if (task.projectName != null) ...[
                        const SizedBox(width: 4),
                        Container(
                          width: 4,
                          height: 4,
                          decoration: BoxDecoration(
                            color: colorScheme.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            task.projectName!,
                            style: TextStyle(
                              fontSize: 9,
                              color: colorScheme.onSurfaceVariant,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),
          PopupMenuButton<String>(
            icon: Icon(
              Icons.more_horiz_rounded,
              size: 14,
              color: colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
            ),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            onSelected: (val) {
              if (val == 'q1') {
                onMoveToQuadrant(MatrixQuadrantType.q1);
              } else if (val == 'q2') {
                onMoveToQuadrant(MatrixQuadrantType.q2);
              } else if (val == 'q3') {
                onMoveToQuadrant(MatrixQuadrantType.q3);
              } else if (val == 'q4') {
                onMoveToQuadrant(MatrixQuadrantType.q4);
              } else if (val == 'toggle') {
                onComplete();
              } else if (val == 'delete') {
                onDelete();
              }
            },
            itemBuilder: (ctx) => [
              const PopupMenuItem(
                value: 'q1',
                child: Text('Move to Q1 (Do First)'),
              ),
              const PopupMenuItem(
                value: 'q2',
                child: Text('Move to Q2 (Schedule)'),
              ),
              const PopupMenuItem(
                value: 'q3',
                child: Text('Move to Q3 (Delegate)'),
              ),
              const PopupMenuItem(
                value: 'q4',
                child: Text('Move to Q4 (Backlog)'),
              ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: 'toggle',
                child: Text(task.isCompleted
                    ? 'Mark incomplete'
                    : 'Mark completed'),
              ),
              const PopupMenuItem(
                value: 'delete',
                child: Text('Delete task', style: TextStyle(color: Colors.red)),
              ),
            ],
          ),
        ],
      ),
    );

    return LongPressDraggable<TaskEntity>(
      data: task,
      feedback: Material(
        elevation: 6,
        borderRadius: BorderRadius.circular(10),
        color: colorScheme.surface,
        child: Container(
          width: 170,
          padding: const EdgeInsets.all(AppConstants.space2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: accentColor, width: 1.5),
          ),
          child: Text(
            task.title,
            style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.3, child: tileContent),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: tileContent,
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Focus Quadrant View (Fullscreen / Tabbed view for a single quadrant)
// ─────────────────────────────────────────────────────────────────────────────

class _QuadrantFocusView extends StatelessWidget {
  const _QuadrantFocusView({
    required this.quadrant,
    required this.tasks,
    required this.completedCount,
    required this.hideCompleted,
    required this.onTaskTap,
    required this.onTaskComplete,
    required this.onTaskArchive,
    required this.onMoveToQuadrant,
    required this.onAddTask,
  });

  final MatrixQuadrantType quadrant;
  final List<TaskEntity> tasks;
  final int completedCount;
  final bool hideCompleted;
  final ValueChanged<String> onTaskTap;
  final ValueChanged<TaskEntity> onTaskComplete;
  final ValueChanged<TaskEntity> onTaskArchive;
  final void Function(TaskEntity, MatrixQuadrantType) onMoveToQuadrant;
  final VoidCallback onAddTask;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final badgeColor = quadrant.colorFor(theme.brightness);

    final activeTasks = tasks.where((t) => !t.isCompleted).toList();
    final completedTasks = tasks.where((t) => t.isCompleted).toList();

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          // Focus Quadrant Header Card
          Container(
            width: double.infinity,
            margin: const EdgeInsets.all(AppConstants.space3),
            padding: const EdgeInsets.all(AppConstants.space3),
            decoration: BoxDecoration(
              color: badgeColor.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: badgeColor.withValues(alpha: 0.35),
                width: 1.2,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: badgeColor,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Icon(quadrant.icon, color: Colors.white, size: 22),
                  ),
                ),
                const SizedBox(width: AppConstants.space3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Quadrant ${quadrant.id}: ${quadrant.name}',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: badgeColor,
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: badgeColor.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '${activeTasks.length} active',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: badgeColor,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: onAddTask,
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: badgeColor.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: badgeColor.withValues(alpha: 0.4),
                                    width: 1,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.add_rounded,
                                      size: 14,
                                      color: badgeColor,
                                    ),
                                    const SizedBox(width: 2),
                                    Text(
                                      'Add',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: badgeColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        quadrant.subtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Task List
          Expanded(
            child: tasks.isEmpty
                ? SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 140),
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const SizedBox(height: 30),
                          Icon(
                            quadrant.icon,
                            size: 56,
                            color: badgeColor.withValues(alpha: 0.35),
                          ),
                          const SizedBox(height: AppConstants.space3),
                          Text(
                            'Quadrant ${quadrant.id} is empty',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: Text(
                              quadrant.subtitle,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                          const SizedBox(height: AppConstants.space4),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: badgeColor,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 12,
                              ),
                            ),
                            onPressed: onAddTask,
                            icon: const Icon(Icons.add_rounded),
                            label: Text('Add to ${quadrant.name}'),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.only(bottom: 140),
                    children: [
                      // Active Tasks
                      ...activeTasks.map((task) {
                        return TaskTile(
                          task: task,
                          showProject: true,
                          onComplete: () => onTaskComplete(task),
                          onArchive: () => onTaskArchive(task),
                          onTap: () => onTaskTap(task.id),
                        );
                      }),

                      // In-line Add Task Button at bottom of active list
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppConstants.space4,
                          vertical: AppConstants.space3,
                        ),
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: badgeColor,
                            side: BorderSide(
                              color: badgeColor.withValues(alpha: 0.5),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: onAddTask,
                          icon: const Icon(Icons.add_rounded),
                          label: Text('Add to ${quadrant.name}'),
                        ),
                      ),

                      // Completed Tasks (if visible)
                      if (!hideCompleted && completedTasks.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            AppConstants.space4,
                            AppConstants.space3,
                            AppConstants.space4,
                            AppConstants.space2,
                          ),
                          child: Row(
                            children: [
                              Text(
                                'Completed (${completedTasks.length})',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const Spacer(),
                            ],
                          ),
                        ),
                        ...completedTasks.map((task) {
                          return TaskTile(
                            task: task,
                            showProject: true,
                            onComplete: () => onTaskComplete(task),
                            onArchive: () => onTaskArchive(task),
                            onTap: () => onTaskTap(task.id),
                          );
                        }),
                      ],
                    ],
                  ),
          ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 90),
        child: FloatingActionButton.extended(
          heroTag: 'matrix_fab_${quadrant.id}',
          backgroundColor: badgeColor,
          foregroundColor: Colors.white,
          elevation: 4,
          onPressed: onAddTask,
          icon: const Icon(Icons.add_rounded),
          label: Text('Add to ${quadrant.name}'),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Add Task to Quadrant Bottom Sheet
// ─────────────────────────────────────────────────────────────────────────────

class _AddMatrixTaskSheet extends ConsumerStatefulWidget {
  const _AddMatrixTaskSheet({required this.quadrant});

  final MatrixQuadrantType quadrant;

  @override
  ConsumerState<_AddMatrixTaskSheet> createState() =>
      _AddMatrixTaskSheetState();
}

class _AddMatrixTaskSheetState extends ConsumerState<_AddMatrixTaskSheet> {
  final _titleController = TextEditingController();
  late TaskPriority _priority;
  DateTime? _dueDate;
  String? _projectId;

  @override
  void initState() {
    super.initState();
    _priority = widget.quadrant.defaultPriority;
    // Quadrants 1 and 3 are Urgent -> default due date to Today
    if (widget.quadrant == MatrixQuadrantType.q1 ||
        widget.quadrant == MatrixQuadrantType.q3) {
      _dueDate = DateTime.now();
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) return;

    HapticFeedback.lightImpact();
    await ref.read(taskActionsProvider.notifier).createTask(
          title: title,
          priority: _priority.value,
          dueDate: _dueDate,
          projectId: _projectId,
        );

    if (mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Added to ${widget.quadrant.name}'),
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final badgeColor = widget.quadrant.colorFor(theme.brightness);
    final projectsAsync = ref.watch(projectsProvider);

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        padding: const EdgeInsets.all(AppConstants.space4),
        decoration: BoxDecoration(
          color: colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(
            color: badgeColor.withValues(alpha: 0.3),
            width: 1.5,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: AppConstants.space3),

            // Header Row with Quadrant Badge
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: badgeColor,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Icon(widget.quadrant.icon,
                        color: Colors.white, size: 16),
                  ),
                ),
                const SizedBox(width: AppConstants.space3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Add to Quadrant ${widget.quadrant.id}: ${widget.quadrant.name}',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: badgeColor,
                        ),
                      ),
                      Text(
                        widget.quadrant.description,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppConstants.space3),

            // Task Title TextField
            TextField(
              controller: _titleController,
              autofocus: true,
              decoration: InputDecoration(
                hintText: 'What needs to be done?',
                filled: true,
                fillColor: colorScheme.surfaceContainerHighest
                    .withValues(alpha: 0.4),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: badgeColor.withValues(alpha: 0.5),
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: badgeColor, width: 1.8),
                ),
              ),
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: AppConstants.space3),

            // Due Date Selector Chips
            Text(
              'Deadline (Urgency)',
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              children: [
                ChoiceChip(
                  label: const Text('Today'),
                  selected: _dueDate != null &&
                      _dueDate!.year == DateTime.now().year &&
                      _dueDate!.month == DateTime.now().month &&
                      _dueDate!.day == DateTime.now().day,
                  onSelected: (selected) {
                    setState(() {
                      _dueDate = selected ? DateTime.now() : null;
                    });
                  },
                ),
                ChoiceChip(
                  label: const Text('Tomorrow'),
                  selected: _dueDate != null &&
                      _dueDate!.day ==
                          DateTime.now().add(const Duration(days: 1)).day,
                  onSelected: (selected) {
                    setState(() {
                      _dueDate = selected
                          ? DateTime.now().add(const Duration(days: 1))
                          : null;
                    });
                  },
                ),
                ChoiceChip(
                  label: Text(_dueDate != null
                      ? DateFormat('MMM d').format(_dueDate!)
                      : 'Pick Date'),
                  selected: _dueDate != null,
                  avatar: const Icon(Icons.calendar_month_rounded, size: 16),
                  onSelected: (_) async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _dueDate ?? DateTime.now(),
                      firstDate: DateTime.now().subtract(const Duration(days: 1)),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (picked != null) {
                      setState(() {
                        _dueDate = picked;
                      });
                    }
                  },
                ),
                if (_dueDate != null)
                  ActionChip(
                    label: const Text('Clear date'),
                    onPressed: () {
                      setState(() {
                        _dueDate = null;
                      });
                    },
                  ),
              ],
            ),
            const SizedBox(height: AppConstants.space3),

            // Priority Selector Chips
            Text(
              'Priority (Importance)',
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              children: TaskPriority.values
                  .where((p) => p != TaskPriority.none)
                  .map((p) {
                final isSelected = _priority == p;
                final pColor = p.colorFor(theme.brightness);
                return FilterChip(
                  label: Text(p.label),
                  selected: isSelected,
                  selectedColor: pColor.withValues(alpha: 0.2),
                  checkmarkColor: pColor,
                  labelStyle: TextStyle(
                    color: isSelected ? pColor : colorScheme.onSurface,
                    fontWeight:
                        isSelected ? FontWeight.bold : FontWeight.normal,
                  ),
                  onSelected: (selected) {
                    if (selected) {
                      setState(() {
                        _priority = p;
                      });
                    }
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: AppConstants.space3),

            // Project Selector (if available)
            projectsAsync.when(
              data: (projects) {
                if (projects.isEmpty) return const SizedBox.shrink();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Project',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String?>(
                      initialValue: _projectId,
                      decoration: InputDecoration(
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      hint: const Text('No project'),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('No project'),
                        ),
                        ...projects.map((proj) => DropdownMenuItem<String?>(
                              value: proj.id,
                              child: Text(proj.name),
                            )),
                      ],
                      onChanged: (val) {
                        setState(() {
                          _projectId = val;
                        });
                      },
                    ),
                    const SizedBox(height: AppConstants.space3),
                  ],
                );
              },
              loading: () => const SizedBox.shrink(),
              error: (error, stackTrace) => const SizedBox.shrink(),
            ),

            // Action Buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: AppConstants.space2),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: badgeColor,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: _submit,
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('Add Task'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
