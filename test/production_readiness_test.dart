import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit_todo/app/app.dart';
import 'package:orbit_todo/app/routes.dart';
import 'package:orbit_todo/core/theme/app_theme.dart';
import 'package:orbit_todo/core/theme/app_tokens.dart';
import 'package:orbit_todo/data/local/database.dart';
import 'package:orbit_todo/features/matrix/presentation/screens/matrix_screen.dart';
import 'package:orbit_todo/features/onboarding/presentation/screens/onboarding_screen.dart';
import 'package:orbit_todo/features/pomodoro/presentation/screens/pomodoro_screen.dart';
import 'package:orbit_todo/features/settings/application/preferences_provider.dart';
import 'package:orbit_todo/features/settings/domain/user_preferences.dart';
import 'package:orbit_todo/features/tasks/application/tasks_provider.dart';
import 'package:orbit_todo/features/tasks/presentation/widgets/task_quick_add.dart';
import 'package:orbit_todo/features/today/presentation/screens/today_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('landingRouteForIndex maps all indices safely', () {
    expect(landingRouteForIndex(0), '/inbox');
    expect(landingRouteForIndex(1), '/pomodoro');
    expect(landingRouteForIndex(2), '/matrix');
    expect(landingRouteForIndex(3), '/projects');
    expect(landingRouteForIndex(99), '/inbox');
  });

  test('UserPrefs defaults to Sky blue brand accent', () {
    const prefs = UserPrefs();
    expect(prefs.accentTheme, AppAccent.skyblue);
    expect(prefs.dailyReminderEnabled, isFalse);
  });

  testWidgets('OrbitTodoApp shows OnboardingScreen on first run',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          appDatabaseProvider.overrideWithValue(db),
        ],
        child: const OrbitTodoApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);
    expect(find.textContaining('Try it:'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 200));
  });

  testWidgets('OrbitTodoApp respects defaultLandingPage after first run',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'first_run_complete': true,
      'default_landing_page': 1,
    });
    final prefs = await SharedPreferences.getInstance();
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          appDatabaseProvider.overrideWithValue(db),
        ],
        child: const OrbitTodoApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(PomodoroScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 200));
  });

  testWidgets('TodayScreen inline search works without broken /search route',
      (tester) async {
    SharedPreferences.setMockInitialValues({'first_run_complete': true});
    final prefs = await SharedPreferences.getInstance();
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          appDatabaseProvider.overrideWithValue(db),
        ],
        child: const MaterialApp(home: TodayScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Destination Not Found'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 200));
  });

  testWidgets(
      'MatrixScreen and TaskQuickAddSheet render cleanly at 2.0 text scale in light and dark',
      (tester) async {
    SharedPreferences.setMockInitialValues({'first_run_complete': true});
    final prefs = await SharedPreferences.getInstance();
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    for (final dark in [false, true]) {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            appDatabaseProvider.overrideWithValue(db),
          ],
          child: MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 780),
              textScaler: TextScaler.linear(2.0),
            ),
            child: MaterialApp(
              theme: buildTheme(dark: dark, accent: AppAccent.skyblue),
              home: const MatrixScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Delegate'), findsWidgets);
    }

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          appDatabaseProvider.overrideWithValue(db),
        ],
        child: MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 780),
            textScaler: TextScaler.linear(2.0),
          ),
          child: MaterialApp(
            theme: buildTheme(dark: true, accent: AppAccent.skyblue),
            home: const Scaffold(body: TaskQuickAddSheet()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Add task'), findsOneWidget);
    expect(find.text('Add another'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 200));
  });
}
