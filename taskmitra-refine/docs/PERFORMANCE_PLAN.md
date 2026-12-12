# Performance Plan (fix lag and hangs first)

Rule: **measure, then fix.** Run in `flutter run --profile` on a real mid-range Android phone (not debug, not emulator).
Use DevTools Performance, CPU Profiler and "Track widget rebuilds". Record before/after numbers in `docs/PERF_LOG.md`.

## Targets
- 60 fps minimum, 90/120 where the device supports it. Frame build <= 8ms, raster <= 8ms.
- Cold start to first interactive frame <= 2s; tab switch <= 100ms; open Add sheet <= 150ms.
- No frame > 32ms during scroll, sheet open or timer running. Memory stable over 10 min of Focus.
- APK/AAB size must not grow more than 10% (watch bundled fonts, sounds).

## Checklist by suspect (from `CURRENT_STATE_AUDIT.md`)
1. **Timer rebuilds.** Only the clock text and ring listen to a `ValueListenable`/`Ticker`. Wrap in `RepaintBoundary`.
   Sound tiles, voice card and tabs are `const` and never rebuild per second.
2. **State granularity.** Use selectors (`select`/`BlocSelector`/`ValueListenableBuilder`) so a task edit rebuilds one row, not the screen.
   Give list items stable `ValueKey(task.id)`.
3. **Lists.** `ListView.builder`/slivers only; no `Column` inside `SingleChildScrollView` for task lists. Set `itemExtent` or
   `prototypeItem` for fixed-height rows. Use `AutomaticKeepAlive` sparingly.
4. **Paint cost.** Remove big blurs, colored glows, gradients on the FAB and swatches, `Opacity` over subtrees (use color alpha),
   nested `ClipRRect` + `BoxShadow` stacks. Prefer border + `shadow-sm`. Check `saveLayer` count in the profiler.
5. **Database.** Run on a background isolate (Drift isolate / Isar async / sqflite is already off-thread but batch writes).
   Add the indexes in `FUNCTIONAL_SPEC.md`. Expose streams with `distinct()` and limit queries per screen (Inbox: open only; Matrix: open + done today).
6. **Startup.** Defer non-critical init (TTS, audio, notifications channels, widgets) until after first frame (`WidgetsBinding.addPostFrameCallback`).
   Bundle Inter; do not fetch fonts at runtime. Avoid synchronous JSON/asset loads before `runApp`.
7. **Audio/TTS.** One shared player, lazy clip load, dispose on leaving Focus (but not while the timer runs), never create a new engine per tap.
8. **Navigation.** Do not keep all 4 tabs rebuilding in an `IndexedStack`; build lazily and keep state with `PageStorageKey`/`AutomaticKeepAlive`.
   Avoid rebuilding the whole app on theme change: theme only at the root, with `const` subtrees.
9. **Images/icons.** Use vector/font icons, `cacheWidth`/`cacheHeight` on any bitmap, precache only what is visible.
10. **Release build** flags: `--release` with R8/proguard on, `--split-per-abi`, Impeller on (Android default in current Flutter). Test the release build, not debug.

## Anti-jank patterns to add as lint/review rules
- No `setState` in a widget that owns more than ~30 lines of subtree.
- No work in `build()` (sorting, parsing, formatting dates): precompute in the view model.
- No `await` before `showModalBottomSheet`'s first frame.
- Animations use `AnimatedBuilder`/implicit animations on small subtrees only.

## Deliverable
`docs/PERF_LOG.md` with: device, build mode, before/after table (startup, scroll fps, timer fps, memory), list of fixes, remaining risks.
