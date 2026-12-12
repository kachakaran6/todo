import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Plays continuous ambient background sound for Focus mode without
/// interrupting external music or stopping when a timer completes.
class FocusAudioService {
  FocusAudioService._();
  static final FocusAudioService instance = FocusAudioService._();

  static const _channel = MethodChannel('com.taskmitra.application/focus_audio');

  String _currentSound = 'None';
  String get currentSound => _currentSound;

  Future<void> setSound(String sound) async {
    _currentSound = sound;
    if (kIsWeb) return;
    try {
      if (sound == 'None') {
        await _channel.invokeMethod<void>('stopSound');
      } else {
        await _channel.invokeMethod<void>('startSound', {'sound': sound});
      }
    } on MissingPluginException {
      // Safe no-op in unit/widget tests and unsupported platforms.
    } catch (e) {
      debugPrint('FocusAudioService error: $e');
    }
  }

  Future<void> stop() async {
    _currentSound = 'None';
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('stopSound');
    } on MissingPluginException {
      // Safe no-op in unit/widget tests.
    } catch (e) {
      debugPrint('FocusAudioService stop error: $e');
    }
  }
}
