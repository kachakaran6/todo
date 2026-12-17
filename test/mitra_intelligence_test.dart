import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart' as sql;
import 'package:orbit_todo/core/theme/app_theme.dart';
import 'package:orbit_todo/core/theme/app_tokens.dart';
import 'package:orbit_todo/data/local/database.dart';
import 'package:orbit_todo/features/mitra/application/mitra_audio_recorder.dart';
import 'package:orbit_todo/features/mitra/application/mitra_intelligence_engine.dart';
import 'package:orbit_todo/features/mitra/application/mitra_language_detector.dart';
import 'package:orbit_todo/features/mitra/application/mitra_providers.dart';
import 'package:orbit_todo/features/mitra/application/mitra_stt_service.dart';
import 'package:orbit_todo/features/mitra/data/mitra_repository.dart';
import 'package:orbit_todo/features/mitra/domain/mitra_models.dart';
import 'package:orbit_todo/features/mitra/presentation/screens/mitra_dashboard_screen.dart';
import 'package:orbit_todo/features/mitra/presentation/screens/mitra_recording_screen.dart';
import 'package:orbit_todo/features/mitra/presentation/screens/mitra_report_screen.dart';
import 'package:orbit_todo/features/projects/data/project_repository.dart';
import 'package:orbit_todo/features/settings/application/data_transfer_service.dart';
import 'package:orbit_todo/features/tasks/application/tasks_provider.dart';
import 'package:orbit_todo/features/tasks/data/task_repository.dart';

