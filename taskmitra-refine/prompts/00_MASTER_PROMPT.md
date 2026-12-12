# MASTER PROMPT (paste this first)

You are a senior mobile product designer and engineer. You will refactor my Android app **TaskMitra** into a premium,
polished, fast, easy-to-use task app. The repo already contains the full brief. Do not skim it.

## Step 0: Read, in this order
`AGENTS.md`, `docs/CURRENT_STATE_AUDIT.md`, `docs/DESIGN_DIRECTION.md`, `design-system/wrapup-design-system/SKILL.md`,
`design-system/mobile/*`, `docs/SCREEN_SPECS.md`, `docs/FUNCTIONAL_SPEC.md`, `docs/UX_COPY.md`, `docs/PERFORMANCE_PLAN.md`,
`docs/QA_CHECKLIST.md`, and look at every image in `reference-screenshots/`.

## What I want
A complete refactor of **UI, UX and functionality**:
1. The current UI is too sober and plain. Apply the Wrapup design system (warm stone neutrals, Inter, restrained accent,
   soft depth) and enhance it as described, so the app feels premium and calm.
2. Fix every bug and friction point in the audit (wrong "4 done" summary, double drag handles, clipped text, mid-word breaks,
   duplicate Add buttons, inconsistent names, jargon).
3. Remove lag and hangs. Measure first, then fix, using the performance plan.
4. Improve functionality per the functional spec: reliable timer, smarter matrix, quick-add parsing, inbox triage, undo, search, backup.
5. Keep every existing feature and all user data safe (migrate, never reset).

## How to work
Follow the phases in order. After each phase: summarize what changed, show before/after notes, run analyze + tests, commit,
then continue without waiting unless blocked.
- Phase 1 `prompts/01_audit.md`
- Phase 2 `prompts/02_design_system.md`
- Phase 3 `prompts/03_performance.md`
- Phase 4 `prompts/04_screens_inbox_add_details.md`
- Phase 5 `prompts/05_screens_priorities_focus_projects_settings.md`
- Phase 6 `prompts/06_functionality.md`
- Phase 7 `prompts/07_qa_polish_release.md`

Start now with Phase 1. Reply first with: detected stack, your plan (max 15 lines), and risks. Then begin.
