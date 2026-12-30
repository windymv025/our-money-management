import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Size of the lock icon of a [PrivateFundBadge].
const double privateFundBadgeIconSize = 12;

/// Whether [account] shows the [PrivateFundBadge]: a private fund, which
/// only its owner ever has in their ledger (Story 6.1).
bool showsPrivateFundBadge(Account account) =>
    account.visibility is PrivateVisibility;

/// The screen reader label of a private fund's row for its owner: "`tên
/// Quỹ`, Tài khoản riêng, chỉ bạn thấy".
String privateFundOwnerLabel(AppLocalizations l10n, Account account) =>
    l10n.privateFundOwnerLabel(account.name);

/// DESIGN `private-fund-badge`, the variant of the fund's owner: a lock
/// and "Tài khoản riêng" (`label-sm`, `on-surface-variant`) in a neutral
/// `surface-container-high` pill, as wide as its content. Not tappable; it
/// replaces the type line of a private fund (S24, Home › Số dư, S29, S11,
/// S26, S28).
///
/// The lock is decoration. The badge reads "Tài khoản riêng"; a row that shows
/// it gives screen readers [privateFundOwnerLabel] instead.
class PrivateFundBadge extends StatelessWidget {
  /// Creates the badge.
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final label = AppLocalizations.of(context).privateFundBadge;
    return Semantics(
      container: true,
      label: label,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainerHigh,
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
                Symbols.lock_rounded,
                size: privateFundBadgeIconSize,
                color: colors.onSurfaceVariant,
              ),
              const SizedBox(width: AppSpacing.spaceXs),
              Flexible(
                child: Text(
                  label,
                  style: AppTypography.labelSm.copyWith(
                    color: colors.onSurfaceVariant,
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
