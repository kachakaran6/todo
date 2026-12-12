// Reference theme for TaskMitra built on app_tokens.dart (Flutter, Material 3).
// Adapt names to the real project; keep the structure: ONE place defines look.
// Bundle Inter in assets/fonts (offline, no runtime font download = faster cold start).
import 'package:flutter/material.dart';
import 'app_tokens.dart';

/// Semantic colors Material does not have. Access: Theme.of(context).extension<TmColors>()!
@immutable
class TmColors extends ThemeExtension<TmColors> {
  const TmColors({
    required this.card, required this.popover, required this.success,
    required this.warning, required this.info, required this.mutedFg,
    required this.q1, required this.q2, required this.q3, required this.q4,
    required this.isDark,
  });
  final Color card, popover, success, warning, info, mutedFg;
  // Matrix quadrants: Do first = red, Schedule = amber, Delegate = sky, Someday = neutral.
  // Never use green for Someday: green reads as "done".
  final Color q1, q2, q3, q4;
  final bool isDark;

  @override
  TmColors copyWith({bool? isDark}) => this;
  @override
  TmColors lerp(ThemeExtension<TmColors>? other, double t) => this;
}

ThemeData buildTheme({required bool dark, required AppAccent accent}) {
  final p = dark ? AppTokens.dark : AppTokens.light;
  final a = dark ? AppTokens.accents[accent]!.$2 : AppTokens.accents[accent]!.$1;
  final scheme = ColorScheme(
    brightness: dark ? Brightness.dark : Brightness.light,
    primary: a.primary, onPrimary: a.onPrimary,
    secondary: p.secondary, onSecondary: p.foreground,
    error: p.destructive, onError: Colors.white,
    surface: p.card, onSurface: p.foreground,
    surfaceContainerHighest: p.muted,
    outline: p.border, outlineVariant: p.border,
  );

  // Inter, tight tracking on headings, tabular numbers for timers and counts.
  const family = 'Inter';
  TextStyle ts(double size, FontWeight w, {double h = 1.5, double ls = 0}) => TextStyle(
      fontFamily: family, fontSize: size, fontWeight: w, height: h, letterSpacing: ls,
      color: p.foreground, fontFeatures: const [FontFeature('cv02'), FontFeature('cv03'), FontFeature('cv04'), FontFeature('cv11')]);

  final text = TextTheme(
    displayLarge: ts(64, FontWeight.w700, h: 1.02, ls: -1.6),   // timer
    headlineLarge: ts(32, FontWeight.w700, h: 1.15, ls: -0.8),  // screen titles
    headlineMedium: ts(24, FontWeight.w700, h: 1.25, ls: -0.6), // sheet titles
    titleLarge: ts(20, FontWeight.w600, h: 1.4, ls: -0.3),
    titleMedium: ts(16, FontWeight.w600, h: 1.5),               // task title
    bodyLarge: ts(16, FontWeight.w400, h: 1.6),
    bodyMedium: ts(14, FontWeight.w400),
    labelLarge: ts(14, FontWeight.w600),                         // buttons
    labelMedium: ts(12, FontWeight.w600, ls: 0.2),               // chips
    bodySmall: ts(12, FontWeight.w400).copyWith(color: p.mutedForeground),
  );

  final r = BorderRadius.circular(AppTokens.rControl);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: p.background,
    textTheme: text,
    dividerColor: p.border,
    splashFactory: InkSparkle.splashFactory,
    extensions: [
      TmColors(
        card: p.card, popover: p.popover, success: p.success, warning: p.warning,
        info: p.info, mutedFg: p.mutedForeground,
        q1: p.destructive, q2: p.warning, q3: p.info, q4: p.mutedForeground, isDark: dark),
    ],
    appBarTheme: AppBarTheme(
      backgroundColor: p.background, elevation: 0, scrolledUnderElevation: 0,
      titleTextStyle: text.headlineMedium, foregroundColor: p.foreground),
    cardTheme: CardThemeData(
      color: p.card, elevation: 0, margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTokens.rCard), side: BorderSide(color: p.border))),
    inputDecorationTheme: InputDecorationTheme(
      filled: true, fillColor: p.card,
      border: OutlineInputBorder(borderRadius: r, borderSide: BorderSide(color: p.input)),
      enabledBorder: OutlineInputBorder(borderRadius: r, borderSide: BorderSide(color: p.input)),
      focusedBorder: OutlineInputBorder(borderRadius: r, borderSide: BorderSide(color: a.primary, width: 2))),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48), shape: RoundedRectangleBorder(borderRadius: r),
        textStyle: text.labelLarge)),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.popover, showDragHandle: true, // ONE handle only
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppTokens.rXl)))),
    dialogTheme: DialogThemeData(
      backgroundColor: p.popover,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTokens.rXl))),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating, backgroundColor: p.foreground,
      contentTextStyle: text.bodyMedium!.copyWith(color: p.background),
      shape: RoundedRectangleBorder(borderRadius: r)),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStatePropertyAll(Colors.white),
      trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? a.primary : p.input)),
  );
}
