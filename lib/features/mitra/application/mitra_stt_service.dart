import 'dart:convert';
import 'dart:io';

import '../domain/mitra_models.dart';
import 'mitra_language_detector.dart';

class SttResult {
  const SttResult({
    required this.text,
    required this.detectedLanguage,
    required this.sourceLabel,
  });

  final String text;
  final DetectedLanguage detectedLanguage;
  final String sourceLabel;
}

class MitraAiConfig {
  const MitraAiConfig({
    this.selfHostedWhisperUrl = '',
    this.selfHostedOllamaUrl = '',
    this.ollamaModel = 'qwen2.5:3b',
  });

  final String selfHostedWhisperUrl;
  final String selfHostedOllamaUrl;
  final String ollamaModel;

  bool get hasWhisperServer => selfHostedWhisperUrl.trim().isNotEmpty;
  bool get hasOllamaServer => selfHostedOllamaUrl.trim().isNotEmpty;
}

/// Free, open-source Speech-to-Text service.
/// Supports self-hosted whisper.cpp / faster-whisper servers.
/// Never invokes paid cloud APIs.
class MitraSpeechToTextService {
  MitraSpeechToTextService._();
  static final MitraSpeechToTextService instance = MitraSpeechToTextService._();

  static const List<String> _blockedPaidHosts = [
    'api.openai.com',
    'generativelanguage.googleapis.com',
    'api.deepgram.com',
    'api.assemblyai.com',
    'api.sarvam.ai',
    'api.anthropic.com',
    'speech.googleapis.com',
  ];

  static bool isAllowedFreeEndpoint(String rawUrl) {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || !uri.hasScheme) return false;
    if (uri.scheme != 'http' && uri.scheme != 'https') return false;
    final host = uri.host.toLowerCase();
    for (final blocked in _blockedPaidHosts) {
      if (host == blocked || host.endsWith('.$blocked')) {
        return false;
      }
    }
    return true;
  }

  /// Attempts to transcribe a WAV audio chunk using a configured free
  /// self-hosted whisper.cpp / faster-whisper server.
  /// Returns null if offline or no server is configured (audio remains safely
  /// persisted on disk for later processing).
  Future<SttResult?> transcribeChunk({
    required String wavFilePath,
    required MitraAiConfig config,
  }) async {
    final endpoint = config.selfHostedWhisperUrl.trim();
    if (endpoint.isEmpty || !isAllowedFreeEndpoint(endpoint)) {
      return null;
    }

    final file = File(wavFilePath);
    if (!await file.exists()) return null;

    final uri = Uri.parse(endpoint);
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    try {
      final boundary =
          '----MitraBoundary${DateTime.now().millisecondsSinceEpoch}';
      final request = await client.postUrl(uri);
      request.headers.set(
        HttpHeaders.contentTypeHeader,
        'multipart/form-data; boundary=$boundary',
      );

      final bytes = await file.readAsBytes();
      final headerBytes = utf8.encode(
        '--$boundary\r\n'
        'Content-Disposition: form-data; name="file"; filename="chunk.wav"\r\n'
        'Content-Type: audio/wav\r\n\r\n',
      );
      final footerBytes = utf8.encode(
        '\r\n--$boundary\r\n'
        'Content-Disposition: form-data; name="response_format"\r\n\r\njson\r\n'
        '--$boundary--\r\n',
      );

      request.add(headerBytes);
      request.add(bytes);
      request.add(footerBytes);

      final response = await request.close().timeout(const Duration(seconds: 30));
      final body = await utf8.decodeStream(response);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        return null;
      }

      final decoded = jsonDecode(body);
      final text = (decoded is Map<String, dynamic>)
          ? (decoded['text'] as String? ?? '').trim()
          : '';
      if (text.isEmpty) return null;

      return SttResult(
        text: text,
        detectedLanguage: MitraLanguageDetector.detect(text),
        sourceLabel: 'Self-hosted Whisper',
      );
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }
}
