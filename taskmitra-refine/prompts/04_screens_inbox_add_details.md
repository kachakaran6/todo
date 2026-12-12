# Phase 4: Inbox, Add task, Task details

Implement exactly per `docs/SCREEN_SPECS.md` sections 1, 2, 3 and `docs/UX_COPY.md`. Use `reference-screenshots/inbox-quick-capture.jpg`,
`add-task-sheet.jpg`, `task-details.jpg` as the "before".

Inbox: rename everywhere to "Inbox"; rich row (title wraps by word, due/project/priority meta); swipe to complete and sort;
multi-select; "Sort inbox" triage mode; search; skeleton and empty states; completed hidden by default.
Add task sheet: opens above bar/keyboard; chips Today/Tomorrow/Next week/Pick date, Priority, Project with clear selected state;
local natural-language parsing with a visible "understood as" hint; "Add another" flow; project/quadrant preselect from context.
Task details: inline title, one grouped card for due/priority/project, auto-growing notes, subtasks with reorder and progress,
"Start focus" action, autosave, Undo for delete.
Add widget tests for Inbox row, Add sheet parsing, and Task details autosave. Unit tests for the parser (30+ phrases).
Acceptance: no clipped or mid-word text at font scale 2.0; one drag handle; 60 fps; dark/light/accents verified in the gallery.
