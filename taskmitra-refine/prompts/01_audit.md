# Phase 1: Audit and codebase map

1. Detect the stack: framework and version, state management, navigation, database/ORM, audio/TTS, notifications, widgets, CI.
   If it is not Flutter, say so and adapt every Dart sample in `design-system/mobile/` to that stack (use `tokens.json` as the source).
2. Create `docs/CODEBASE_MAP.md`: folder structure, screens to files, state flow, DB schema, platform channels, key packages.
3. Verify each finding in `docs/CURRENT_STATE_AUDIT.md` in code. Mark each: confirmed / not reproduced / worse than described,
   with file and line references. Add new findings.
4. Profile baseline on a real device in `--profile`: startup time, scroll fps in Inbox and Priorities, timer screen fps, memory over 5 min.
   Save to `docs/PERF_LOG.md` (baseline section).
5. List dead code, duplicated widgets and hardcoded colors/sizes (grep counts).
6. Back up: create branch `refine/main`, tag the current state `pre-refine`, document how to roll back.
7. Output a phased plan with effort and risk per phase. Do **not** change app code in this phase except adding the branch and docs.
