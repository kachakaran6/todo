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
