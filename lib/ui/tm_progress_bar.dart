import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_tokens.dart';

class TmProgressBar extends StatelessWidget {
  const TmProgressBar({
    super.key,
    required this.value,
    this.color,
    this.height = 6,
  });

  /// Progress from 0.0 to 1.0.
  final double value;
  final Color? color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final tm = context.tm;
    final cs = context.cs;
    final clamped = value.clamp(0.0, 1.0);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return ClipRRect(
      borderRadius: BorderRadius.circular(AppTokens.rPill),
      child: SizedBox(
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: tm.muted),
            FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: clamped,
              child: AnimatedContainer(
                duration: reduceMotion ? Duration.zero : AppTokens.base,
                curve: AppTokens.ease,
                color: color ?? cs.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
