import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_tokens.dart';

class TmSectionHeader extends StatelessWidget {
  const TmSectionHeader({
    super.key,
    required this.title,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(
      AppTokens.s4,
      AppTokens.s4,
      AppTokens.s4,
      AppTokens.s2,
    ),
  });

  final String title;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final tm = context.tm;
    final tt = context.tt;

    return Padding(
      padding: padding,
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: tt.labelMedium?.copyWith(
                color: tm.mutedFg,
                fontWeight: FontWeight.w600,
                letterSpacing: 0,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}
