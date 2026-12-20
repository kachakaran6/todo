import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/font_tokens.dart';
import '../../../core/constants/app_constants.dart';
import '../data/preferences_repository.dart';
import '../domain/user_preferences.dart';

part 'preferences_provider.g.dart';

/// Provides the SharedPreferences instance (initialized before runApp).
/// Override this in main() after awaiting SharedPreferences.getInstance().
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('Initialize SharedPreferences before creating ProviderScope');
});

/// Provides the PreferencesRepository.
@Riverpod(keepAlive: true)
PreferencesRepository preferencesRepository(Ref ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return PreferencesRepository(prefs);
}

/// The primary user preferences notifier.
/// Loaded synchronously from SharedPreferences (already initialized).
@Riverpod(keepAlive: true)
class PreferencesNotifier extends _$PreferencesNotifier {
  @override
  UserPrefs build() {
    return ref.watch(preferencesRepositoryProvider).loadPreferences();
  }

  PreferencesRepository get _repo => ref.read(preferencesRepositoryProvider);

  Future<void> setThemeMode(ThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    await _repo.setThemeMode(mode);
  }

  Future<void> setAccentTheme(AppAccent accent) async {
    state = state.copyWith(accentTheme: accent);
    await _repo.setAccentTheme(accent);
  }

  Future<void> setFontStyle(AppFontStyle style) async {
    await _repo.setFontStyle(style);
    state = state.copyWith(fontStyle: style);
  }

  Future<void> setTaskDensity(TaskDensity density) async {
    await _repo.setTaskDensity(density);
    state = state.copyWith(taskDensity: density);
  }

  Future<void> setDefaultLandingPage(int index) async {
    await _repo.setDefaultLandingPage(index);
    state = state.copyWith(defaultLandingPage: index);
  }

  Future<void> setShowCompletedInToday(bool value) async {
    await _repo.setShowCompletedInToday(value);
    state = state.copyWith(showCompletedInToday: value);
  }

  Future<void> completeFirstRun() async {
    await _repo.setFirstRunComplete(true);
    state = state.copyWith(firstRunComplete: true);
  }

  Future<void> setDailyReminder({required bool enabled, int? minutes}) async {
    await _repo.setDailyReminder(enabled: enabled, minutes: minutes);
    state = state.copyWith(
      dailyReminderEnabled: enabled,
      dailyReminderMinutes: minutes ?? state.dailyReminderMinutes,
    );
  }
}
