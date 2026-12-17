import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../tasks/application/tasks_provider.dart';
import '../data/mitra_repository.dart';
import '../domain/mitra_models.dart';
import 'mitra_audio_recorder.dart';
import 'mitra_intelligence_engine.dart';
import 'mitra_language_detector.dart';
import 'mitra_stt_service.dart';

final mitraRepositoryProvider = Provider<MitraRepository>((ref) {
  return MitraRepository(ref.watch(appDatabaseProvider));
});

final mitraIntelligenceEngineProvider =
    Provider<MitraIntelligenceEngine>((ref) {
  return MitraIntelligenceEngine(ref.watch(mitraRepositoryProvider));
});

final allMeetingsProvider = StreamProvider<List<MeetingEntity>>((ref) {
  return ref.watch(mitraRepositoryProvider).watchAllMeetings();
});

final pendingMitraActionCountProvider = StreamProvider<int>((ref) {
  return ref.watch(mitraRepositoryProvider).watchPendingActionItemCount();
});

final meetingProvider =
    StreamProvider.family<MeetingEntity?, String>((ref, meetingId) {
  return ref.watch(mitraRepositoryProvider).watchMeeting(meetingId);
});

final meetingSegmentsProvider =
    StreamProvider.family<List<MeetingTranscriptSegmentEntity>, String>(
        (ref, meetingId) {
  return ref.watch(mitraRepositoryProvider).watchSegments(meetingId);
});

final meetingNotesProvider =
    StreamProvider.family<List<MeetingNoteEntity>, String>((ref, meetingId) {
  return ref.watch(mitraRepositoryProvider).watchNotes(meetingId);
});

final meetingActionItemsProvider =
    StreamProvider.family<List<MeetingActionItemEntity>, String>(
        (ref, meetingId) {
  return ref.watch(mitraRepositoryProvider).watchActionItems(meetingId);
});

final meetingChunksProvider =
    StreamProvider.family<List<MeetingChunkEntity>, String>((ref, meetingId) {
  return ref.watch(mitraRepositoryProvider).watchChunks(meetingId);
});

final projectMeetingsProvider =
    StreamProvider.family<List<MeetingEntity>, String>((ref, projectId) {
  return ref.watch(mitraRepositoryProvider).watchMeetingsForProject(projectId);
});

final linkedTaskCompletionProvider =
    StreamProvider.family<Map<String, bool>, String>((ref, meetingId) {
  return ref
      .watch(mitraRepositoryProvider)
      .watchLinkedTaskCompletionMap(meetingId);
});

class MitraAiConfigNotifier extends StateNotifier<MitraAiConfig> {
  MitraAiConfigNotifier() : super(const MitraAiConfig()) {
    _load();
  }

  static const _kWhisperUrl = 'mitra_self_hosted_whisper_url';
  static const _kOllamaUrl = 'mitra_self_hosted_ollama_url';
  static const _kOllamaModel = 'mitra_ollama_model';

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      state = MitraAiConfig(
        selfHostedWhisperUrl: prefs.getString(_kWhisperUrl) ?? '',
        selfHostedOllamaUrl: prefs.getString(_kOllamaUrl) ?? '',
        ollamaModel: prefs.getString(_kOllamaModel) ?? 'qwen2.5:3b',
      );
    } catch (_) {}
  }

  Future<bool> updateConfig({
    required String whisperUrl,
    required String ollamaUrl,
    required String ollamaModel,
  }) async {
    if (whisperUrl.trim().isNotEmpty &&
        !MitraSpeechToTextService.isAllowedFreeEndpoint(whisperUrl)) {
      return false;
    }
    if (ollamaUrl.trim().isNotEmpty &&
        !MitraSpeechToTextService.isAllowedFreeEndpoint(ollamaUrl)) {
      return false;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kWhisperUrl, whisperUrl.trim());
    await prefs.setString(_kOllamaUrl, ollamaUrl.trim());
    await prefs.setString(
      _kOllamaModel,
      ollamaModel.trim().isEmpty ? 'qwen2.5:3b' : ollamaModel.trim(),
    );
    state = MitraAiConfig(
      selfHostedWhisperUrl: whisperUrl.trim(),
      selfHostedOllamaUrl: ollamaUrl.trim(),
      ollamaModel:
          ollamaModel.trim().isEmpty ? 'qwen2.5:3b' : ollamaModel.trim(),
    );
    return true;
  }
}

final mitraAiConfigProvider =
    StateNotifierProvider<MitraAiConfigNotifier, MitraAiConfig>((ref) {
  return MitraAiConfigNotifier();
});

