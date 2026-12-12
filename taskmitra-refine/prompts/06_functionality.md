# Phase 6: Functionality

Implement `docs/FUNCTIONAL_SPEC.md` fully where not already done in earlier phases:
1. Matrix function as a pure, unit-tested module (smart sort + overrides + reset).
2. Data migration (accents, new fields, indexes) with a test that upgrades a copy of the current production DB without loss.
3. Reminders and notification actions (Done, Snooze, Tomorrow); permission asked in context; works after reboot.
4. Undo everywhere; search; backup/restore/export (versioned JSON, validated import).
5. Focus stats basics (sessions and minutes per day) if the schema allows without risk.
6. Home widgets restyled and verified.
Do not add accounts, sync, AI or subscriptions. Document every decision in `docs/DECISIONS.md`.
Acceptance: all functional items in `docs/QA_CHECKLIST.md` pass on a release build.
