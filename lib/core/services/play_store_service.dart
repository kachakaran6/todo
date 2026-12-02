import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ecosystem_service.dart';

/// Official Google Play In-App Updates & In-App Review integration.
class PlayStoreService {
  PlayStoreService._();

  static final InAppReview _inAppReview = InAppReview.instance;

  static const String lastReviewAttemptKey = 'samyukt_last_review_attempt_ms';
  static const Duration reviewCooldown = Duration(days: 15);
  static const int immediatePriorityThreshold = 4;

  static bool _isCheckingUpdate = false;
  static bool _updatePromptedThisSession = false;
  static bool _reviewAttemptedThisSession = false;

  /// Checks Google Play for updates on startup or foreground resume.
  /// - Recovers in-progress updates (`developerTriggeredUpdateInProgress`)
  /// - Completes already-downloaded flexible updates (`InstallStatus.downloaded`)
  /// - Uses immediate flow for high-priority updates (>= 4), flexible otherwise.
  static Future<void> checkForUpdate({bool fromResume = false}) async {
    if (kIsWeb || !Platform.isAndroid) return;
    if (_isCheckingUpdate) return;

    _isCheckingUpdate = true;
    try {
      final info = await InAppUpdate.checkForUpdate();

      // 1. Complete any downloaded flexible update waiting for install.
      if (info.installStatus == InstallStatus.downloaded) {
        await InAppUpdate.completeFlexibleUpdate();
        return;
      }

      // 2. Resume an interrupted immediate update on foreground return.
      if (info.updateAvailability ==
          UpdateAvailability.developerTriggeredUpdateInProgress) {
        if (info.immediateUpdateAllowed) {
          await InAppUpdate.performImmediateUpdate();
        }
        return;
      }

      // 3. Avoid duplicate update prompts in the same session.
      if (fromResume && _updatePromptedThisSession) return;

      if (info.updateAvailability == UpdateAvailability.updateAvailable) {
        _updatePromptedThisSession = true;
        final isMandatory = info.updatePriority >= immediatePriorityThreshold;
        if (isMandatory && info.immediateUpdateAllowed) {
          await InAppUpdate.performImmediateUpdate();
        } else if (info.flexibleUpdateAllowed) {
          final result = await InAppUpdate.startFlexibleUpdate();
          if (result == AppUpdateResult.success) {
            await InAppUpdate.completeFlexibleUpdate();
          }
        } else if (info.immediateUpdateAllowed) {
          await InAppUpdate.performImmediateUpdate();
        }
      }
    } catch (e) {
      debugPrint('[PlayStoreService] Update check skipped: $e');
    } finally {
      _isCheckingUpdate = false;
    }
  }

  /// Pure eligibility check for the 15-day In-App Review cooldown policy.
  static bool isReviewEligible(
    SharedPreferences prefs, {
    required bool engaged,
    DateTime? now,
  }) {
    if (!engaged) return false;
    final lastMs = prefs.getInt(lastReviewAttemptKey);
    if (lastMs == null) return true;
    final current = now ?? DateTime.now();
    final last = DateTime.fromMillisecondsSinceEpoch(lastMs);
    return current.difference(last) >= reviewCooldown;
  }

  /// Requests the official Google Play In-App Review flow if eligible
  /// (engaged, 15-day cooldown elapsed, and not already attempted this session).
  static Future<void> requestReviewIfEligible(
    SharedPreferences prefs, {
    required bool engaged,
  }) async {
    if (kIsWeb || !Platform.isAndroid) return;
    if (_reviewAttemptedThisSession) return;
    if (!isReviewEligible(prefs, engaged: engaged)) return;

    _reviewAttemptedThisSession = true;
    try {
      final available = await _inAppReview.isAvailable();
      if (!available) return;
      await prefs.setInt(
        lastReviewAttemptKey,
        DateTime.now().millisecondsSinceEpoch,
      );
      await _inAppReview.requestReview();
    } catch (e) {
      debugPrint('[PlayStoreService] In-App Review error: $e');
    }
  }

  /// Opens the official Google Play Store listing for "Rate Now".
  static Future<void> openRateNow() async {
    final meta = await EcosystemService.getAppMetadata();
    try {
      await _inAppReview.openStoreListing(appStoreId: meta.packageName);
    } catch (_) {
      await EcosystemService.openUrl(meta.playStoreUrl);
    }
  }
}
