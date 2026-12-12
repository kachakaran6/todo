# TaskMitra Home Screen Widgets — Audit & Architecture

**Date:** 2026-12-13  
**Branch:** `master` (target refactor branch: `refine/main` or feature branch per user direction)  
**Target:** Android 5.0+ (`minSdk 21`), tested on Vivo Android 13 (SDK 33) & Xiaomi HyperOS / MIUI compatibility.

---

## 1. Phase 0 Audit Findings

### 1.1 Detected Stack
- **Framework:** Flutter `3.44.8` (Dart `3.12.2`), Material 3 (`orbit_todo` / TaskMitra `1.3.4+19`).
- **State Management:** `flutter_riverpod` `^2.6.1` (`riverpod_annotation` / `riverpod_generator`).
- **Navigation:** `go_router` `^15.1.2` with `orbit://` custom scheme deep links handled in `lib/app/routes.dart` via `WidgetActionResolver`.
- **Database:** `drift` `^2.22.1` + `sqlite3_flutter_libs`, `schemaVersion = 6`, stored at `<app_flutter>/orbit_todo.db` (`getApplicationDocumentsDirectory()`). Configured with `PRAGMA foreign_keys = ON`, `PRAGMA journal_mode = WAL`, `PRAGMA synchronous = NORMAL`.
- **Preferences:** `shared_preferences` `^2.3.5` (stored on Android in `FlutterSharedPreferences` with `flutter.` key prefix). Theme, accent (`violet`, `skyblue`, `pink`, `yellow`, `monochrome`), density, and Focus timer state (`focus_kind`, `focus_status`, `focus_ends_at`, `focus_started_at`, `focus_paused_remaining`, `focus_task_id`, `focus_cycles`) are all persisted here.
- **Current Widget Bridge:** `home_widget: ^0.7.0` + 4 native Kotlin `AppWidgetProvider` classes (`TodayWidgetProvider`, `QuickAddWidgetProvider`, `InboxWidgetProvider`, `FocusWidgetProvider`) under `android/app/src/main/kotlin/com/example/todo/` (misplaced directory for `package com.taskmitra.application`).

### 1.2 How Data Currently Reaches Widgets
1. `OrbitTodoApp` (`lib/app/app.dart`) listens to `allActiveTasksProvider` with a 400ms debounce, and `TaskActions` (`lib/features/tasks/application/tasks_provider.dart`) calls `WidgetSnapshotService.rebuildAllSnapshots()`.
2. `WidgetSnapshotService` queries Drift, builds JSON snapshots (`widget_snapshot_today`, `widget_snapshot_inbox`, `widget_snapshot_quick_add`, `widget_snapshot_focus`), writes them to `HomeWidget` `SharedPreferences`, and calls `HomeWidget.updateWidget(...)`.
3. Kotlin `AppWidgetProvider`s read the JSON string from `HomeWidgetPlugin.getData(context)` and populate static `TextView`s.

### 1.3 Why Each Current Widget Fails

| Widget | Current Implementation | Root Causes of Failure |
|---|---|---|
| **All 4 Widgets** | `AppWidgetProvider` + `HomeWidget` JSON snapshots | 1. **Stale data when app is killed / midnight / time passes:** No `BOOT_COMPLETED`, `DATE_CHANGED`, `TIME_SET`, `TIMEZONE_CHANGED`, or periodic `WorkManager` refresh. Tasks with `due_time` never flip from Today to Overdue.<br>2. **No in-widget actions:** Zero `PendingIntent`s for complete, snooze, delete, priority cycle, or timer controls.<br>3. **No theme/accent sync:** Hardcoded `#1E1C1A` / `#363230` / `#3A5CCC` / `#F26989` colors in XML; ignores Light/Dark/System and the 5 Wrapup accents.<br>4. **No picker previews or config:** Missing `previewLayout` / `previewImage` / `description` in `appwidget-provider` XML.<br>5. **Misplaced Kotlin package folder:** Files sit in `kotlin/com/example/todo/` instead of `kotlin/com/taskmitra/application/`. |
| **Quick Add** | `QuickAddWidgetProvider` + `widget_quick_add.xml` | Tapping opens `orbit://app/quick-add` which launches the full `MainActivity` (routed to `/inbox`), instead of a lightweight transparent dialog overlay over the home screen. No 4x1 bar or mic button. |
| **Today** | `TodayWidgetProvider` + `widget_today_small.xml` | Only displays **one** task title (`items.getJSONObject(0)`) and a badge count. Not scrollable (`ListView` + `RemoteViewsService` absent), no Overdue vs Today sections, no checkboxes, no due time, no priority cue, no Add/Edit buttons, no resize support. |
| **Inbox** | `InboxWidgetProvider` + `widget_today_medium.xml` | Reuses `widget_today_medium.xml` with 3 hardcoded `TextView`s (`item_1..3`). Truncates after 3 items, not scrollable, no checkboxes, no Add/Edit buttons, tapping anywhere just opens `/inbox`. |
| **Focus** | `FocusWidgetProvider` + `widget_focus.xml` | Only displays a candidate task title and static `"Open TaskMitra"` text. No live countdown (`Chronometer`), no Start/Pause/Reset/Skip buttons, no Android `ForegroundService` or notification, completely disconnected from `FocusController`. |

