import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../ui/ui.dart';
import '../../domain/widget_configuration.dart';
import '../../domain/widget_snapshot_model.dart';
import '../../application/widget_snapshot_service.dart';
import '../../application/widget_sync_service.dart';
import '../widgets/widget_preview_card.dart';

/// Dedicated configuration screen for Orbit Todo home-screen widgets (PRD Section 8).
class WidgetConfigurationScreen extends ConsumerStatefulWidget {
  const WidgetConfigurationScreen({super.key});

  @override
  ConsumerState<WidgetConfigurationScreen> createState() => _WidgetConfigurationScreenState();
}

class _WidgetConfigurationScreenState extends ConsumerState<WidgetConfigurationScreen> {
  WidgetConfig _config = const WidgetConfig(widgetId: 'primary');
  final WidgetSnapshotData _sampleSnapshot = WidgetSnapshotData(
    timestamp: DateTime.now().toIso8601String(),
    widgetType: 'today',
    totalCount: 4,
    overdueCount: 1,
    items: const [
      WidgetTaskItem(id: '1', title: 'Review Product PRD & Widget Specs', isOverdue: true),
      WidgetTaskItem(id: '2', title: 'Finalize core app design system'),
      WidgetTaskItem(id: '3', title: 'Test Android Glance & WidgetKit parity'),
      WidgetTaskItem(id: '4', title: 'Submit release build to QA'),
    ],
    focusTask: const WidgetTaskItem(id: '1', title: 'Review Product PRD & Widget Specs', isOverdue: true),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Home Screen Widgets'),
        actions: [
          IconButton(
            icon: const Icon(Icons.bug_report_outlined),
            tooltip: 'Diagnostics & Debug',
            onPressed: () => context.push('/settings/widget-diagnostics'),
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          AppConstants.space4,
          AppConstants.space4,
          AppConstants.space4,
          AppConstants.space6 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          Text(
            'LIVE WIDGET PREVIEW',
            style: theme.textTheme.labelSmall?.copyWith(
              color: colorScheme.primary,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: AppConstants.space3),

          // Widget Preview Carousels
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                WidgetPreviewCard(
                  widgetType: 'today',
                  size: 'medium',
                  snapshot: _sampleSnapshot,
                  config: _config,
                ),
                const SizedBox(width: AppConstants.space3),
                WidgetPreviewCard(
                  widgetType: 'focus',
                  size: 'small',
                  snapshot: _sampleSnapshot,
                  config: _config,
                ),
                const SizedBox(width: AppConstants.space3),
                WidgetPreviewCard(
                  widgetType: 'quick_add',
                  size: 'small',
                  snapshot: _sampleSnapshot,
                  config: _config,
                ),
              ],
            ),
          ),

          const SizedBox(height: AppConstants.space6),
          const Divider(),
          const SizedBox(height: AppConstants.space3),

          Text(
            'WIDGET CONFIGURATION',
            style: theme.textTheme.labelSmall?.copyWith(
              color: colorScheme.primary,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: AppConstants.space3),

          SwitchListTile(
            title: const Text('Widget Title Visibility'),
            subtitle: const Text('Show "Today", "Inbox", or "Focus" header'),
            value: _config.titleVisible,
            onChanged: (val) {
              setState(() {
                _config = _config.copyWith(titleVisible: val);
              });
            },
          ),

          SwitchListTile(
            title: const Text('Include Overdue Tasks'),
            subtitle: const Text('Group overdue tasks in Today widgets'),
            value: _config.showOverdue,
            onChanged: (val) {
              setState(() {
                _config = _config.copyWith(showOverdue: val);
              });
            },
          ),

          ListTile(
            title: const Text('Focus Task Source'),
            subtitle: Text(_config.focusSourceMode == 'auto'
                ? 'Automatic (Top Today task)'
                : 'Pinned Task'),
            trailing: DropdownButton<String>(
              value: _config.focusSourceMode,
              onChanged: (val) {
                if (val != null) {
                  setState(() {
                    _config = _config.copyWith(focusSourceMode: val);
                  });
                }
              },
              items: const [
                DropdownMenuItem(value: 'auto', child: Text('Automatic')),
                DropdownMenuItem(value: 'pinned', child: Text('Pinned')),
              ],
            ),
          ),

          const SizedBox(height: AppConstants.space6),

          TmButton(
            label: 'Rebuild & Sync Widgets Now',
            icon: Icons.refresh_rounded,
            fullWidth: true,
            onPressed: () async {
              await ref.read(widgetSyncServiceProvider).notifyWidgetsDataChanged();
              await ref.read(widgetSnapshotServiceProvider).rebuildAllSnapshots();
              if (context.mounted) {
                showTmSnack(context, 'All home screen widgets refreshed!');
              }
            },
          ),

          const SizedBox(height: AppConstants.space3),

          TmButton(
            label: 'Open Widget Diagnostics Log',
            icon: Icons.developer_mode_rounded,
            variant: TmButtonVariant.secondary,
            fullWidth: true,
            onPressed: () => context.push('/settings/widget-diagnostics'),
          ),

          const SizedBox(height: AppConstants.space6),
          const Divider(),
          const SizedBox(height: AppConstants.space3),

          Text(
            'WIDGET HELP & RELIABILITY',
            style: theme.textTheme.labelSmall?.copyWith(
              color: colorScheme.primary,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: AppConstants.space3),

          const _HelpCard(
            title: 'How to add & customize widgets',
            body:
                '1. Long-press an empty area on your home screen and tap Widgets.\n'
                '2. Scroll to TaskMitra and drag any of the 9 widgets (Quick Add, Today, Inbox, Focus, Priorities, Next Task, Project List, Upcoming, Progress).\n'
                '3. Long-press a placed widget to resize it or tap its settings icon to change theme, Material You, opacity, density, or project.',
          ),
          const SizedBox(height: AppConstants.space3),
          const _HelpCard(
            title: 'Xiaomi / HyperOS / MIUI',
            body:
                '• Settings → Apps → Manage apps → TaskMitra → Enable Autostart.\n'
                '• Battery saver → Choose "No restrictions".\n'
                '• In Recents, long-press TaskMitra and tap the Lock icon so the system does not kill background widget updates.',
          ),
          const SizedBox(height: AppConstants.space3),
          const _HelpCard(
            title: 'Vivo / OriginOS / FuntouchOS',
            body:
                '• iManager → App manager → Autostart → Enable TaskMitra.\n'
                '• Settings → Battery → Background power consumption management → TaskMitra → High background power usage.',
          ),
          const SizedBox(height: AppConstants.space3),
          const _HelpCard(
            title: 'Realme / Oppo (ColorOS) & Samsung (One UI)',
            body:
                '• Realme/Oppo: App Info → Battery usage → Allow background activity & Allow auto-launch.\n'
                '• Samsung: App Info → Battery → Unrestricted (remove TaskMitra from Sleeping apps).',
          ),
          const SizedBox(height: AppConstants.space4),
          TmButton(
            label: 'Open TaskMitra App & Battery Settings',
            icon: Icons.settings_applications_outlined,
            variant: TmButtonVariant.secondary,
            fullWidth: true,
            onPressed: () => ref.read(widgetSyncServiceProvider).openAppSettings(),
          ),
        ],
      ),
    );
  }
}

class _HelpCard extends StatelessWidget {
  const _HelpCard({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppConstants.space4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: AppConstants.space2),
            Text(body, style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
