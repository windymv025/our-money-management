import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/announcements/announcement_banner.dart';
import 'package:our_money/presentation/proposals/proposal_banner.dart';
import 'package:our_money/presentation/sync/pending_sync_pill.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Minimum height of [SyncReviewRow] (a touch target).
const double syncReviewRowMinHeight = 48;

/// What the app has to tell, on top of the book, where it opens (Story
/// 24.15); each only while there is something, so usually nothing:
///
/// - "N thay đổi chờ đồng bộ" for this household ([PendingSyncPill]), hidden
///   while the warning band says it instead ([staleSyncWarningProvider]);
/// - "N thay đổi cần xem lại" ([SyncReviewRow], Story 3.12);
/// - the proposals of AI waiting ([ProposalBanner], Story 14.4);
/// - the announcement of OurMoney ([AnnouncementBanner], Story 12.9).
class BookNotices extends ConsumerWidget {
  /// Creates the notices of household [householdId].
  const new({super.key, required this.householdId});

  /// The household shown.
  final String householdId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final pending = ref.watch(
      pendingChangesProvider.select(
        (changes) => changes.value?.of(householdId) ?? 0,
      ),
    );
    final warned = ref.watch(
      staleSyncWarningProvider.select((warning) => warning != null),
    );
    final toReview = ref.watch(
      syncReviewProvider.select((review) => review.count),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (pending > 0 && !warned)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.spaceSm),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: PendingSyncPill(l10n.homePendingSyncCount(pending)),
            ),
          ),
        if (toReview > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.spaceSm),
            child: SyncReviewRow(count: toReview),
          ),
        const ProposalBanner(),
        const AnnouncementBanner(),
      ],
    );
  }
}

/// The row "N thay đổi cần xem lại" (Story 3.12): the `error_outline`
/// icon in `error`, the count, and an arrow; a tap opens the review screen
/// ([AppRoutes.syncReview]).
class SyncReviewRow extends StatelessWidget {
  /// Creates the row of [count] changes.
  const new({super.key, required this.count});

  /// How many changes need a look.
  final int count;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    const radius = BorderRadius.all(Radius.circular(AppRadius.md));
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: const ValueKey('book-sync-review'),
            borderRadius: radius,
            onTap: () => unawaited(context.push<void>(AppRoutes.syncReview)),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: syncReviewRowMinHeight,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.spaceSm,
                  vertical: AppSpacing.spaceXs,
                ),
                child: Row(
                  children: [
                    Icon(Symbols.error_rounded, color: colors.error),
                    const SizedBox(width: AppSpacing.spaceSm),
                    Expanded(
                      child: Text(
                        l10n.syncReviewCount(count),
                        style: AppTypography.labelLg.copyWith(
                          color: colors.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.spaceSm),
                    ExcludeSemantics(
                      child: Icon(
                        Symbols.chevron_right_rounded,
                        color: colors.onSurfaceVariant,
                      ),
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
