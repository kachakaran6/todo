import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_tokens.dart';

enum TmButtonVariant { primary, secondary, ghost, destructive }

class TmButton extends StatefulWidget {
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
  State<TmButton> createState() => _TmButtonState();
}

class _TmButtonState extends State<TmButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    final tm = context.tm;
    final tt = context.tt;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final enabled = widget.onPressed != null && !widget.isLoading;

    final (Color bg, Color fg, Color? edgeColor, Color? glowColor) =
        switch (widget.variant) {
      TmButtonVariant.primary => (
          cs.primary,
          cs.onPrimary,
          Color.lerp(cs.primary, tm.background, tm.isDark ? 0.45 : 0.0) != null
              ? Color.lerp(cs.primary, tm.foreground, tm.isDark ? 0.0 : 0.32)!
              : cs.primary,
          cs.primary.withValues(alpha: 0.24),
        ),
      TmButtonVariant.secondary => (
          tm.card,
          tm.foreground,
          tm.border,
          tm.foreground.withValues(alpha: 0.06),
        ),
      TmButtonVariant.ghost => (
          cs.surface.withValues(alpha: 0),
          cs.primary,
          null,
          null,
        ),
      TmButtonVariant.destructive => (
          tm.destructive,
          cs.onError,
          Color.lerp(tm.destructive, tm.foreground, tm.isDark ? 0.0 : 0.35)!,
          tm.destructive.withValues(alpha: 0.20),
        ),
    };

    final bool isDisabled = !enabled && !widget.isLoading;
    final Color effectiveBg = isDisabled ? tm.secondary : bg;
    final Color effectiveFg = isDisabled ? tm.mutedFg : fg;
    final bool isRaised = widget.variant != TmButtonVariant.ghost && enabled;
    final depth = isRaised ? (_pressed ? 1.0 : 3.0) : 0.0;
    final translateY = isRaised && _pressed ? 2.0 : 0.0;

    final child = widget.isLoading
        ? SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(effectiveFg),
            ),
          )
        : Row(
            mainAxisSize: widget.fullWidth ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (widget.icon != null) ...[
                Icon(widget.icon, size: 18, color: effectiveFg),
                const SizedBox(width: AppTokens.s2),
              ],
              Flexible(
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tt.labelLarge?.copyWith(color: effectiveFg),
                ),
              ),
            ],
          );

    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: widget.height < AppTokens.minTouch
            ? AppTokens.minTouch
            : widget.height,
        minWidth: widget.fullWidth ? double.infinity : AppTokens.minTouch,
      ),
      child: AnimatedContainer(
        duration: reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        transform: Matrix4.translationValues(0, translateY, 0),
        decoration: BoxDecoration(
          color: effectiveBg,
          borderRadius: BorderRadius.circular(AppTokens.rCard),
          border: (widget.variant == TmButtonVariant.secondary || isDisabled)
              ? Border.all(color: tm.border)
              : null,
          boxShadow: isRaised && edgeColor != null
              ? [
                  BoxShadow(
                    color: edgeColor,
                    offset: Offset(0, depth),
                    blurRadius: 0,
                  ),
                  if (!_pressed && glowColor != null)
                    BoxShadow(
                      color: glowColor,
                      offset: Offset(0, depth + 4),
                      blurRadius: 12,
                    ),
                ]
              : null,
        ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: BorderRadius.circular(AppTokens.rCard),
          child: InkWell(
            onTap: enabled ? widget.onPressed : null,
            onHighlightChanged: (v) {
              if (mounted && _pressed != v) setState(() => _pressed = v);
            },
            borderRadius: BorderRadius.circular(AppTokens.rCard),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTokens.s4,
                vertical: AppTokens.s2,
              ),
              child: Center(
                widthFactor: widget.fullWidth ? null : 1,
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
