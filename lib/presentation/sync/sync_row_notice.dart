import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/reports/book_days.dart';
import 'package:our_money/domain/sync/sync_issues.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/field_error.dart';
import 'package:our_money/presentation/sync/sync_reason_text.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Width of the `error` edge on the left of a row whose change could not
/// sync.
const double syncRejectedEdgeWidth = 4;

/// Size of the `history` icon of [SyncRowNotice].
const double syncRowNoticeIconSize = 16;

/// What a row says about the sync of its transaction (Story 3.12).
@immutable
final class SyncRowState {
  /// Creates the state.
  const new({this.lost = false, this.rejected = false, this.reason});

  /// Nothing to say.
  static const SyncRowState none = SyncRowState();

  /// The user's edit was not kept ("Bản sửa của bạn không được giữ — xem
  /// Lịch sử sửa").
  final bool lost;

  /// A change of the row could not sync, for [reason].
  final bool rejected;

  /// Why, when [rejected]; `null` while not known.
  final RejectReason? reason;

  /// Whether the row says anything.
  bool get any => lost || rejected;

  /// What the row says, as text (also for screen readers), or `null`.
  String? text(AppLocalizations l10n) {
    if (rejected) return syncReasonTitle(l10n, reason);
    if (lost) return l10n.syncLostEdit;
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is SyncRowState &&
      other.lost == lost &&
      other.rejected == rejected &&
      other.reason == reason;

  @override
  int get hashCode => Object.hash(lost, rejected, reason);
}

/// What the row of [entry] says in [review]: refused when the transaction
/// or the fee of its transfer is in [SyncReview.rejectedIds], otherwise
/// not kept when one of them is in [SyncReview.lostIds].
SyncRowState syncRowStateOf(SyncReview review, BookEntry entry) {
  final ids = [entry.transaction.id, ?entry.fee?.id];
  for (final id in ids) {
    if (review.rejectedIds.containsKey(id)) {
      return SyncRowState(rejected: true, reason: review.rejectedIds[id]);
    }
  }
  return ids.any(review.lostIds.contains)
      ? const SyncRowState(lost: true)
      : SyncRowState.none;
}

/// The line a row shows under its meta line about [state]: for a refused
/// change the `field-error` with the title of its reason; for an edit not
/// kept the `history` icon and "Bản sửa của bạn không được giữ — xem Lịch
/// sử sửa" (`body-sm`, `on-surface-variant`). Nothing otherwise.
class SyncRowNotice extends StatelessWidget {
  /// Creates the line of [state].
  const new({super.key, required this.state});

  /// What to say.
  final SyncRowState state;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    if (state.rejected) {
      return FieldError(
        key: const ValueKey('sync-row-rejected'),
        message: syncReasonTitle(l10n, state.reason),
      );
    }
    if (!state.lost) return const SizedBox.shrink();
    return Row(
      key: const ValueKey('sync-row-lost'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(
            Symbols.history_rounded,
            size: syncRowNoticeIconSize,
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(width: AppSpacing.spaceXs),
        Expanded(
          child: Text(
            l10n.syncLostEdit,
            style: AppTypography.bodySm.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}
