import 'package:flutter/material.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/font_tokens.dart';
import '../../../core/constants/app_constants.dart';

/// User preferences domain model.
/// Defaults: Light theme, Sky blue accent, Inter font, Comfortable density.
class UserPrefs {
  const UserPrefs({
    this.themeMode = ThemeMode.light,
    this.accentTheme = AppAccent.skyblue,
    this.fontStyle = AppFontStyle.modern,
    this.taskDensity = TaskDensity.comfortable,
    this.defaultLandingPage = 0,
    this.showCompletedInToday = false,
    this.firstRunComplete = false,
    this.dailyReminderEnabled = false,
    this.dailyReminderMinutes = 510,
  });

  final ThemeMode themeMode;
  final AppAccent accentTheme;
  final AppFontStyle fontStyle;
  final TaskDensity taskDensity;
  final int defaultLandingPage; // nav index
  final bool showCompletedInToday;
  final bool firstRunComplete;
  final bool dailyReminderEnabled;
  final int dailyReminderMinutes;

  UserPrefs copyWith({
    ThemeMode? themeMode,
    AppAccent? accentTheme,
    AppFontStyle? fontStyle,
    TaskDensity? taskDensity,
    int? defaultLandingPage,
    bool? showCompletedInToday,
    bool? firstRunComplete,
    bool? dailyReminderEnabled,
    int? dailyReminderMinutes,
  }) {
    return UserPrefs(
      themeMode: themeMode ?? this.themeMode,
      accentTheme: accentTheme ?? this.accentTheme,
      fontStyle: fontStyle ?? this.fontStyle,
      taskDensity: taskDensity ?? this.taskDensity,
      defaultLandingPage: defaultLandingPage ?? this.defaultLandingPage,
      showCompletedInToday: showCompletedInToday ?? this.showCompletedInToday,
      firstRunComplete: firstRunComplete ?? this.firstRunComplete,
      dailyReminderEnabled: dailyReminderEnabled ?? this.dailyReminderEnabled,
      dailyReminderMinutes: dailyReminderMinutes ?? this.dailyReminderMinutes,
    );
  }
}
