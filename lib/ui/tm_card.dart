import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_tokens.dart';

class TmCard extends StatelessWidget {
  const TmCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppTokens.s4),
    this.onTap,
    this.leadingStripeColor,
    this.elevated = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? leadingStripeColor;
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    final tm = context.tm;
    final radius = BorderRadius.circular(AppTokens.rCard);

    final content = leadingStripeColor == null
        ? Padding(padding: padding, child: child)
        : IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  width: 3,
                  decoration: BoxDecoration(
                    color: leadingStripeColor,
                    borderRadius: const BorderRadius.horizontal(
                      left: Radius.circular(AppTokens.rCard),
                    ),
                  ),
                ),
                Expanded(child: Padding(padding: padding, child: child)),
              ],
            ),
          );

    return Container(
      decoration: BoxDecoration(
        color: tm.card,
        borderRadius: radius,
        border: Border.all(color: tm.border),
        boxShadow: elevated ? AppTokens.shadowSm(tm.isDark) : null,
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: radius,
        child: onTap != null
            ? InkWell(
                onTap: onTap,
                borderRadius: radius,
                child: content,
              )
            : content,
      ),
    );
  }
}
