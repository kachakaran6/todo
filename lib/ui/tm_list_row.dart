import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_tokens.dart';

class TmListRow extends StatelessWidget {
  const TmListRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.showChevron = false,
    this.minHeight = AppTokens.rowComfortable,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool showChevron;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final tm = context.tm;
    final tt = context.tt;

    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: minHeight < AppTokens.minTouch ? AppTokens.minTouch : minHeight,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppTokens.s4,
            vertical: AppTokens.s3,
          ),
          child: Row(
            children: [
              if (leading != null) ...[
                leading!,
                const SizedBox(width: AppTokens.s3),
              ],
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: tt.titleMedium,
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: tt.bodySmall?.copyWith(color: tm.mutedFg),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: AppTokens.s2),
                trailing!,
              ] else if (showChevron) ...[
                const SizedBox(width: AppTokens.s2),
                Icon(Icons.chevron_right_rounded, size: 20, color: tm.mutedFg),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
