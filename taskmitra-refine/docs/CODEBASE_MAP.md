# Codebase Map & Phase 1 Audit

## 1. Detected Stack
- **Framework**: Flutter `3.44.8` (Dart `3.12.2`), Material 3 (`orbit_todo` / TaskMitra `1.0.0+9`).
- **State Management**: `flutter_riverpod` `^2.6.1` + `riverpod_annotation` / `riverpod_generator`.
- **Navigation**: `go_router` `^15.1.2` using `StatefulShellRoute.indexedStack` (4 branches: Capture, Pomodoro, Matrix, Projects) + top-level `GoRoute`s.
- **Database**: `drift` `^2.22.1` + `sqlite3_flutter_libs` (`schemaVersion = 3`, 14 tables, 3 DAOs: `TasksDao`, `ProjectsDao`, `TagsDao`).
- **Preferences**: `shared_preferences` `^2.3.5` (plus `UserPreferences` Drift table).
- **Audio / TTS**: `flutter_tts` `^4.2.1` (no dedicated audio player package in `pubspec.yaml` yet — ambient sounds are currently simulated/unimplemented or need checking).
- **Fonts**: `google_fonts` `^6.2.1` (runtime font fetching; needs bundling `Inter` offline per `PERFORMANCE_PLAN.md`).
- **Widgets & Play Store**: `home_widget` `^0.7.0`, `in_app_update` `^4.2.3`, `in_app_review` `^2.0.9`.
- **Notifications**: `notification_service.dart` is currently a stub (no `flutter_local_notifications` dependency in `pubspec.yaml`).
- **CI**: None (`.github/` not present).
- **Android Native**: `android/app/build.gradle.kts` (`minSdk 21`), 4 home-screen `WidgetProvider` Kotlin classes under `android/app/src/main/kotlin/com/example/todo/` (`TodayWidgetProvider.kt`, `QuickAddWidgetProvider.kt`, `InboxWidgetProvider.kt`, `FocusWidgetProvider.kt`), plus `AppUpdateHelper.kt` & `InAppReviewHelper.kt` under `com/taskmitra/application/play/`.
- **Assets**: `assets/fonts/` directory exists.
- **Tests**: 4 test files (`widget_test.dart`, `widget_snapshot_test.dart`, `widget_action_resolver_test.dart`, `matrix_categorizer_test.dart`) — 32/32 passing.

## 2. Folder Structure & Screens
- `lib/main.dart`: `SharedPreferences.getInstance()` before `runApp`, `ProviderScope`, `OrbitTodoApp`.
- `lib/app/`: `app.dart`, `routes.dart` (GoRouter), `shell.dart` (`AppShell` with `IntegratedBottomBar` / `_WideLayout`).
- `lib/core/theme/`: `color_tokens.dart` (350 color refs), `app_colors.dart` (89 refs), `typography.dart`, `font_tokens.dart`, `motion.dart`, `app_theme.dart`, `design_tokens.dart` (uncommitted).
- `lib/core/widgets/`: `integrated_bottom_bar.dart`, `orbit_checkbox.dart`, `empty_state.dart`, `priority_badge.dart`, `quick_theme_sheet.dart`, `custom_section.dart`, `format_switcher_chip.dart`.
- `lib/data/local/`: `database.dart`, `tables.dart`, `daos/{tasks,projects,tags}_dao.dart`, `connection/{native,web,unsupported,connection}.dart`.
- `lib/features/`:
  - `inbox/presentation/screens/inbox_screen.dart` (Quick Capture / Inbox)
  - `pomodoro/` (`pomodoro_screen.dart`, `pomodoro_voice_settings_sheet.dart`, `pomodoro_voice_service.dart`, `pomodoro_voice_provider.dart`)
  - `matrix/` (`matrix_screen.dart`, `matrix_quadrant.dart`)
  - `projects/` (`projects_screen.dart`, `project_detail_screen.dart`, `project_repository.dart`, `projects_provider.dart`)
  - `tasks/` (`task_detail_screen.dart`, `task_quick_add.dart`, `task_tile.dart`, `tasks_provider.dart`, `task_repository.dart`)
  - `settings/` (`settings_screen.dart`, `preferences_provider.dart`, `preferences_repository.dart`, `user_preferences.dart`, `data_transfer_service.dart`, `paywall_sheet.dart`)
  - `widgets/` & `widgets_dashboard/`: Home widget configuration, snapshot service, action resolver, diagnostics.
  - Other screens: `today_screen.dart`, `upcoming_screen.dart`, `all_tasks_screen.dart`, `completed_screen.dart`, `habits_screen.dart`, `onboarding_screen.dart`.

## 3. Audit Verification (Code-Confirmed)
- **Matrix "4 done" / "Backlog"**: Confirmed in `matrix_screen.dart` (`L826`: `'Focus Grid Summary'`, `L849`: `'$totalCompleted done'`, `L652`: `'Backlog (${q4Active.length})'`, `L334`: `'Eisenhower 4-Quadrant Focus'`).
- **Two drag handles & bar overlap**: Confirmed `showModalBottomSheet` in `matrix_screen.dart` (`L112`, `L124`) without `useRootNavigator: true` over `extendBody: true` in `shell.dart` (`L127`).
- **Inconsistent naming & copy**: Confirmed `shell.dart` (`L97`: `'Capture'`, `L103`: `'Pomodoro'`, `L115`: `'Matrix'`), `inbox_screen.dart` (`L27`: `'Quick Capture'`), `task_quick_add.dart` (`L311`: `'Add description'`), `projects_screen.dart` (`L29`: `'Workspaces & Folder Categories'`), `task_detail_screen.dart` (`L306`: `'No due date'`).
- **Timer `setState` rebuilds**: Confirmed in `pomodoro_screen.dart` (`L122-138`): `Timer.periodic(Duration(seconds: 1))` calls `setState` on the entire screen inside `SingleChildScrollView` (`L204`).
- **Tab shell**: Confirmed `StatefulShellRoute.indexedStack` in `routes.dart` (`L96`).
- **Hardcoded colors**: `color_tokens.dart` (350), `app_colors.dart` (89), `matrix_screen.dart` (16), `integrated_bottom_bar.dart` (15), `task_detail_screen.dart` (13), `settings_screen.dart` (10), `quick_theme_sheet.dart` (8), `matrix_quadrant.dart` (8), `app_theme.dart` (7), plus 20+ other files.
- **Uncommitted working tree on `master` prior to `refine/main`**: `lib/app/app.dart`, `matrix_screen.dart`, `projects_screen.dart`, `task_quick_add.dart`, `pubspec.yaml`, `lib/core/theme/design_tokens.dart`.

## 4. Rollback Plan
- Tag `pre-refine` marks commit `0f6c823` on `master`.
- All refactor work happens on branch `refine/main`.
- To roll back completely: `git checkout master` (or `git reset --hard pre-refine`).
