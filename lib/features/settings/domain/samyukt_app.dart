import 'package:flutter/foundation.dart';

enum SamyuktAppStatus {
  production('Production'),
  published('Published'),
  comingSoon('Coming soon');

  const SamyuktAppStatus(this.label);
  final String label;

  bool get isLive =>
      this == SamyuktAppStatus.production || this == SamyuktAppStatus.published;
}

@immutable
class SamyuktApp {
  const SamyuktApp({
    required this.id,
    required this.name,
    required this.description,
    required this.status,
    this.iconUrl,
    this.playStoreUrl,
    this.packageId,
  });

  final String id;
  final String name;
  final String description;
  final SamyuktAppStatus status;
  final String? iconUrl;
  final String? playStoreUrl;
  final String? packageId;

  bool get hasValidPlayStoreUrl =>
      playStoreUrl != null &&
      (playStoreUrl!.startsWith('https://') ||
          playStoreUrl!.startsWith('http://'));
}
