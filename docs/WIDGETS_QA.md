# TaskMitra Home Screen Widgets — QA Report & User Guide

**Date:** 2026-12-13  
**Connected Device:** `3086027538000H5` (Android)

---

## 1. Automated Verification Results

| Check | Command | Result | Notes |
|---|---|---|---|
| **Android Unit Tests** | `.\gradlew :app:testDebugUnitTest` | **PASS** (`BUILD SUCCESSFUL`) | Compiled all 9 widget providers, `QuickAddDialogActivity`, `TaskListRemoteViewsService`, `FocusTimerService`, `WidgetConfigActivity`, `QuickAddTileService`, and passed `WidgetDbHelperTest` (Robolectric SQLite WAL parity, mutations, matrix, upcoming, progress). |
| **Flutter Static Analysis** | `flutter analyze` | **PASS (0 errors)** | 49 pre-existing info/warning lints; 0 errors and 0 new warnings from widget sync/help changes. |
| **Android Instrumented Test** | `WidgetActionInstrumentedTest` | **BLOCKED (Disk Full)** | `C:` has `0 MB` free and `K:` has `157 MB` free; `ExtractJniTransform` / `mergeDebugNativeLibs` failed with `There is not enough space on the disk`. |
| **Flutter Test Suite** | `flutter test` | **BLOCKED (Disk Full)** | `C:\Users\karan\AppData\Local\Temp` could not write `listener.dart` (`errno = 112`). |

---

## 2. Implemented Widget Suite (9 Widgets + Extras)

1. **Quick Add** (`1x1` icon, `4x1` bar with mic) -> Opens transparent `QuickAddDialogActivity` over the home screen with keyboard, Today/Tomorrow/Priority/Project chips, and voice input without opening the full app.
2. **Today List** (`2x2`, `4x2`, `4x4`) -> Scrollable `ListView` with Overdue/Today sections, checkboxes, word-wrapped titles, due times, priority color bars, Edit mode (Snooze/Delete), 5-second Undo, and `"Today is clear"` empty state.
3. **Inbox List** (`2x2`, `4x4`) -> Scrollable unsorted tasks with checkboxes, Edit mode, 5-second Undo, and Add button.
4. **Focus Timer** (`2x2`, `4x2`) -> Live `Chronometer` countdown synced with `FocusTimerService` foreground notification and Flutter `FocusController`, with Start/Pause, Reset, and Skip.
5. **Priorities 2x2 Grid** -> 4 Eisenhower quadrants (`Do first`, `Schedule`, `Delegate`, `Someday`) with counts, top task previews, and quadrant deep links.
6. **Next Task** (`2x1`, `2x2`) -> Single highest-priority/overdue task with Done, Snooze (tomorrow), and Start Focus buttons.
7. **Project List** -> Configurable via `WidgetConfigActivity` project picker, with scrollable tasks, Edit mode, and Undo.
8. **Upcoming 7 Days Agenda** (`4x4`) -> Scrollable 7-day grouped task list.
9. **Progress** (`1x1`, `2x1`) -> Canvas-rendered progress ring (`X of Y done today`) and daily streak.
10. **Extras** -> App icon long-press shortcuts (`Add task`, `Start focus`, `Today`), Quick Settings tile (`Add task`), and in-app **Widget Help & OEM Reliability** guide in Settings → Home screen widgets.

---

## 3. Real-Device Manual QA Matrix (To Run After Freeing Disk Space)

Once `>= 3 GB` is freed on `C:` and `K:`, run:
```powershell
flutter build apk --debug --target-platform android-arm64
adb install -r build\app\outputs\flutter-apk\app-debug.apk
cd android; .\gradlew :app:connectedDebugAndroidTest -Pandroid.testInstrumentationRunnerArguments.class=com.taskmitra.application.widget.WidgetActionInstrumentedTest
```

Verify on device (`3086027538000H5`):
- [ ] All 9 widgets appear in launcher picker with previews and descriptions, place, and resize cleanly.
- [ ] Quick Add adds a task with the app force-stopped (`adb shell am force-stop com.taskmitra.application`) and never opens the full app.
- [ ] Today / Inbox / Project List: checkbox shows 5s Undo -> removes row; Edit pencil reveals Snooze & Delete; tapping row opens Task Details from cold start.
- [ ] Focus widget Start/Pause/Reset/Skip stays synced with notification and in-app Pomodoro screen.
- [ ] Two-way sync < 1s when adding/editing/completing/changing theme or all 5 accents in-app.
- [ ] Doze test (`adb shell dumpsys deviceidle force-idle`), airplane mode, reboot, date/timezone change, and font scale `2.0`.

---

## 4. Short User Guide

- **Add a widget:** Long-press your home screen → **Widgets** → **TaskMitra** → drag any widget onto your home screen.
- **Customize a widget:** Long-press a placed widget → **Settings** (or gear icon) to choose **Theme** (App Default, Light, Dark, Material You), **Background opacity**, **Density** (Comfortable/Compact), **Show completed**, or **Project**.
- **Edit tasks on list widgets:** Tap the **pencil** icon in the widget header to reveal **Snooze to tomorrow** and **Delete** buttons on every row; tap **Undo** within 5 seconds after completing a task to restore it.
- **Keep widgets updating on Xiaomi/Vivo/Oppo/Samsung:** Open TaskMitra → **Settings → Home screen widgets** and follow the **Widget Help & Reliability** card for your device, or tap **Open TaskMitra App & Battery Settings**.
