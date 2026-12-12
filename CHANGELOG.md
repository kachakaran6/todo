# Changelog

## 1.3.4+19
- **Mitra Audio Capture**: Added `AudioRecord` source fallback (`MIC` → `VOICE_RECOGNITION` → `DEFAULT`) in `MitraRecordingService` for reliable initialization across Android devices.
- **Mitra Live Speech-to-Text**: Fixed `ParcelFileDescriptor` read-end cleanup after `SpeechRecognizer.startListening`, added automatic fallback to direct STT when `EXTRA_AUDIO_SOURCE` is rejected, added locale fallback, and flushed buffered partial transcripts on silence, pause, and end meeting.
- **Mitra Recording UI**: Passed preferred meeting language (`en-IN`, `hi-IN`, `gu-IN`) to native STT and surfaced recording errors with an inline dismissible banner.

## 1.3.3+18
- **Task Assignee**: Added an "Assign to" option in Quick Add and Task Details with recent assignee suggestions and metadata pills on task rows.
- **Inbox First-Launch Polish**: Removed the duplicate "Add task" button from the Inbox empty state so only the bottom bar `+` action is shown.
- **Priorities & Matrix**: Fixed live task state updates when moving tasks to Do First, added quadrant move actions in single-quadrant views, and ensured tasks stay in their project and remain movable across all quadrants.
- **Theme Consistency**: Updated Projects and Project Details to follow the active app theme color (such as Yellow) when using the default/theme project color.
- **Live Sync**: Switched single-task detail views to a live database stream so scheduled dates and project changes reflect immediately.
- **Focus Audio**: Added continuous Focus background ambient sound playback (`Clock`, `Rain`, `Cafe`, `Forest`) that keeps playing smoothly after the timer ends without interrupting external music.

## 1.3.0+15
- **Mitra Intelligence**: Added always-on, offline-first AI Meeting Recorder & Smart Notes Engine inside TaskMitra.
- **Continuous Recording**: Native Android foreground microphone service (`MitraRecordingService`) with 30s sequential WAV chunking, live waveform, Pause/Resume, crash/interruption recovery, and no arbitrary duration cap.
- **Multilingual Free AI**: Automatic detection for English, Hindi, Gujarati, Gujlish, and Hinglish; extracts discussion points, decisions, ideas, deadlines, questions, announcements, and action items with smart deduplication and zero paid cloud APIs (optional self-hosted Whisper & Ollama support).
- **TaskMitra Integration**: 12-section structured meeting reports, speaker renaming, Markdown export, and one-tap "Review & Add to DoIt" task creation linked to the originating meeting.
- **Database**: Upgraded Drift schema to v5 (`meetings`, `meeting_chunks`, `meeting_transcript_segments`, `meeting_notes`, `meeting_action_items`).

## 1.1.0+10
- **Design System**: Applied Wrapup warm-stone palette (Light default + Dark + System), bundled offline `Inter` (400/500/600/700), 5 refined accent presets (`violet`, `skyblue`, `pink`, `yellow`, `monochrome`), flat bottom bar, and `lib/ui/` component library.
- **Inbox & Quick Add**: Renamed Capture to Inbox, added one-card-at-a-time "Sort inbox" triage, swipe-to-complete/sort, multi-select bulk actions, offline natural-language parser (`today`, `tomorrow`, weekdays, times, `!priority`, `#project`), and inline Task Details autosave with "Start focus".
- **Priorities, Focus, Projects, Settings**: Fixed Matrix open vs. done counts, renamed Backlog to Someday (neutral, not green), single Add action, end-time Focus timer (`endsAt`) in an isolated `RepaintBoundary`, compact Projects with bottom-sheet creation, and searchable grouped Settings with live Appearance preview.
- **Performance & Data**: Added Drift v4 schema migration with composite indexes, `focus_sessions` table, matrix override columns, stream deduplication, R8 release minification, and v2 JSON backup/restore validation.
