import 'dart:async';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../../data/local/database.dart';
import '../../settings/application/preferences_provider.dart';
import '../../tasks/application/tasks_provider.dart';
import '../../widgets/application/widget_sync_service.dart';
import 'focus_audio_service.dart';

enum FocusKind {
  focus('Focus', 25 * 60),
  shortBreak('Short break', 5 * 60),
  longBreak('Long break', 15 * 60),
  stopwatch('Stopwatch', 0);

  const FocusKind(this.label, this.defaultSeconds);
  final String label;
  final int defaultSeconds;
}

enum FocusStatus { idle, running, paused, finished }

@immutable
class FocusState {
  const FocusState({
    this.kind = FocusKind.focus,
    this.status = FocusStatus.idle,
    this.plannedSeconds = 25 * 60,
    this.pausedRemainingSeconds = 25 * 60,
    this.endsAtEpochMs,
    this.startedAtEpochMs,
    this.taskId,
    this.completedCycles = 0,
    this.todaySessions = 0,
    this.todayMinutes = 0,
    this.selectedSound = 'None',
    this.keepScreenOn = false,
  });

  final FocusKind kind;
  final FocusStatus status;
  final int plannedSeconds;
  final int pausedRemainingSeconds;
  final int? endsAtEpochMs;
  final int? startedAtEpochMs;
  final String? taskId;
  final int completedCycles;
  final int todaySessions;
  final int todayMinutes;
  final String selectedSound;
  final bool keepScreenOn;

  int computeDisplaySeconds(DateTime now) {
    if (kind == FocusKind.stopwatch) {
      if (status == FocusStatus.running && startedAtEpochMs != null) {
        return now
            .difference(DateTime.fromMillisecondsSinceEpoch(startedAtEpochMs!))
            .inSeconds
            .clamp(0, 86400);
      }
      return pausedRemainingSeconds;
    }

    if (status == FocusStatus.running && endsAtEpochMs != null) {
      final diff = DateTime.fromMillisecondsSinceEpoch(endsAtEpochMs!)
          .difference(now)
          .inSeconds;
      return diff.clamp(0, plannedSeconds);
    }
    return pausedRemainingSeconds;
  }

  FocusState copyWith({
    FocusKind? kind,
    FocusStatus? status,
    int? plannedSeconds,
    int? pausedRemainingSeconds,
    int? endsAtEpochMs,
    bool clearEndsAt = false,
    int? startedAtEpochMs,
    bool clearStartedAt = false,
    String? taskId,
    bool clearTaskId = false,
    int? completedCycles,
    int? todaySessions,
    int? todayMinutes,
    String? selectedSound,
    bool? keepScreenOn,
  }) {
    return FocusState(
      kind: kind ?? this.kind,
      status: status ?? this.status,
      plannedSeconds: plannedSeconds ?? this.plannedSeconds,
      pausedRemainingSeconds:
          pausedRemainingSeconds ?? this.pausedRemainingSeconds,
      endsAtEpochMs:
          clearEndsAt ? null : (endsAtEpochMs ?? this.endsAtEpochMs),
      startedAtEpochMs:
          clearStartedAt ? null : (startedAtEpochMs ?? this.startedAtEpochMs),
      taskId: clearTaskId ? null : (taskId ?? this.taskId),
      completedCycles: completedCycles ?? this.completedCycles,
      todaySessions: todaySessions ?? this.todaySessions,
      todayMinutes: todayMinutes ?? this.todayMinutes,
      selectedSound: selectedSound ?? this.selectedSound,
      keepScreenOn: keepScreenOn ?? this.keepScreenOn,
    );
  }
}

final focusControllerProvider =
    NotifierProvider<FocusController, FocusState>(FocusController.new);

class FocusController extends Notifier<FocusState> {
  static const _kKind = 'focus_kind';
  static const _kStatus = 'focus_status';
  static const _kEndsAt = 'focus_ends_at';
  static const _kStartedAt = 'focus_started_at';
  static const _kPausedRemaining = 'focus_paused_remaining';
  static const _kTaskId = 'focus_task_id';
  static const _kCycles = 'focus_cycles';
  static const _kSound = 'focus_sound';
  static const _kKeepScreenOn = 'focus_keep_screen_on';

