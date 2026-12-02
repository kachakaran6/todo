import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_tokens.dart';

/// Semantic colors Material 3 does not have.
/// Access via `Theme.of(context).extension<TmColors>()!` or `context.tm`.
@immutable
class TmColors extends ThemeExtension<TmColors> {
  const TmColors({
    required this.background,
    required this.foreground,
    required this.card,
    required this.popover,
    required this.secondary,
    required this.muted,
    required this.mutedFg,
    required this.border,
    required this.input,
    required this.destructive,
    required this.success,
    required this.warning,
    required this.info,
    required this.q1,
    required this.q2,
    required this.q3,
    required this.q4,
    required this.isDark,
  });

  final Color background;
  final Color foreground;
  final Color card;
  final Color popover;
  final Color secondary;
  final Color muted;
  final Color mutedFg;
  final Color border;
  final Color input;
  final Color destructive;
  final Color success;
  final Color warning;
  final Color info;

  /// Matrix quadrants: Do first = red, Schedule = amber, Delegate = sky, Someday = neutral.
  /// Never use green for Someday: green reads as "done".
  final Color q1;
  final Color q2;
  final Color q3;
  final Color q4;
  final bool isDark;

  @override
  TmColors copyWith({
    Color? background,
    Color? foreground,
    Color? card,
    Color? popover,
    Color? secondary,
    Color? muted,
    Color? mutedFg,
    Color? border,
    Color? input,
    Color? destructive,
    Color? success,
    Color? warning,
    Color? info,
    Color? q1,
    Color? q2,
    Color? q3,
    Color? q4,
    bool? isDark,
  }) {
    return TmColors(
      background: background ?? this.background,
      foreground: foreground ?? this.foreground,
      card: card ?? this.card,
      popover: popover ?? this.popover,
      secondary: secondary ?? this.secondary,
      muted: muted ?? this.muted,
      mutedFg: mutedFg ?? this.mutedFg,
      border: border ?? this.border,
      input: input ?? this.input,
      destructive: destructive ?? this.destructive,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      info: info ?? this.info,
      q1: q1 ?? this.q1,
      q2: q2 ?? this.q2,
      q3: q3 ?? this.q3,
      q4: q4 ?? this.q4,
      isDark: isDark ?? this.isDark,
    );
  }

