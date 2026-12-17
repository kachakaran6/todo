# Meeting Notes (Mitra Intelligence) — Codebase Map

## Overview
The Meeting Notes feature in TaskMitra is implemented under **Mitra Intelligence** (`lib/features/mitra/`) with native Android foreground audio recording & live speech-to-text (`MitraRecordingService.kt`), Drift SQLite persistence (`Meetings`, `MeetingChunks`, `MeetingTranscriptSegments`, `MeetingNotes`, `MeetingActionItems`), Riverpod state management, and GoRouter navigation.

## 1. Entry Points & Routes
- **Inbox AppBar**: Mic icon button (`Icons.mic_none_rounded`, tooltip `'Mitra Intelligence'`) in `lib/features/inbox/presentation/screens/inbox_screen.dart` (line 393-397) → `context.push('/mitra')`.
- **Settings Screen**: `TmListRow` `'Mitra Intelligence'` in `lib/features/settings/presentation/screens/settings_screen.dart` (line 370-377) → `context.push('/mitra')`.
- **Routes** (`lib/app/routes.dart`, lines 221-239):
  - `/mitra` (`mitra_dashboard`) → `MitraDashboardScreen`
  - `/mitra/record` (`mitra_record`) → `MitraRecordingScreen`
  - `/mitra/meeting/:id` (`mitra_report`) → `MitraReportScreen(meetingId: id)`

## 2. UI Files (`lib/features/mitra/presentation/screens/`)
- `mitra_dashboard_screen.dart`: Lists all meetings (`allMeetingsProvider`), search/filter by query & project, pending action item badge, active recording banner, "Start Meeting" bottom sheet (title, language, project, consent), and Free AI Settings sheet (self-hosted Whisper/Ollama URLs).
- `mitra_recording_screen.dart`: Live recording view with waveform, elapsed timer, pause/resume/end controls, speaker selector & rename dialog, live notes & transcript tabs, and manual note/transcript text input.
- `mitra_report_screen.dart`: Post-meeting report view with executive summary, categorized notes (discussion, decision, idea, deadline, question, announcement), action items (approve to TaskMitra task / dismiss / view task), full transcript search, markdown copy, and delete.

## 3. State & Application Logic (`lib/features/mitra/application/`)
- `mitra_providers.dart`:
  - `mitraRepositoryProvider` → `MitraRepository(appDatabaseProvider)`
  - `mitraIntelligenceEngineProvider` → `MitraIntelligenceEngine`
  - `allMeetingsProvider`, `pendingMitraActionCountProvider`, `meetingProvider(id)`, `meetingSegmentsProvider(id)`, `meetingNotesProvider(id)`, `meetingActionItemsProvider(id)`, `meetingChunksProvider(id)`
  - `mitraAiConfigProvider` (`MitraAiConfigNotifier` backed by `SharedPreferences`)
  - `mitraSessionProvider` (`MitraSessionController` managing recording lifecycle, STT events, chunk queue, and recovery)
- `mitra_audio_recorder.dart`: `MitraAudioRecorder` interface and `PlatformMitraAudioRecorder` backed by `MethodChannel('com.taskmitra.application/mitra_audio')` and `EventChannel('com.taskmitra.application/mitra_audio_events')`.
- `mitra_intelligence_engine.dart`: Rule-based + optional local Ollama extraction of decisions, ideas, questions, deadlines, action items, and executive summaries.
- `mitra_language_detector.dart`: Heuristic detector for `en`, `hi`, `gu`, `hinglish`, `gujlish`, `gu_hi`.
- `mitra_stt_service.dart`: Self-hosted Whisper HTTP client with Free AI Guard (blocks paid cloud endpoints).

## 4. Domain & Repository
- `lib/features/mitra/domain/mitra_models.dart`: `MeetingEntity`, `MeetingChunkEntity`, `MeetingTranscriptSegmentEntity`, `MeetingNoteEntity`, `MeetingActionItemEntity`, `MeetingReport`, `MitraAiConfig`, enums (`MeetingStatus`, `NotesLanguage`, `DetectedLanguage`, `NoteCategory`, `ActionItemStatus`, `ChunkStatus`).
- `lib/features/mitra/data/mitra_repository.dart`: Drift queries, streams, mutations, search, `approveActionItemToTask` (inserts into `Tasks` table and links `taskId`), and `deleteMeetingPermanently`.

## 5. Database Schema & Migrations (`lib/data/local/`)
- `tables.dart` (lines 232-340): `Meetings`, `MeetingChunks`, `MeetingTranscriptSegments`, `MeetingNotes`, `MeetingActionItems`.
- `database.dart`: `schemaVersion => 6`. Tables added in `from < 5` migration (lines 79-86) + `_createMitraIndexes()` (lines 113-129). `database.g.dart` is generated and up to date (unit tests pass).

## 6. Platform Code (Android)
- `android/app/src/main/AndroidManifest.xml`: `MitraRecordingService` declared with `foregroundServiceType="microphone"`. Permissions: `RECORD_AUDIO`, `POST_NOTIFICATIONS`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MICROPHONE`, `WAKE_LOCK`.
- `android/app/src/main/kotlin/com/example/todo/MainActivity.kt`: Registers `mitra_audio` MethodChannel & `mitra_audio_events` EventChannel.
- `android/app/src/main/kotlin/com/taskmitra/application/MitraRecordingService.kt`: Foreground service recording 16kHz 16-bit mono PCM WAV in 30s chunks, streaming amplitude telemetry, and running Android `SpeechRecognizer` (via `EXTRA_AUDIO_SOURCE` pipe on Android 13+ / fallback on older APIs).

## 7. Wiring & Gaps Observed
- **Wired**: Entry points (Inbox + Settings), GoRouter routes, Riverpod providers, Drift tables + v5 migration, generated `database.g.dart`, Android manifest & service.
- **Gaps relative to complete Meeting Notes**:
  - No standalone "Create text/manual meeting note" flow without starting an audio recording (must have mic permission & start recording).
  - No `attendees` or `agenda` fields on `Meetings`, no rich note editor with autosave (debounced 400ms), no Undo on delete.
  - Project detail screen (`project_detail_screen.dart`) does not display linked meetings.
  - Backup/restore (`data_transfer_service.dart`) does not include Mitra meeting tables.
  - Action item completion in `Tasks` is not reflected back in the meeting note UI.
  - No PDF/text file share/export beyond clipboard Markdown copy.
