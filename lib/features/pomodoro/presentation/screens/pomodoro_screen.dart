import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../ui/ui.dart';
import '../../../tasks/application/tasks_provider.dart';
import '../../application/focus_controller.dart';
import '../../application/pomodoro_voice_provider.dart';
import '../widgets/pomodoro_voice_settings_sheet.dart';

class PomodoroScreen extends ConsumerStatefulWidget {
  const PomodoroScreen({super.key, this.initialTaskId});

  final String? initialTaskId;

  @override
  ConsumerState<PomodoroScreen> createState() => _PomodoroScreenState();
}

class _PomodoroScreenState extends ConsumerState<PomodoroScreen> {
  static const _sounds = ['None', 'Clock', 'Rain', 'Cafe', 'Forest'];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final controller = ref.read(focusControllerProvider.notifier);
      controller.onFinished = _handleFinish;
      if (widget.initialTaskId != null && widget.initialTaskId!.isNotEmpty) {
        controller.setTaskId(widget.initialTaskId);
      }
    });
  }

  void _handleFinish() {
    if (!mounted) return;
    HapticFeedback.mediumImpact();
    showTmSnack(
      context,
      'Focus complete. Take a 5 minute break.',
      actionLabel: 'Start break',
      onAction: () {
        final c = ref.read(focusControllerProvider.notifier);
        c.skip();
        c.startOrResume();
      },
    );
  }

  String _formatClock(int totalSeconds) {
    final m = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _formatTotal(int sessions, int minutes) {
    final h = minutes ~/ 60;
    final m = minutes % 60;
    final dur = h > 0 ? '${h}h ${m}m' : '${m}m';
    final label = sessions == 1 ? 'session' : 'sessions';
    return '$sessions $label · $dur';
  }

  void _pickTask(String? currentTaskId) {
    final tasks = ref.read(allActiveTasksProvider).valueOrNull ?? const [];
    final openTasks = tasks.where((t) => !t.isCompleted).toList();
    final tm = context.tm;
    final cs = context.cs;
    final tt = context.tt;
    final controller = ref.read(focusControllerProvider.notifier);

    showTmSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppTokens.s4),
                child: Text('Focus task', style: tt.headlineMedium),
              ),
              const SizedBox(height: AppTokens.s2),
              TmListRow(
                title: 'No task',
                trailing: currentTaskId == null
                    ? Icon(Icons.check_rounded, color: cs.primary)
                    : null,
                onTap: () {
                  controller.setTaskId(null);
                  Navigator.of(ctx).pop();
                },
              ),
              for (final t in openTasks.take(20))
                TmListRow(
                  title: t.title,
                  subtitle: t.projectName,
                  trailing: currentTaskId == t.id
                      ? Icon(Icons.check_rounded, color: cs.primary)
                      : null,
                  onTap: () {
                    controller.setTaskId(t.id);
                    Navigator.of(ctx).pop();
                  },
                ),
              if (openTasks.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(AppTokens.s4),
                  child: Text(
                    'No open tasks yet.',
                    style: tt.bodyMedium?.copyWith(color: tm.mutedFg),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tm = context.tm;
    final cs = context.cs;
    final tt = context.tt;

    final state = ref.watch(focusControllerProvider);
    final controller = ref.read(focusControllerProvider.notifier);
    final voiceState = ref.watch(pomodoroVoiceSettingsProvider);
    final tasks = ref.watch(allActiveTasksProvider).valueOrNull ?? const [];

    String? taskTitle;
    if (state.taskId != null) {
      for (final t in tasks) {
        if (t.id == state.taskId) {
          taskTitle = t.title;
          break;
        }
      }
    }

    final isRunning = state.status == FocusStatus.running;
    final isIdle = state.status == FocusStatus.idle;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            toolbarHeight: 60,
            titleSpacing: AppTokens.s4,
            title: const Text('Focus'),
            actions: [
              PopupMenuButton<String>(
                tooltip: 'More options',
                icon: const Icon(Icons.more_horiz_rounded),
                onSelected: (v) {
                  if (v == 'keep') {
                    controller.setKeepScreenOn(!state.keepScreenOn);
                  } else if (v == 'settings') {
                    context.push('/settings');
                  }
                },
                itemBuilder: (_) => [
                  CheckedPopupMenuItem(
                    value: 'keep',
                    checked: state.keepScreenOn,
                    child: const Text('Keep screen on'),
                  ),
                  const PopupMenuItem(
                    value: 'settings',
                    child: Text('Settings'),
                  ),
                ],
              ),
            ],
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              AppTokens.s4,
              AppTokens.s2,
              AppTokens.s4,
              AppTokens.s6,
            ),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                TmSegmented<FocusKind>(
                  selected: state.kind,
                  onChanged: controller.selectKind,
                  items: [
                    for (final k in FocusKind.values)
                      TmSegmentItem(value: k, label: k.label),
                  ],
                ),
                const SizedBox(height: AppTokens.s6),

                // Isolated RepaintBoundary for 60fps ring + tabular clock
                Center(
                  child: RepaintBoundary(
                    child: ValueListenableBuilder<int>(
                      valueListenable: controller.displaySeconds,
                      builder: (context, seconds, _) {
                        final progress = state.kind == FocusKind.stopwatch ||
                                state.plannedSeconds == 0
                            ? 0.0
                            : isIdle
                                ? 0.0
                                : (1 - (seconds / state.plannedSeconds))
                                    .clamp(0.0, 1.0);
                        return SizedBox(
                          width: 228,
                          height: 228,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              SizedBox(
                                width: 220,
                                height: 220,
                                child: CircularProgressIndicator(
                                  value: progress,
                                  strokeWidth: 8,
                                  strokeCap: StrokeCap.round,
                                  backgroundColor: tm.muted,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    isIdle ? tm.muted : cs.primary,
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.all(AppTokens.s6),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        _formatClock(seconds),
                                        style: tt.displayLarge?.copyWith(
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: AppTokens.s1),
                                      Text(
                                        state.kind.label,
                                        style: tt.bodySmall?.copyWith(
                                          color: tm.mutedFg,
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
                    ),
                  ),
                ),
                const SizedBox(height: AppTokens.s4),

                // Linked task chip
                Center(
                  child: TmChip(
                    label: taskTitle != null
                        ? 'Working on: $taskTitle'
                        : 'No task',
                    icon: Icons.task_alt_rounded,
                    selected: taskTitle != null,
                    onTap: () => _pickTask(state.taskId),
                  ),
                ),
                const SizedBox(height: AppTokens.s4),

                // Controls: Start/Pause primary + Reset + Skip
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      tooltip: 'Reset',
                      onPressed: controller.reset,
                      icon: Icon(Icons.refresh_rounded, color: tm.mutedFg),
                      style: IconButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        backgroundColor: tm.secondary,
                      ),
                    ),
                    const SizedBox(width: AppTokens.s3),
                    SizedBox(
                      width: 156,
                      child: TmButton(
                        height: 56,
                        label: isRunning ? 'Pause' : 'Start',
                        icon: isRunning
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        onPressed: () {
                          HapticFeedback.mediumImpact();
                          if (isRunning) {
                            controller.pause();
                          } else {
                            controller.startOrResume();
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: AppTokens.s3),
                    IconButton(
                      tooltip: 'Skip',
                      onPressed: controller.skip,
                      icon: Icon(Icons.skip_next_rounded, color: tm.mutedFg),
                      style: IconButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        backgroundColor: tm.secondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppTokens.s4),

                // 4 session dots + today total
                Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(4, (i) {
                        final filled = i < state.completedCycles;
                        return Container(
                          width: 10,
                          height: 10,
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: filled ? cs.primary : tm.muted,
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: AppTokens.s2),
                    Text(
                      _formatTotal(state.todaySessions, state.todayMinutes),
                      style: tt.bodySmall?.copyWith(
                        color: tm.mutedFg,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppTokens.s5),

                // Compact Voice coach row
                TmCard(
                  padding: EdgeInsets.zero,
                  child: TmListRow(
                    title:
                        'Voice coach: ${voiceState.voiceEnabled ? 'On' : 'Off'}',
                    subtitle: voiceState.persona.name,
                    leading: Icon(Icons.record_voice_over_rounded,
                        size: 20, color: tm.mutedFg),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Switch(
                          value: voiceState.voiceEnabled,
                          onChanged: (v) => ref
                              .read(pomodoroVoiceSettingsProvider.notifier)
                              .setVoiceEnabled(v),
                        ),
                        Icon(Icons.chevron_right_rounded,
                            size: 20, color: tm.mutedFg),
                      ],
                    ),
                    onTap: () {
                      showModalBottomSheet<void>(
                        context: context,
                        useRootNavigator: true,
                        showDragHandle: true,
                        builder: (_) => const PomodoroVoiceSettingsSheet(),
                      );
                    },
                  ),
                ),
                const SizedBox(height: AppTokens.s4),

                // Background sound horizontal chips
                const TmSectionHeader(
                  title: 'Background sound',
                  padding: EdgeInsets.only(bottom: AppTokens.s2),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final s in _sounds) ...[
                        TmChip(
                          label: s,
                          selected: state.selectedSound == s,
                          onTap: () => controller.setSound(s),
                        ),
                        const SizedBox(width: AppTokens.s2),
                      ],
                    ],
                  ),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}
