---
name: wrapup-design-system
description: Apply the Wrapup UI/UX design system, warm stone neutral palette, typography, elevation, layout primitives, and component patterns to any web application. Use when building or restyling an app with the Wrapup look and feel.
---

# Wrapup Design System

Use this skill to apply the **Wrapup** UI/UX design system to any React + Tailwind CSS web application.

## 1. Design Philosophy & Feel
- **Calm, friendly, and easy to scan**: Warm stone neutrals in light mode (low-glare, paper-like) and warm charcoal in dark mode.
- **Theme**: Light is the default. Theme control is **Light** or **Dark** only.
- **Accent discipline**: Use `--primary` (`bg-primary`, `text-primary`) only for primary actions, active states, and key highlights. Never hardcode raw hex values in components.
- **Semantic status**: Green (`--success`), Amber (`--warning`), and Red (`--destructive`).

## 2. Design Tokens & Templates
Copy the reference files from this skill's `references/` directory into your target project:
1. `references/tokens.css` → merge into `src/index.css` (includes Light/Dark warm stone neutrals, 5 `data-accent` presets: `violet`, `skyblue`, `pink`, `yellow`, `monochrome`, elevation shadows, and radii).
2. `references/tailwind.config.js` → merge into `tailwind.config.js`.

### Key Token Summary
- **Typography**: `Inter` for UI (`font-feature-settings: "cv02", "cv03", "cv04", "cv11"`), `JetBrains Mono` for code/technical details.
- **Type Scale**: `12px` (`xs`), `14px` (`sm`), `16px` (`base`), `18px` (`lg`), `20px` (`xl`), `24px` (`2xl`), `32px` (`3xl`), `48px` (`4xl`), `64px` (`5xl`).
- **Radii**: `12px` cards (`--radius`), `10px` controls (`--radius-control`), `8px` (`sm`), `16px` (`xl`), `999px` / `full` pills.
- **Elevations**: Three distinct surfaces — page (`--background`), card (`--card`), popover (`--popover`) — paired with `--shadow-sm`, `--shadow-md`, `--shadow-lg`.

## 3. Component & Layout Architecture
Organize UI into two layers:
- **Primitives (`src/components/ui/`)**: Radix/shadcn-style accessible primitives: `accordion`, `badge`, `button`, `card`, `date-field`, `dialog`, `dropdown-menu`, `input`, `label`, `select`, `separator`, `sheet`, `skeleton`, `switch`, `tabs`, `textarea`, `tooltip`.
- **Layout Primitives (`src/components/layout/primitives.tsx`)**:
  - `Container`: Max-width centered page wrapper with consistent horizontal padding.
  - `Section`: Vertical spacing block for grouping related content.
  - `PageHeader`: Title, optional subtitle/description, and right-aligned primary action slot.
  - `EmptyState`: Centered icon, concise message, and optional CTA when no data exists.
  - `ErrorState`: Clear error message with retry action.
  - `StatusBadge`: Pill badge mapped to `--success`, `--warning`, `--destructive`, or `--muted`.
  - `LoadingSkeleton`: Shimmering placeholder matching card/list geometry.

## 4. UX & Copy Guidelines
- **Plain, human language**: Prefer active, everyday words (*write, activity, send, summary*).
- **Avoid jargon on customer-facing pages**: Do not use *synthesize, telemetry, ingestion, autonomous, pipeline,* or *radar*.
- **Navigation naming**: Keep top-level nav short and noun-based (e.g., *Today, Reports, Activity, Integrations, Settings*). Gate admin views behind role checks.