  final ValueNotifier<int> displaySeconds = ValueNotifier<int>(25 * 60);
  Timer? _ticker;
  VoidCallback? onFinished;

  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);
  AppDatabase get _db => ref.read(appDatabaseProvider);

  @override
  FocusState build() {
    final syncSub = ref.read(widgetSyncServiceProvider).onFocusChanged.listen((_) {
      reloadFromPrefs();
    });
    ref.onDispose(() {
      syncSub.cancel();
      _ticker?.cancel();
      displaySeconds.dispose();
    });

    final loaded = _restoreState();
    displaySeconds.value = loaded.computeDisplaySeconds(DateTime.now());
    if (loaded.status == FocusStatus.running) {
      _startTicker();
    }
    Future.microtask(_loadTodayStats);
    return loaded;
  }

  Future<void> reloadFromPrefs() async {
    await _prefs.reload();
    final loaded = _restoreState();
    state = loaded.copyWith(
      todaySessions: state.todaySessions,
      todayMinutes: state.todayMinutes,
    );
    displaySeconds.value = loaded.computeDisplaySeconds(DateTime.now());
    if (loaded.status == FocusStatus.running) {
      _startTicker();
    } else {
      _ticker?.cancel();
    }
  }

  FocusState _restoreState() {
    final kindIdx = _prefs.getInt(_kKind) ?? 0;
    final kind = FocusKind.values[kindIdx.clamp(0, FocusKind.values.length - 1)];
    final statusIdx = _prefs.getInt(_kStatus) ?? 0;
    var status =
        FocusStatus.values[statusIdx.clamp(0, FocusStatus.values.length - 1)];
    final endsAt = _prefs.getInt(_kEndsAt);
    final startedAt = _prefs.getInt(_kStartedAt);
    final pausedRem =
        _prefs.getInt(_kPausedRemaining) ?? kind.defaultSeconds;
    final taskId = _prefs.getString(_kTaskId);
    final cycles = _prefs.getInt(_kCycles) ?? 0;
    final sound = _prefs.getString(_kSound) ?? 'None';
    final keepOn = _prefs.getBool(_kKeepScreenOn) ?? false;

    if (status == FocusStatus.running &&
        kind != FocusKind.stopwatch &&
        endsAt != null) {
      final remaining = DateTime.fromMillisecondsSinceEpoch(endsAt)
          .difference(DateTime.now())
          .inSeconds;
      if (remaining <= 0) {
        status = FocusStatus.finished;
      }
    }

    return FocusState(
      kind: kind,
      status: status,
      plannedSeconds: kind.defaultSeconds,
      pausedRemainingSeconds: pausedRem,
      endsAtEpochMs: endsAt,
      startedAtEpochMs: startedAt,
      taskId: taskId,
      completedCycles: cycles,
      selectedSound: sound,
      keepScreenOn: keepOn,
    );
  }

  Future<void> _loadTodayStats() async {
    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day);
    final sessions = await (_db.select(_db.focusSessions)
          ..where((s) =>
              s.completed.equals(true) &
              s.kind.equals('focus') &
              s.endedAt.isBiggerOrEqualValue(startOfDay)))
        .get();
    final totalSecs =
        sessions.fold<int>(0, (acc, s) => acc + s.plannedSeconds);
    state = state.copyWith(
      todaySessions: sessions.length,
      todayMinutes: totalSecs ~/ 60,
    );
  }

  void _persist() {
    _prefs.setInt(_kKind, state.kind.index);
    _prefs.setInt(_kStatus, state.status.index);
    _prefs.setInt(_kPausedRemaining, state.pausedRemainingSeconds);
    _prefs.setInt(_kCycles, state.completedCycles);
    _prefs.setString(_kSound, state.selectedSound);
    _prefs.setBool(_kKeepScreenOn, state.keepScreenOn);
    if (state.endsAtEpochMs != null) {
      _prefs.setInt(_kEndsAt, state.endsAtEpochMs!);
    } else {
      _prefs.remove(_kEndsAt);
    }
    if (state.startedAtEpochMs != null) {
      _prefs.setInt(_kStartedAt, state.startedAtEpochMs!);
    } else {
      _prefs.remove(_kStartedAt);
    }
    if (state.taskId != null) {
      _prefs.setString(_kTaskId, state.taskId!);
    } else {
      _prefs.remove(_kTaskId);
    }
    unawaited(ref.read(widgetSyncServiceProvider).syncFocusService());
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) {
      final now = DateTime.now();
      final secs = state.computeDisplaySeconds(now);
      if (displaySeconds.value != secs) {
        displaySeconds.value = secs;
      }
      if (state.kind != FocusKind.stopwatch &&
          state.status == FocusStatus.running &&
          secs <= 0) {
        _completeSession(now);
      }
    });
  }

  Future<void> _completeSession(DateTime now) async {
    _ticker?.cancel();
    final started = state.startedAtEpochMs != null
        ? DateTime.fromMillisecondsSinceEpoch(state.startedAtEpochMs!)
        : now.subtract(Duration(seconds: state.plannedSeconds));

    await _db.into(_db.focusSessions).insert(
          FocusSessionsCompanion.insert(
            id: const Uuid().v4(),
            taskId: Value(state.taskId),
            kind: state.kind.name,
            startedAt: started,
            endedAt: now,
            plannedSeconds: state.plannedSeconds,
            completed: const Value(true),
          ),
        );

    if (state.kind == FocusKind.focus && state.taskId != null) {
      await _db.customStatement(
        'UPDATE tasks SET focus_sessions = focus_sessions + 1 WHERE id = ?',
        [state.taskId],
      );
    }

    final nextCycles = state.kind == FocusKind.focus
        ? (state.completedCycles + 1) % 4
        : state.completedCycles;

    state = state.copyWith(
      status: FocusStatus.finished,
      pausedRemainingSeconds: 0,
      completedCycles: nextCycles,
      clearEndsAt: true,
      clearStartedAt: true,
    );
    displaySeconds.value = 0;
    _persist();
    await _loadTodayStats();
    onFinished?.call();
  }

  void selectKind(FocusKind kind) {
    _ticker?.cancel();
    state = state.copyWith(
      kind: kind,
      status: FocusStatus.idle,
      plannedSeconds: kind.defaultSeconds,
      pausedRemainingSeconds: kind.defaultSeconds,
      clearEndsAt: true,
      clearStartedAt: true,
    );
    displaySeconds.value = kind.defaultSeconds;
    _persist();
  }

  void setTaskId(String? taskId) {
    state = state.copyWith(
      taskId: taskId,
      clearTaskId: taskId == null,
    );
    _persist();
  }

  void setSound(String sound) {
    state = state.copyWith(selectedSound: sound);
    _persist();
    unawaited(FocusAudioService.instance.setSound(sound));
  }

  void setKeepScreenOn(bool value) {
    state = state.copyWith(keepScreenOn: value);
    _persist();
  }

  void startOrResume() {
    if (state.status == FocusStatus.running) return;
    final now = DateTime.now();
    if (state.selectedSound != 'None' &&
        FocusAudioService.instance.currentSound != state.selectedSound) {
      unawaited(FocusAudioService.instance.setSound(state.selectedSound));
    }

    if (state.kind == FocusKind.stopwatch) {
      final started = now.subtract(Duration(seconds: state.pausedRemainingSeconds));
      state = state.copyWith(
        status: FocusStatus.running,
        startedAtEpochMs: started.millisecondsSinceEpoch,
        clearEndsAt: true,
      );
    } else {
      final remaining = state.status == FocusStatus.finished ||
              state.pausedRemainingSeconds <= 0
          ? state.plannedSeconds
          : state.pausedRemainingSeconds;
      final endsAt = now.add(Duration(seconds: remaining));
      state = state.copyWith(
        status: FocusStatus.running,
        pausedRemainingSeconds: remaining,
        endsAtEpochMs: endsAt.millisecondsSinceEpoch,
        startedAtEpochMs:
            state.startedAtEpochMs ?? now.millisecondsSinceEpoch,
      );
    }

    displaySeconds.value = state.computeDisplaySeconds(now);
    _persist();
    _startTicker();
  }

  void pause() {
    if (state.status != FocusStatus.running) return;
    _ticker?.cancel();
    final remaining = state.computeDisplaySeconds(DateTime.now());
    state = state.copyWith(
      status: FocusStatus.paused,
      pausedRemainingSeconds: remaining,
      clearEndsAt: true,
    );
    displaySeconds.value = remaining;
    _persist();
  }

  void reset() {
    _ticker?.cancel();
    state = state.copyWith(
      status: FocusStatus.idle,
      pausedRemainingSeconds: state.plannedSeconds,
      clearEndsAt: true,
      clearStartedAt: true,
    );
    displaySeconds.value = state.plannedSeconds;
    _persist();
  }

  void skip() {
    _ticker?.cancel();
    final nextKind = switch (state.kind) {
      FocusKind.focus => state.completedCycles >= 3
          ? FocusKind.longBreak
          : FocusKind.shortBreak,
      FocusKind.shortBreak || FocusKind.longBreak => FocusKind.focus,
      FocusKind.stopwatch => FocusKind.focus,
    };
    selectKind(nextKind);
  }
}
