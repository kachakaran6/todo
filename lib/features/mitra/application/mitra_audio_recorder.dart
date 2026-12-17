import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Events emitted by the native continuous audio recorder.
sealed class MitraRecorderEvent {
  const MitraRecorderEvent();
}

class MitraTelemetryEvent extends MitraRecorderEvent {
  const MitraTelemetryEvent({
    required this.meetingId,
    required this.amplitude,
    required this.elapsedSeconds,
  });

  final String meetingId;
  final double amplitude;
  final int elapsedSeconds;
}

class MitraChunkReadyEvent extends MitraRecorderEvent {
  const MitraChunkReadyEvent({
    required this.meetingId,
    required this.sequenceNumber,
    required this.filePath,
    required this.startOffsetSeconds,
    required this.endOffsetSeconds,
    required this.durationSeconds,
  });

  final String meetingId;
  final int sequenceNumber;
  final String filePath;
  final int startOffsetSeconds;
  final int endOffsetSeconds;
  final int durationSeconds;
}

class MitraRecorderStateEvent extends MitraRecorderEvent {
  const MitraRecorderStateEvent({
    required this.meetingId,
    required this.state,
    required this.elapsedSeconds,
  });

  final String meetingId;
  final String state; // recording | paused | stopped
  final int elapsedSeconds;
}

class MitraRecorderErrorEvent extends MitraRecorderEvent {
  const MitraRecorderErrorEvent({
    required this.meetingId,
    required this.message,
  });

  final String meetingId;
  final String message;
}

class MitraTranscriptEvent extends MitraRecorderEvent {
  const MitraTranscriptEvent({
    required this.meetingId,
    required this.text,
    required this.elapsedSeconds,
    this.isFinal = true,
  });

  final String meetingId;
  final String text;
  final int elapsedSeconds;
  final bool isFinal;
}

class MitraSttStatusEvent extends MitraRecorderEvent {
  const MitraSttStatusEvent({
    required this.meetingId,
    required this.status,
  });

  final String meetingId;
  final String status;
}

/// Abstract audio recorder interface for continuous chunked recording.
abstract class MitraAudioRecorder {
  Stream<MitraRecorderEvent> get events;
  String? get lastError => null;
  Future<bool> hasMicPermission();
  Future<bool> requestMicPermission();
  Future<bool> startRecording({
    required String meetingId,
    required String outputDir,
    required String title,
    int chunkSeconds = 30,
    String language = 'en-IN',
  });
  Future<bool> pauseRecording();
  Future<bool> resumeRecording();
  Future<bool> stopRecording();
  Future<({bool isRecording, String? meetingId})> getStatus();
}

/// Platform-channel implementation backed by [MitraRecordingService] on Android.
class PlatformMitraAudioRecorder implements MitraAudioRecorder {
  PlatformMitraAudioRecorder._();
  static final PlatformMitraAudioRecorder instance = PlatformMitraAudioRecorder._();

  static const _methodChannel =
      MethodChannel('com.taskmitra.application/mitra_audio');
  static const _eventChannel =
      EventChannel('com.taskmitra.application/mitra_audio_events');

  Stream<MitraRecorderEvent>? _cachedStream;
  String? _lastError;

  @override
  String? get lastError => _lastError;

  bool get _isSupportedMobile => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  @override
  Stream<MitraRecorderEvent> get events {
    if (!_isSupportedMobile) {
      return const Stream.empty();
    }
    _cachedStream ??= _eventChannel.receiveBroadcastStream().map((raw) {
      final map = Map<String, dynamic>.from(raw as Map);
      final type = map['type'] as String? ?? '';
      final meetingId = map['meetingId'] as String? ?? '';
      return switch (type) {
        'telemetry' => MitraTelemetryEvent(
            meetingId: meetingId,
            amplitude: (map['amplitude'] as num?)?.toDouble() ?? 0.0,
            elapsedSeconds: (map['elapsedSeconds'] as num?)?.toInt() ?? 0,
          ),
        'chunk_ready' => MitraChunkReadyEvent(
            meetingId: meetingId,
            sequenceNumber: (map['sequenceNumber'] as num?)?.toInt() ?? 1,
            filePath: map['filePath'] as String? ?? '',
            startOffsetSeconds:
                (map['startOffsetSeconds'] as num?)?.toInt() ?? 0,
            endOffsetSeconds: (map['endOffsetSeconds'] as num?)?.toInt() ?? 0,
            durationSeconds: (map['durationSeconds'] as num?)?.toInt() ?? 0,
          ),
        'state' => MitraRecorderStateEvent(
            meetingId: meetingId,
            state: map['state'] as String? ?? 'stopped',
            elapsedSeconds: (map['elapsedSeconds'] as num?)?.toInt() ?? 0,
          ),
        'transcript' => MitraTranscriptEvent(
            meetingId: meetingId,
            text: map['text'] as String? ?? '',
            elapsedSeconds: (map['elapsedSeconds'] as num?)?.toInt() ?? 0,
            isFinal: true,
          ),
        'partial_transcript' => MitraTranscriptEvent(
            meetingId: meetingId,
            text: map['text'] as String? ?? '',
            elapsedSeconds: (map['elapsedSeconds'] as num?)?.toInt() ?? 0,
            isFinal: false,
          ),
        'stt_status' => MitraSttStatusEvent(
            meetingId: meetingId,
            status: map['status'] as String? ?? '',
          ),
        _ => MitraRecorderErrorEvent(
            meetingId: meetingId,
            message: map['message'] as String? ?? 'Unknown recording error',
          ),
      };
    }).asBroadcastStream();
    return _cachedStream!;
  }

  @override
  Future<bool> hasMicPermission() async {
    if (!_isSupportedMobile) return true;
    try {
      return await _methodChannel.invokeMethod<bool>('hasMicPermission') ??
          false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> requestMicPermission() async {
    if (!_isSupportedMobile) return true;
    try {
      return await _methodChannel.invokeMethod<bool>('requestMicPermission') ??
          false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> startRecording({
    required String meetingId,
    required String outputDir,
    required String title,
    int chunkSeconds = 30,
    String language = 'en-IN',
  }) async {
    if (!_isSupportedMobile) return true;
    _lastError = null;
    try {
      return await _methodChannel.invokeMethod<bool>('startRecording', {
            'meetingId': meetingId,
            'outputDir': outputDir,
            'title': title,
            'chunkSeconds': chunkSeconds,
            'language': language,
          }) ??
          false;
    } on PlatformException catch (e) {
      _lastError = e.message ?? e.code;
      return false;
    } catch (e) {
      _lastError = e.toString();
      return false;
    }
  }

  @override
  Future<bool> pauseRecording() async {
    if (!_isSupportedMobile) return true;
    try {
      return await _methodChannel.invokeMethod<bool>('pauseRecording') ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> resumeRecording() async {
    if (!_isSupportedMobile) return true;
    try {
      return await _methodChannel.invokeMethod<bool>('resumeRecording') ??
          false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> stopRecording() async {
    if (!_isSupportedMobile) return true;
    try {
      return await _methodChannel.invokeMethod<bool>('stopRecording') ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<({bool isRecording, String? meetingId})> getStatus() async {
    if (!_isSupportedMobile) return (isRecording: false, meetingId: null);
    try {
      final res = await _methodChannel.invokeMapMethod<String, dynamic>('getStatus');
      return (
        isRecording: res?['isRecording'] as bool? ?? false,
        meetingId: res?['meetingId'] as String?,
      );
    } catch (_) {
      return (isRecording: false, meetingId: null);
    }
  }
}
