import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_tokens.dart';

void showTmSnack(
  BuildContext context,
  String message, {
  String? actionLabel,
  VoidCallback? onAction,
  Duration duration = const Duration(seconds: 5),
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;

  final tm = context.tm;
  final cs = context.cs;
  final tt = context.tt;

  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      duration: duration,
      behavior: SnackBarBehavior.floating,
      backgroundColor: tm.foreground,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTokens.rControl),
      ),
      content: Text(
        message,
        style: tt.bodyMedium?.copyWith(color: tm.background),
      ),
      action: actionLabel != null && onAction != null
          ? SnackBarAction(
              label: actionLabel,
              textColor: cs.primary,
              onPressed: onAction,
            )
          : null,
    ),
  );
}
