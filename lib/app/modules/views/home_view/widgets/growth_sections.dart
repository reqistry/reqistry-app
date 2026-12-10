import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import 'package:api_scout/app/data/models/feature_models.dart';
import 'package:api_scout/app/services/fetch_api/remote_service.dart';
import 'package:api_scout/app/utils/design_system/app_colors.dart';
import 'package:api_scout/app/utils/design_system/app_spacing.dart';
import 'package:api_scout/app/utils/design_system/app_text_styles.dart';
import 'package:api_scout/config/app_routes.dart';
import 'package:api_scout/l10n/app_localizations.dart';
import 'package:api_scout/shared/widgets/app_empty_state.dart';
import 'package:api_scout/shared/widgets/app_error_state.dart';
import 'package:api_scout/shared/widgets/app_loading.dart';
import 'package:api_scout/shared/widgets/ui/section_header_link.dart';

/// Live catalog snapshot strip (published / last-probe-passed counts).
class CatalogStatsSection extends StatelessWidget {
  const CatalogStatsSection({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final c = AppColors.of(Theme.of(context).brightness);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.catalogStatsTitle,
            style: AppTextStyles.labelSmUpper.copyWith(color: c.onSurface),
          ),
          const SizedBox(height: AppSpacing.s8),
          FutureBuilder<CatalogStats>(
            future: RemoteService.getCatalogStats(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const AppLoading(compact: true);
              }
              if (snapshot.hasError || snapshot.data == null) {
                return const SizedBox.shrink();
              }
              final s = snapshot.data!;
              final alivePct = s.publishedApis == 0
                  ? 0
                  : (s.aliveApis * 100 / s.publishedApis).round();
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.s12),
                decoration: BoxDecoration(
                  color: c.surface,
                  border: Border.all(color: c.outlineVariant),
                ),
                child: Text(
                  '${l10n.catalogStatsLine(s.publishedApis, s.aliveApis)} · $alivePct%',
                  style: AppTextStyles.withTabular(AppTextStyles.bodyMd),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Authenticated 7-day alerts for saved/project/watched APIs.
class AlertsSection extends StatefulWidget {
  final int refreshTick;

  const AlertsSection({super.key, required this.refreshTick});

  @override
  State<AlertsSection> createState() => _AlertsSectionState();
}

class _AlertsSectionState extends State<AlertsSection> {
  late Future<List<UserAlert>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(covariant AlertsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshTick != widget.refreshTick) {
      _future = _load();
    }
  }

  Future<List<UserAlert>> _load() => RemoteService.getAlerts();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeaderLink(title: l10n.alertsTitle, onTap: () {}),
        const SizedBox(height: AppSpacing.s12),
        FutureBuilder<List<UserAlert>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const AppLoading(compact: true);
            }
            if (snapshot.hasError) {
              return AppErrorState(
                title: l10n.stateSomethingWentWrong,
                message: snapshot.error.toString(),
                compact: true,
              );
            }
            final alerts = snapshot.data ?? const <UserAlert>[];
            if (alerts.isEmpty) {
              return AppEmptyState(
                title: l10n.alertsEmpty,
                icon: PhosphorIconsRegular.bell,
                compact: true,
              );
            }
            final c = AppColors.of(Theme.of(context).brightness);
            String reasonLabel(String r) => switch (r) {
                  'saved' => l10n.alertsReasonSaved,
                  'project' => l10n.alertsReasonProject,
                  _ => l10n.alertsReasonWatch,
                };
            return Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: AppSpacing.s16),
              child: Column(
                children: [
                  for (final a in alerts.take(5))
                    GestureDetector(
                      onTap: () {
                        final slug = a.apiSlug;
                        if (slug != null && slug.isNotEmpty) {
                          context.push(AppRoutes.apiDetailPath(slug));
                        }
                      },
                      child: Container(
                        margin:
                            const EdgeInsets.only(bottom: AppSpacing.s8),
                        padding: const EdgeInsets.all(AppSpacing.s12),
                        decoration: BoxDecoration(
                          color: c.surface,
                          border: Border.all(color: c.outlineVariant),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              PhosphorIconsRegular.bellSimple,
                              size: 18,
                              color: c.onSurfaceVariant,
                            ),
                            const SizedBox(width: AppSpacing.s12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    a.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextStyles.bodyMd,
                                  ),
                                  Text(
                                    reasonLabel(a.reason),
                                    style: AppTextStyles.bodySm.copyWith(
                                      color: c.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}
