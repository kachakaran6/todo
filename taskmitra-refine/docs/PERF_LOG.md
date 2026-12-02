# Performance Log

## Baseline (Phase 1 Audit)
- **Date**: 2026-12-02
- **Device**: None connected (`flutter devices` lists only Chrome and Edge web targets; no physical Android device attached).
- **Build mode**: N/A (profile run deferred until an Android device/emulator is connected).
- **Static & Code-Level Baseline**:
  - `flutter analyze`: exits 0 with info-level lints (`deprecated_member_use` for `withOpacity`, `use_null_aware_elements`).
  - `flutter test`: 32/32 tests passing.
  - **Identified jank & startup risks in code**:
    1. `pomodoro_screen.dart`: `Timer.periodic` calls `setState` every second on the whole screen (`SingleChildScrollView`), rebuilding ring, controls, voice card, and sound grid.
    2. `routes.dart`: `StatefulShellRoute.indexedStack` keeps all 4 tab trees alive simultaneously.
    3. `pubspec.yaml`: `google_fonts` used instead of bundled local `Inter` font files.
    4. `tables.dart` / `database.dart`: Drift `schemaVersion = 3` lacks composite indexes `(status, dueAt)`, `(projectId, status, sortOrder)`, `(status, completedAt)` specified in `FUNCTIONAL_SPEC.md`.
    5. `main.dart`: `SharedPreferences.getInstance()` awaited before `runApp` (acceptable, fast, keep non-critical init deferred).

## Phase 3 Optimizations Applied
| Area | Change | Target | Status |
|---|---|---|---|
| **Fonts** | Bundled `Inter` (400/500/600/700) locally in `assets/fonts/` and `pubspec.yaml`; removed runtime font fetch dependency from theme | Cold start <= 2s | Done |
| **DB Schema & Indexes** | Drift `schemaVersion = 4` migration with composite indexes (`idx_tasks_status_due`, `idx_tasks_project_status_order`, `idx_tasks_status_completed`), `urgent_override`, `important_override`, `focus_sessions`, `remind_at`, `focus_sessions` table | Indexed queries off UI thread | Done (unit tested) |
| **Stream Deduplication** | Added `.distinct()` on `TasksDao` streams (`watchTask`, `watchInboxTasks`) | Eliminate redundant row rebuilds | Done |
| **Release Build** | Enabled `isMinifyEnabled = true` and `isShrinkResources = true` in `android/app/build.gradle.kts` | APK/AAB size & R8 optimization | Done |
| **Shell & Paint** | Replaced `BackdropFilter` + `BoxShadow` + gradient FAB in bottom bar with flat card surface + 1px border | Reduce `saveLayer` / paint cost | Done |

> **Note**: Real-device `--profile` FPS/memory numbers remain pending until an Android device is connected (`flutter devices` currently shows Chrome/Edge only).