---

## 2. Chosen Architecture & Justification

### 2.1 UI Layer: Native `RemoteViews` + `RemoteViewsService` (vs. Jetpack Glance)
**Decision:** Pure Android `RemoteViews` + `RemoteViewsService` (`RemoteViewsFactory`) with Android 12+ responsive `SizeF` layout mapping and `< API 31` fallback.

**Justification:**
- **`minSdk 21` compatibility & OEM reliability:** `RemoteViews` + `ListView` (`RemoteViewsService`) works natively from API 21 through API 35+ without Compose/Glance runtime overhead, ProGuard/R8 Compose rules, or Glance's `WorkManager` session delays on Xiaomi HyperOS / MIUI / Vivo launchers.
- **Live countdown without battery drain:** `RemoteViews.setChronometer(viewId, baseElapsedRealtime, format, started)` + `setChronometerCountDown(viewId, true)` (API 24+, with static fallback on API 21–23) renders a smooth per-second Focus countdown inside the launcher process with **zero** per-second widget broadcasts.
- **Responsive sizing:** On API 31+, providers construct `RemoteViews(Map<SizeF, RemoteViews>)` for compact (1x1 / 2x1 / 2x2) vs expanded (4x2 / 4x4) layouts; on API < 31, `onAppWidgetOptionsChanged` selects the matching layout based on `OPTION_APPWIDGET_MIN_WIDTH` / `MIN_HEIGHT`.
- **Wrapup Design Tokens + Material You:** Theme colors (Light/Dark/System warm-stone palette + 5 accents: `violet`, `skyblue`, `pink`, `yellow`, `monochrome`) are resolved dynamically in Kotlin from `FlutterSharedPreferences`, with an optional Material You dynamic color mode (`@android:color/system_accent1_*` on API 31+) and configurable background opacity + density.

### 2.2 Data & Action Layer: Single Source of Truth (`orbit_todo.db` in WAL Mode)
**Decision:** Native Kotlin `WidgetDbHelper` reading and writing directly to `<app_flutter>/orbit_todo.db` (SQLite WAL mode), **not** JSON snapshots and **not** a headless Dart background isolate.

**Justification:**
1. **Works when app is killed, with zero cold-start penalty:** Spawning a headless Flutter/Dart isolate for every checkbox tap takes 1–3 seconds and ~40–80MB RAM, and often fails under Xiaomi HyperOS/Vivo background restrictions. Native Kotlin SQLite writes complete in < 10ms.
2. **Single Source of Truth, No Two-Writer Corruption:**
   - Drift already opens `orbit_todo.db` with `PRAGMA journal_mode = WAL`, `PRAGMA synchronous = NORMAL`, and `PRAGMA foreign_keys = ON`.
   - `WidgetDbHelper` opens the exact same file with `enableWriteAheadLogging()`, `PRAGMA foreign_keys = ON`, and `PRAGMA busy_timeout = 5000`.
   - SQLite WAL guarantees atomic transactions, concurrent reads, and serialized writes with zero corruption.
   - Schema parity: `WidgetDbHelper` mirrors Drift's exact column names and types (including Drift's Unix-epoch-seconds `INTEGER` storage for `DateTimeColumn`, `0/1` `INTEGER` for `BoolColumn`, `tasks.priority` 0..4, `urgent_override`, `important_override`, `updated_at`, etc.).
3. **Optimistic UI + 5-Second Undo:**
   - Checkbox tap immediately updates `tasks.is_completed = 1`, `completed_at = now`, `updated_at = now` in `orbit_todo.db` AND records `(taskId, expiresAt = now + 5000)` in `widget_undo_prefs`.
   - The widget immediately refreshes to show strikethrough + an **Undo** button for 5 seconds, then a `WorkManager` one-time job (5s delay) clears the undo state and removes the row from the active list.
   - Tapping **Undo** within 5s sets `is_completed = 0, completed_at = null` and refreshes all widgets + notifies Flutter.

