import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../ui/ui.dart';
import '../../application/preferences_provider.dart';

/// Debug-only Design Gallery showing every `ui/` component across themes and accents.
class DesignGalleryScreen extends ConsumerStatefulWidget {
  const DesignGalleryScreen({super.key});

  @override
  ConsumerState<DesignGalleryScreen> createState() =>
      _DesignGalleryScreenState();
}

class _DesignGalleryScreenState extends ConsumerState<DesignGalleryScreen> {
  int _segment = 0;
  bool _checked = false;

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(preferencesNotifierProvider);
    final notifier = ref.read(preferencesNotifierProvider.notifier);
    final tm = context.tm;
    final tt = context.tt;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Design gallery'),
        actions: [
          IconButton(
            tooltip: 'Toggle theme',
            icon: Icon(
              tm.isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
            ),
            onPressed: () {
              notifier.setThemeMode(
                tm.isDark ? ThemeMode.light : ThemeMode.dark,
              );
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppTokens.s4),
        children: [
          const TmSectionHeader(title: 'Accent presets'),
          Wrap(
            spacing: AppTokens.s2,
            runSpacing: AppTokens.s2,
            children: AppAccent.values.map((accent) {
              return TmChip(
                label: accent.displayName,
                selected: prefs.accentTheme == accent,
                color: accent.swatch(dark: tm.isDark),
                onTap: () => notifier.setAccentTheme(accent),
              );
            }).toList(),
          ),
          const SizedBox(height: AppTokens.s4),
          const TmSectionHeader(title: 'Buttons'),
          Wrap(
            spacing: AppTokens.s2,
            runSpacing: AppTokens.s2,
            children: [
              TmButton(
                label: 'Primary',
                icon: Icons.play_arrow_rounded,
                onPressed: () {},
              ),
              TmButton(
                label: 'Secondary',
                variant: TmButtonVariant.secondary,
                onPressed: () {},
              ),
              TmButton(
                label: 'Ghost',
                variant: TmButtonVariant.ghost,
                onPressed: () {},
              ),
              TmButton(
                label: 'Destructive',
                variant: TmButtonVariant.destructive,
                onPressed: () {},
              ),
              const TmButton(
                label: 'Loading',
                isLoading: true,
                onPressed: null,
              ),
            ],
          ),
          const SizedBox(height: AppTokens.s4),
          const TmSectionHeader(title: 'Segmented & chips'),
          TmSegmented<int>(
            selected: _segment,
            onChanged: (v) => setState(() => _segment = v),
            items: [
              TmSegmentItem(value: 0, label: 'All', count: 4),
              TmSegmentItem(value: 1, label: 'Do first', count: 1, dotColor: tm.q1),
              TmSegmentItem(value: 2, label: 'Schedule', count: 2, dotColor: tm.q2),
              TmSegmentItem(value: 3, label: 'Delegate', count: 0, dotColor: tm.q3),
              TmSegmentItem(value: 4, label: 'Someday', count: 1, dotColor: tm.q4),
            ],
          ),
          const SizedBox(height: AppTokens.s4),
          const TmSectionHeader(title: 'Task row & card'),
          TmTaskRow(
            title: 'Call Raj tomorrow 5pm about Indus Application',
            isCompleted: _checked,
            onToggle: () => setState(() => _checked = !_checked),
            dueLabel: 'Tomorrow, 5:00 pm',
            priorityLabel: 'High',
            priorityColor: tm.destructive,
            projectLabel: 'Work',
            projectColor: tm.info,
            subtaskSummary: '2 of 5',
            density: prefs.taskDensity,
          ),
          const SizedBox(height: AppTokens.s3),
          TmCard(
            leadingStripeColor: tm.q1,
            elevated: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('Project progress', style: tt.titleMedium),
                    const Spacer(),
                    const TmBadge(label: '3 of 8 done'),
                  ],
                ),
                const SizedBox(height: AppTokens.s2),
                const TmProgressBar(value: 0.375),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.s4),
          const TmSectionHeader(title: 'Sheet, snack & states'),
          Row(
            children: [
              Expanded(
                child: TmButton(
                  label: 'Open sheet',
                  variant: TmButtonVariant.secondary,
                  onPressed: () {
                    showTmSheet(
                      context: context,
                      builder: (_) => Padding(
                        padding: const EdgeInsets.all(AppTokens.s4),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Single handle sheet', style: tt.headlineMedium),
                            const SizedBox(height: AppTokens.s2),
                            Text(
                              'Opens above the bottom bar using the root navigator.',
                              style: tt.bodyMedium,
                            ),
                            const SizedBox(height: AppTokens.s4),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(width: AppTokens.s2),
              Expanded(
                child: TmButton(
                  label: 'Show snack',
                  variant: TmButtonVariant.secondary,
                  onPressed: () {
                    showTmSnack(
                      context,
                      'Done',
                      actionLabel: 'Undo',
                      onAction: () {},
                    );
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.s4),
          const TmSkeleton(height: 56),
          const SizedBox(height: AppTokens.s3),
          const TmEmptyState(
            icon: Icons.inbox_rounded,
            title: 'Inbox zero. Nice work.',
            subtitle: 'Everything has been sorted.',
          ),
          const SizedBox(height: AppTokens.s3),
          TmErrorState(
            message: 'Couldn\'t save. Try again.',
            onRetry: () {},
          ),
        ],
      ),
    );
  }
}
