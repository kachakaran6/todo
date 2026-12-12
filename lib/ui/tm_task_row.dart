import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/constants/app_constants.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_tokens.dart';

class TmTaskRow extends StatelessWidget {
  const TmTaskRow({
    super.key,
    required this.title,
    required this.isCompleted,
    required this.onToggle,
    this.onTap,
    this.onLongPress,
    this.dueLabel,
    this.isOverdue = false,
    this.projectLabel,
    this.projectColor,
    this.priorityLabel,
    this.priorityColor,
    this.subtaskSummary,
    this.assigneeLabel,
    this.density = TaskDensity.comfortable,
    this.selected = false,
    this.trailing,
  });

  final String title;
  final bool isCompleted;
  final VoidCallback onToggle;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final String? dueLabel;
  final bool isOverdue;
  final String? projectLabel;
  final Color? projectColor;
  final String? priorityLabel;
  final Color? priorityColor;
  final String? subtaskSummary;
  final String? assigneeLabel;
  final TaskDensity density;
  final bool selected;
  final Widget? trailing;

  double get _minHeight => switch (density) {
        TaskDensity.compact => AppTokens.rowCompact,
        TaskDensity.comfortable => AppTokens.rowComfortable,
        TaskDensity.spacious => AppTokens.rowSpacious,
      };

  @override
  Widget build(BuildContext context) {
    final tm = context.tm;
    final cs = context.cs;
    final tt = context.tt;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    final hasMeta = dueLabel != null ||
        projectLabel != null ||
        priorityLabel != null ||
        subtaskSummary != null ||
        (assigneeLabel != null && assigneeLabel!.isNotEmpty);

    final semanticParts = <String>[
      title,
      if (dueLabel != null) 'due $dueLabel',
      if (priorityLabel != null) '$priorityLabel priority',
      if (projectLabel != null) 'in $projectLabel',
      if (assigneeLabel != null && assigneeLabel!.isNotEmpty)
        'assigned to $assigneeLabel',
      isCompleted ? 'completed' : 'not completed',
    ];

    return Semantics(
      label: semanticParts.join(', '),
      child: Material(
        color: selected ? cs.primary.withValues(alpha: 0.08) : tm.card,
        borderRadius: BorderRadius.circular(AppTokens.rCard),
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          borderRadius: BorderRadius.circular(AppTokens.rCard),
          child: Container(
            constraints: BoxConstraints(minHeight: _minHeight),
            padding: const EdgeInsets.symmetric(
              horizontal: AppTokens.s2,
              vertical: AppTokens.s2,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppTokens.rCard),
              border: Border.all(
                color: selected ? cs.primary : tm.border,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // 48x48dp accessible hit target with 24dp visual circle
                Semantics(
                  button: true,
                  checked: isCompleted,
                  label: isCompleted ? 'Mark incomplete' : 'Mark complete',
                  child: InkWell(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      onToggle();
                    },
                    borderRadius: BorderRadius.circular(AppTokens.rPill),
                    child: SizedBox(
                      width: AppTokens.minTouch,
                      height: AppTokens.minTouch,
                      child: Center(
                        child: AnimatedContainer(
                          duration: reduceMotion ? Duration.zero : AppTokens.fast,
                          curve: AppTokens.ease,
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isCompleted
                                ? tm.success
                                : cs.surface.withValues(alpha: 0),
                            border: Border.all(
                              color: isCompleted
                                  ? tm.success
                                  : (priorityColor ?? tm.mutedFg),
                              width: 1.75,
                            ),
                          ),
                          child: isCompleted
                              ? Icon(
                                  Icons.check_rounded,
                                  size: 15,
                                  color: cs.onPrimary,
                                )
                              : null,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppTokens.s1),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AnimatedDefaultTextStyle(
                        duration: reduceMotion ? Duration.zero : AppTokens.fast,
                        style: (tt.titleMedium ?? const TextStyle()).copyWith(
                          color: isCompleted ? tm.mutedFg : tm.foreground,
                          decoration: isCompleted
                              ? TextDecoration.lineThrough
                              : TextDecoration.none,
                          decorationColor: tm.mutedFg,
                        ),
                        child: Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          softWrap: true,
                        ),
                      ),
                      if (hasMeta) ...[
                        const SizedBox(height: AppTokens.s1),
                        Wrap(
                          spacing: AppTokens.s2,
                          runSpacing: AppTokens.s1,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (dueLabel != null)
                              _MetaPill(
                                icon: Icons.calendar_today_rounded,
                                label: dueLabel!,
                                color: isOverdue ? tm.destructive : tm.mutedFg,
                              ),
                            if (priorityLabel != null)
                              _MetaPill(
                                icon: Icons.flag_rounded,
                                label: priorityLabel!,
                                color: priorityColor ?? tm.mutedFg,
                              ),
                            if (projectLabel != null)
                              _MetaPill(
                                dotColor: projectColor ?? tm.mutedFg,
                                label: projectLabel!,
                                color: tm.mutedFg,
                              ),
                            if (subtaskSummary != null)
                              _MetaPill(
                                icon: Icons.checklist_rounded,
                                label: subtaskSummary!,
                                color: tm.mutedFg,
                              ),
                            if (assigneeLabel != null &&
                                assigneeLabel!.isNotEmpty)
                              _MetaPill(
                                icon: Icons.person_outline_rounded,
                                label: assigneeLabel!,
                                color: tm.mutedFg,
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({
    this.icon,
    this.dotColor,
    required this.label,
    required this.color,
  });

  final IconData? icon;
  final Color? dotColor;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (dotColor != null) ...[
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 4),
        ] else if (icon != null) ...[
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
        ],
        Text(
          label,
          style: tt.bodySmall?.copyWith(
            color: color,
            fontWeight: FontWeight.w500,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
