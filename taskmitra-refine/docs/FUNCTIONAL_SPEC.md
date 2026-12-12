# Functional Spec

Principle: **do not break or lose user data.** Inspect the existing storage first and migrate; never reset the DB.
If a feature already exists, improve it. Only add what is listed here.

## 1. Data model (reconcile with existing schema)
Task: `id, title, notes, status(open|done), createdAt, updatedAt, completedAt?, dueAt?, hasTime(bool), remindAt?,
priority(none|low|medium|high), projectId? (null = Inbox), urgentOverride?(bool), importantOverride?(bool),
sortOrder, estimatePomodoros?, focusSessions(int)`
Subtask: `id, taskId, title, done, sortOrder`
Project: `id, name, colorKey, iconKey?, archived, sortOrder, createdAt`
FocusSession: `id, taskId?, kind(focus|short|long|stopwatch), startedAt, endedAt, plannedSeconds, completed`
Settings: theme, accent (violet|skyblue|pink|yellow|monochrome), font scale, density, startScreen, timer lengths, voice, sound, showCompletedInToday.
Indexes: `(status, dueAt)`, `(projectId, status, sortOrder)`, `(status, completedAt)`.
Migration: map old accent `blue->skyblue, black->monochrome, orange->yellow`. Keep all existing task ids.

## 2. Priority matrix logic (single source of truth: one pure function, unit tested)
```
urgent    = urgentOverride ?? (smartSort && (overdue || dueToday))
important = importantOverride ?? (priority in [medium, high])
quadrant  = urgent&&important -> DoFirst
            !urgent&&important -> Schedule
            urgent&&!important -> Delegate
            else               -> Someday
```
- Tasks with no date and no priority land in Someday. This is why Inbox tasks show under Backlog today.
- Dragging a task to a quadrant sets the two overrides. "Reset to smart" clears them.
- Counts: `open` = status open. `done today` = completedAt is today. Summary text uses these only.
- Smart sort toggle lives in the overflow menu and is on by default (as today).

## 3. Quick add parsing (local, deterministic, no network)
Recognize (English first; structure for later Hindi): `today, tomorrow, tmr, mon..sun, next week, in 3 days, 5pm, 17:30, at 5`;
`!low !med !high` or `!1 !2 !3`; `#projectname` (fuzzy match, case-insensitive); `@` reserved for labels (phase 2).
Show the parsed result as chips. User can tap a chip to undo that token. Time zone = device. Unit tests for 30+ phrases.

## 4. Inbox triage
- Inbox = tasks with `projectId == null` and not done.
- Triage mode cards: Today, Tomorrow, Later (Someday), Pick project, Delete. Swipe or buttons. Undo last action.
- Bulk actions in multi-select: move to project, set date, set priority, delete.

## 5. Focus / Pomodoro
- Defaults 25 / 5 / 15, long break after 4 focus sessions. All configurable.
- State machine: `idle -> running -> paused -> finished`; transitions persisted. Timer uses `endsAt = now + remaining` and recomputes remaining on each frame; never decrement a counter.
- Foreground service + ongoing notification with Pause/Stop actions (Android). Reschedule exact alarm for finish. Handle Doze and app kill.
- Optional link to a task: finished sessions increment `focusSessions`; log to FocusSession.
- Voice coach: pre-load TTS off the UI thread; milestone phrases (start, halfway, 5 min left, done); respects Do Not Disturb and silent mode; volume setting.
- Ambient sounds: lazy-load one clip when selected, loop gaplessly, fade in/out 300ms, stop on finish. Do not decode all clips at startup.
- Stats (phase 2): daily sessions, minutes, streak.

## 6. Reminders and notifications
Local notifications for `remindAt` and due dates; channels: Reminders, Focus timer. Notification actions: Done, Snooze 10m, Tomorrow.
Ask notification permission in context (first time the user sets a reminder), not at launch.

## 7. Reliability and quality-of-life
- Undo for complete/delete/move (snackbar 5s). Soft delete 7 days (Trash) optional.
- Search across title+notes, with recent searches.
- Backup/restore to a JSON file (share sheet / file picker). Versioned format. Import validates schema.
- Autosave every edit (debounced 400ms). No "Save" buttons on details.
- Offline-first. If cloud sync exists today, keep it and do not change its protocol in this refactor.
- Home widgets (Today, Quick Add, Inbox, Focus) keep working; restyle to the new tokens.
- Crash-safe: global error handler + non-fatal logging (local only unless the app already has analytics).

## 8. Out of scope (do not build unless owner asks)
Accounts/teams, cloud sync redesign, AI features, subscriptions, calendars integration.
