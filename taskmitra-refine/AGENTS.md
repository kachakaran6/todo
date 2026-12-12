# AGENTS.md: TaskMitra refactor rules
(For Claude Code, copy this file to `CLAUDE.md`. For Cursor, copy into `.cursor/rules/taskmitra.mdc`.)

## Mission
Refactor TaskMitra (Android task app: Inbox, Priorities/Eisenhower matrix, Focus/Pomodoro, Projects) into a fast,
polished, premium-feeling product. Better UI, UX, performance and function. **No user data loss. No feature removed
unless this repo's docs say so.**

## Source of truth (read in this order before coding)
1. `docs/CURRENT_STATE_AUDIT.md`: what is wrong today
2. `docs/DESIGN_DIRECTION.md` + `design-system/` : the look (Wrapup design system, mobile adaptation)
3. `docs/SCREEN_SPECS.md` : target screens
4. `docs/FUNCTIONAL_SPEC.md` : data, logic, focus timer, parsing
5. `docs/UX_COPY.md` : every user-visible word
6. `docs/PERFORMANCE_PLAN.md`, `docs/QA_CHECKLIST.md`
7. `reference-screenshots/` : how the app looks now

## Working rules
- **Audit first.** Confirm framework, state management, DB and structure. Verify each audit finding in code. Write
  `docs/CODEBASE_MAP.md`. Do not assume Flutter if the code says otherwise; then translate `design-system/mobile/tokens.json`.
- **Plan before code.** Post a short phased plan, then work in small steps. One logical change per commit, conventional commit messages.
- **Safe changes.** Never reset or drop the database; write migrations with tests. Keep a rollback path (feature flag or git branch `refine/*`).
- **One look system.** All colors, radii, spacing, text styles, shadows come from `design-system/mobile/` tokens and the theme.
  No hardcoded colors or magic numbers in widgets.
- **Performance is a feature.** Profile on a real device in profile/release mode. Follow `PERFORMANCE_PLAN.md`. Log results in `docs/PERF_LOG.md`.
- **Copy** comes from `UX_COPY.md`/localization files, plain language, no jargon.
- **Accessibility** is required: 48dp targets, labels, contrast, text scale to 200%, reduce motion.
- **Tests** with each change: unit (matrix, parser, timer, migration), widget (key screens), one integration flow.
- **Quality gate before saying done:** analyze clean, tests pass, release build runs, checklist in `QA_CHECKLIST.md` updated.
- **Ask the owner only when truly blocked** (missing credentials, ambiguous product decision with data impact). Otherwise decide, note the decision in `docs/DECISIONS.md`.
- **Do not** add accounts, AI features, subscriptions, ads, new analytics or new permissions without approval.
- Keep dependencies minimal; justify each new package in `docs/DECISIONS.md`.

## Definition of done (per screen)
Matches spec, all states (loading/empty/error), dark + light, all accents, font scale 2.0, no overflow, 60 fps in profile mode,
tests written, copy approved, no hardcoded style values.
