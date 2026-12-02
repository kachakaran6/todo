import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_tokens.dart';

class TmChip extends StatelessWidget {
  const TmChip({
    super.key,
    required this.label,
    this.selected = false,
    this.onTap,
    this.onClear,
    this.icon,
    this.color,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final VoidCallback? onClear;
  final IconData? icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tm = context.tm;
    final cs = context.cs;
    final tt = context.tt;
    final activeColor = color ?? cs.primary;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTokens.rPill),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTokens.minTouch),
          child: Center(
            widthFactor: 1,
            child: AnimatedContainer(
              duration: reduceMotion ? Duration.zero : AppTokens.fast,
              curve: AppTokens.ease,
              padding: const EdgeInsets.symmetric(
                horizontal: AppTokens.s3,
                vertical: AppTokens.s2,
              ),
              decoration: BoxDecoration(
                color: selected
                    ? activeColor.withValues(alpha: 0.14)
                    : tm.card,
                borderRadius: BorderRadius.circular(AppTokens.rPill),
                border: Border.all(
                  color: selected ? activeColor : tm.border,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (selected) ...[
                    Icon(Icons.check_rounded, size: 15, color: activeColor),
                    const SizedBox(width: AppTokens.s1),
                  ] else if (icon != null) ...[
                    Icon(icon, size: 15, color: tm.mutedFg),
                    const SizedBox(width: AppTokens.s1),
                  ],
                  Text(
                    label,
                    style: tt.labelMedium?.copyWith(
                      color: selected ? activeColor : tm.foreground,
                    ),
                  ),
                  if (onClear != null) ...[
                    const SizedBox(width: AppTokens.s1),
                    GestureDetector(
                      onTap: onClear,
                      child: Icon(
                        Icons.close_rounded,
                        size: 14,
                        color: selected ? activeColor : tm.mutedFg,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
