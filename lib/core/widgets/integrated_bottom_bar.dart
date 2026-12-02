import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';

class NavTabItem {
  final IconData selectedIcon;
  final IconData unselectedIcon;
  final String label;
  final int? branchIndex;
  final Widget? badge;

  const NavTabItem({
    required this.selectedIcon,
    required this.unselectedIcon,
    required this.label,
    this.branchIndex,
    this.badge,
  });
}

/// Flat Wrapup-styled bottom navigation bar (card surface + 1px top border,
/// 4 destinations + 48dp center Add button, no gradient or blur).
class IntegratedBottomBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final VoidCallback onQuickAddTap;
  final List<NavTabItem>? tabs;

  const IntegratedBottomBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.onQuickAddTap,
    this.tabs,
  });

  static const List<NavTabItem> _defaultTabs = [
    NavTabItem(
      selectedIcon: Icons.inbox_rounded,
      unselectedIcon: Icons.inbox_outlined,
      label: 'Inbox',
      branchIndex: 0,
    ),
    NavTabItem(
      selectedIcon: Icons.grid_view_rounded,
      unselectedIcon: Icons.grid_view_outlined,
      label: 'Priorities',
      branchIndex: 2,
    ),
    NavTabItem(
      selectedIcon: Icons.add_rounded,
      unselectedIcon: Icons.add_rounded,
      label: 'Add task',
      branchIndex: null,
    ),
    NavTabItem(
      selectedIcon: Icons.timer_rounded,
      unselectedIcon: Icons.timer_outlined,
      label: 'Focus',
      branchIndex: 1,
    ),
    NavTabItem(
      selectedIcon: Icons.folder_rounded,
      unselectedIcon: Icons.folder_open_outlined,
      label: 'Projects',
      branchIndex: 3,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final tm = context.tm;
    final cs = context.cs;
    final tt = context.tt;
    final activeTabs = tabs ?? _defaultTabs;
    final bottomPadding = MediaQuery.paddingOf(context).bottom;

    return Container(
      height: AppTokens.bottomBarHeight + bottomPadding,
      padding: EdgeInsets.only(bottom: bottomPadding),
      decoration: BoxDecoration(
        color: tm.card,
        border: Border(
          top: BorderSide(color: tm.border, width: 1),
        ),
      ),
      child: Row(
        children: List.generate(activeTabs.length, (index) {
          final tab = activeTabs[index];

          if (tab.branchIndex == null || index == 2) {
            return Expanded(
              child: Center(
                child: Semantics(
                  button: true,
                  label: 'Add task',
                  child: Material(
                    color: cs.primary,
                    shape: const CircleBorder(),
                    child: InkWell(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        onQuickAddTap();
                      },
                      customBorder: const CircleBorder(),
                      child: Container(
                        width: AppTokens.minTouch,
                        height: AppTokens.minTouch,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: AppTokens.shadowMd(tm.isDark),
                        ),
                        child: Icon(
                          Icons.add_rounded,
                          color: cs.onPrimary,
                          size: 26,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          }

          final isSelected = tab.branchIndex == currentIndex;
          final color = isSelected ? cs.primary : tm.mutedFg;

          return Expanded(
            child: Semantics(
              button: true,
              selected: isSelected,
              label: tab.label,
              child: InkWell(
                onTap: () {
                  HapticFeedback.lightImpact();
                  onTap(tab.branchIndex!);
                },
                child: SizedBox(
                  height: AppTokens.bottomBarHeight,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        isSelected ? tab.selectedIcon : tab.unselectedIcon,
                        color: color,
                        size: 22,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        tab.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tt.labelMedium?.copyWith(
                          color: color,
                          fontSize: 11,
                          fontWeight:
                              isSelected ? FontWeight.w600 : FontWeight.w500,
                          letterSpacing: 0,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}
