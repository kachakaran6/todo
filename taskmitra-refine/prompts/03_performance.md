# Phase 3: Performance

Follow `docs/PERFORMANCE_PLAN.md` exactly.
1. Reproduce the lag and hangs with the Phase 1 baseline. Identify top 5 causes with evidence (profiler screenshots or numbers).
2. Fix in this order: timer rebuilds (`RepaintBoundary`, scoped listeners), state granularity and list keys, lists to builders/slivers,
   paint cost (shadows, opacity, gradients), DB queries and indexes off the UI thread, startup deferral, audio/TTS lazy init,
   tab/page lifecycle.
3. After each fix re-measure and add a row to `docs/PERF_LOG.md` (before/after).
4. Add a performance regression test or a simple `integration_test` with `traceAction` for scroll and timer if feasible.
Acceptance: targets in the plan met on a real mid-range device in profile mode; no jank when the Add sheet opens or the timer runs.
