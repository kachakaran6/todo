import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../ui/ui.dart';
import '../../../tasks/application/tasks_provider.dart';
import '../../application/projects_provider.dart';
import '../../domain/project_entity.dart';

class ProjectsScreen extends ConsumerStatefulWidget {
  const ProjectsScreen({super.key});

  @override
  ConsumerState<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends ConsumerState<ProjectsScreen> {
  bool _isGrid = true;

  static const _projectPalette = [
    'theme', // Active app theme color
    '#CA2148', // rose
    '#107FB2', // sky
    '#218355', // green
    '#AE6C09', // amber
    '#6425D0', // violet
    '#CA2121', // red
    '#5F554E', // stone
    '#2C2826', // charcoal
  ];

  void _openCreateOrRenameSheet({ProjectEntity? existing}) {
    final nameController = TextEditingController(text: existing?.name ?? '');
    var selectedHex = existing?.colorHex ?? _projectPalette[0];
    final tt = context.tt;
    final tm = context.tm;

    showTmSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final canSave = nameController.text.trim().isNotEmpty;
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
                Text(
                  existing == null ? 'New project' : 'Rename project',
                  style: tt.headlineMedium,
                ),
                const SizedBox(height: AppTokens.s3),
                TextField(
                  controller: nameController,
                  autofocus: true,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Name',
                    hintText: 'Project name',
                  ),
                  onChanged: (_) => setSheetState(() {}),
                ),
                const SizedBox(height: AppTokens.s4),
                Text(
                  'Color',
                  style: tt.labelMedium?.copyWith(color: tm.mutedFg),
                ),
                const SizedBox(height: AppTokens.s2),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _projectPalette.map((hex) {
                      final color = hex == 'theme'
                          ? context.cs.primary
                          : Color(
                              int.parse('FF${hex.replaceAll('#', '')}', radix: 16),
                            );
                      final isSelected = selectedHex == hex ||
                          (hex == 'theme' &&
                              selectedHex.toUpperCase() == '#4F46E5');
                      return GestureDetector(
                        onTap: () => setSheetState(() => selectedHex = hex),
                        child: SizedBox(
                          width: AppTokens.minTouch,
                          height: AppTokens.minTouch,
                          child: Center(
                            child: Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: isSelected
                                      ? tm.foreground
                                      : tm.border,
                                  width: isSelected ? 2.5 : 1,
                                ),
                              ),
                              child: isSelected
                                  ? Icon(
                                      Icons.check_rounded,
                                      size: 18,
                                      color: context.cs.onPrimary,
                                    )
                                  : null,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: AppTokens.s4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TmButton(
                      label: 'Cancel',
                      variant: TmButtonVariant.ghost,
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                    const SizedBox(width: AppTokens.s2),
                    TmButton(
                      label: existing == null ? 'Create' : 'Save',
                      onPressed: canSave
                          ? () async {
                              final name = nameController.text.trim();
                              final actions =
                                  ref.read(projectActionsProvider.notifier);
                              if (existing == null) {
                                await actions.createProject(
                                  name: name,
                                  colorHex: selectedHex,
                                );
                              } else {
                                await ref
                                    .read(projectRepositoryProvider)
                                    .updateProject(
                                      id: existing.id,
                                      name: name,
                                      colorHex: selectedHex,
                                    );
                              }
                              if (ctx.mounted) Navigator.of(ctx).pop();
                            }
                          : null,
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _confirmDelete(ProjectEntity project) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete project?'),
        content: Text('Delete "${project.name}"? Tasks inside will move to Inbox.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Delete',
              style: TextStyle(color: context.tm.destructive),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await ref.read(projectRepositoryProvider).deleteProject(project.id);
      if (mounted) {
        showTmSnack(context, 'Project deleted');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tm = context.tm;
    final tt = context.tt;
    final projectsAsync = ref.watch(projectsProvider);
    final allTasks = ref.watch(allActiveTasksProvider).valueOrNull ?? const [];

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            toolbarHeight: 60,
            titleSpacing: AppTokens.s4,
            title: const Text('Projects'),
            actions: [
              IconButton(
                tooltip: 'New project',
                icon: const Icon(Icons.add_rounded),
                onPressed: () => _openCreateOrRenameSheet(),
              ),
              PopupMenuButton<String>(
                tooltip: 'More options',
                icon: const Icon(Icons.more_horiz_rounded),
                onSelected: (v) {
                  if (v == 'layout') {
                    setState(() => _isGrid = !_isGrid);
                  } else if (v == 'settings') {
                    context.push('/settings');
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'layout',
                    child: Text(_isGrid ? 'List view' : 'Grid view'),
                  ),
                  const PopupMenuItem(
                    value: 'settings',
                    child: Text('Settings'),
                  ),
                ],
              ),
            ],
          ),
          projectsAsync.when(
            loading: () => const SliverToBoxAdapter(child: TmSkeletonList()),
            error: (_, _) => SliverFillRemaining(
              child: TmErrorState(
                message: 'Couldn\'t load projects. Try again.',
                onRetry: () => ref.invalidate(projectsProvider),
              ),
            ),
            data: (projects) {
              if (projects.isEmpty) {
                return SliverFillRemaining(
                  hasScrollBody: false,
                  child: TmEmptyState(
                    icon: Icons.folder_outlined,
                    title: 'No projects yet',
                    subtitle: 'Group related tasks into a project.',
                    actionLabel: 'New project',
                    onAction: () => _openCreateOrRenameSheet(),
                  ),
                );
              }

              Widget buildProjectCard(ProjectEntity p) {
                final cs = context.cs;
                final projectColor = p.resolveColor(cs.primary);
                final projectTasks =
                    allTasks.where((t) => t.projectId == p.id).toList();
                final doneCount =
                    projectTasks.where((t) => t.isCompleted).length;
                final totalCount = projectTasks.length;
                final progress =
                    totalCount == 0 ? 0.0 : doneCount / totalCount;
                final progressLabel = totalCount == 0
                    ? 'No tasks yet'
                    : '$doneCount of $totalCount done';

                return TmCard(
                  onTap: () => context.push('/project/${p.id}'),
                  padding: const EdgeInsets.all(AppTokens.s3),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: projectColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: AppTokens.s2),
                          Expanded(
                            child: Text(
                              p.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: tt.titleMedium,
                            ),
                          ),
                          PopupMenuButton<String>(
                            tooltip: 'Project options',
                            padding: EdgeInsets.zero,
                            icon: Icon(Icons.more_horiz_rounded,
                                size: 20, color: tm.mutedFg),
                            onSelected: (v) async {
                              if (v == 'rename') {
                                _openCreateOrRenameSheet(existing: p);
                              } else if (v == 'archive') {
                                await ref
                                    .read(projectRepositoryProvider)
                                    .archiveProject(p.id);
                                if (mounted) {
                                  showTmSnack(context, 'Project archived');
                                }
                              } else if (v == 'delete') {
                                await _confirmDelete(p);
                              }
                            },
                            itemBuilder: (_) => [
                              const PopupMenuItem(
                                value: 'rename',
                                child: Text('Rename & color'),
                              ),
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
                      const SizedBox(height: AppTokens.s2),
                      Text(
                        progressLabel,
                        style: tt.bodySmall?.copyWith(
                          color: tm.mutedFg,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: AppTokens.s2),
                      TmProgressBar(value: progress, color: projectColor),
                    ],
                  ),
                );
              }

              if (_isGrid) {
                return SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    AppTokens.s4,
                    AppTokens.s2,
                    AppTokens.s4,
                    AppTokens.s6,
                  ),
                  sliver: SliverGrid.builder(
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: AppTokens.s3,
                      mainAxisSpacing: AppTokens.s3,
                      mainAxisExtent: 112,
                    ),
                    itemCount: projects.length,
                    itemBuilder: (_, i) => buildProjectCard(projects[i]),
                  ),
                );
              }

              return SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppTokens.s4,
                  AppTokens.s2,
                  AppTokens.s4,
                  AppTokens.s6,
                ),
                sliver: SliverList.separated(
                  itemCount: projects.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppTokens.s2),
                  itemBuilder: (_, i) => buildProjectCard(projects[i]),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
