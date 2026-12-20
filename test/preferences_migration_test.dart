import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orbit_todo/core/theme/app_tokens.dart';
import 'package:orbit_todo/features/settings/data/preferences_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('PreferencesRepository accent & theme migration', () {
    test('migrates legacy accent indices to Wrapup AppAccent', () async {
      final cases = <int, AppAccent>{
        0: AppAccent.pink, // legacy pink
        1: AppAccent.skyblue, // legacy skyBlue
        2: AppAccent.yellow, // legacy yellow
        3: AppAccent.yellow, // legacy orange -> yellow
        4: AppAccent.monochrome, // legacy monochrome/black
        5: AppAccent.skyblue, // legacy indigo -> skyblue
        6: AppAccent.yellow, // legacy emerald -> yellow
        7: AppAccent.pink, // legacy coral -> pink
        8: AppAccent.yellow, // legacy amber -> yellow
        9: AppAccent.violet, // legacy violet
      };

      for (final entry in cases.entries) {
        SharedPreferences.setMockInitialValues({'accent_theme': entry.key});
        final prefs = await SharedPreferences.getInstance();
        final repo = PreferencesRepository(prefs);
        final loaded = repo.loadPreferences();
        expect(
          loaded.accentTheme,
          entry.value,
          reason: 'Legacy index ${entry.key} should migrate to ${entry.value}',
        );
        expect(prefs.getString('accent_v2'), entry.value.name);
      }
    });

    test('defaults to Light theme and Sky blue accent when unset', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo = PreferencesRepository(prefs);
      final loaded = repo.loadPreferences();
      expect(loaded.themeMode, ThemeMode.light);
      expect(loaded.accentTheme, AppAccent.skyblue);
    });
  });
}
