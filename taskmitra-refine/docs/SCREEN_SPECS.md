# Screen Specs (target design)

Reference images are in `reference-screenshots/`. All colors/radii come from tokens. All strings from `UX_COPY.md`.
Layout width target: 360 to 430dp wide phones, 16dp side padding. Test 320dp and tablets (max content width 640, centered).

## Global shell
- Bar: flat surface (card color), 1px top border, height 64 + safe area. Four tabs + center Add.
- Tabs: Inbox, Priorities, Focus, Projects. Active = accent icon + label, filled icon; inactive = muted.
- Center Add: 48dp accent circle, no gradient, `shadow-md`, sits inside the bar (no overlap on content).
- Every tab uses a large collapsing title (32) with at most 2 actions on the right; overflow goes in a "more" menu.
- Settings moves to a profile/gear in the Inbox header and a row in the overflow menu elsewhere. Never repeat it on every screen.
- Sheets and dialogs use the root navigator so they cover the bar. One drag handle.

## 1. Inbox (was Capture / Quick Capture)
Purpose: capture fast, then sort. 
- Header: "Inbox" + search + overflow. Subtitle "N to sort".
- Row (56 comfortable): checkbox (24dp, 48dp hit), title (16/600, wrap by word, max 2 lines), meta line (12, muted): due date chip,
  project chip, priority flag. Metadata appears only if set.
- Swipe right: complete (success). Swipe left: **Sort** (opens quick sort sheet: date, priority, project). Long press: multi-select.
- "Sort inbox" button when N > 0: one-card-at-a-time triage (Today / Tomorrow / Later / Project / Delete). Keyboard-free, thumb-reach.
- Empty: illustration-free icon, "Inbox zero. Nice work."
- Completed tasks hidden by default (Settings: Show completed).

## 2. Add task sheet
- Opens above bar and keyboard. Autofocus text field. Chips row: Today, Tomorrow, Next week, Pick date | Priority | Project.
- Selected chip = accent tint + check. Unselected = outlined. Tap selected again to clear.
- Natural-language parse as user types (local, offline): "call Raj tomorrow 5pm !high #Work". Show an inline
  "Due tomorrow, 5:00 pm" hint; tokens are removed from title only when the user taps the hint or submits.
- Defaults: no date, no priority, project = Inbox (or current project if opened from a project, or quadrant if from Priorities).
- Primary "Add task" button disabled until title non-empty. Enter key = add and keep sheet open for next task ("Add another" toggle).
- "Add details" expands notes + subtasks inline.

## 3. Task details
- Title editable inline, large. Check circle left.
- One grouped card: Due (date + time + reminder), Priority (segmented: None Low Med High), Project, Repeat (phase 2).
- Notes: auto-growing field with placeholder "Add notes".
- Subtasks: list with inline add, drag to reorder, progress "2 of 5".
- Primary action row: **Start focus** (starts Pomodoro on this task), Move to quadrant, Delete (in overflow, with Undo).
- Footer: "Created 12 Sep 2026" muted.

## 4. Priorities (was Priority Matrix)
- Header: "Priorities" + one Info icon + overflow (Filters, Hide done, Smart sort). Remove the 5 icons.
- Summary strip (compact, 1 row): "4 open · 1 done today" + thin stacked bar of the four quadrant counts (real colors).
- Segmented control: **All | Do first | Schedule | Delegate | Someday**, scrollable, full labels, counts as small badges.
- All = 2x2 grid. Each cell: neutral card, colored dot + name (14/600) + count, up to 3 task rows (wrap by word), "+N more".
  Empty cell: just "+ Add" text button in the quadrant color, no big icon, no "No tasks here".
  Tap cell header to open the single-quadrant view (replaces the tiny expand arrows).
- Single quadrant view: full list, drag to reorder, drag between quadrants via the All view; swipe to complete/move.
- Exactly ONE add action per view: the center Add in the bar (pre-selects the visible quadrant). Remove "+ Add" in header,
  the in-body orange pill and the floating button.
- Info sheet: 4 short rows, one handle, scrolls, closes above bar. Contains the Smart sort explanation.
- Fix: counts. "Open" = not completed. "Done" = completed. Never mix.

## 5. Focus (was Pomodoro Focus)
- Segmented: Focus / Short break / Long break / Stopwatch.
- Big timer (64, tabular) centered in a thin ring. Below: current task chip ("Working on: Indus Application", tap to change, or "No task").
- Controls: Start (primary, 56 high, pill), Reset (secondary icon), Skip. While running: Pause (primary), Stop.
- Session dots (4) show progress to the long break. Today total: "3 sessions · 1h 15m".
- Voice coach card: compact row with On/Off switch and a chevron to options. Sound: horizontal chips ("None, Clock, Rain...") not a 3x3 grid of big tiles.
- Timer is **end-time based** (store `endsAt`), runs in a foreground service with a persistent notification, survives app kill
  and screen off, and never drifts.
- Finish: haptic + sound + notification "Focus complete. Take a 5 minute break." with Start break / Skip.
- Keep screen on while running (optional setting).

## 6. Projects
- Header: "Projects" + Add icon. No banner.
- Grid or list (toggle remembered). Card: color dot, name, "3 of 8 done", thin progress bar, overflow. Compact height (about 96).
- New project: bottom sheet (not center dialog) with name field, color row (8 colors, 1 row, scroll), optional icon, "Create".
- Project detail: header uses page color (not a tinted block; status bar matches). Tabs or filter: Open / Done. List with the
  same task row as Inbox. Empty state with one "Add task" button (no duplicate FAB; choose FAB OR button, not both).
- Overflow: Rename, Change color, Archive, Delete (with confirm + Undo).

## 7. Settings
- Grouped list with search. Group headers 12/600 muted (not pink caps). Rows: icon (muted), title, value line, chevron/switch.
- Appearance: Theme (Light / Dark / System), Accent (5 swatches, flat, selected = ring + check), Font size, Density.
- Live preview card at top of Appearance showing a sample task row with chosen accent and density.
- Data: Backup, Restore, Export (JSON/CSV). About: version, privacy, feedback.

## States every screen must have
Loading (skeleton, not spinner), Empty, Error + Retry, Offline-safe (local first), Large text (200%), Dark mode, Landscape-safe (no overflow).
