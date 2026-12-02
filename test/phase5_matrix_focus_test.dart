import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit_todo/core/theme/app_theme.dart';
import 'package:orbit_todo/core/theme/app_tokens.dart';
import 'package:orbit_todo/data/local/database.dart';
import 'package:orbit_todo/features/matrix/domain/matrix_classifier.dart';
import 'package:orbit_todo/features/matrix/presentation/screens/matrix_screen.dart';
import 'package:orbit_todo/features/pomodoro/application/focus_controller.dart';
import 'package:orbit_todo/features/pomodoro/presentation/screens/pomodoro_screen.dart';
import 'package:orbit_todo/features/projects/presentation/screens/projects_screen.dart';
import 'package:orbit_todo/features/settings/application/preferences_provider.dart';
import 'package:orbit_todo/features/settings/presentation/screens/settings_screen.dart';
import 'package:orbit_todo/features/tasks/application/tasks_provider.dart';
import 'package:orbit_todo/features/tasks/domain/task_entity.dart';
import 'package:shared_preferences/shared_preferences.dart';

TaskEntity _makeTask({
  required String id,
  String title = 'Task',
  int priority = 0,
  DateTime? dueDate,
  bool isCompleted = false,
  DateTime? completedAt,
  bool? urgentOverride,
  bool? importantOverride,
}) {
  final now = DateTime(2026, 12, 2, 10, 0);
  return TaskEntity(
    task: Task(
      id: id,
      title: title,
      isCompleted: isCompleted,
      completedAt: completedAt,
      dueDate: dueDate,
      priority: priority,
      sortOrder: 0,
      focusSessions: 0,
      urgentOverride: urgentOverride,
      importantOverride: importantOverride,
      isArchived: false,
      isDeleted: false,
      createdAt: now,
      updatedAt: now,
    ),
  );
}

void main() {
  final refNow = DateTime(2026, 12, 2, 10, 0);

  group('Matrix classifier', () {
    test('classifies smart sort and overrides accurately', () {
      final overdueHigh = _makeTask(
        id: '1',
        priority: 3,
        dueDate: DateTime(2026, 12, 1),
      );
      final todayNone = _makeTask(
        id: '2',
        priority: 0,
        dueDate: DateTime(2026, 12, 2),
      );
      final futureHigh = _makeTask(
        id: '3',
        priority: 3,
        dueDate: DateTime(2026, 12, 10),
      );
      final plain = _makeTask(id: '4', priority: 0);
      final overridden = _makeTask(
        id: '5',
        priority: 0,
        urgentOverride: true,
        importantOverride: true,
      );

      expect(classifyTask(overdueHigh, now: refNow), MatrixBucket.doFirst);
      expect(classifyTask(todayNone, now: refNow), MatrixBucket.delegate);
      expect(classifyTask(futureHigh, now: refNow), MatrixBucket.schedule);
      expect(classifyTask(plain, now: refNow), MatrixBucket.someday);
      expect(classifyTask(overridden, now: refNow), MatrixBucket.doFirst);

      // With smartSort off, dueToday does not force urgency
      expect(
        classifyTask(todayNone, smartSort: false, now: refNow),
        MatrixBucket.someday,
      );
    });

    test('never mixes open and doneToday counts', () {
      final snap = buildMatrixSnapshot([
        _makeTask(id: '1'),
        _makeTask(id: '2'),
        _makeTask(id: '3', isCompleted: true, completedAt: refNow),
      ], now: refNow);

      expect(snap.openCount, 2);
      expect(snap.doneTodayCount, 1);
      expect(snap.someday, hasLength(2));
    });
  });

  group('FocusController state machine', () {
    late AppDatabase db;
    late SharedPreferences prefs;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      db = AppDatabase(NativeDatabase.memory());
    });

    tearDown(() async => db.close());

    test('transitions idle -> running -> paused -> idle with endsAt', () {
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          appDatabaseProvider.overrideWithValue(db),
        ],
      );
      addTearDown(container.dispose);

      final ctrl = container.read(focusControllerProvider.notifier);
      expect(container.read(focusControllerProvider).status, FocusStatus.idle);

      ctrl.startOrResume();
      final running = container.read(focusControllerProvider);
      expect(running.status, FocusStatus.running);
      expect(running.endsAtEpochMs, isNotNull);

      ctrl.pause();
      final paused = container.read(focusControllerProvider);
      expect(paused.status, FocusStatus.paused);
      expect(paused.endsAtEpochMs, isNull);

      ctrl.reset();
      expect(container.read(focusControllerProvider).status, FocusStatus.idle);
      expect(ctrl.displaySeconds.value, FocusKind.focus.defaultSeconds);
    });
  });

  group('Phase 5 screens render at 320px and 2.0 text scale', () {
    late AppDatabase db;
    late SharedPreferences prefs;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      db = AppDatabase(NativeDatabase.memory());
    });

    tearDown(() async => db.close());

    Widget wrap320(Widget child) {
      return ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          appDatabaseProvider.overrideWithValue(db),
        ],
        child: MaterialApp(
          theme: buildTheme(dark: false, accent: AppAccent.pink),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(2.0),
            ),
            child: child,
          ),
        ),
      );
    }

    for (final (name, widget) in [
      ('MatrixScreen', const MatrixScreen()),
      ('PomodoroScreen', const PomodoroScreen()),
      ('ProjectsScreen', const ProjectsScreen()),
      ('SettingsScreen', const SettingsScreen()),
    ]) {
      testWidgets('$name renders without error', (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(wrap320(widget));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
      });
    }
  });
}
