import 'package:flutter_test/flutter_test.dart';
import 'package:orbit_todo/core/services/ecosystem_service.dart';
import 'package:orbit_todo/core/services/play_store_service.dart';
import 'package:orbit_todo/features/settings/data/samyukt_registry_service.dart';
import 'package:orbit_todo/features/settings/domain/samyukt_app.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('SamyuktRegistryService', () {
    test('parses only eligible mobile apps and ignores websites', () {
      const jsonStr = '''
      {
        "websites": [
          {"id": "web1", "name": "Samyukt Web", "status": "production"}
        ],
        "apps": [
          {"id": "a1", "name": "Habitly", "description": "Habit tracker", "status": "production", "icon": "/images/habitly.png", "playStoreUrl": "https://play.google.com/store/apps/details?id=com.samyukt.habitly"},
          {"id": "a2", "name": "TaskMitra", "description": "Tasks", "status": "published", "icon": "https://example.com/icon.png", "playStoreUrl": "https://play.google.com/store/apps/details?id=com.taskmitra.application"},
          {"id": "a3", "name": "NextApp", "description": "Soon", "status": "coming_soon", "icon": "/images/next.png"},
          {"id": "a4", "name": "DraftApp", "status": "draft"},
          {"id": "a5", "name": "WipApp", "status": "in_progress"},
          {"id": "a6", "name": "ClosedApp", "status": "closed_testing"},
          {"id": "a7", "name": "UnknownApp", "status": "beta"}
        ]
      }
      ''';

      final apps = SamyuktRegistryService.parseRegistryJson(jsonStr);
      expect(apps.map((a) => a.name).toList(), ['Habitly', 'TaskMitra', 'NextApp']);
      expect(apps[0].status, SamyuktAppStatus.production);
      expect(
        apps[0].iconUrl,
        'https://raw.githubusercontent.com/kachakaran6/Application-json/main/images/habitly.png',
      );
      expect(apps[1].iconUrl, 'https://example.com/icon.png');
      expect(apps[2].status, SamyuktAppStatus.comingSoon);
    });

    test('throws on malformed JSON and falls back to offline cache', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final service = SamyuktRegistryService(prefs);

      const validJson = '''
      {"apps": [{"id": "a1", "name": "Habitly", "status": "production"}]}
      ''';

      final live = await service.fetchApps(fetcher: () async => validJson);
      expect(live.fromCache, isFalse);
      expect(live.apps, hasLength(1));

      final cached = await service.fetchApps(
        fetcher: () async => throw Exception('offline'),
      );
      expect(cached.fromCache, isTrue);
      expect(cached.apps.first.name, 'Habitly');

      expect(
        () => SamyuktRegistryService.parseRegistryJson('{bad json'),
        throwsFormatException,
      );
    });
  });

  group('PlayStoreService 15-day review cooldown', () {
    test('enforces engagement and 15-day interval', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime(2026, 12, 2);

      expect(
        PlayStoreService.isReviewEligible(prefs, engaged: false, now: now),
        isFalse,
      );
      expect(
        PlayStoreService.isReviewEligible(prefs, engaged: true, now: now),
        isTrue,
      );

      await prefs.setInt(
        PlayStoreService.lastReviewAttemptKey,
        now.subtract(const Duration(days: 14)).millisecondsSinceEpoch,
      );
      expect(
        PlayStoreService.isReviewEligible(prefs, engaged: true, now: now),
        isFalse,
      );

      await prefs.setInt(
        PlayStoreService.lastReviewAttemptKey,
        now.subtract(const Duration(days: 15)).millisecondsSinceEpoch,
      );
      expect(
        PlayStoreService.isReviewEligible(prefs, engaged: true, now: now),
        isTrue,
      );
    });
  });

  group('EcosystemService sharing', () {
    test('builds dynamic app-specific share message', () {
      const meta = AppMetadata(
        appName: 'TaskMitra',
        packageName: 'com.taskmitra.application',
        versionName: '1.1.0',
        buildNumber: '10',
      );
      final msg = EcosystemService.buildShareMessage(meta);
      expect(msg, contains('TaskMitra'));
      expect(
        msg,
        contains(
          'https://play.google.com/store/apps/details?id=com.taskmitra.application',
        ),
      );
      expect(msg, contains('Made with care by Samyukt.'));
    });
  });
}
