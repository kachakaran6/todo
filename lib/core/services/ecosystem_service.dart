import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

@immutable
class AppMetadata {
  const AppMetadata({
    required this.appName,
    required this.packageName,
    required this.versionName,
    required this.buildNumber,
  });

  final String appName;
  final String packageName;
  final String versionName;
  final String buildNumber;

  String get formattedVersion => 'Version $versionName (Build $buildNumber)';

  String get playStoreUrl =>
      'https://play.google.com/store/apps/details?id=$packageName';
}

/// Bridges native Android package metadata, native Sharesheet, and external URLs.
class EcosystemService {
  EcosystemService._();

  static const _channel = MethodChannel('com.taskmitra.application/ecosystem');

  static const AppMetadata fallbackMetadata = AppMetadata(
    appName: 'TaskMitra',
    packageName: 'com.taskmitra.application',
    versionName: '1.3.6',
    buildNumber: '23',
  );

  static Future<AppMetadata> getAppMetadata() async {
    if (kIsWeb || !Platform.isAndroid) return fallbackMetadata;
    try {
      final raw =
          await _channel.invokeMapMethod<String, dynamic>('getAppMetadata');
      if (raw == null) return fallbackMetadata;
      return AppMetadata(
        appName: (raw['appName'] as String?)?.trim().isNotEmpty == true
            ? raw['appName'] as String
            : fallbackMetadata.appName,
        packageName: (raw['packageName'] as String?)?.trim().isNotEmpty == true
            ? raw['packageName'] as String
            : fallbackMetadata.packageName,
        versionName: (raw['versionName'] as String?)?.trim().isNotEmpty == true
            ? raw['versionName'] as String
            : fallbackMetadata.versionName,
        buildNumber: (raw['buildNumber'] as String?)?.trim().isNotEmpty == true
            ? raw['buildNumber'] as String
            : fallbackMetadata.buildNumber,
      );
    } catch (_) {
      return fallbackMetadata;
    }
  }

  static String buildShareMessage(AppMetadata meta) {
    return 'Discover ${meta.appName} — calm, offline-first tasks, priorities, and focus timer.\n\n'
        'Explore the app and try it today:\n'
        '${meta.playStoreUrl}\n\n'
        'Made with care by Samyukt.';
  }

  static Future<bool> shareApp() async {
    final meta = await getAppMetadata();
    final text = buildShareMessage(meta);
    return shareText(text, subject: meta.appName);
  }

  static Future<bool> shareText(String text, {String subject = 'TaskMitra'}) async {
    if (kIsWeb || !Platform.isAndroid) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('shareApp', {
        'text': text,
        'subject': subject,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> openUrl(String url) async {
    if (kIsWeb || !Platform.isAndroid) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('openUrl', {'url': url});
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }
}
