import 'package:flutter/material.dart';

/// Unified Design System Tokens for TaskMitra.
///
/// Consolidates spacing (4/8dp grid), radii, elevation, touch targets,
/// and motion durations in one place.
abstract final class AppTokens {
  // ── Spacing (4/8dp grid) ──────────────────────────────────────────────────
  static const double space1 = 4.0;
  static const double space2 = 8.0;
  static const double space3 = 12.0;
  static const double space4 = 16.0;
  static const double space5 = 20.0;
  static const double space6 = 24.0;
  static const double space8 = 32.0;
  static const double space10 = 40.0;
  static const double space12 = 48.0;

  // ── Radii ─────────────────────────────────────────────────────────────────
  static const double radiusSm = 8.0;
  static const double radiusMd = 12.0;
  static const double radiusLg = 16.0;
  static const double radiusXl = 20.0;
  static const double radiusFull = 999.0;

  // ── Elevation ─────────────────────────────────────────────────────────────
  static const double elevationNone = 0.0;
  static const double elevationSubtle = 1.0;
  static const double elevationRaised = 3.0;

  // ── Touch Targets & Accessibility ─────────────────────────────────────────
  static const double minTouchTarget = 48.0;

  // ── Motion (150–250ms subtle transitions) ─────────────────────────────────
  static const Duration durationFast = Duration(milliseconds: 150);
  static const Duration durationStandard = Duration(milliseconds: 200);
  static const Duration durationEmphasis = Duration(milliseconds: 250);
  static const Curve curveStandard = Curves.easeOutCubic;
}
