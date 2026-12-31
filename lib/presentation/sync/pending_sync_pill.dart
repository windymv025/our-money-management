import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Size of the sync icon in the pending pill (DESIGN `pending-pill`
/// `iconSize`).
const double pendingPillIconSize = 12;

/// DESIGN `pending-pill`: a `sync` icon and [label] (`label-sm`,
/// `on-pending-container`) in a `pending-container` pill, as wide as its
/// content. Screen readers read it as one node labelled [label].
///
/// The sync status of the sidebar foot ("N thay đổi chờ đồng bộ") and of
/// the top of the book ("N Giao dịch chờ đồng bộ"); each place shows it only
/// while the count is above 0, and never says "all up to date"
/// (UX-DR384).
class PendingSyncPill extends StatelessWidget {
  /// Creates the pill showing [label].
  const new(this.label, {super.key});

  /// The text, such as "2 thay đổi chờ đồng bộ".
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Semantics(
      container: true,
      label: label,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.pendingContainer,
          borderRadius: const BorderRadius.all(Radius.circular(AppRadius.full)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            vertical: AppSpacing.space2xs,
            horizontal: AppSpacing.spaceSm,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Symbols.sync_rounded,
                size: pendingPillIconSize,
                color: colors.pending,
              ),
              const SizedBox(width: AppSpacing.spaceXs),
              Flexible(
                child: Text(
                  label,
                  style: AppTypography.labelSm.copyWith(
                    color: colors.onPendingContainer,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
