import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:orbit_todo/core/theme/app_theme.dart';
import 'package:orbit_todo/core/theme/app_tokens.dart';
import 'package:orbit_todo/data/local/database.dart';
import 'package:orbit_todo/features/mitra/application/mitra_intelligence_engine.dart';
import 'package:orbit_todo/features/mitra/application/mitra_language_detector.dart';
import 'package:orbit_todo/features/mitra/application/mitra_stt_service.dart';
import 'package:orbit_todo/features/mitra/data/mitra_repository.dart';
import 'package:orbit_todo/features/mitra/domain/mitra_models.dart';
import 'package:orbit_todo/features/mitra/presentation/screens/mitra_dashboard_screen.dart';
import 'package:orbit_todo/features/mitra/presentation/screens/mitra_recording_screen.dart';
import 'package:orbit_todo/features/mitra/presentation/screens/mitra_report_screen.dart';
import 'package:orbit_todo/features/tasks/application/tasks_provider.dart';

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
      expect(find.text('Executive Summary'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(() => db.close());
    });
  });
}
