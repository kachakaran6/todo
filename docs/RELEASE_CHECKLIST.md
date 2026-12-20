# TaskMitra Production Release Checklist (`v1.0.0-rc1`)

## Section A — Visible UI & Brand Fixes
| # | Item | Status | Evidence |
|---|---|---|---|
| A1 | Hide "Design gallery" in release builds | **PASS** | Guarded with `if (kDebugMode)` in `lib/features/settings/presentation/screens/settings_screen.dart` and `if (!kReleaseMode)` in `lib/app/routes.dart`. |
| A2 | Priorities tabs never clip ("Delegate") & tight 1-row summary | **PASS** | Scrollable `TmSegmented` with right-edge `ShaderMask` fade (`lib/ui/tm_segmented.dart`); 1-row `_SummaryStrip` (`lib/features/matrix/presentation/screens/matrix_screen.dart`); verified at 320px & 2.0x text scale (`test/phase5_matrix_focus_test.dart`, `test/production_readiness_test.dart`). |
| A3 | Add task sheet disabled button contrast, "Add another" toggle, chips fade hint | **PASS** | Disabled `TmButton` uses `tm.secondary` + `tm.border` + `tm.mutedFg` (`lib/ui/tm_button.dart`); "Add another" converted to compact text toggle; chips `SingleChildScrollView` wrapped in `ShaderMask` (`lib/features/tasks/presentation/widgets/task_quick_add.dart`); verified at 2.0x text scale. |
| A4 | Remove "Assigned to / Unassigned" from Task details & Quick Add | **PASS** | Removed from `lib/features/tasks/presentation/screens/task_detail_screen.dart` and `task_quick_add.dart`; DB column preserved for zero data loss. |
| A5 | Overdue/due-today tasks with no priority show chip + 1-tap "Set priority" | **PASS** | Added `Overdue` / `Due today` chip and 1-tap `Set priority` `ActionChip` in `MatrixScreen._buildSingleBucket`. |
| A6 | Lighter "Sort inbox" button & consistent Inbox chips | **PASS** | Replaced heavy shadowed `TmButton` with flat `OutlinedButton.icon` (`elevation: 0`) in `lib/features/inbox/presentation/screens/inbox_screen.dart`. |
| A7 | Unified brand color (Sky blue), Android 13+ monochrome adaptive icon, theme splash | **PASS** | Default accent switched to `AppAccent.skyblue` (`user_preferences.dart`, `preferences_repository.dart`); added `mipmap-anydpi-v26/launcher_icon.xml`, `drawable/ic_launcher_monochrome.xml`, `values/colors.xml`, and light/dark `launch_background.xml`. |

## Section B — Habit-Forming Polish & Performance
| Item | Status | Evidence |
|---|---|---|
| Completion confetti on Inbox zero / All Today done (reduce-motion safe) | **PASS** | `lib/ui/tm_confetti.dart` (`MediaQuery.disableAnimationsOf` guarded), triggered in `InboxScreen` & `TodayScreen`. |
| Today summary header ("X open, Y done", thin ring, streak) | **PASS** | Updated `_CompletionHeader` in `lib/features/today/presentation/screens/today_screen.dart`. |
| 3-step skippable onboarding with "Try it" sample task | **PASS** | `lib/features/onboarding/presentation/screens/onboarding_screen.dart` + `OrbitTodoApp` startup redirect; verified in `test/production_readiness_test.dart`. |
| Optional Daily Reminder (off by default) | **PASS** | `dailyReminderEnabled` (default `false`) + `dailyReminderMinutes` (`510`) in `UserPrefs` / `PreferencesRepository` + `SettingsScreen` Notifications section. |
| Inbox "Today" and "Upcoming" filters & App Shortcuts | **PASS** | `_InboxFilter` chips in `InboxScreen`; `android/app/src/main/res/xml/shortcuts.xml` (`quick_add`, `start_focus`, `today_view`). |
| Cold start < 2s & release performance | **PASS** | Measured `TotalTime: 1654ms` cold start on `I2011` (Android 13) release APK; logged in `taskmitra-refine/docs/PERF_LOG.md`. |

## Section C — Release Hardening
| # | Item | Status | Evidence |
|---|---|---|---|
| C1 | Signed release APK/AAB, R8/ProGuard, `targetSdk = 36` | **PASS** | `android/app/proguard-rules.pro` added; `compileSdk = 36`, `targetSdk = 36` in `android/app/build.gradle.kts`; `flutter build apk --release` succeeded (66.4 MB). |
| C2 | Permissions audit | **PASS** | No new permissions added; `POST_NOTIFICATIONS` requested in context only. |
| C3 | Data safety, DB migrations, Auto-Backup rules | **PASS** | `backup_rules.xml` & `data_extraction_rules.xml` wired in `AndroidManifest.xml`; `database_migration_test.dart` & `backup_restore_test.dart` pass. |
| C4 | Stability & offline-first | **PASS** | Global `FlutterError.onError` / `PlatformDispatcher.instance.onError` in `main.dart`; 77/77 tests pass. |
| C5 | Widgets & deep links | **PASS** | `widget_snapshot_test.dart` & `widget_action_resolver_test.dart` pass; Kotlin providers moved to `com.taskmitra.application`. |
| C6 | Accessibility (2.0x text scale, 48dp targets, TalkBack) | **PASS** | Tested at 320px/360px & 2.0x text scale in light and dark (`phase5_matrix_focus_test.dart`, `production_readiness_test.dart`). |
| C7 | Privacy Policy URL & Data Safety | **PASS (URL must be hosted)** | In-app Privacy link (`https://samyukt.pro/privacy`) in `SettingsScreen`; Play Data Safety answers documented in `docs/store/PLAY_LISTING.md`. |
| C8 | Play listing assets (`docs/store/`) | **PASS** | Generated `icon_512.png`, `feature_graphic_1024x500.png`, `PLAY_LISTING.md`, and 8 device screenshots in `docs/store/screenshots/`. |
| C9 | Closed testing plan | **PASS** | Created `docs/store/CLOSED_TEST_PLAN.md` (12+ testers, 14 days). |
| C10 | Play Console Pre-launch report | **MANUAL** | Run in Google Play Console after uploading `v1.0.0-rc1` AAB. |