void main() {
  setUpAll(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('MitraLanguageDetector', () {
    test('detects English, Gujarati, Hindi, Gujlish, Hinglish, and Gu+Hi', () {
      expect(
        MitraLanguageDetector.detect(
            'We need to fix the authentication issue before production.'),
        DetectedLanguage.en,
      );
      expect(
        MitraLanguageDetector.detect('આપણું deployment આજે complete કરવાનું છે.'),
        DetectedLanguage.gujlish,
      );
      expect(
        MitraLanguageDetector.detect('Kal tak API integration finish kar dena.'),
        DetectedLanguage.hinglish,
      );
      expect(
        MitraLanguageDetector.detect('આજે મીટિંગમાં બધું નક્કી થયું છે.'),
        DetectedLanguage.gu,
      );
      expect(
        MitraLanguageDetector.detect('आज की मीटिंग में सब तय हो गया है।'),
        DetectedLanguage.hi,
      );
      expect(
        MitraLanguageDetector.detect('આ task आज complete કરવાનું है.'),
        DetectedLanguage.guHi,
      );
    });
  });

  group('MitraSpeechToTextService Free AI Guard', () {
    test('blocks paid cloud AI endpoints and allows local/self-hosted', () {
      expect(
        MitraSpeechToTextService.isAllowedFreeEndpoint(
            'https://api.openai.com/v1/audio/transcriptions'),
        isFalse,
      );
      expect(
        MitraSpeechToTextService.isAllowedFreeEndpoint(
            'https://generativelanguage.googleapis.com/v1beta/models'),
        isFalse,
      );
      expect(
        MitraSpeechToTextService.isAllowedFreeEndpoint(
            'https://api.deepgram.com/v1/listen'),
        isFalse,
      );
      expect(
        MitraSpeechToTextService.isAllowedFreeEndpoint(
            'https://api.sarvam.ai/speech-to-text'),
        isFalse,
      );
      expect(
        MitraSpeechToTextService.isAllowedFreeEndpoint(
            'http://localhost:8080/inference'),
        isTrue,
      );
      expect(
        MitraSpeechToTextService.isAllowedFreeEndpoint(
            'http://192.168.1.50:11434'),
        isTrue,
      );
    });
  });

  group('MitraRepository & MitraIntelligenceEngine', () {
    late AppDatabase db;
    late MitraRepository repo;
    late MitraIntelligenceEngine engine;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      repo = MitraRepository(db);
      engine = MitraIntelligenceEngine(repo);
    });

    tearDown(() async {
      await db.close();
    });

    test('extracts multilingual tasks, decisions, ideas, questions, and avoids duplicates',
        () async {
      final meeting = await repo.createMeeting(
        title: 'Sprint Sync',
        preferredNotesLanguage: NotesLanguage.en,
      );

      final inputs = [
        'Karan, please finish the payment integration by tomorrow.',
        'Decision: Use PostgreSQL for the new module.',
        'Idea: Maybe we could add keyboard shortcuts for quick review.',
        'How will we handle offline sync during travel?',
        'Kal tak API integration finish kar dena.',
        'આ task Karan handle કરશે.',
        // Duplicate/repeated discussion point should merge, not duplicate:
        'Decision: Use PostgreSQL for the new module.',
      ];

      for (var i = 0; i < inputs.length; i++) {
        final seg = await repo.addTranscriptSegment(
          meetingId: meeting.id,
          sequenceNumber: i + 1,
          speakerId: i.isEven ? 'Speaker 1' : 'Speaker 2',
          startTimeSeconds: i * 15,
          endTimeSeconds: (i + 1) * 15,
          originalText: inputs[i],
          detectedLanguage: MitraLanguageDetector.detect(inputs[i]),
        );
        final updatedMeeting = (await repo.getMeeting(meeting.id))!;
        await engine.processSegment(meeting: updatedMeeting, segment: seg);
      }

      final notes = await repo.getNotes(meeting.id);
      final actions = await repo.getActionItems(meeting.id);

      final decisions =
          notes.where((n) => n.category == NoteCategory.decision).toList();
      final ideas =
          notes.where((n) => n.category == NoteCategory.idea).toList();
      final questions =
          notes.where((n) => n.category == NoteCategory.question).toList();

      // Duplicate decision merged into 1
      expect(decisions.length, 1);
      expect(decisions.first.content, contains('PostgreSQL'));
      expect(ideas.length, 1);
      expect(questions.length, 1);

      // Action items extracted with explicit owner & deadline where present
      expect(actions.length, greaterThanOrEqualTo(2));
      final karanPayment = actions.firstWhere(
          (a) => a.title.toLowerCase().contains('payment integration'));
      expect(karanPayment.assignee, 'Karan');
      expect(karanPayment.dueDateText, 'Tomorrow');
      expect(karanPayment.status, ActionItemStatus.pendingConfirmation);

      // Approving action item creates a real TaskMitra task linked to meeting
      final taskId = await repo.approveActionItemToTask(
        actionItemId: karanPayment.id,
      );
      expect(taskId, isNotNull);

      final taskRow = await (db.select(db.tasks)
            ..where((t) => t.id.equals(taskId!)))
          .getSingleOrNull();
      expect(taskRow, isNotNull);
      expect(taskRow!.title, contains('payment integration'));
      expect(taskRow.notes, contains('Sprint Sync'));
    });

    test('supports 2-hour chunked meetings (240 chunks), idempotency, and recovery',
        () async {
      final meeting = await repo.createMeeting(
        title: '2-Hour Architecture Review',
      );

      for (var seq = 1; seq <= 240; seq++) {
        await repo.upsertChunk(
          meetingId: meeting.id,
          sequenceNumber: seq,
          filePath: '/tmp/mitra/${meeting.id}/chunk_$seq.wav',
          startOffsetSeconds: (seq - 1) * 30,
          endOffsetSeconds: seq * 30,
          durationSeconds: 30,
        );
      }

      // Idempotent duplicate upsert does not create extra chunks
      await repo.upsertChunk(
        meetingId: meeting.id,
        sequenceNumber: 240,
        filePath: '/tmp/mitra/${meeting.id}/chunk_240.wav',
        startOffsetSeconds: 239 * 30,
        endOffsetSeconds: 240 * 30,
        durationSeconds: 30,
      );

      final pending = await repo.getPendingChunks(meeting.id);
      expect(pending.length, 240);

      final incomplete = await repo.getIncompleteMeetings();
      expect(incomplete.any((m) => m.id == meeting.id), isTrue);

      // Search & delete
      final found = await repo.searchMeetings(query: 'Architecture');
      expect(found.length, 1);

      await repo.deleteMeetingPermanently(meeting.id);
      expect(await repo.getMeeting(meeting.id), isNull);
    });
  });

  group('Mitra UI Screens', () {
    testWidgets('MitraDashboard, Recording, and Report render without error',
        (tester) async {
      final db = AppDatabase(NativeDatabase.memory());

      final repo = MitraRepository(db);
      final meeting = await repo.createMeeting(title: 'UI Test Meeting');

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
          ],
          child: MaterialApp(
            theme: buildTheme(dark: false, accent: AppAccent.violet),
            home: const MitraDashboardScreen(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Mitra Intelligence'), findsOneWidget);
      expect(find.text('Start Meeting'), findsOneWidget);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
          ],
          child: MaterialApp(
            theme: buildTheme(dark: true, accent: AppAccent.violet),
            home: const MitraRecordingScreen(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('No active meeting'), findsOneWidget);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
          ],
          child: MaterialApp(
            theme: buildTheme(dark: false, accent: AppAccent.violet),
            home: MitraReportScreen(meetingId: meeting.id),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('UI Test Meeting'), findsOneWidget);
      expect(find.text('Agenda'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(() => db.close());
    });
  });

  group('MitraSessionController Capture & STT', () {
    test('passes language, captures STT transcripts, flushes partials on end, and surfaces errors',
        () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      final fakeRecorder = _FakeMitraAudioRecorder();
      addTearDown(fakeRecorder.dispose);

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          mitraSessionProvider.overrideWith(
            (ref) => MitraSessionController(ref, recorder: fakeRecorder),
          ),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(mitraSessionProvider.notifier);
      final meetingId = await controller.startMeeting(
        title: 'Sprint Sync',
        preferredNotesLanguage: NotesLanguage.hi,
      );

      expect(meetingId, isNotNull);
      expect(fakeRecorder.lastLanguage, 'hi-IN');
      expect(container.read(mitraSessionProvider).isRecording, isTrue);

      // Emit telemetry & STT status
      fakeRecorder.emit(MitraTelemetryEvent(
        meetingId: meetingId!,
        amplitude: 0.72,
        elapsedSeconds: 5,
      ));
      fakeRecorder.emit(MitraSttStatusEvent(
        meetingId: meetingId,
        status: 'Live Speech-to-Text active',
      ));
      await Future<void>.delayed(const Duration(milliseconds: 20));

      var state = container.read(mitraSessionProvider);
      expect(state.amplitude, 0.72);
      expect(state.elapsedSeconds, 5);
      expect(state.processingStatusText, 'Live Speech-to-Text active');

      // Emit partial then final transcript
      fakeRecorder.emit(MitraTranscriptEvent(
        meetingId: meetingId,
        text: 'We decided to',
        elapsedSeconds: 6,
        isFinal: false,
      ));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(container.read(mitraSessionProvider).partialTranscript, 'We decided to');

      fakeRecorder.emit(MitraTranscriptEvent(
        meetingId: meetingId,
        text: 'We decided to ship the release tomorrow.',
        elapsedSeconds: 8,
        isFinal: true,
      ));
      await Future<void>.delayed(const Duration(milliseconds: 30));

      final repo = container.read(mitraRepositoryProvider);
      var segments = await repo.getSegments(meetingId);
      expect(segments, hasLength(1));
      expect(segments.first.originalText, 'We decided to ship the release tomorrow.');

      // Emit another partial right before ending meeting — verify it is flushed
      fakeRecorder.emit(MitraTranscriptEvent(
        meetingId: meetingId,
        text: 'Action item: assign QA check to Priya',
        elapsedSeconds: 10,
        isFinal: false,
      ));
      await Future<void>.delayed(const Duration(milliseconds: 20));

      await controller.endMeeting();
      segments = await repo.getSegments(meetingId);
      expect(segments, hasLength(2));
      expect(segments.last.originalText, 'Action item: assign QA check to Priya');

      // Verify error surfacing and clearError
      fakeRecorder.emit(const MitraRecorderErrorEvent(
        meetingId: 'err-id',
        message: 'Microphone busy',
      ));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      state = container.read(mitraSessionProvider);
      expect(state.errorMessage, 'Microphone busy');
      expect(state.isRecording, isFalse);

      controller.clearError();
      expect(container.read(mitraSessionProvider).errorMessage, isNull);
    });

    test('retryPendingChunks processes chunks even when activeMeetingId is null',
        () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final fakeRecorder = _FakeMitraAudioRecorder();
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          mitraSessionProvider.overrideWith(
            (ref) => MitraSessionController(ref, recorder: fakeRecorder),
          ),
        ],
      );
      addTearDown(() {
        fakeRecorder.dispose();
        container.dispose();
      });

      final repo = container.read(mitraRepositoryProvider);
      final meeting = await repo.createMeeting(title: 'Offline Chunk Meeting');
      final chunk = await repo.upsertChunk(
        meetingId: meeting.id,
        sequenceNumber: 1,
        filePath: '/nonexistent/chunk_0001.wav',
        startOffsetSeconds: 0,
        endOffsetSeconds: 30,
        durationSeconds: 30,
      );
      expect(chunk.retryCount, 0);

      // activeMeetingId is null (no active recording)
      expect(container.read(mitraSessionProvider).activeMeetingId, isNull);

      await container
          .read(mitraSessionProvider.notifier)
          .retryPendingChunks(meeting.id);

      final updatedChunk = await repo.getChunkById(chunk.id);
      expect(updatedChunk, isNotNull);
      // Since no Whisper server is configured, chunk stays pending with retryCount incremented (proving it was processed, not skipped!)
      expect(updatedChunk!.retryCount, 1);
    });
  });

  group('Meeting Notes Regression & Integration', () {
    test('AppDatabase migrates v6 to v7 preserving meetings and adding new fields',
        () async {
      final raw = sql.sqlite3.openInMemory();
      raw.execute('''
        CREATE TABLE tasks (
          id TEXT NOT NULL PRIMARY KEY,
          title TEXT NOT NULL,
          notes TEXT,
          is_completed INTEGER NOT NULL DEFAULT 0,
          completed_at INTEGER,
          due_date INTEGER,
          due_time TEXT,
          priority INTEGER NOT NULL DEFAULT 0,
          project_id TEXT,
          recurrence_rule TEXT,
          sort_order INTEGER NOT NULL DEFAULT 0,
          urgent_override INTEGER,
          important_override INTEGER,
          focus_sessions INTEGER NOT NULL DEFAULT 0,
          remind_at INTEGER,
          assignee TEXT,
          is_archived INTEGER NOT NULL DEFAULT 0,
          is_deleted INTEGER NOT NULL DEFAULT 0,
          created_at INTEGER NOT NULL DEFAULT 0,
          updated_at INTEGER NOT NULL DEFAULT 0
        );
        CREATE TABLE meetings (
          id TEXT NOT NULL PRIMARY KEY,
          project_id TEXT,
          title TEXT NOT NULL,
          preferred_notes_language TEXT NOT NULL DEFAULT 'en',
          detected_languages_json TEXT NOT NULL DEFAULT '[]',
          status TEXT NOT NULL DEFAULT 'completed',
          started_at INTEGER NOT NULL,
          ended_at INTEGER,
          duration_seconds INTEGER NOT NULL DEFAULT 0,
          executive_summary TEXT,
          audio_directory_path TEXT,
          speaker_map_json TEXT NOT NULL DEFAULT '{}',
          consent_confirmed INTEGER NOT NULL DEFAULT 0,
          retention_days INTEGER,
          created_at INTEGER NOT NULL DEFAULT 0,
          updated_at INTEGER NOT NULL DEFAULT 0
        );
        INSERT INTO meetings (id, title, started_at) VALUES ('m1', 'Legacy v6 Meeting', 1700000000);
        PRAGMA user_version = 6;
      ''');

      final migrated = AppDatabase(NativeDatabase.opened(raw));
      addTearDown(migrated.close);

      final rows = await migrated.select(migrated.meetings).get();
      expect(rows, hasLength(1));
      expect(rows.first.title, 'Legacy v6 Meeting');
      expect(rows.first.isDeleted, isFalse);
      expect(rows.first.attendees, isNull);
    });

    test(
        'manual note CRUD, undo delete, project link, task completion sync, and backup/restore',
        () async {
      final db = AppDatabase(NativeDatabase.memory());
      final repo = MitraRepository(db);
      final projectRepo = ProjectRepository(db);
      final taskRepo = TaskRepository(db);
      final transfer = DataTransferService(db);

      final projectId = await projectRepo.createProject(name: 'Roadmap');
      final note = await repo.createManualMeetingNote(
        title: 'Q4 Planning',
        projectId: projectId,
        attendees: 'Karan, Priya',
        agenda: 'Milestones',
        notesBody: '- [ ] Finalize API spec\n• Review metrics',
        decisionsBody: 'Ship v1.4 on Friday',
      );

      expect(note.title, 'Q4 Planning');
      expect(note.attendees, 'Karan, Priya');
      expect(note.projectId, projectId);

      // Project link
      final projectMeetings =
          await repo.watchMeetingsForProject(projectId).first;
      expect(projectMeetings.map((m) => m.id), contains(note.id));

      // Create task from note line & sync completion
      final taskId = await repo.createTaskFromNoteLine(
        meetingId: note.id,
        title: 'Finalize API spec',
        projectId: projectId,
      );
      var completionMap =
          await repo.watchLinkedTaskCompletionMap(note.id).first;
      expect(completionMap[taskId], isFalse);

      await taskRepo.toggleTaskCompleted(taskId, completed: true);
      completionMap = await repo.watchLinkedTaskCompletionMap(note.id).first;
      expect(completionMap[taskId], isTrue);

      // Soft delete & Undo restore
      await repo.softDeleteMeeting(note.id);
      var all = await repo.watchAllMeetings().first;
      expect(all.where((m) => m.id == note.id), isEmpty);

      await repo.restoreMeeting(note.id);
      all = await repo.watchAllMeetings().first;
      expect(all.where((m) => m.id == note.id), hasLength(1));

      // Backup & restore JSON round-trip
      final backupJson = await transfer.exportToJson();
      await transfer.importFromJson(backupJson, overwrite: true);

      final restored = await repo.getMeeting(note.id);
      expect(restored, isNotNull);
      expect(restored!.title, 'Q4 Planning');
      expect(restored.attendees, 'Karan, Priya');
      expect(restored.decisionsBody, 'Ship v1.4 on Friday');
    });

    testWidgets('MitraReportScreen autosaves edits after 400ms and handles missing note',
        (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      final repo = MitraRepository(db);
      final note = await repo.createManualMeetingNote(title: 'Initial Title');

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: buildTheme(dark: false, accent: AppAccent.violet),
            home: MitraReportScreen(meetingId: note.id),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Initial Title'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextField, 'Initial Title'),
        'Updated Meeting Title',
      );
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      final updated = await repo.getMeeting(note.id);
      expect(updated?.title, 'Updated Meeting Title');

      // Missing meeting shows empty state instead of infinite spinner
      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: buildTheme(dark: false, accent: AppAccent.violet),
            home: const MitraReportScreen(meetingId: 'does-not-exist'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Meeting note not found'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(() => db.close());
    });
  });
}

class _FakeMitraAudioRecorder implements MitraAudioRecorder {
  final _controller = StreamController<MitraRecorderEvent>.broadcast();
  String? lastLanguage;
  bool recording = false;
  String? activeId;

  void emit(MitraRecorderEvent event) => _controller.add(event);

  void dispose() {
    _controller.close();
  }

  @override
  Stream<MitraRecorderEvent> get events => _controller.stream;

  @override
  String? get lastError => null;

  @override
  Future<bool> hasMicPermission() async => true;

  @override
  Future<bool> requestMicPermission() async => true;

  @override
  Future<bool> startRecording({
    required String meetingId,
    required String outputDir,
    required String title,
    int chunkSeconds = 30,
    String language = 'en-IN',
  }) async {
    lastLanguage = language;
    recording = true;
    activeId = meetingId;
    return true;
  }

  @override
  Future<bool> pauseRecording() async => true;

  @override
  Future<bool> resumeRecording() async => true;

  @override
  Future<bool> stopRecording() async {
    recording = false;
    activeId = null;
    return true;
  }

  @override
  Future<({bool isRecording, String? meetingId})> getStatus() async =>
      (isRecording: recording, meetingId: activeId);
}
