import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../features/settings/application/preferences_provider.dart';
import '../../features/tasks/application/tasks_provider.dart';
import '../../features/widgets/application/widget_snapshot_service.dart';
import '../../features/widgets/application/widget_sync_service.dart';
import '../../l10n/app_localizations.dart';
import 'routes.dart';

/// Root MaterialApp for TaskMitra.
/// Uses granular Riverpod selectors so theme rebuilds only when
/// themeMode, accentTheme, or fontStyle actually change.
class OrbitTodoApp extends ConsumerStatefulWidget {
  const OrbitTodoApp({super.key});

  @override
  ConsumerState<OrbitTodoApp> createState() => _OrbitTodoAppState();
}

class _OrbitTodoAppState extends ConsumerState<OrbitTodoApp>
    with WidgetsBindingObserver {
  Timer? _widgetSyncDebounce;
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    final prefs = ref.read(preferencesNotifierProvider);
    final initialRoute = prefs.firstRunComplete
        ? landingRouteForIndex(prefs.defaultLandingPage)
        : '/onboarding';
    _router = createRouter(initialLocation: initialRoute);
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(() {
      if (mounted) {
        ref.read(widgetSyncServiceProvider).startListening();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _widgetSyncDebounce?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Refresh Drift streams in case a widget mutated orbit_todo.db while backgrounded
      ref.read(widgetSyncServiceProvider).markDatabaseTablesUpdated();
    }
  }

  void _scheduleWidgetSync() {
    _widgetSyncDebounce?.cancel();
    _widgetSyncDebounce = Timer(const Duration(milliseconds: 150), () {
      if (mounted) {
        ref.read(widgetSyncServiceProvider).notifyWidgetsDataChanged();
        ref.read(widgetSnapshotServiceProvider).rebuildAllSnapshots();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(
      preferencesNotifierProvider.select((p) => p.themeMode),
    );
    final accentTheme = ref.watch(
      preferencesNotifierProvider.select((p) => p.accentTheme),
    );

    // Debounced auto-sync for home screen widgets on database & theme/accent changes
    ref.listen(allActiveTasksProvider, (_, _) {
      _scheduleWidgetSync();
    });
    ref.listen(preferencesNotifierProvider, (_, _) {
      _scheduleWidgetSync();
    });

    return MaterialApp.router(
      title: 'TaskMitra',
      debugShowCheckedModeBanner: false,
      routerConfig: _router,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      themeMode: themeMode,
      theme: buildTheme(dark: false, accent: accentTheme),
      darkTheme: buildTheme(dark: true, accent: accentTheme),
      // Global scroll behavior (more natural physics on all platforms)
      scrollBehavior: const _OrbitScrollBehavior(),
    );
  }
}

/// Custom scroll behavior: bouncing physics on iOS, clamping on Android.
/// Removes the glow effect on Android for a cleaner look.
class _OrbitScrollBehavior extends ScrollBehavior {
  const _OrbitScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    switch (getPlatform(context)) {
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
        return const BouncingScrollPhysics();
      default:
        return const ClampingScrollPhysics();
    }
  }

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child; // Suppress glow effect
  }
}
