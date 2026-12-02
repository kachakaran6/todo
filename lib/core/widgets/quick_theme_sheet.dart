import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../constants/app_constants.dart';
import '../theme/app_tokens.dart';
import '../theme/app_theme.dart';
import '../theme/font_tokens.dart';
import '../../features/settings/application/preferences_provider.dart';

/// Shows a quick 1-tap Theme Mode, Accent Color, & Font Style picker sheet.
void showQuickThemeSheet(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => const QuickThemeSheet(),
  );
}

class QuickThemeSheet extends ConsumerWidget {
  const QuickThemeSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(preferencesNotifierProvider);
    final notifier = ref.read(preferencesNotifierProvider.notifier);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      padding: EdgeInsets.fromLTRB(
        AppConstants.space5,
        AppConstants.space3,
        AppConstants.space5,
        MediaQuery.of(context).padding.bottom + AppConstants.space5,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Drag handle
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: colorScheme.onSurfaceVariant.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: AppConstants.space4),

          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.palette_rounded,
                      size: 20,
                      color: colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: AppConstants.space3),
                  Text(
                    'Theme & Appearance',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              IconButton(
                icon: const Icon(Icons.settings_outlined),
                tooltip: 'All Settings',
                onPressed: () {
                  Navigator.pop(context);
                  context.push('/settings');
                },
              ),
            ],
          ),
          const SizedBox(height: AppConstants.space4),

          // ── Theme Mode Switch Toggle (Dark Mode) ─────────────────────────
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: Icon(
              prefs.themeMode == ThemeMode.dark
                  ? Icons.dark_mode_rounded
                  : Icons.light_mode_rounded,
              color: colorScheme.primary,
            ),
            title: const Text('Dark Mode'),
            subtitle: Text(
              prefs.themeMode == ThemeMode.dark ? 'Dark theme active' : 'Light theme active',
            ),
            value: prefs.themeMode == ThemeMode.dark,
            onChanged: (isDark) {
              notifier.setThemeMode(isDark ? ThemeMode.dark : ThemeMode.light);
            },
          ),
          const SizedBox(height: AppConstants.space4),

          // ── Accent Color Swatches ─────────────────────────────────────────
          Text(
            'ACCENT COLOR',
            style: theme.textTheme.labelSmall?.copyWith(
              color: colorScheme.primary,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: AppConstants.space3),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: AppAccent.values.map((accent) {
              final isSelected = prefs.accentTheme == accent;
              final swatch = accent.swatch(dark: context.tm.isDark);
              final onSwatch = context.tm.isDark
                  ? AppTokens.accents[accent]!.$2.onPrimary
                  : AppTokens.accents[accent]!.$1.onPrimary;

              return GestureDetector(
                onTap: () {
                  notifier.setAccentTheme(accent);
                },
                child: AnimatedContainer(
                  duration: AppTokens.fast,
                  width: 48,
                  height: 48,
                  alignment: Alignment.center,
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: swatch,
                      border: Border.all(
                        color: isSelected
                            ? context.tm.foreground
                            : context.tm.border,
                        width: isSelected ? 2.5 : 1,
                      ),
                    ),
                    child: isSelected
                        ? Icon(Icons.check_rounded, size: 20, color: onSwatch)
                        : null,
                  ),
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: AppConstants.space4),


          // ── Font Style Selector (PRD Requirement 9) ──────────────────────
          Text(
            'FONT STYLE',
            style: theme.textTheme.labelSmall?.copyWith(
              color: colorScheme.primary,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: AppConstants.space2),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: AppFontStyle.values.map((font) {
                final isSelected = prefs.fontStyle == font;
                return Padding(
                  padding: const EdgeInsets.only(right: AppConstants.space2),
                  child: InkWell(
                    onTap: () => notifier.setFontStyle(font),
                    borderRadius: BorderRadius.circular(AppConstants.radiusMD),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppConstants.space3,
                        vertical: AppConstants.space2,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? colorScheme.primaryContainer
                            : colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(AppConstants.radiusMD),
                        border: Border.all(
                          color: isSelected
                              ? colorScheme.primary
                              : Colors.transparent,
                          width: 2,
                        ),
                      ),
                      child: Row(
                        children: [
                          Text(
                            font.displayName,
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                              color: isSelected
                                  ? colorScheme.primary
                                  : colorScheme.onSurface,
                            ),
                          ),
                          if (isSelected) ...[
                            const SizedBox(width: AppConstants.space1),
                            Icon(
                              Icons.check_rounded,
                              size: 14,
                              color: colorScheme.primary,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemeModeCard extends StatelessWidget {
  const _ThemeModeCard({
    required this.mode,
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  final ThemeMode mode;
  final String label;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppConstants.radiusMD),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(
            vertical: AppConstants.space3,
            horizontal: AppConstants.space2,
          ),
          decoration: BoxDecoration(
            color: isSelected
                ? colorScheme.primaryContainer
                : colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(AppConstants.radiusMD),
            border: Border.all(
              color: isSelected ? colorScheme.primary : Colors.transparent,
              width: 2,
            ),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                color: isSelected
                    ? colorScheme.primary
                    : colorScheme.onSurfaceVariant,
                size: 24,
              ),
              const SizedBox(height: AppConstants.space1),
              Text(
                label,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                      color: isSelected
                          ? colorScheme.primary
                          : colorScheme.onSurfaceVariant,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
