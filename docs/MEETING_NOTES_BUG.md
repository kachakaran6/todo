# Meeting Notes (Mitra Intelligence) — Bug & Root Cause Report

## Reproduction Environment
- **Device**: Android 13 (SDK 33), `3086027538000H5` (`2011i` / `I2011`)
- **Branch**: `fix/meeting-notes` (branched from `master` at `30adf10`)
- **Test baseline**: `flutter test` passes 67/67 existing tests; `flutter analyze lib/features/mitra/` reports 0 issues.

## Root Causes Identified (with File & Line Evidence)

### 1. Pending/Final Audio Chunks Dropped When `activeMeetingId == null`
- **Where**: `lib/features/mitra/application/mitra_providers.dart`
  - `endMeeting()` (lines 328–367): calls `await _recorder.stopRecording()`, which only dispatches `ACTION_STOP` via `startService(intent)` in `MainActivity.kt` (lines 248–254) and returns `true` immediately before `MitraRecordingService.stopRecordingSession()` finishes closing the final WAV chunk and emitting `chunk_ready`. `endMeeting()` immediately runs `retryPendingChunks(id)` and resets `state = const MitraSessionState()` (`activeMeetingId = null`).
  - `_drainChunkQueue()` (lines 524–530):
    ```dart
    final activeId = state.activeMeetingId;
    if (activeId == null) continue;
    final pending = await _repo.getPendingChunks(activeId);
    ```
  - **Impact**:
    1. The final audio chunk emitted after `endMeeting()` is silently skipped because `state.activeMeetingId` is `null`.
    2. `recoverInterruptedSessions()` (line 426) calls `retryPendingChunks(m.id)` when `state.activeMeetingId` is `null` — every chunk is skipped.
    3. Tapping **Retry** on `MitraReportScreen` (line 351) calls `retryPendingChunks(meeting.id)` when `state.activeMeetingId` is `null` — nothing is ever retried.

### 2. Platform Recording Errors Swallowed
- **Where**: `lib/features/mitra/application/mitra_audio_recorder.dart` (lines 175–260)
  - `startRecording()`, `pauseRecording()`, `resumeRecording()`, `stopRecording()` catch all exceptions (`catch (_) { return false; }`), hiding `PlatformException` details (`PERMISSION_DENIED`, `ForegroundServiceStartNotAllowedException`, `INVALID_ARGS`) from the UI.

### 3. Live STT Pipe Conflict on Android 13+ & No Non-Recording Meeting Note Flow
- **Where**: `android/app/src/main/kotlin/com/taskmitra/application/MitraRecordingService.kt` (lines 503–527, 577–598)
  - On Android 13+, `EXTRA_AUDIO_SOURCE` pipe is used while `AudioRecord` holds the mic. If the device's `SpeechRecognizer` rejects `EXTRA_AUDIO_SOURCE`, it falls back to `sttUsePipe = false` (direct mic `SpeechRecognizer`), which conflicts with `AudioRecord` holding the microphone and fails permanently with `ERROR_AUDIO`/`ERROR_CLIENT`.
  - Meanwhile, the app has **no way to create or edit a standalone meeting note** (title, date/time, attendees, agenda, rich notes with bullets/checkboxes, decisions) without starting an audio recording.

### 4. Infinite Spinner on Missing/Errored Report & Missing Loading/Error States on Dashboard
- **Where**:
  - `lib/features/mitra/presentation/screens/mitra_report_screen.dart` (lines 248–267): `if (meeting == null)` renders `CircularProgressIndicator()` indefinitely even when `meetingProvider(id)` has completed with `null` (deleted/missing) or `AsyncError`.
  - `lib/features/mitra/presentation/screens/mitra_dashboard_screen.dart` (lines 271–278): reads `meetingsAsync.valueOrNull ?? const []`, showing `"No meetings yet"` while loading or on DB error instead of a loading skeleton or error state with Retry.

### 5. Missing Integration, Autosave, Undo, and Backup/Restore
- **Where**:
  - `lib/features/settings/application/data_transfer_service.dart`: JSON backup/restore omits all meeting tables (`Meetings`, `MeetingNotes`, `MeetingActionItems`, `MeetingTranscriptSegments`).
  - `lib/features/projects/presentation/screens/project_detail_screen.dart`: does not show meeting notes linked to the project.
  - `lib/features/mitra/presentation/screens/mitra_report_screen.dart`: no debounced autosave editor for `attendees`, `agenda`, `notes` (bullets & checkboxes), `decisions`; no Undo on delete; completing a linked TaskMitra task does not reflect in the meeting note's action item status.
  - `TextEditingController` instances in modal sheets/dialogs (`mitra_dashboard_screen.dart`, `mitra_recording_screen.dart`, `mitra_report_screen.dart`) are not disposed.

## Verification Plan
- Fix all root causes cleanly on `fix/meeting-notes` in small conventional commits.
- Bump Drift `schemaVersion` from `6` to `7` and add migration for `attendees`, `agenda`, `notesBody` (structured markdown/checklist notes), `decisionsBody`, and `isDeleted` (for Undo) on `Meetings` without losing existing data, plus a migration test.
- Add regression unit & widget tests (chunk queue draining when `activeMeetingId == null`, debounced autosave, action item <-> task completion sync, project meeting notes, backup/restore round-trip).
