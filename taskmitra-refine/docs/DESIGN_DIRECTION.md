# Design Direction: Wrapup system, adapted for TaskMitra mobile

Base: `design-system/wrapup-design-system/` (provided by the owner, unchanged).
Wrapup is written for React + Tailwind. TaskMitra is a phone app, so this file says what carries over
and what is added. Mobile code lives in `design-system/mobile/` (`tokens.json`, `app_tokens.dart`, `app_theme.dart`).

## Feel
Calm, warm, paper-like, quick to scan. Premium comes from restraint: one accent, real type hierarchy,
soft depth, smooth motion. Not from more color or bigger shadows.

## Carried over from Wrapup (do not change)
- Warm stone neutrals (light: `#ECE9E4` page, `#F5F3EF` card; dark: warm charcoal `#141110` page, `#1E1C1A` card).
- Light is default. Theme setting is Light / Dark (Follow system may be added as a third option).
- Accent discipline: primary color ONLY for the main action, active state, and key highlights.
- Semantic status colors: success green, warning amber, destructive red.
- Inter font, tight heading tracking, type scale 12/14/16/18/20/24/32/48/64.
- Radii: card 12, control 10, small 8, large 16, pill full. Three surfaces: page, card, popover.
- Plain human copy; short noun navigation.

## Accent presets
Wrapup ships five presets: violet, skyblue, pink, yellow, monochrome.
- TaskMitra's current accents: pink, blue, yellow, orange, black.
- Mapping for existing users (migrate saved value): pink to pink, blue to skyblue, yellow to yellow,
  black to monochrome, **orange to yellow** (no orange token exists). Violet is new.
- **Default accent: pink** (keeps today's identity). Wrapup's own default is violet; owner may switch the default.
- Pink here is the Wrapup rose `hsl(346 72% 46%)` = `#CA2148`: deeper and more refined than today's hot pink, passes contrast on white text.

## Added for mobile (not in Wrapup)
1. **`info` token** (sky blue) for the Delegate quadrant and informational chips.
2. **Quadrant colors**: Do first = destructive red, Schedule = warning amber, Delegate = info sky,
   **Someday = neutral muted** (not green; green means done).
3. **Neutral cards + small color cue.** Today's matrix uses colored borders and tinted fills. Replace with
   a neutral card, 1px border, and a 8px colored dot or 3px leading bar. Color is information, not decoration.
4. **Tabular numerals** (`FontFeature.tabularFigures()`) on timer, counts, dates, so digits do not jitter.
5. **Timer type**: 64/700 with -1.6 tracking. Ring is a thin 8px stroke, muted track, accent progress. At rest the
   ring shows track only (or full track + small accent cap), so the Start button is the loudest item.
6. **Elevation rule**: resting cards = border + `shadow-sm`; floating bar/FAB = `shadow-md`;
   sheets/dialogs = `shadow-lg`. Never stack. Blur radius max 24 for lists.
7. **Touch**: min 48x48dp targets. Row height 56 (comfortable), 48 (compact), 64 (spacious) for the density setting.
8. **Motion**: 150ms (press, check), 220ms (sheet, tab), ease-out-cubic. Honor "reduce motion".
   Check-off: ring fills, title strike-through fades, row collapses with Undo snackbar.
9. **Haptics**: light on check/uncheck and tab change, medium on timer start/finish, none on scroll.
10. **Bottom navigation**: flat bar (card surface + top hairline), 4 destinations + center Add.
    Content must have bottom padding equal to the bar height. Sheets open above the bar (use root navigator).

## Palette (hex, generated from Wrapup HSL)
| Token | Light | Dark |
|---|---|---|
| background | #ECE9E4 | #141110 |
| card | #F5F3EF | #1E1C1A |
| popover | #F7F5F2 | #272321 |
| foreground | #231E1A | #F7F5F3 |
| muted-foreground | #5F554E | #BFB8B0 |
| border | #D2CCC6 | #363230 |
| destructive | #CA2121 | #DF4949 |
| success | #218355 | #5EC997 |
| warning | #AE6C09 | #F5B547 |
| info (added) | #107FB2 | #63C4EE |

Accents: see `design-system/mobile/tokens.json`.

## Typography roles (Inter)
| Role | Size / weight | Use |
|---|---|---|
| Timer | 64 / 700, tabular | Pomodoro clock |
| Screen title | 32 / 700, -0.8 | Tab title (large, collapses on scroll) |
| Sheet title | 24 / 700 | Sheets, dialogs |
| Section | 12 / 600, caps off, muted | Group headers (stop using ALL-CAPS pink) |
| Task title | 16 / 600 | Rows |
| Body | 14-16 / 400 | Notes, descriptions |
| Meta | 12 / 500, muted, tabular | Due date, project, counts |

## Do not
- Hardcode hex or `Colors.*` in widgets. Everything from theme/tokens.
- Use the accent for section labels, icons, borders and buttons all at once.
- Add gradients or glow (the current FAB gradient and accent-swatch glow go).
- Nest a card inside a card. Use whitespace and 1px dividers.
