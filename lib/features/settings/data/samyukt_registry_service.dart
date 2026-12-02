import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/samyukt_app.dart';

class SamyuktRegistryResult {
  const SamyuktRegistryResult({
    required this.apps,
    required this.fromCache,
  });

  final List<SamyuktApp> apps;
  final bool fromCache;
}

/// Fetches, filters, and caches the centralized Samyukt mobile app catalog.
class SamyuktRegistryService {
  SamyuktRegistryService(this._prefs);

  final SharedPreferences _prefs;

  static const String registryUrl =
      'https://raw.githubusercontent.com/kachakaran6/Application-json/main/app.json';
  static const String assetBaseUrl =
      'https://raw.githubusercontent.com/kachakaran6/Application-json/main';
  static const String cacheKey = 'samyukt_registry_cache_v1';

  /// Normalizes a raw status string and returns null if ineligible.
  static SamyuktAppStatus? parseEligibleStatus(String? raw) {
    if (raw == null) return null;
    final normalized =
        raw.trim().toLowerCase().replaceAll('-', '_').replaceAll(' ', '_');
    return switch (normalized) {
      'production' => SamyuktAppStatus.production,
      'published' => SamyuktAppStatus.published,
      'coming_soon' => SamyuktAppStatus.comingSoon,
      _ => null, // Excludes draft, in_progress, closed_testing, unknown
    };
  }

  /// Resolves relative `/images/...` paths against [assetBaseUrl], or allows
  /// valid `https://` URLs directly.
  static String? resolveIconUrl(String? rawIcon) {
    if (rawIcon == null) return null;
    final trimmed = rawIcon.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.startsWith('https://')) return trimmed;
    if (trimmed.startsWith('/')) return '$assetBaseUrl$trimmed';
    return '$assetBaseUrl/images/$trimmed';
  }

  /// Parses `apps[]` strictly from the registry JSON. Never reads `websites[]`.
  static List<SamyuktApp> parseRegistryJson(String rawJson) {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Registry root must be a JSON object');
    }

    final appsRaw = decoded['apps'];
    if (appsRaw is! List) return const [];

    final result = <SamyuktApp>[];
    for (final item in appsRaw) {
      if (item is! Map<String, dynamic>) continue;

      final status = parseEligibleStatus(item['status']?.toString());
      if (status == null) continue;

      final name = (item['name'] ?? item['title'])?.toString().trim() ?? '';
      if (name.isEmpty) continue;

      final description = (item['shortDescription'] ??
                  item['description'] ??
                  item['tagline'])
              ?.toString()
              .trim() ??
          '';
      final id = (item['id'] ?? item['packageId'] ?? name).toString().trim();
      final playStoreUrl =
          (item['playStoreUrl'] ?? item['storeUrl'] ?? item['url'])
              ?.toString()
              .trim();
      final packageId =
          (item['packageId'] ?? item['applicationId'])?.toString().trim();
      final iconUrl = resolveIconUrl(
        (item['icon'] ?? item['iconUrl'] ?? item['logo'])?.toString(),
      );

      result.add(
        SamyuktApp(
          id: id,
          name: name,
          description: description,
          status: status,
          iconUrl: iconUrl,
          playStoreUrl: playStoreUrl,
          packageId: packageId,
        ),
      );
    }
    return result;
  }

  /// Fetches live registry JSON, caching valid responses, and falls back to
  /// cached data when offline or when GitHub is temporarily unavailable.
  Future<SamyuktRegistryResult> fetchApps({
    Future<String> Function()? fetcher,
  }) async {
    try {
      final raw = await (fetcher != null ? fetcher() : _httpGet(registryUrl));
      final apps = parseRegistryJson(raw);
      await _prefs.setString(cacheKey, raw);
      return SamyuktRegistryResult(apps: apps, fromCache: false);
    } catch (_) {
      final cached = _prefs.getString(cacheKey);
      if (cached != null) {
        try {
          final apps = parseRegistryJson(cached);
          return SamyuktRegistryResult(apps: apps, fromCache: true);
        } catch (_) {}
      }
      rethrow;
    }
  }

  Future<String> _httpGet(String url) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 8);
    try {
      final request = await client.getUrl(Uri.parse(url));
      final response =
          await request.close().timeout(const Duration(seconds: 8));
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException('HTTP ${response.statusCode}');
      }
      return await response.transform(utf8.decoder).join();
    } finally {
      client.close(force: true);
    }
  }
}
