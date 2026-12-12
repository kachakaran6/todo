# Phase 2: Design system and shell

1. Add `app_tokens.dart`, `app_theme.dart` (adapt paths) from `design-system/mobile/`. Bundle Inter (400, 500, 600, 700) locally.
2. Replace the old theme. Support Light, Dark, System and the five accents (`violet, skyblue, pink, yellow, monochrome`); default **pink**.
   Migrate saved accents (blue to skyblue, black to monochrome, orange to yellow).
3. Create a small component library in one folder (`ui/`): `TmButton`, `TmChip`, `TmCard`, `TmListRow`, `TmTaskRow`,
   `TmSectionHeader`, `TmEmptyState`, `TmErrorState`, `TmSkeleton`, `TmSheet` (one handle, root navigator), `TmSegmented`,
   `TmProgressBar`, `TmBadge`, `TmSnack` (with Undo). Each: const-friendly, accessible, tokens only, 48dp targets.
4. Build the new shell: flat bottom bar with Inbox, Priorities, Focus, Projects and a center Add. Large collapsing titles,
   max 2 header actions, overflow menu. Content padding accounts for the bar. Sheets cover the bar.
5. Remove gradients, glows, colored card borders, and ALL-CAPS pink section labels.
6. Add a debug-only "Design gallery" screen showing every component in every state/theme/accent for visual review.
7. Add a CI/lint check or script that fails on hardcoded colors outside theme files.
Acceptance: gallery looks right in light/dark and all accents; no hardcoded colors in `ui/` or screens; analyze clean.
