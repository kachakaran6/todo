# taskmitra-refine

Everything an AI coding assistant needs to refactor **TaskMitra** into a polished, premium, fast app.

## What is inside
| Path | What it is |
|---|---|
| `AGENTS.md` | Rules the AI must follow (copy to `CLAUDE.md` for Claude Code) |
| `prompts/00_MASTER_PROMPT.md` | Paste this first |
| `prompts/01..07_*.md` | One prompt per phase (audit, design system, performance, screens x2, functionality, QA) |
| `docs/` | Audit, design direction, screen specs, functional spec, UX copy, performance plan, QA checklist |
| `design-system/wrapup-design-system/` | Your Wrapup design system, unchanged |
| `design-system/mobile/` | Wrapup converted for a phone app: `tokens.json`, `app_tokens.dart`, `app_theme.dart` |
| `reference-screenshots/` | 11 screenshots of the current app, named by screen |

## How to use
1. Unzip into the **root of your TaskMitra project** (so `AGENTS.md`, `docs/`, `prompts/`, `design-system/` sit beside your code).
   If a `docs/` folder already exists, merge. Commit before you start.
2. Open your AI tool in the project (Claude Code, Cursor, Copilot agent, Codex, etc.).
   - Claude Code: `cp AGENTS.md CLAUDE.md`. Optional: copy `design-system/wrapup-design-system` to `.claude/skills/`.
   - Cursor: put AGENTS.md content in `.cursor/rules/`.
3. Paste `prompts/00_MASTER_PROMPT.md`. The AI audits first and replies with a plan.
4. Feed the phase prompts one by one, in order, after each phase is reviewed and committed. Attach screenshots when the tool allows.
5. Test every phase on your phone before moving on. Keep the `pre-refine` git tag as your safety net.

## Notes and assumptions
- The package assumes **Flutter** (the screens look like Material/Flutter). If your app is native Android (Compose/XML) or React Native, Phase 1 tells
  the AI to adapt; `tokens.json` is the neutral source of truth.
- The Wrapup system is for React/Tailwind. Its colors, type scale, radii and rules are kept; the mobile additions (info color, quadrant colors,
  tabular numbers, motion, nav) are listed in `docs/DESIGN_DIRECTION.md`.
- Default accent stays pink to preserve identity. Change it in one line if you prefer Wrapup's violet.
- Copy changes (Capture to Inbox, Matrix to Priorities, Pomodoro to Focus, Backlog to Someday) are proposals in `docs/UX_COPY.md`; edit before use if you disagree.
- Screens I could not see (Today, notifications, widgets, voice settings detail) are covered by rules, not pixel specs. The AI should inspect them in code.
