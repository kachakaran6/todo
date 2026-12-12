import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../ui/ui.dart';
import '../../../settings/application/preferences_provider.dart';
import '../../../tasks/application/tasks_provider.dart';
import '../../../tasks/domain/task_priority.dart';
import '../../../tasks/presentation/widgets/task_quick_add.dart';
import '../../application/projects_provider.dart';

class ProjectDetailScreen extends ConsumerStatefulWidget {
  const ProjectDetailScreen({super.key, required this.projectId});

  final String projectId;

  @override
  ConsumerState<ProjectDetailScreen> createState() =>
      _ProjectDetailScreenState();
}

class _ProjectDetailScreenState extends ConsumerState<ProjectDetailScreen> {
  int _filter = 0; // 0 = Open, 1 = Done

  @override
  Widget build(BuildContext context) {
    final tm = context.tm;
    final cs = context.cs;
    final density = ref.watch(
      preferencesNotifierProvider.select((p) => p.taskDensity),
    );
    final projectsAsync = ref.watch(projectsProvider);
    final tasksAsync = ref.watch(projectTasksProvider(widget.projectId));

    final project = projectsAsync.valueOrNull?.cast<dynamic>().firstWhere(
          (p) => p.id == widget.projectId,
          orElse: () => null,
        );

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            if (project != null) ...[
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: project.resolveColor(cs.primary) as Color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: AppTokens.s2),
            ],
            Expanded(
              child: Text(
                (project?.name as String?) ?? 'Project',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Add task',
            icon: const Icon(Icons.add_rounded),
            onPressed: () =>
                showQuickAdd(context, initialProjectId: widget.projectId),
          ),
          if (project != null)
            PopupMenuButton<String>(
              tooltip: 'Project options',
              icon: const Icon(Icons.more_horiz_rounded),
              onSelected: (v) async {
                if (v == 'archive') {
                  await ref
                      .read(projectRepositoryProvider)
                      .archiveProject(widget.projectId);
                  if (mounted) {
                    context.pop();
                    showTmSnack(context, 'Project archived');
                  }
                } else if (v == 'delete') {
                  final confirm = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Delete project?'),
                      content: Text(
                        'Delete "${project.name}"? Tasks inside will move to Inbox.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(ctx).pop(false),
                          child: const Text('Cancel'),
                        ),
                        TextButton(
                          onPressed: () => Navigator.of(ctx).pop(true),
                          child: Text(
                            'Delete',
                            style: TextStyle(color: tm.destructive),
                          ),
                        ),
                      ],
                    ),
                  );
                  if (confirm == true) {
                    await ref
                        .read(projectRepositoryProvider)
                        .deleteProject(widget.projectId);
                    if (mounted) {
                      context.pop();
                      showTmSnack(context, 'Project deleted');
                    }
                  }
                }
              },
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: 'archive',
                  child: Text('Archive'),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: Text(
                    'Delete',
                    style: TextStyle(color: tm.destructive),
                  ),
                ),
              ],
            ),
        ],
      ),
      body: tasksAsync.when(
        loading: () => const TmSkeletonList(),
        error: (_, _) => TmErrorState(
          message: 'Couldn\'t load tasks. Try again.',
          onRetry: () =>
              ref.invalidate(projectTasksProvider(widget.projectId)),
        ),
        data: (tasks) {
          final openCount = tasks.where((t) => !t.isCompleted).length;
          final doneCount = tasks.where((t) => t.isCompleted).length;
          final visible = tasks
              .where((t) => _filter == 0 ? !t.isCompleted : t.isCompleted)
              .toList();

          return ListView(
            padding: const EdgeInsets.all(AppTokens.s4),
            children: [
              TmSegmented<int>(
                scrollable: false,
                selected: _filter,
                onChanged: (v) => setState(() => _filter = v),
                items: [
                  TmSegmentItem(value: 0, label: 'Open', count: openCount),
                  TmSegmentItem(value: 1, label: 'Done', count: doneCount),
                ],
              ),
              const SizedBox(height: AppTokens.s4),
              if (visible.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: AppTokens.s8),
                  child: TmEmptyState(
                    icon: Icons.checklist_rounded,
                    title: _filter == 0
                        ? 'Nothing here yet'
                        : 'No completed tasks',
                    subtitle: _filter == 0
                        ? 'Add the first task for this project.'
                        : null,
                    actionLabel: _filter == 0 ? 'Add task' : null,
                    onAction: _filter == 0
                        ? () => showQuickAdd(
                              context,
                              initialProjectId: widget.projectId,
                            )
                        : null,
                  ),
                )
              else
                for (var i = 0; i < visible.length; i++) ...[
                  TmTaskRow(
                    key: ValueKey(visible[i].id),
                    title: visible[i].title,
                    isCompleted: visible[i].isCompleted,
                    density: density,
                    assigneeLabel: visible[i].assignee,
                    priorityLabel: visible[i].priority == TaskPriority.none
                        ? null
                        : visible[i].priority.label,
                    priorityColor: switch (visible[i].priority) {
                      TaskPriority.urgent ||
                      TaskPriority.high =>
                        tm.destructive,
                      TaskPriority.medium => tm.warning,
                      TaskPriority.low => tm.info,
                      TaskPriority.none => null,
                    },
                    onToggle: () async {
                      final repo = ref.read(taskRepositoryProvider);
                      final next = !visible[i].isCompleted;
                      await repo.toggleTaskCompleted(
                        visible[i].id,
                        completed: next,
                      );
                      if (context.mounted) {
                        showTmSnack(
                          context,
                          next ? 'Done' : 'Reopened',
                          actionLabel: 'Undo',
                          onAction: () => repo.toggleTaskCompleted(
                            visible[i].id,
                            completed: !next,
                          ),
                        );
                      }
                    },
                    onTap: () => context.push('/task/${visible[i].id}'),
                  ),
                  if (i < visible.length - 1)
                    const SizedBox(height: AppTokens.s2),
                ],
            ],
          );
        },
      ),
    );
  }
}
