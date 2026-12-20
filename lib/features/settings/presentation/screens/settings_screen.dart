import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/services/ecosystem_service.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/services/play_store_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../ui/ui.dart';
import '../../../pomodoro/presentation/widgets/pomodoro_voice_settings_sheet.dart';
import '../../../widgets/application/widget_sync_service.dart';
import '../../application/data_transfer_service.dart';
import '../../application/preferences_provider.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  String _query = '';
  bool _previewDone = false;

  bool _matches(String text) {
    if (_query.isEmpty) return true;
    return text.toLowerCase().contains(_query);
  }

  String _densityLabel(TaskDensity d) => switch (d) {
        TaskDensity.compact => 'Compact',
        TaskDensity.comfortable => 'Comfortable',
        TaskDensity.spacious => 'Spacious',
      };

  String _landingLabel(int idx) => switch (idx) {
        0 => 'Inbox',
        1 => 'Focus',
        2 => 'Priorities',
        3 => 'Projects',
        _ => 'Inbox',
      };

  @override
  Widget build(BuildContext context) {
    final tm = context.tm;
    final cs = context.cs;
    final tt = context.tt;
    final prefs = ref.watch(preferencesNotifierProvider);
    final notifier = ref.read(preferencesNotifierProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          AppTokens.s4,
          AppTokens.s2,
          AppTokens.s4,
          AppTokens.s6 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          TextField(
            decoration: const InputDecoration(
              hintText: 'Search settings',
              prefixIcon: Icon(Icons.search_rounded),
            ),
            onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
          ),
          const SizedBox(height: AppTokens.s3),

          // Live preview card
          if (_query.isEmpty) ...[
            const TmSectionHeader(
              title: 'Preview',
              padding: EdgeInsets.only(bottom: AppTokens.s2),
            ),
            TmTaskRow(
              title: 'Prepare presentation for Friday',
              isCompleted: _previewDone,
              density: prefs.taskDensity,
              dueLabel: 'Tomorrow',
              priorityLabel: 'High',
              priorityColor: tm.destructive,
              projectLabel: 'Work',
              projectColor: cs.primary,
              onToggle: () => setState(() => _previewDone = !_previewDone),
            ),
            const SizedBox(height: AppTokens.s4),
          ],

          // Appearance
          if (_matches('appearance theme accent density light dark design gallery')) ...[
            const TmSectionHeader(
              title: 'Appearance',
              padding: EdgeInsets.only(bottom: AppTokens.s2),
            ),
            TmCard(
              padding: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(AppTokens.s3),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Theme', style: tt.titleMedium),
                        const SizedBox(height: AppTokens.s2),
                        TmSegmented<ThemeMode>(
                          scrollable: false,
                          selected: prefs.themeMode,
                          onChanged: notifier.setThemeMode,
                          items: const [
                            TmSegmentItem(
                                value: ThemeMode.light, label: 'Light'),
                            TmSegmentItem(value: ThemeMode.dark, label: 'Dark'),
                            TmSegmentItem(
                                value: ThemeMode.system, label: 'System'),
                          ],
                        ),
                        const SizedBox(height: AppTokens.s4),
                        Text('Accent', style: tt.titleMedium),
                        const SizedBox(height: AppTokens.s2),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: AppAccent.values.map((accent) {
                            final isSelected = prefs.accentTheme == accent;
                            final swatch = accent.swatch(dark: tm.isDark);
                            final onSwatch = tm.isDark
                                ? AppTokens.accents[accent]!.$2.onPrimary
                                : AppTokens.accents[accent]!.$1.onPrimary;
                            return GestureDetector(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                notifier.setAccentTheme(accent);
                              },
                              child: Semantics(
                                button: true,
                                selected: isSelected,
                                label: accent.displayName,
                                child: SizedBox(
                                  width: AppTokens.minTouch,
                                  height: AppTokens.minTouch,
                                  child: Center(
                                    child: Container(
                                      width: 36,
                                      height: 36,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: swatch,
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
                                              color: onSwatch,
                                            )
                                          : null,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                  const Divider(),
                  TmListRow(
                    title: 'Task density',
                    subtitle: _densityLabel(prefs.taskDensity),
                    leading: Icon(Icons.view_headline_rounded,
                        size: 20, color: tm.mutedFg),
                    showChevron: true,
                    onTap: () => _pickDensity(prefs.taskDensity, notifier),
                  ),
                  if (kDebugMode) ...[
                    const Divider(),
                    TmListRow(
                      title: 'Design gallery',
                      subtitle: 'Component & theme preview',
                      leading: Icon(Icons.palette_outlined,
                          size: 20, color: tm.mutedFg),
                      showChevron: true,
                      onTap: () => context.push('/design-gallery'),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppTokens.s4),
          ],

          // Home
          if (_matches('home start screen widgets')) ...[
            const TmSectionHeader(
              title: 'Home',
              padding: EdgeInsets.only(bottom: AppTokens.s2),
            ),
            TmCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  TmListRow(
                    title: 'Start screen',
                    subtitle: _landingLabel(prefs.defaultLandingPage),
                    leading: Icon(Icons.home_outlined,
                        size: 20, color: tm.mutedFg),
                    showChevron: true,
                    onTap: () => _pickLanding(prefs.defaultLandingPage, notifier),
                  ),
                  const Divider(),
                  TmListRow(
                    title: 'Home screen widgets',
                    subtitle: '9 widgets, Quick Add, Focus & OEM help',
                    leading: Icon(Icons.widgets_outlined,
                        size: 20, color: tm.mutedFg),
                    showChevron: true,
                    onTap: () => context.push('/settings/widgets'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTokens.s4),
          ],

          // Focus
          if (_matches('focus timer voice coach sound')) ...[
            const TmSectionHeader(
              title: 'Focus',
              padding: EdgeInsets.only(bottom: AppTokens.s2),
            ),
            TmCard(
              padding: EdgeInsets.zero,
              child: TmListRow(
                title: 'Voice coach',
                subtitle: 'Personas, milestone speech alerts, volume',
                leading: Icon(Icons.record_voice_over_outlined,
                    size: 20, color: tm.mutedFg),
                showChevron: true,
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
          ],

          // Tasks
          if (_matches('tasks show completed today')) ...[
            const TmSectionHeader(
              title: 'Tasks',
              padding: EdgeInsets.only(bottom: AppTokens.s2),
            ),
            TmCard(
              padding: EdgeInsets.zero,
              child: TmListRow(
                title: 'Show completed in Today',
                subtitle: prefs.showCompletedInToday ? 'On' : 'Off',
                leading: Icon(Icons.check_circle_outline_rounded,
                    size: 20, color: tm.mutedFg),
                trailing: Switch(
                  value: prefs.showCompletedInToday,
                  onChanged: notifier.setShowCompletedInToday,
                ),
                onTap: () => notifier
                    .setShowCompletedInToday(!prefs.showCompletedInToday),
              ),
            ),
            const SizedBox(height: AppTokens.s4),
          ],

          // Notifications
          if (_matches('notifications daily reminder plan your day')) ...[
            const TmSectionHeader(
              title: 'Notifications',
              padding: EdgeInsets.only(bottom: AppTokens.s2),
            ),
            TmCard(
              padding: EdgeInsets.zero,
              child: TmListRow(
                title: 'Daily reminder',
                subtitle: prefs.dailyReminderEnabled
                    ? 'Plan your day at ${_formatMinutes(prefs.dailyReminderMinutes)}'
                    : 'Off · Plan your day',
                leading: Icon(Icons.notifications_outlined,
                    size: 20, color: tm.mutedFg),
                trailing: Switch(
                  value: prefs.dailyReminderEnabled,
                  onChanged: (v) => _toggleDailyReminder(v, prefs, notifier),
                ),
                onTap: () async {
                  if (prefs.dailyReminderEnabled) {
                    await _pickReminderTime(prefs, notifier);
                  } else {
                    await _toggleDailyReminder(true, prefs, notifier);
                  }
                },
              ),
            ),
            const SizedBox(height: AppTokens.s4),
          ],

          // Data
          if (_matches('data backup restore export json csv')) ...[
            const TmSectionHeader(
              title: 'Data',
              padding: EdgeInsets.only(bottom: AppTokens.s2),
            ),
            TmCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  TmListRow(
                    title: 'Backup (JSON)',
                    subtitle: 'Copy or share full JSON backup',
                    leading: Icon(Icons.download_outlined,
                        size: 20, color: tm.mutedFg),
                    trailing: IconButton(
                      icon: Icon(Icons.share_outlined,
                          size: 20, color: tm.mutedFg),
                      tooltip: 'Share backup JSON',
                      onPressed: () async {
                        final svc = ref.read(dataTransferServiceProvider);
                        final json = await svc.exportToJson();
                        final shared = await EcosystemService.shareText(
                          json,
                          subject: 'TaskMitra Backup',
                        );
                        if (!shared && context.mounted) {
                          await Clipboard.setData(ClipboardData(text: json));
                          if (context.mounted) {
                            showTmSnack(context, 'Backup copied to clipboard');
                          }
                        }
                      },
                    ),
                    onTap: () async {
                      final svc = ref.read(dataTransferServiceProvider);
                      final json = await svc.exportToJson();
                      await Clipboard.setData(ClipboardData(text: json));
                      if (context.mounted) {
                        showTmSnack(context, 'Backup copied to clipboard');
                      }
                    },
                  ),
                  const Divider(),
                  TmListRow(
                    title: 'Restore (JSON)',
                    subtitle: 'Import from pasted JSON backup',
                    leading: Icon(Icons.upload_outlined,
                        size: 20, color: tm.mutedFg),
                    onTap: () => _openRestoreSheet(),
                  ),
                  const Divider(),
                  TmListRow(
                    title: 'Export CSV',
                    subtitle: 'Copy or share tasks as CSV',
                    leading: Icon(Icons.table_chart_outlined,
                        size: 20, color: tm.mutedFg),
                    trailing: IconButton(
                      icon: Icon(Icons.share_outlined,
                          size: 20, color: tm.mutedFg),
                      tooltip: 'Share CSV',
                      onPressed: () async {
                        final svc = ref.read(dataTransferServiceProvider);
                        final csv = await svc.exportToCsv();
                        final shared = await EcosystemService.shareText(
                          csv,
                          subject: 'TaskMitra Tasks CSV',
                        );
                        if (!shared && context.mounted) {
                          await Clipboard.setData(ClipboardData(text: csv));
                          if (context.mounted) {
                            showTmSnack(context, 'CSV copied to clipboard');
                          }
                        }
                      },
                    ),
                    onTap: () async {
                      final svc = ref.read(dataTransferServiceProvider);
                      final csv = await svc.exportToCsv();
                      await Clipboard.setData(ClipboardData(text: csv));
                      if (context.mounted) {
                        showTmSnack(context, 'CSV copied to clipboard');
                      }
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTokens.s4),
          ],

          // About
          if (_matches('about version privacy feedback our apps share rate samyukt mitra intelligence')) ...[
            const TmSectionHeader(
              title: 'About',
              padding: EdgeInsets.only(bottom: AppTokens.s2),
            ),
            TmCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  FutureBuilder<AppMetadata>(
                    future: EcosystemService.getAppMetadata(),
                    builder: (context, snap) {
                      final meta = snap.data ?? EcosystemService.fallbackMetadata;
                      return TmListRow(
                        title: meta.appName,
                        subtitle: meta.formattedVersion,
                        leading: Icon(Icons.info_outline_rounded,
                            size: 20, color: tm.mutedFg),
                      );
                    },
                  ),
                  const Divider(),
                  TmListRow(
                    title: 'Our apps',
                    subtitle: 'More apps by Samyukt',
                    leading: Icon(Icons.apps_rounded,
                        size: 20, color: tm.mutedFg),
                    showChevron: true,
                    onTap: () => context.push('/settings/our-apps'),
                  ),
                  const Divider(),
                  TmListRow(
                    title: 'Share this app',
                    subtitle: 'Send a link to friends',
                    leading: Icon(Icons.share_outlined,
                        size: 20, color: tm.mutedFg),
                    showChevron: true,
                    onTap: () => EcosystemService.shareApp(),
                  ),
                  const Divider(),
                  TmListRow(
                    title: 'Rate now',
                    subtitle: 'Open Google Play listing',
                    leading: Icon(Icons.star_outline_rounded,
                        size: 20, color: tm.mutedFg),
                    showChevron: true,
                    onTap: () => PlayStoreService.openRateNow(),
                  ),
                  const Divider(),
                  TmListRow(
                    title: 'Privacy',
                    subtitle: 'Local-first storage; optional network for app catalog',
                    leading: Icon(Icons.lock_outline_rounded,
                        size: 20, color: tm.mutedFg),
                    showChevron: true,
                    onTap: () =>
                        EcosystemService.openUrl('https://samyukt.pro/privacy'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTokens.s4),
            Center(
              child: InkWell(
                onTap: () => EcosystemService.openUrl('https://samyukt.pro'),
                borderRadius: BorderRadius.circular(AppTokens.rSm),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTokens.s3,
                    vertical: AppTokens.s3,
                  ),
                  child: Text(
                    'Made with care by Samyukt',
                    style: tt.bodySmall?.copyWith(
                      color: tm.mutedFg,
                      decoration: TextDecoration.underline,
                      decorationColor: tm.mutedFg,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _formatMinutes(int totalMinutes) {
    final h = (totalMinutes ~/ 60) % 24;
    final m = totalMinutes % 60;
    final tod = TimeOfDay(hour: h, minute: m);
    return tod.format(context);
  }

  Future<void> _toggleDailyReminder(
    bool enable,
    dynamic prefs,
    PreferencesNotifier notifier,
  ) async {
    final notif = ref.read(notificationServiceProvider);
    if (enable) {
      final granted = await notif.requestPermissions();
      if (!granted) {
        if (mounted) {
          showTmSnack(context, 'Notification permission is required.');
        }
        return;
      }
      await notifier.setDailyReminder(enabled: true);
      final now = DateTime.now();
      final h = (prefs.dailyReminderMinutes as int) ~/ 60;
      final m = (prefs.dailyReminderMinutes as int) % 60;
      var next = DateTime(now.year, now.month, now.day, h, m);
      if (next.isBefore(now)) next = next.add(const Duration(days: 1));
      await notif.scheduleReminder(
        taskId: 'daily_plan',
        taskTitle: 'Plan your day',
        scheduledTime: next,
      );
    } else {
      await notifier.setDailyReminder(enabled: false);
      await notif.cancelTaskReminders('daily_plan');
    }
  }

  Future<void> _pickReminderTime(
    dynamic prefs,
    PreferencesNotifier notifier,
  ) async {
    final currentMin = prefs.dailyReminderMinutes as int;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: currentMin ~/ 60, minute: currentMin % 60),
    );
    if (picked == null) return;
    final minutes = picked.hour * 60 + picked.minute;
    await notifier.setDailyReminder(enabled: true, minutes: minutes);
    if (mounted) {
      await _toggleDailyReminder(true, ref.read(preferencesNotifierProvider), notifier);
    }
  }

  void _pickDensity(TaskDensity current, PreferencesNotifier notifier) {
    showTmSheet<void>(
      context: context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final d in TaskDensity.values)
            TmListRow(
              title: _densityLabel(d),
              trailing: current == d
                  ? Icon(Icons.check_rounded, color: context.cs.primary)
                  : null,
              onTap: () {
                notifier.setTaskDensity(d);
                Navigator.of(ctx).pop();
              },
            ),
        ],
      ),
    );
  }

  void _pickLanding(int current, PreferencesNotifier notifier) {
    showTmSheet<void>(
      context: context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final idx in [0, 2, 1, 3])
            TmListRow(
              title: _landingLabel(idx),
              trailing: current == idx
                  ? Icon(Icons.check_rounded, color: context.cs.primary)
                  : null,
              onTap: () {
                notifier.setDefaultLandingPage(idx);
                Navigator.of(ctx).pop();
              },
            ),
        ],
      ),
    );
  }

  Future<void> _openRestoreSheet() async {
    final controller = TextEditingController();
    var replaceExisting = true;
    try {
      await showTmSheet<void>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setSheetState) => Padding(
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
                Text('Restore backup', style: context.tt.headlineMedium),
                const SizedBox(height: AppTokens.s2),
                TextField(
                  controller: controller,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    hintText: 'Paste JSON backup here',
                  ),
                ),
                const SizedBox(height: AppTokens.s2),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Replace existing data'),
                  subtitle: const Text(
                    'Restore exact snapshot from backup',
                  ),
                  value: replaceExisting,
                  onChanged: (v) => setSheetState(() => replaceExisting = v),
                ),
                const SizedBox(height: AppTokens.s2),
                TmButton(
                  label: 'Restore',
                  fullWidth: true,
                  onPressed: () async {
                    final raw = controller.text.trim();
                    if (raw.isEmpty) return;
                    try {
                      final svc = ref.read(dataTransferServiceProvider);
                      final count = await svc.importFromJson(
                        raw,
                        overwrite: replaceExisting,
                      );
                      ref
                          .read(widgetSyncServiceProvider)
                          .markDatabaseTablesUpdated();
                      if (ctx.mounted) Navigator.of(ctx).pop();
                      if (mounted) {
                        showTmSnack(context, 'Restored $count items');
                      }
                    } catch (_) {
                      if (mounted) {
                        showTmSnack(context, 'Invalid backup file.');
                      }
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      );
    } finally {
      controller.dispose();
    }
  }
}
