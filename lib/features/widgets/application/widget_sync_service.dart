import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/local/database.dart';
import '../../tasks/application/tasks_provider.dart';

/// Two-way sync bridge between Flutter (Drift) and native Android widgets.
class WidgetSyncService {
  WidgetSyncService(this._db);

  final AppDatabase _db;

  static const _methodChannel = MethodChannel('com.taskmitra.application/widget_sync');
  static const _eventChannel = EventChannel('com.taskmitra.application/widget_sync_events');

  StreamSubscription<dynamic>? _eventSub;
  final StreamController<void> _focusChangedController = StreamController<void>.broadcast();

  Stream<void> get onFocusChanged => _focusChangedController.stream;

  /// Starts listening for native widget mutations so Drift streams refresh in < 1s.
  void startListening() {
    if (_eventSub != null || kIsWeb) return;
    _eventSub = _eventChannel.receiveBroadcastStream().listen(
      (event) {
        if (event is Map && event['type'] == 'focus_changed') {
          _focusChangedController.add(null);
        }
        markDatabaseTablesUpdated();
      },
      onError: (_) {},
    );
  }

  void dispose() {
    _eventSub?.cancel();
    _eventSub = null;
    _focusChangedController.close();
  }

  /// Marks Drift tables updated so all active watch*() streams re-query orbit_todo.db.
  void markDatabaseTablesUpdated() {
    _db.markTablesUpdated({_db.tasks, _db.projects, _db.focusSessions});
  }

  /// Notifies Android AppWidgetProviders immediately after any app mutation or theme change.
  Future<void> notifyWidgetsDataChanged() async {
    if (kIsWeb) return;
    try {
      await _methodChannel.invokeMethod('notifyDataChanged');
    } catch (_) {}
  }

  /// Syncs the native FocusTimerService notification and Focus widgets with Flutter state.
  Future<void> syncFocusService() async {
    if (kIsWeb) return;
    try {
      await _methodChannel.invokeMethod('syncFocusService');
    } catch (_) {}
  }

  /// Opens Android App Info / Battery settings so users can enable Autostart / Unrestricted battery.
  Future<void> openAppSettings() async {
    if (kIsWeb) return;
    try {
      await _methodChannel.invokeMethod('openAppSettings');
    } catch (_) {}
  }
}

final widgetSyncServiceProvider = Provider<WidgetSyncService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final service = WidgetSyncService(db);
  ref.onDispose(service.dispose);
  return service;
});