### 2.3 Two-Way Sync (< 1 Second)
- **App -> Widgets:**
  - `OrbitTodoApp` / repositories / `PreferencesNotifier` call `MethodChannel("com.taskmitra.application/widget_sync").invokeMethod("notifyDataChanged")` whenever tasks, projects, focus sessions, theme, accent, or density change.
  - Native handler triggers `AppWidgetManager.notifyAppWidgetViewDataChanged` for list widgets and `onUpdate` for all placed widget providers immediately.
- **Widgets -> App:**
  - Every native widget mutation writes to `orbit_todo.db` and calls `WidgetSyncBridge.notifyFlutterDataChanged()`, which emits an event over `EventChannel("com.taskmitra.application/widget_sync_events")` if the Flutter engine is alive.
  - Flutter listens to this `EventChannel` and calls `db.markTablesUpdated({db.tasks, db.projects, db.focusSessions})`, updating all Riverpod `watch*()` streams in < 100ms.
  - On `AppLifecycleState.resumed`, Flutter also calls `db.markTablesUpdated(...)` as a safety net for writes that occurred while the app was backgrounded/killed.
- **System Refresh Triggers & Reliability:**
  - `WidgetRefreshReceiver` handles `BOOT_COMPLETED`, `MY_PACKAGE_REPLACED`, `DATE_CHANGED`, `TIME_SET`, `TIMEZONE_CHANGED`, `LOCALE_CHANGED`, and `POWER_SAVE_MODE_CHANGED`.
  - `WorkManager` periodic `WidgetRefreshWorker` (every 30 min) acts as a Doze-safe safety net.
  - `PendingIntent`s use unique request codes `(appWidgetId * 1000 + actionCode)` / unique `Uri` data (`taskmitra://widget/...`) with `FLAG_UPDATE_CURRENT | FLAG_IMMUTABLE` (and `FLAG_MUTABLE` only on `RemoteViews` `PendingIntent` templates for `ListView` item fills).

### 2.4 Focus Timer Service Sync
- A native `FocusTimerService` (`ForegroundService`) manages the active Pomodoro/Stopwatch notification and timer state in `FlutterSharedPreferences` (`flutter.focus_kind`, `flutter.focus_status`, `flutter.focus_ends_at`, `flutter.focus_started_at`, `flutter.focus_paused_remaining`, `flutter.focus_task_id`, `flutter.focus_cycles`).
- Both `FocusWidgetProvider` (Start/Pause/Reset/Skip buttons) and Flutter `FocusController` (via `MethodChannel`) send commands to `FocusTimerService`, guaranteeing 100% sync between the app, the persistent notification, and the home screen widget—even when the app is killed.

---

## 3. Phased Implementation Plan
1. **Phase 1 (Current):** Audit & `docs/WIDGETS_ARCHITECTURE.md` -> **Wait for user OK**.
2. **Phase 2: Data & Action Layer:** `WidgetDbHelper` (WAL SQLite), `WidgetThemeTokens` (Wrapup + Material You), `WidgetSyncBridge` (MethodChannel/EventChannel), `WidgetActionReceiver`, `WidgetRefreshReceiver` + `WorkManager`, unit tests.
3. **Phase 3: Widgets One by One (commit after each):**
   1. Quick Add (1x1, 4x1 + transparent `QuickAddDialogActivity` with keyboard, chips, voice/mic)
   2. Today List (2x2, 4x2, 4x4 + `RemoteViewsService` + Overdue/Today + Edit mode + 5s Undo)
   3. Inbox List (2x2, 4x4 + Edit mode + 5s Undo)
   4. Focus Timer (2x2, 4x2 + `FocusTimerService` + `Chronometer` + Start/Pause/Reset/Skip)
   5. Priorities 2x2 Grid (Do first, Schedule, Delegate, Someday + counts + deep links)
   6. Next Task (2x1, 2x2 + Done, Snooze, Start focus)
   7. Project List (configurable via `WidgetConfigActivity` + project picker)
   8. Upcoming 7 Days Agenda (4x4)
   9. Progress (1x1, 2x1 + "X of Y done today" ring + streak)
   10. Extras: App Shortcuts (long-press launcher icon) & Quick Settings Tile ("Add task")
4. **Phase 4: Sync Hardening & In-App Widget Help:** Xiaomi/HyperOS/Vivo/Oppo/Samsung Autostart & battery guide screen, `WidgetConfigActivity` (theme, Material You, opacity, density, show completed).
5. **Phase 5: Tests & QA:** Unit tests, instrumented test (app force-stopped), real-device matrix on `vivo I2011`, `docs/WIDGETS_QA.md`, screenshots, short user guide.
