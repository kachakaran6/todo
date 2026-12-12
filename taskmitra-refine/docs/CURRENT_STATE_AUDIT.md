# TaskMitra: Current State Audit (from screenshots)

Source: `reference-screenshots/`. Findings are from the UI only. The AI must confirm each one in code
(see `prompts/01_audit.md`) before changing anything. Framework is assumed Flutter (Material widgets,
`com.taskmitra.application`); confirm first.

## App map today
Bottom bar: Capture, Pomodoro, [+], Matrix, Projects. Settings is a gear on each screen.
Also exists: Task Details, New Project dialog, Project detail, Matrix info sheet, Add Task sheet,
Pomodoro voice guidance + ambient sounds, home screen widgets (Today, Quick Add, Inbox, Focus).

## What works (keep)
- Clear core idea: capture fast, sort by priority, focus with a timer, group by project.
- Eisenhower matrix with a 2x2 view and per-quadrant tabs.
- Pomodoro with voice guidance and ambient sound, which is a real differentiator.
- Accent colors, dark mode, task density, default home screen, widgets.
- Empty states already exist (project detail, matrix quadrants).

## Problems by severity

### P0: Bugs and wrong information
1. **Matrix summary contradicts itself.** Header says "4 done" and "4 active tasks", but all 4 are
   unfinished in the Backlog quadrant (`matrix-2x2-grid.jpg`). The green bar shows Backlog's color, so it reads as progress.
2. **Matrix info sheet has two drag handles** and the bottom nav draws over the sheet; a pink bar peeks out
   under the nav (`matrix-info-sheet.jpg`). Sheets must sit above the nav and have one handle.
3. **Task titles break mid-word**: "Indus Ap / plication" in the Backlog card.
4. **Truncated labels everywhere**: "Eisenhower 4-Quadra...", "Urgent & Im...", "Not Urgent &...",
   tab "Deleg" is clipped.
5. **Backlog quadrant list is cut off** by the Add task button (third task is half hidden).
6. **Lag and hangs** reported by the owner (see `PERFORMANCE_PLAN.md`).

### P1: UX friction
7. **Three "Add" buttons on one screen** (`matrix-single-quadrant-schedule.jpg`): header "+ Add",
   center "Add to Schedule", floating "Add to Schedule", plus the global [+] in the nav. Pick one.
8. **Add Task sheet has an unclear date row**: a "Date" chip and a "Tomorrow" chip side by side. Is Tomorrow selected?
   No visible chosen state, no Today, no "Next week".
9. **Same screen, three names**: "Capture" (tab), "Quick Capture" (title), "Inbox" (Settings: default home screen).
10. **Jargon**: "Focus Grid Summary", "Workspaces & Folder Categories", "Eisenhower 4-Quadrant",
    "Ambient White Noise", "Quadrant II is empty". Use plain words (see `UX_COPY.md`).
11. **Matrix header has 5 unlabeled icons** (info, hide, filters, timer, settings). Too many; some belong in a menu.
12. **Projects screen repeats itself**: the "1 Workspace Project" banner says what the card below already shows.
    Project card is 60% empty space.
13. **Inbox shows only titles.** No due date, project or priority hint, so triage means opening each task.
14. **Task Details**: "No due date / No priority / Inbox" are three full-width rows for the lightest data. Notes and subtasks
    are fine, but there is no quick action row and no timer shortcut.
15. **Settings is one long flat list** with no grouping for Data, Notifications, About. No search.

### P2: Visual polish (why it feels "sober")
16. **Pink everywhere**: active tab, section labels, switches, buttons, selected states all use the same hot pink at the
    same weight. No hierarchy.
17. **Tinted + outlined colored cards** (red, amber, blue, green borders and fills) look busy. Use neutral cards with a small color dot.
18. **Near-white flat background** with pale cards: low depth, no warmth.
19. **Huge Pomodoro ring in full accent** at rest (25:00 untouched) competes with the Start button.
20. **Settings accent list includes orange and black** with no matching tokens; no palette logic.
21. **Typography is one weight and one size family**: titles, rows, labels look alike. No tabular numerals on the timer.
22. **Bottom nav is a floating pill** with a raised center FAB that overlaps list content and sheets.
23. **Status bar color** on Project detail does not match the header tint.
24. **No visible motion or feedback design** (haptics, check animation, undo).

## Likely technical causes of lag (verify in code)
- Timer ticks via `setState` on the whole Pomodoro screen (rebuilds ring, sound grid, voice card every second).
- Heavy shadows and many `BoxShadow` blur layers on lists and cards; colored glow on accent swatches.
- Whole-screen rebuilds when any task changes (no granular state or selectors).
- Non-lazy lists, or lists inside `SingleChildScrollView + Column`.
- TTS and audio initialised on the UI thread or on every screen open.
- Database reads on the main isolate, unindexed queries, no stream de-duplication.
- Multiple screens kept alive in an `IndexedStack` all rebuilding on every state change.
