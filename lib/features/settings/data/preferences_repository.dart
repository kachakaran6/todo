import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/font_tokens.dart';
import '../../../core/constants/app_constants.dart';
import '../domain/user_preferences.dart';

/// Keys for SharedPreferences storage.
abstract class _Keys {
  static const themeMode = 'theme_mode';
  static const legacyAccentTheme = 'accent_theme';
  static const accentV2 = 'accent_v2';
  static const fontStyle = 'font_style';
  static const taskDensity = 'task_density';
  static const defaultLandingPage = 'default_landing_page';
  static const showCompletedInToday = 'show_completed_in_today';
  static const firstRunComplete = 'first_run_complete';
  static const dailyReminderEnabled = 'daily_reminder_enabled';
  static const dailyReminderMinutes = 'daily_reminder_minutes';
}

/// Persists and retrieves user preferences using SharedPreferences.
class PreferencesRepository {
  PreferencesRepository(this._prefs);

  final SharedPreferences _prefs;

  /// Migrate legacy AccentTheme integer indices to Wrapup [AppAccent].
  /// Mapping per DESIGN_DIRECTION.md / FUNCTIONAL_SPEC.md:
  ///   0 (pink) / 7 (coral) -> pink
  ///   1 (skyBlue) / 5 (indigo) -> skyblue
  ///   2 (yellow) / 3 (orange) / 6 (emerald) / 8 (amber) -> yellow
  ///   4 (monochrome / black) -> monochrome
  ///   9 (violet) -> violet
  static AppAccent migrateLegacyAccentIndex(int index) {
    return switch (index) {
      0 || 7 => AppAccent.pink,
      1 || 5 => AppAccent.skyblue,
      2 || 3 || 6 || 8 => AppAccent.yellow,
      4 => AppAccent.monochrome,
      9 => AppAccent.violet,
      _ => AppAccent.pink,
    };
  }

  /// Load all preferences, migrating legacy accent values if needed.
  UserPrefs loadPreferences() {
    final themeModeIndex =
        _prefs.getInt(_Keys.themeMode) ?? ThemeMode.light.index;
    final fontIndex =
        _prefs.getInt(_Keys.fontStyle) ?? AppFontStyle.modern.index;
    final densityIndex =
        _prefs.getInt(_Keys.taskDensity) ?? TaskDensity.comfortable.index;

    AppAccent accent = AppAccent.skyblue;
    final savedV2 = _prefs.getString(_Keys.accentV2);
    if (savedV2 != null) {
      accent = AppAccent.values.firstWhere(
        (e) => e.name == savedV2,
        orElse: () => AppAccent.skyblue,
      );
    } else if (_prefs.containsKey(_Keys.legacyAccentTheme)) {
      final legacyIdx = _prefs.getInt(_Keys.legacyAccentTheme);
      if (legacyIdx != null) {
        accent = migrateLegacyAccentIndex(legacyIdx);
        // Persist migrated value asynchronously
        _prefs.setString(_Keys.accentV2, accent.name);
      }
    }

    return UserPrefs(
      themeMode:
          ThemeMode.values[themeModeIndex.clamp(0, ThemeMode.values.length - 1)],
      accentTheme: accent,
      fontStyle:
          AppFontStyle.values[fontIndex.clamp(0, AppFontStyle.values.length - 1)],
      taskDensity:
          TaskDensity.values[densityIndex.clamp(0, TaskDensity.values.length - 1)],
      defaultLandingPage: _prefs.getInt(_Keys.defaultLandingPage) ?? 0,
      showCompletedInToday: _prefs.getBool(_Keys.showCompletedInToday) ?? false,
      firstRunComplete: _prefs.getBool(_Keys.firstRunComplete) ?? false,
      dailyReminderEnabled:
          _prefs.getBool(_Keys.dailyReminderEnabled) ?? false,
      dailyReminderMinutes: _prefs.getInt(_Keys.dailyReminderMinutes) ?? 510,
    );
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    await _prefs.setInt(_Keys.themeMode, mode.index);
  }

  Future<void> setAccentTheme(AppAccent accent) async {
    await _prefs.setString(_Keys.accentV2, accent.name);
  }

  Future<void> setFontStyle(AppFontStyle style) async {
    await _prefs.setInt(_Keys.fontStyle, style.index);
  }

  Future<void> setTaskDensity(TaskDensity density) async {
    await _prefs.setInt(_Keys.taskDensity, density.index);
  }

  Future<void> setDefaultLandingPage(int index) async {
    await _prefs.setInt(_Keys.defaultLandingPage, index);
  }

  Future<void> setShowCompletedInToday(bool value) async {
    await _prefs.setBool(_Keys.showCompletedInToday, value);
  }

  Future<void> setFirstRunComplete(bool value) async {
    await _prefs.setBool(_Keys.firstRunComplete, value);
  }

  Future<void> setDailyReminder({
    required bool enabled,
    int? minutes,
  }) async {
    await _prefs.setBool(_Keys.dailyReminderEnabled, enabled);
    if (minutes != null) {
      await _prefs.setInt(_Keys.dailyReminderMinutes, minutes);
    }
  }
}