class MitraSessionState {
  const MitraSessionState({
    this.activeMeetingId,
    this.isRecording = false,
    this.isPaused = false,
    this.isProcessingChunk = false,
    this.elapsedSeconds = 0,
    this.amplitude = 0.0,
    this.micReady = false,
    this.processingStatusText = 'Ready',
    this.partialTranscript = '',
    this.errorMessage,
  });

  final String? activeMeetingId;
  final bool isRecording;
  final bool isPaused;
  final bool isProcessingChunk;
  final int elapsedSeconds;
  final double amplitude;
  final bool micReady;
  final String processingStatusText;
  final String partialTranscript;
  final String? errorMessage;

  String get formattedElapsed {
    final h = elapsedSeconds ~/ 3600;
    final m = (elapsedSeconds % 3600) ~/ 60;
    final s = elapsedSeconds % 60;
    if (h > 0) {
      return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  MitraSessionState copyWith({
    String? activeMeetingId,
    bool clearMeetingId = false,
    bool? isRecording,
    bool? isPaused,
    bool? isProcessingChunk,
    int? elapsedSeconds,
    double? amplitude,
    bool? micReady,
    String? processingStatusText,
    String? partialTranscript,
    String? errorMessage,
    bool clearError = false,
  }) {
    return MitraSessionState(
      activeMeetingId:
          clearMeetingId ? null : (activeMeetingId ?? this.activeMeetingId),
      isRecording: isRecording ?? this.isRecording,
      isPaused: isPaused ?? this.isPaused,
      isProcessingChunk: isProcessingChunk ?? this.isProcessingChunk,
      elapsedSeconds: elapsedSeconds ?? this.elapsedSeconds,
      amplitude: amplitude ?? this.amplitude,
      micReady: micReady ?? this.micReady,
      processingStatusText: processingStatusText ?? this.processingStatusText,
      partialTranscript: partialTranscript ?? this.partialTranscript,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class MitraSessionController extends StateNotifier<MitraSessionState> {
  MitraSessionController(
    this._ref, {
    MitraAudioRecorder? recorder,
  })  : _recorder = recorder ?? PlatformMitraAudioRecorder.instance,
        super(const MitraSessionState()) {
    _sub = _recorder.events.listen(_handleRecorderEvent);
  }

  final Ref _ref;
  final MitraAudioRecorder _recorder;
  StreamSubscription<MitraRecorderEvent>? _sub;
  final Queue<String> _chunkQueue = Queue<String>();
  bool _drainingQueue = false;
  static const _uuid = Uuid();

  MitraRepository get _repo => _ref.read(mitraRepositoryProvider);
  MitraIntelligenceEngine get _engine =>
      _ref.read(mitraIntelligenceEngineProvider);

  Future<String?> startMeeting({
    required String title,
    String? projectId,
    NotesLanguage preferredNotesLanguage = NotesLanguage.en,
    bool consentConfirmed = true,
  }) async {
    final hasPerm = await _recorder.hasMicPermission();
    final granted = hasPerm || await _recorder.requestMicPermission();
    if (!granted) {
      state = state.copyWith(
        micReady: false,
        errorMessage: 'Microphone permission is required to record meetings.',
      );
      return null;
    }

    final meetingId = _uuid.v4();
    String? audioDirPath;
    try {
      final appDocs = await getApplicationDocumentsDirectory();
      final dir = Directory(p.join(appDocs.path, 'mitra_meetings', meetingId));
      await dir.create(recursive: true);
      audioDirPath = dir.path;
    } catch (_) {
      audioDirPath = null;
    }

    final cleanTitle = title.trim().isEmpty
        ? 'Meeting ${DateTime.now().hour.toString().padLeft(2, '0')}:${DateTime.now().minute.toString().padLeft(2, '0')}'
        : title.trim();

    await _repo.createMeeting(
      id: meetingId,
      title: cleanTitle,
      projectId: projectId,
      preferredNotesLanguage: preferredNotesLanguage,
      audioDirectoryPath: audioDirPath,
      consentConfirmed: consentConfirmed,
    );

    final languageTag = switch (preferredNotesLanguage) {
      NotesLanguage.hi => 'hi-IN',
      NotesLanguage.gu => 'gu-IN',
      NotesLanguage.en => 'en-IN',
    };

    final started = await _recorder.startRecording(
      meetingId: meetingId,
      outputDir: audioDirPath ?? '',
      title: cleanTitle,
      chunkSeconds: 30,
      language: languageTag,
    );

    if (!started) {
      await _repo.updateMeeting(
        meetingId: meetingId,
        status: MeetingStatus.interrupted,
      );
      state = state.copyWith(
        errorMessage: _recorder.lastError ??
            'Could not start native audio recorder.',
      );
      return null;
    }

    state = MitraSessionState(
      activeMeetingId: meetingId,
      isRecording: true,
      isPaused: false,
      micReady: true,
      elapsedSeconds: 0,
      processingStatusText: 'Listening continuously (30s segments)',
    );
    return meetingId;
  }

  Future<void> _flushPartialTranscript(String meetingId) async {
    final pending = state.partialTranscript.trim();
    if (pending.isEmpty) return;
    state = state.copyWith(partialTranscript: '');
    await addTranscriptText(
      meetingId: meetingId,
      text: pending,
      startTimeSeconds: state.elapsedSeconds,
      endTimeSeconds: state.elapsedSeconds,
    );
  }

  void clearError() {
    if (state.errorMessage != null) {
      state = state.copyWith(clearError: true);
    }
  }

  Future<void> pauseMeeting() async {
    final id = state.activeMeetingId;
    if (id == null) return;
    await _recorder.pauseRecording();
    await _flushPartialTranscript(id);
    await _repo.updateMeeting(
      meetingId: id,
      status: MeetingStatus.paused,
      durationSeconds: state.elapsedSeconds,
    );
    state = state.copyWith(
      isPaused: true,
      amplitude: 0.0,
      processingStatusText: 'Paused • Audio saved safely',
    );
  }

  Future<void> resumeMeeting() async {
    final id = state.activeMeetingId;
    if (id == null) return;
    await _recorder.resumeRecording();
    await _repo.updateMeeting(
      meetingId: id,
      status: MeetingStatus.recording,
    );
    state = state.copyWith(
      isPaused: false,
      processingStatusText: 'Listening continuously (30s segments)',
    );
  }

  Future<void> endMeeting() async {
    final id = state.activeMeetingId;
    if (id == null) return;

    await _recorder.stopRecording();
    await _flushPartialTranscript(id);
    state = state.copyWith(
      isRecording: false,
      isPaused: false,
      amplitude: 0.0,
      processingStatusText: 'Finalizing meeting report...',
    );

    await _repo.updateMeeting(
      meetingId: id,
      status: MeetingStatus.processing,
      endedAt: DateTime.now(),
      durationSeconds: state.elapsedSeconds,
    );

    await retryPendingChunks(id);

    final report = await _repo.getFullReport(id);
    if (report != null) {
      final config = _ref.read(mitraAiConfigProvider);
      await _engine.generateExecutiveSummary(
        report: report,
        aiConfig: config,
      );
    }

    await _repo.updateMeeting(
      meetingId: id,
      status: MeetingStatus.completed,
      endedAt: DateTime.now(),
      durationSeconds: state.elapsedSeconds,
    );

    state = const MitraSessionState();
  }

  /// Adds a live transcript segment (from STT, live speech input, or testing)
  /// and runs the Free AI Intelligence Engine immediately.
  Future<void> addTranscriptText({
    required String meetingId,
    required String text,
    String speakerId = 'Speaker 1',
    int? startTimeSeconds,
    int? endTimeSeconds,
    String? chunkId,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    final meeting = await _repo.getMeeting(meetingId);
    if (meeting == null) return;

    final existing = await _repo.getSegments(meetingId);
    final nextSeq = existing.isEmpty ? 1 : existing.last.sequenceNumber + 1;
    final startSec = startTimeSeconds ?? state.elapsedSeconds;
    final endSec = endTimeSeconds ?? startSec;

    final segment = await _repo.addTranscriptSegment(
      meetingId: meetingId,
      chunkId: chunkId,
      sequenceNumber: nextSeq,
      speakerId: speakerId,
      startTimeSeconds: startSec,
      endTimeSeconds: endSec,
      originalText: trimmed,
      detectedLanguage: MitraLanguageDetector.detect(trimmed),
    );

    await _engine.processSegment(meeting: meeting, segment: segment);
  }

  /// Recovers any interrupted meetings and retries pending audio chunks.
  Future<void> recoverInterruptedSessions() async {
    final nativeStatus = await _recorder.getStatus();
    final incomplete = await _repo.getIncompleteMeetings();
    for (final m in incomplete) {
      if (nativeStatus.isRecording && nativeStatus.meetingId == m.id) {
        state = state.copyWith(
          activeMeetingId: m.id,
          isRecording: true,
          micReady: true,
          elapsedSeconds: m.durationSeconds,
          processingStatusText: 'Recovered active recording',
        );
        continue;
      }
      if (m.status == MeetingStatus.recording ||
          m.status == MeetingStatus.paused) {
        await _repo.updateMeeting(
          meetingId: m.id,
          status: MeetingStatus.interrupted,
        );
      }
      await retryPendingChunks(m.id);
    }
  }

  Future<void> retryPendingChunks(String meetingId) async {
    final pending = await _repo.getPendingChunks(meetingId);
    for (final chunk in pending) {
      _enqueueChunk(chunk.id);
    }
    await _drainChunkQueue();
  }

  void _handleRecorderEvent(MitraRecorderEvent event) {
    switch (event) {
      case MitraTelemetryEvent():
        if (event.meetingId == state.activeMeetingId) {
          state = state.copyWith(
            amplitude: event.amplitude,
            elapsedSeconds: event.elapsedSeconds,
          );
          if (event.elapsedSeconds % 10 == 0) {
            _repo.updateMeeting(
              meetingId: event.meetingId,
              durationSeconds: event.elapsedSeconds,
            );
          }
        }
      case MitraChunkReadyEvent():
        _onChunkReady(event);
      case MitraRecorderStateEvent():
        if (event.meetingId == state.activeMeetingId) {
          if (event.state == 'paused') {
            state = state.copyWith(
              isPaused: true,
              elapsedSeconds: event.elapsedSeconds,
            );
          } else if (event.state == 'recording') {
            state = state.copyWith(
              isRecording: true,
              isPaused: false,
              elapsedSeconds: event.elapsedSeconds,
            );
          }
        }
      case MitraTranscriptEvent():
        if (event.meetingId == state.activeMeetingId) {
          if (event.isFinal) {
            state = state.copyWith(partialTranscript: '');
            unawaited(addTranscriptText(
              meetingId: event.meetingId,
              text: event.text,
              startTimeSeconds: event.elapsedSeconds,
              endTimeSeconds: event.elapsedSeconds,
            ));
          } else {
            state = state.copyWith(partialTranscript: event.text);
          }
        }
      case MitraSttStatusEvent():
        if (event.meetingId == state.activeMeetingId &&
            event.status.trim().isNotEmpty) {
          state = state.copyWith(processingStatusText: event.status);
        }
      case MitraRecorderErrorEvent():
        state = state.copyWith(
          errorMessage: event.message,
          isRecording: false,
          micReady: false,
          processingStatusText: event.message,
        );
    }
  }

  Future<void> _onChunkReady(MitraChunkReadyEvent event) async {
    final chunk = await _repo.upsertChunk(
      meetingId: event.meetingId,
      sequenceNumber: event.sequenceNumber,
      filePath: event.filePath,
      startOffsetSeconds: event.startOffsetSeconds,
      endOffsetSeconds: event.endOffsetSeconds,
      durationSeconds: event.durationSeconds,
    );
    _enqueueChunk(chunk.id);
    unawaited(_drainChunkQueue());
  }

  void _enqueueChunk(String chunkId) {
    if (!_chunkQueue.contains(chunkId)) {
      _chunkQueue.add(chunkId);
    }
  }

  Future<void> _drainChunkQueue() async {
    if (_drainingQueue) return;
    _drainingQueue = true;
    state = state.copyWith(isProcessingChunk: true);
    try {
      final config = _ref.read(mitraAiConfigProvider);
      while (_chunkQueue.isNotEmpty) {
        final chunkId = _chunkQueue.removeFirst();
        final chunk = await _repo.getChunkById(chunkId);
        if (chunk == null || chunk.processingStatus == ChunkStatus.completed) {
          continue;
        }

        await _repo.updateChunkStatus(
          chunkId: chunk.id,
          status: ChunkStatus.processing,
        );

        final stt = await MitraSpeechToTextService.instance.transcribeChunk(
          wavFilePath: chunk.filePath,
          config: config,
        );

        if (stt != null) {
          await addTranscriptText(
            meetingId: chunk.meetingId,
            text: stt.text,
            startTimeSeconds: chunk.startOffsetSeconds,
            endTimeSeconds: chunk.endOffsetSeconds,
            chunkId: chunk.id,
          );
          await _repo.updateChunkStatus(
            chunkId: chunk.id,
            status: ChunkStatus.completed,
          );
        } else {
          // Offline / no Whisper server: keep audio safely on disk as pending
          await _repo.updateChunkStatus(
            chunkId: chunk.id,
            status: ChunkStatus.pending,
            retryCount: chunk.retryCount + 1,
            errorMessage:
                'Audio saved offline. Configure local Whisper or transcribe later.',
          );
        }
      }
    } finally {
      _drainingQueue = false;
      state = state.copyWith(isProcessingChunk: false);
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

final mitraSessionProvider =
    StateNotifierProvider<MitraSessionController, MitraSessionState>((ref) {
  return MitraSessionController(ref);
});
