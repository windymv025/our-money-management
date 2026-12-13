import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/accounts/account_layout.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/account_card.dart';
import 'package:our_money/presentation/accounts/private_fund_badge.dart';
import 'package:our_money/presentation/common/money_speech.dart';
import 'package:our_money/presentation/gold/gold_labels.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';

/// DESIGN `gold-account-row` (Story 16.2): an [AccountCard] for an account
/// that counts gold. Under the name it has the gold type (a private fund also
/// has the [PrivateFundBadge]); at the end the quantity with its unit
/// ("12,50 chỉ") and, under it, the approximate value ("≈ 106.500.000 ₫")
/// at the price of the gold type today. While the gold type has no usable
/// price the quantity shows alone.
///
/// Screen readers hear the name, the gold type, the quantity with its unit
/// and the value. The row watches only its own gold type and the main
/// currency, never the ledger.
class GoldAccountRow extends ConsumerWidget {
  /// Creates the row of [entry].
  const new({
    super.key,
    required this.entry,
    required this.language,
    this.onTap,
    this.action,
  });

  /// The account and its balance in gold.
  final AccountEntry entry;

  /// The language of the amounts.
  final AppLanguage language;

  /// What a tap does, or `null`.
  final VoidCallback? onTap;

  /// A button under the content, or `null`.
  final Widget? action;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final account = entry.account;
    final type = ref.watch(
      goldTypesByCodeProvider.select((types) => types[account.currency]),
    );
    final main = ref.watch(
      currentHouseholdProvider.select((state) => state.value?.mainCurrency),
    );
    final value = main == null
        ? null
        : goldValueText(l10n, language, entry.balance, type, main);
    final spokenValue = main == null
        ? null
        : goldValueOf(entry.balance, type, main);
    final quantity = formatMoney(entry.balance, language);
    final typeName = type?.label ?? l10n.accountTypeGold;
    final spokenQuantity = spokenGoldQuantity(l10n, language, entry.balance);
    final spokenBase = spokenValue == null
        ? l10n.goldRowSpoken(account.name, typeName, spokenQuantity)
        : l10n.goldRowSpokenValue(
            account.name,
            typeName,
            spokenQuantity,
            spokenMoney(l10n, language, spokenValue),
          );
    final spoken = showsPrivateFundBadge(account)
        ? '$spokenBase, ${privateFundOwnerLabel(l10n, account)}'
        : spokenBase;
    return AccountCard(
      entry: entry,
      language: language,
      onTap: onTap,
      action: action,
      typeLine: typeName,
      semanticsLabel: spoken,
      balanceBuilder: (context, rowWidth) => boundedAmount(
        rowWidth,
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              quantity,
              key: ValueKey('gold-quantity-${account.id}'),
              textAlign: TextAlign.end,
              style: AppTypography.currencyBody.copyWith(
                color: colors.onSurface,
              ),
            ),
            if (value != null)
              Text(
                value,
                key: ValueKey('gold-value-${account.id}'),
                textAlign: TextAlign.end,
                style: AppTypography.bodySm.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
