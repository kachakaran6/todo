import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_tokens.dart';

@immutable
class TmSegmentItem<T> {
  const TmSegmentItem({
    required this.value,
    required this.label,
    this.count,
    this.dotColor,
  });

  final T value;
  final String label;
  final int? count;
  final Color? dotColor;
}

class TmSegmented<T> extends StatelessWidget {
  const TmSegmented({
    super.key,
    required this.items,
    required this.selected,
    required this.onChanged,
    this.scrollable = true,
  });

  final List<TmSegmentItem<T>> items;
  final T selected;
  final ValueChanged<T> onChanged;
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final tm = context.tm;
    final cs = context.cs;
    final tt = context.tt;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final useScrollable = scrollable ||
        MediaQuery.textScalerOf(context).scale(1.0) > 1.3 ||
        MediaQuery.sizeOf(context).width < 360;

    Widget buildItem(TmSegmentItem<T> item) {
      final isSelected = item.value == selected;
      return InkWell(
        onTap: () => onChanged(item.value),
        borderRadius: BorderRadius.circular(AppTokens.rControl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTokens.minTouch),
          child: Center(
            widthFactor: useScrollable ? 1 : null,
            child: AnimatedContainer(
              duration: reduceMotion ? Duration.zero : AppTokens.fast,
              curve: AppTokens.ease,
              padding: const EdgeInsets.symmetric(
                horizontal: AppTokens.s3,
                vertical: AppTokens.s2,
              ),
              decoration: BoxDecoration(
                color: isSelected ? tm.card : cs.surface.withValues(alpha: 0),
                borderRadius: BorderRadius.circular(AppTokens.rControl),
                border: Border.all(
                  color: isSelected ? tm.border : cs.surface.withValues(alpha: 0),
                ),
                boxShadow: isSelected ? AppTokens.shadowSm(tm.isDark) : null,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (item.dotColor != null) ...[
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: item.dotColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: AppTokens.s2),
                  ],
                  if (useScrollable)
                    Text(
                      item.label,
                      maxLines: 1,
                      softWrap: false,
                      style: tt.labelLarge?.copyWith(
                        color: isSelected ? cs.primary : tm.mutedFg,
                      ),
                    )
                  else
                    Flexible(
                      child: Text(
                        item.label,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: tt.labelLarge?.copyWith(
                          color: isSelected ? cs.primary : tm.mutedFg,
                        ),
                      ),
                    ),
                  if (item.count != null) ...[
                    const SizedBox(width: AppTokens.s1),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? cs.primary.withValues(alpha: 0.14)
                            : tm.muted,
                        borderRadius: BorderRadius.circular(AppTokens.rPill),
                      ),
                      child: Text(
                        '${item.count}',
                        style: tt.bodySmall?.copyWith(
                          color: isSelected ? cs.primary : tm.mutedFg,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(AppTokens.s1),
      decoration: BoxDecoration(
        color: tm.secondary,
        borderRadius: BorderRadius.circular(AppTokens.rCard),
      ),
      child: useScrollable
          ? ShaderMask(
              shaderCallback: (bounds) => const LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [Colors.white, Colors.white, Colors.transparent],
                stops: [0.0, 0.92, 1.0],
              ).createShader(bounds),
              blendMode: BlendMode.dstIn,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(right: AppTokens.s3),
                child: Row(
                  children: [
                    for (var i = 0; i < items.length; i++) ...[
                      buildItem(items[i]),
                      if (i < items.length - 1) const SizedBox(width: AppTokens.s1),
                    ],
                  ],
                ),
              ),
            )
          : Row(
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  Expanded(child: buildItem(items[i])),
                  if (i < items.length - 1) const SizedBox(width: AppTokens.s1),
                ],
              ],
            ),
    );
  }
}
