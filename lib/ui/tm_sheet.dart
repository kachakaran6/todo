import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_tokens.dart';

/// Shows a modal bottom sheet above the bottom navigation bar (`useRootNavigator: true`)
/// with a single drag handle from [BottomSheetThemeData].
Future<T?> showTmSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: isScrollControlled,
    showDragHandle: true,
    backgroundColor: context.tm.popover,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppTokens.rXl)),
    ),
    builder: (ctx) {
      final bottomInset = MediaQuery.viewInsetsOf(ctx).bottom;
      return SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(bottom: bottomInset),
          child: builder(ctx),
        ),
      );
    },
  );
}
