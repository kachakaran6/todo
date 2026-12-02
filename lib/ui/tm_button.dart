import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_tokens.dart';

enum TmButtonVariant { primary, secondary, ghost, destructive }

class TmButton extends StatelessWidget {
  const TmButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = TmButtonVariant.primary,
    this.icon,
    this.isLoading = false,
    this.fullWidth = false,
    this.height = AppTokens.minTouch,
  });

  final String label;
  final VoidCallback? onPressed;
  final TmButtonVariant variant;
  final IconData? icon;
  final bool isLoading;
  final bool fullWidth;
  final double height;

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    final tm = context.tm;
    final tt = context.tt;

    final (Color bg, Color fg, BorderSide? border) = switch (variant) {
      TmButtonVariant.primary => (cs.primary, cs.onPrimary, null),
      TmButtonVariant.secondary => (
          tm.secondary,
          tm.foreground,
          BorderSide(color: tm.border),
        ),
      TmButtonVariant.ghost => (
          cs.surface.withValues(alpha: 0),
          cs.primary,
          null,
        ),
      TmButtonVariant.destructive => (
          tm.destructive,
          cs.onError,
          null,
        ),
    };

    final child = isLoading
        ? SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(fg),
            ),
          )
        : Row(
            mainAxisSize: fullWidth ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: fg),
                const SizedBox(width: AppTokens.s2),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tt.labelLarge?.copyWith(color: fg),
                ),
              ),
            ],
          );

    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: height < AppTokens.minTouch ? AppTokens.minTouch : height,
        minWidth: fullWidth ? double.infinity : AppTokens.minTouch,
      ),
      child: Material(
        color: onPressed == null && !isLoading
            ? tm.muted
            : bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTokens.rControl),
          side: border ?? BorderSide.none,
        ),
        child: InkWell(
          onTap: isLoading ? null : onPressed,
          borderRadius: BorderRadius.circular(AppTokens.rControl),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppTokens.s4,
              vertical: AppTokens.s2,
            ),
            child: Center(widthFactor: fullWidth ? null : 1, child: child),
          ),
        ),
      ),
    );
  }
}
