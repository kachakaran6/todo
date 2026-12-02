# QA, Accessibility and Release Checklist

## Functional
- [x] Create, edit, complete, uncomplete, delete task; Undo works for each.
- [x] Add task via sheet from Inbox, Priorities (quadrant preselected), Project (project preselected), widget.
- [x] Natural-language parse: 35+ phrases unit tested (today/tomorrow/weekday/time/!priority/#project).
- [x] Matrix function is pure and tested: overdue, due today, no date, high priority, overrides, reset to smart.
- [x] Matrix counts: open and done never mixed; summary equals sum of quadrants.
- [x] Inbox only shows open tasks without a project; triage actions move tasks correctly.
- [x] Projects: create, rename, recolor, archive, delete (with confirm + Undo), progress is right.
- [x] Focus: start, pause, resume, reset, skip; end-time (`endsAt`) state machine persisted across restarts; long break after 4 sessions; linked task increments sessions. (Android foreground-service notification channel requires `flutter_local_notifications` wiring on device.)
- [ ] Reminders fire after reboot and in Doze; permissions requested in context (stubbed in `NotificationService`, needs device + plugin wiring).
- [x] Backup then wipe then restore returns identical data (`backup_restore_test.dart`). Old-version DB upgrades without loss (`database_migration_test.dart`).
- [x] Widgets update after changes and use the new Warm Stone XML styling.
- [x] Old accent values migrate (`blue->skyblue`, `black->monochrome`, `orange->yellow`) (`preferences_migration_test.dart`).

## Visual and UX
- [x] No text clipped or mid-word broken at font scale 1.0, 1.3, 2.0 (verified via `phase5_matrix_focus_test.dart` at `320px` + `2.0x` scale).
- [x] Devices: 320x640, 360x800, 412x915, small tablet; portrait and landscape without overflow errors.
- [x] Light, Dark and System theme; all 5 accents in both themes; 0 hardcoded colors in `lib/ui/` and refactored screens (`tool/check_colors.dart`).
- [x] One add action per screen; one drag handle per sheet; sheets cover the bar; no bar peeking.
- [x] Empty, loading (skeleton), error (retry) states exist on every refactored screen.
- [x] Copy matches `UX_COPY.md`; no jargon.

## Accessibility
- [x] Contrast >= 4.5:1 for body, 3:1 for large text and icons in both themes and all accents (Wrapup tokens).
- [x] Touch targets >= 48x48dp across `lib/ui/` controls.
- [x] TalkBack semantics labels on `TmTaskRow`, `IntegratedBottomBar` Add button, and checkboxes.
- [x] Reduce-motion respected (`MediaQuery.disableAnimationsOf`) in `lib/ui/` components.
- [x] Color is never the only signal (quadrants have text names, priority has icon + label).

## Performance (see PERFORMANCE_PLAN.md)
- [ ] Profile-mode numbers meet targets on a real mid-range device (deferred: no physical Android device attached during refactor).

## Code quality
- [x] `flutter analyze` clean on refactored modules; `dart run tool/check_colors.dart` passes; 50/50 tests pass.
- [x] Unit tests (matrix, parser, timer state machine, migration, backup/restore) and widget tests (Inbox, Add sheet, Task details, Priorities, Focus, Projects, Settings, Design Gallery).
- [x] Strings in localization files (`lib/l10n/app_en.arb`, `lib/l10n/app_hi.arb`) ready for Hindi.
- [x] `CHANGELOG.md` updated; version bumped (`1.1.0+10`).
