import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/ecosystem_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../ui/ui.dart';
import '../../application/preferences_provider.dart';
import '../../data/samyukt_registry_service.dart';
import '../../domain/samyukt_app.dart';

class OurAppsScreen extends ConsumerStatefulWidget {
  const OurAppsScreen({super.key});

  @override
  ConsumerState<OurAppsScreen> createState() => _OurAppsScreenState();
}

class _OurAppsScreenState extends ConsumerState<OurAppsScreen> {
  late Future<SamyuktRegistryResult> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final prefs = ref.read(sharedPreferencesProvider);
    _future = SamyuktRegistryService(prefs).fetchApps();
  }

  void _retry() {
    setState(_load);
  }

  @override
  Widget build(BuildContext context) {
    final tm = context.tm;
    final cs = context.cs;
    final tt = context.tt;

    return Scaffold(
      appBar: AppBar(title: const Text('Our apps')),
      body: FutureBuilder<SamyuktRegistryResult>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const TmSkeletonList(count: 4);
          }
          if (snapshot.hasError) {
            return TmErrorState(
              message: 'Couldn\'t load Samyukt apps. Check your connection.',
              onRetry: _retry,
            );
          }

          final result = snapshot.data;
          if (result == null || result.apps.isEmpty) {
            return const TmEmptyState(
              icon: Icons.apps_rounded,
              title: 'No apps available right now',
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(AppTokens.s4),
            itemCount: result.apps.length,
            separatorBuilder: (_, _) => const SizedBox(height: AppTokens.s3),
            itemBuilder: (context, index) {
              final app = result.apps[index];
              return TmCard(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppTokens.rControl),
                      child: SizedBox(
                        width: 48,
                        height: 48,
                        child: app.iconUrl != null
                            ? Image.network(
                                app.iconUrl!,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => ColoredBox(
                                  color: tm.muted,
                                  child: Icon(Icons.apps_rounded,
                                      color: tm.mutedFg),
                                ),
                              )
                            : ColoredBox(
                                color: tm.muted,
                                child:
                                    Icon(Icons.apps_rounded, color: tm.mutedFg),
                              ),
                      ),
                    ),
                    const SizedBox(width: AppTokens.s3),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  app.name,
                                  style: tt.titleMedium,
                                ),
                              ),
                              const SizedBox(width: AppTokens.s2),
                              TmBadge(
                                label: app.status.label,
                                color: app.status.isLive
                                    ? tm.success.withValues(alpha: 0.14)
                                    : tm.muted,
                                foregroundColor:
                                    app.status.isLive ? tm.success : tm.mutedFg,
                              ),
                            ],
                          ),
                          if (app.description.isNotEmpty) ...[
                            const SizedBox(height: AppTokens.s1),
                            Text(
                              app.description,
                              style: tt.bodyMedium?.copyWith(color: tm.mutedFg),
                            ),
                          ],
                          const SizedBox(height: AppTokens.s3),
                          if (app.status.isLive && app.hasValidPlayStoreUrl)
                            TmButton(
                              label: 'View app',
                              icon: Icons.open_in_new_rounded,
                              variant: TmButtonVariant.secondary,
                              onPressed: () =>
                                  EcosystemService.openUrl(app.playStoreUrl!),
                            )
                          else if (app.status == SamyuktAppStatus.comingSoon)
                            Text(
                              'Coming soon on Google Play',
                              style: tt.bodySmall?.copyWith(color: cs.primary),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
