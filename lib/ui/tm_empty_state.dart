import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_tokens.dart';
import 'tm_button.dart';

class TmEmptyState extends StatelessWidget {
  const TmEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final tm = context.tm;
    final tt = context.tt;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppTokens.s6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: tm.muted,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 26, color: tm.mutedFg),
            ),
            const SizedBox(height: AppTokens.s4),
            Text(
              title,
              textAlign: TextAlign.center,
              style: tt.titleMedium,
            ),
            if (subtitle != null && subtitle!.isNotEmpty) ...[
              const SizedBox(height: AppTokens.s1),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: tt.bodyMedium?.copyWith(color: tm.mutedFg),
              ),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: AppTokens.s4),
              TmButton(
                label: actionLabel!,
                onPressed: onAction,
                variant: TmButtonVariant.secondary,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
