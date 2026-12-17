import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../ui/ui.dart';
import '../../../mitra/application/mitra_providers.dart';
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
    final meetingsAsync = ref.watch(projectMeetingsProvider(widget.projectId));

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
              const SizedBox(height: AppTokens.s5),
              Row(
                children: [
                  const Expanded(
                    child: TmSectionHeader(
                      title: 'Meeting Notes',
                      padding: EdgeInsets.zero,
                    ),
                  ),
                  TextButton.icon(
                    icon: const Icon(Icons.note_add_outlined, size: 16),
                    label: const Text('New Note'),
                    onPressed: () async {
                      final created = await ref
                          .read(mitraRepositoryProvider)
                          .createManualMeetingNote(
                            title: '${project?.name ?? 'Project'} Meeting',
                            projectId: widget.projectId,
                          );
                      if (context.mounted) {
                        context.push('/mitra/meeting/${created.id}');
                      }
                    },
                  ),
                ],
              ),
              const SizedBox(height: AppTokens.s2),
              meetingsAsync.when(
                loading: () => const TmSkeletonList(count: 2),
                error: (_, _) => TmErrorState(
                  message: 'Could not load meeting notes.',
                  onRetry: () =>
                      ref.invalidate(projectMeetingsProvider(widget.projectId)),
                ),
                data: (meetings) {
                  if (meetings.isEmpty) {
                    return const TmCard(
                      child: Text('No meeting notes linked to this project yet.'),
                    );
                  }
                  return Column(
                    children: [
                      for (var i = 0; i < meetings.length; i++) ...[
                        TmCard(
                          onTap: () =>
                              context.push('/mitra/meeting/${meetings[i].id}'),
                          child: Row(
                            children: [
                              Icon(Icons.event_note_rounded,
                                  size: 20, color: cs.primary),
                              const SizedBox(width: AppTokens.s3),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      meetings[i].title,
                                      style: context.tt.titleSmall,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    Text(
                                      meetings[i]
                                          .startedAt
                                          .toLocal()
                                          .toString()
                                          .split('.')
                                          .first,
                                      style: context.tt.bodySmall
                                          ?.copyWith(color: tm.mutedFg),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(Icons.chevron_right_rounded,
                                  color: tm.mutedFg),
                            ],
                          ),
                        ),
                        if (i < meetings.length - 1)
                          const SizedBox(height: AppTokens.s2),
                      ],
                    ],
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }
}
