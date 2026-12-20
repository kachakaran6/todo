import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit_todo/app/app.dart';
import 'package:orbit_todo/app/routes.dart';
import 'package:orbit_todo/data/local/database.dart';
import 'package:orbit_todo/features/onboarding/presentation/screens/onboarding_screen.dart';
import 'package:orbit_todo/features/pomodoro/presentation/screens/pomodoro_screen.dart';
import 'package:orbit_todo/features/settings/application/preferences_provider.dart';
import 'package:orbit_todo/features/tasks/application/tasks_provider.dart';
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
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 200));
  });

  testWidgets('OrbitTodoApp respects defaultLandingPage after first run',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'first_run_complete': true,
      'default_landing_page': 1, // Focus / Pomodoro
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
}
