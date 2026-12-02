// GENERATED from tokens.json (Wrapup warm-stone tokens, HSL converted to hex).
// RULE: never hardcode a Color in widgets. Read from Theme / AppTokens only.
import 'package:flutter/material.dart';

enum AppAccent {
  violet,
  skyblue,
  pink,
  yellow,
  monochrome;

  String get displayName => switch (this) {
        AppAccent.violet => 'Violet',
        AppAccent.skyblue => 'Sky blue',
        AppAccent.pink => 'Pink',
        AppAccent.yellow => 'Yellow',
        AppAccent.monochrome => 'Monochrome',
      };

  Color swatch({bool dark = false}) {
    final pair = AppTokens.accents[this]!;
    return dark ? pair.$2.primary : pair.$1.primary;
  }
}

@immutable
class AppPalette {
  const AppPalette({
    required this.background,
    required this.foreground,
    required this.card,
    required this.popover,
    required this.secondary,
    required this.muted,
    required this.mutedForeground,
    required this.border,
    required this.input,
    required this.destructive,
    required this.success,
    required this.warning,
    required this.info,
  });

  final Color background;
  final Color foreground;
  final Color card;
  final Color popover;
  final Color secondary;
  final Color muted;
  final Color mutedForeground;
  final Color border;
  final Color input;
  final Color destructive;
  final Color success;
  final Color warning;
  final Color info;
}

@immutable
class AccentColors {
  const AccentColors(this.primary, this.onPrimary);
  final Color primary;
  final Color onPrimary;
}

class AppTokens {
  AppTokens._();

  static const light = AppPalette(
    background: Color(0xFFECE9E4),
    foreground: Color(0xFF231E1A),
    card: Color(0xFFF5F3EF),
    popover: Color(0xFFF7F5F2),
    secondary: Color(0xFFE1DCD6),
    muted: Color(0xFFE2DED9),
    mutedForeground: Color(0xFF5F554E),
    border: Color(0xFFD2CCC6),
    input: Color(0xFFCEC7C0),
    destructive: Color(0xFFCA2121),
    success: Color(0xFF218355),
    warning: Color(0xFFAE6C09),
    info: Color(0xFF107FB2),
  );

  static const dark = AppPalette(
    background: Color(0xFF141110),
    foreground: Color(0xFFF7F5F3),
    card: Color(0xFF1E1C1A),
    popover: Color(0xFF272321),
    secondary: Color(0xFF2B2826),
    muted: Color(0xFF2B2826),
    mutedForeground: Color(0xFFBFB8B0),
    border: Color(0xFF363230),
    input: Color(0xFF363230),
    destructive: Color(0xFFDF4949),
    success: Color(0xFF5EC997),
    warning: Color(0xFFF5B547),
    info: Color(0xFF63C4EE),
  );

  static const Map<AppAccent, (AccentColors light, AccentColors dark)> accents = {
    AppAccent.violet: (
      AccentColors(Color(0xFF6425D0), Color(0xFFFFFFFF)),
      AccentColors(Color(0xFFAF88F2), Color(0xFF1B122B)),
    ),
    AppAccent.skyblue: (
      AccentColors(Color(0xFF107FB2), Color(0xFFFFFFFF)),
      AccentColors(Color(0xFF63C4EE), Color(0xFF0F1D24)),
    ),
    AppAccent.pink: (
      AccentColors(Color(0xFFCA2148), Color(0xFFFFFFFF)),
      AccentColors(Color(0xFFF26989), Color(0xFF320B14)),
    ),
    AppAccent.yellow: (
      AccentColors(Color(0xFFB8780A), Color(0xFF241D0F)),
      AccentColors(Color(0xFFF5C147), Color(0xFF261E0D)),
    ),
    AppAccent.monochrome: (
      AccentColors(Color(0xFF2C2826), Color(0xFFFFFFFF)),
      AccentColors(Color(0xFFE9E6E2), Color(0xFF1C1917)),
    ),
  };

  // Radii (Wrapup): card 12, control 10, small 8, large 16, pill 999
  static const double rCard = 12;
  static const double rControl = 10;
  static const double rSm = 8;
  static const double rXl = 16;
  static const double rPill = 999;

  // 4pt spacing grid
  static const double s1 = 4;
  static const double s2 = 8;
  static const double s3 = 12;
  static const double s4 = 16;
  static const double s5 = 20;
  static const double s6 = 24;
  static const double s8 = 32;
  static const double s10 = 40;

  // Touch & row targets
  static const double minTouch = 48;
  static const double rowCompact = 48;
  static const double rowComfortable = 56;
  static const double rowSpacious = 64;
  static const double bottomBarHeight = 64;

  // Motion
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration base = Duration(milliseconds: 220);
  static const Curve ease = Curves.easeOutCubic;

  // Elevation: sm = resting card, md = floating bar/FAB, lg = sheets/dialogs.
  // Keep blur <= 24 for sm/md. Do not stack shadows. Prefer border + sm.
  static List<BoxShadow> shadowSm(bool dark) => [
        BoxShadow(
          color: Color(dark ? 0x59000000 : 0x0D231E1A),
          blurRadius: 2,
          offset: const Offset(0, 1),
        ),
      ];

  static List<BoxShadow> shadowMd(bool dark) => [
        BoxShadow(
          color: Color(dark ? 0x59000000 : 0x0F231E1A),
          blurRadius: 24,
          offset: const Offset(0, 8),
        ),
      ];

  static List<BoxShadow> shadowLg(bool dark) => [
        BoxShadow(
          color: Color(dark ? 0x73000000 : 0x1A231E1A),
          blurRadius: 48,
          offset: const Offset(0, 18),
        ),
      ];
}
