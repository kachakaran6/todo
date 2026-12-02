# Changelog

## 1.1.0+10
- **Design System**: Applied Wrapup warm-stone palette (Light default + Dark + System), bundled offline `Inter` (400/500/600/700), 5 refined accent presets (`violet`, `skyblue`, `pink`, `yellow`, `monochrome`), flat bottom bar, and `lib/ui/` component library.
- **Inbox & Quick Add**: Renamed Capture to Inbox, added one-card-at-a-time "Sort inbox" triage, swipe-to-complete/sort, multi-select bulk actions, offline natural-language parser (`today`, `tomorrow`, weekdays, times, `!priority`, `#project`), and inline Task Details autosave with "Start focus".
- **Priorities, Focus, Projects, Settings**: Fixed Matrix open vs. done counts, renamed Backlog to Someday (neutral, not green), single Add action, end-time Focus timer (`endsAt`) in an isolated `RepaintBoundary`, compact Projects with bottom-sheet creation, and searchable grouped Settings with live Appearance preview.
- **Performance & Data**: Added Drift v4 schema migration with composite indexes, `focus_sessions` table, matrix override columns, stream deduplication, R8 release minification, and v2 JSON backup/restore validation.
