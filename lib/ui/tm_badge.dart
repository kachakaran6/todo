import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_tokens.dart';

class TmBadge extends StatelessWidget {
  const TmBadge({
    super.key,
    required this.label,
    this.color,
    this.foregroundColor,
  });

  final String label;
  final Color? color;
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    final tm = context.tm;
    final tt = context.tt;
    final bg = color ?? tm.muted;
    final fg = foregroundColor ??
        (color != null
            ? (ThemeData.estimateBrightnessForColor(bg) == Brightness.dark
                ? AppTokens.dark.foreground
                : AppTokens.light.foreground)
            : tm.mutedFg);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.s2,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppTokens.rPill),
      ),
      child: Text(
        label,
        style: tt.labelMedium?.copyWith(
          color: fg,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
