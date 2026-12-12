import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/proposals/proposals_providers.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Key of the Home banner of the proposals waiting.
const ValueKey<String> proposalBannerKey = ValueKey('proposal-banner');

/// The `proposal-banner` on Home (Story 14.4, S42): "N đề xuất từ AI đang
/// chờ" below the Period card; a tap opens S42. Nothing when none wait.
class ProposalBanner extends ConsumerWidget {
  /// Creates the banner.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(pendingProposalCountProvider);
    if (count == 0) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final text = l10n.proposalBannerCount(count);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.spaceMd),
      child: Semantics(
        container: true,
        button: true,
        label: text,
        excludeSemantics: true,
        child: Material(
          key: proposalBannerKey,
          color: colors.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
            side: BorderSide(color: colors.outlineVariant),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.md),
            onTap: () => unawaited(context.push(AppRoutes.proposals)),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppSpacing.minTouchTarget,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.spaceMd,
                  vertical: AppSpacing.spaceSmMd,
                ),
                child: Row(
                  children: [
                    Icon(
                      Symbols.auto_awesome_rounded,
                      color: colors.primary,
                      size: 24,
                    ),
                    const SizedBox(width: AppSpacing.spaceSm),
                    Expanded(
                      child: Text(
                        text,
                        style: AppTypography.labelLg.copyWith(
                          color: colors.onSurface,
                        ),
                      ),
                    ),
                    Icon(
                      Symbols.chevron_right_rounded,
                      color: colors.onSurfaceVariant,
                      size: 24,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