  @override
  TmColors lerp(ThemeExtension<TmColors>? other, double t) {
    if (other is! TmColors) return this;
    return TmColors(
      background: Color.lerp(background, other.background, t)!,
      foreground: Color.lerp(foreground, other.foreground, t)!,
      card: Color.lerp(card, other.card, t)!,
      popover: Color.lerp(popover, other.popover, t)!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      mutedFg: Color.lerp(mutedFg, other.mutedFg, t)!,
      border: Color.lerp(border, other.border, t)!,
      input: Color.lerp(input, other.input, t)!,
      destructive: Color.lerp(destructive, other.destructive, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      info: Color.lerp(info, other.info, t)!,
      q1: Color.lerp(q1, other.q1, t)!,
      q2: Color.lerp(q2, other.q2, t)!,
      q3: Color.lerp(q3, other.q3, t)!,
      q4: Color.lerp(q4, other.q4, t)!,
      isDark: t < 0.5 ? isDark : other.isDark,
    );
  }
}

extension TmThemeContext on BuildContext {
  TmColors get tm => Theme.of(this).extension<TmColors>()!;
  ColorScheme get cs => Theme.of(this).colorScheme;
  TextTheme get tt => Theme.of(this).textTheme;
}

ThemeData buildTheme({required bool dark, required AppAccent accent}) {
  final p = dark ? AppTokens.dark : AppTokens.light;
  final a = dark ? AppTokens.accents[accent]!.$2 : AppTokens.accents[accent]!.$1;
  final scheme = ColorScheme(
    brightness: dark ? Brightness.dark : Brightness.light,
    primary: a.primary,
    onPrimary: a.onPrimary,
    secondary: p.secondary,
    onSecondary: p.foreground,
    error: p.destructive,
    onError: const Color(0xFFFFFFFF),
    surface: p.card,
    onSurface: p.foreground,
    onSurfaceVariant: p.mutedForeground,
    surfaceContainerHighest: p.muted,
    outline: p.border,
    outlineVariant: p.border,
  );

  // Inter bundled in assets/fonts, tight tracking on headings, tabular numerals available.
  const family = 'Inter';
  TextStyle ts(double size, FontWeight w, {double h = 1.5, double ls = 0}) =>
      TextStyle(
        fontFamily: family,
        fontSize: size,
        fontWeight: w,
        height: h,
        letterSpacing: ls,
        color: p.foreground,
        fontFeatures: const [
          FontFeature('cv02'),
          FontFeature('cv03'),
          FontFeature('cv04'),
          FontFeature('cv11'),
        ],
      );

  final text = TextTheme(
    displayLarge: ts(64, FontWeight.w700, h: 1.02, ls: -1.6), // timer
    headlineLarge: ts(32, FontWeight.w700, h: 1.15, ls: -0.8), // screen titles
    headlineMedium: ts(24, FontWeight.w700, h: 1.25, ls: -0.6), // sheet titles
    titleLarge: ts(20, FontWeight.w600, h: 1.4, ls: -0.3),
    titleMedium: ts(16, FontWeight.w600, h: 1.5), // task title
    bodyLarge: ts(16, FontWeight.w400, h: 1.6),
    bodyMedium: ts(14, FontWeight.w400),
    labelLarge: ts(14, FontWeight.w600), // buttons
    labelMedium: ts(12, FontWeight.w600, ls: 0.2), // chips
    bodySmall: ts(12, FontWeight.w400).copyWith(color: p.mutedForeground),
  );

  final r = BorderRadius.circular(AppTokens.rControl);
  return ThemeData(
    useMaterial3: true,
    brightness: dark ? Brightness.dark : Brightness.light,
    colorScheme: scheme,
    scaffoldBackgroundColor: p.background,
    textTheme: text,
    dividerColor: p.border,
    dividerTheme: DividerThemeData(color: p.border, thickness: 1, space: 1),
    splashFactory: InkSparkle.splashFactory,
    extensions: [
      TmColors(
        background: p.background,
        foreground: p.foreground,
        card: p.card,
        popover: p.popover,
        secondary: p.secondary,
        muted: p.muted,
        mutedFg: p.mutedForeground,
        border: p.border,
        input: p.input,
        destructive: p.destructive,
        success: p.success,
        warning: p.warning,
        info: p.info,
        q1: p.destructive,
        q2: p.warning,
        q3: p.info,
        q4: p.mutedForeground,
        isDark: dark,
      ),
    ],
    appBarTheme: AppBarTheme(
      backgroundColor: p.background,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: text.headlineMedium,
      foregroundColor: p.foreground,
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        statusBarBrightness: dark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: p.card,
        systemNavigationBarIconBrightness:
            dark ? Brightness.light : Brightness.dark,
      ),
    ),
    cardTheme: CardThemeData(
      color: p.card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTokens.rCard),
        side: BorderSide(color: p.border),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.card,
      hintStyle: text.bodyMedium?.copyWith(color: p.mutedForeground),
      border: OutlineInputBorder(
        borderRadius: r,
        borderSide: BorderSide(color: p.input),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: r,
        borderSide: BorderSide(color: p.input),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: r,
        borderSide: BorderSide(color: a.primary, width: 2),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: r),
        textStyle: text.labelLarge,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: p.foreground,
        side: BorderSide(color: p.border),
        shape: RoundedRectangleBorder(borderRadius: r),
        textStyle: text.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: r),
        textStyle: text.labelLarge,
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.popover,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: p.border,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppTokens.rXl)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.popover,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTokens.rXl),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.foreground,
      contentTextStyle: text.bodyMedium!.copyWith(color: p.background),
      actionTextColor: a.primary,
      shape: RoundedRectangleBorder(borderRadius: r),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(Color(0xFFFFFFFF)),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? a.primary : p.input,
      ),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    listTileTheme: const ListTileThemeData(
      minVerticalPadding: AppTokens.s2,
      minLeadingWidth: 24,
    ),
  );
}
