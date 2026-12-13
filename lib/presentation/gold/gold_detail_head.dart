import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/money/fx.dart';
import 'package:our_money/domain/money/gold_quantity.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/gold/gold_labels.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The head of S52, the detail of a gold account or a private gold fund
/// (Story 16.2): the quantity large, "≈ value", the line with the other
/// units ("= 1,25 lượng = 46,88 g") and the read-only `price-freshness`: the
/// conversion price, where it came from and when it was set. There is no
/// "Áp dụng" here (market prices come with Stories 16.3 and 16.4), and a
/// private fund never has one.
///
/// While the gold type has no usable price the quantity shows with a note
/// instead of a value. Only the gold type and the main currency are watched.
class GoldDetailHead extends ConsumerWidget {
  /// Creates the head for [quantity] of the gold account.
  const new({super.key, required this.quantity, required this.language});

  /// The balance of the account, in its gold code.
  final Money quantity;

  /// The language of the amounts.
  final AppLanguage language;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final type = ref.watch(
      goldTypesByCodeProvider.select((types) => types[quantity.currency]),
    );
    final main = ref.watch(
      currentHouseholdProvider.select((state) => state.value?.mainCurrency),
    );
    final value = main == null
        ? null
        : goldValueText(l10n, language, quantity, type, main);
    final units = goldUnitEquivalents(quantity);
    final secondary = AppTypography.bodyMd.copyWith(
      color: colors.onSurfaceVariant,
    );
    return MergeSemantics(
      child: Column(
        key: const ValueKey('account-detail-balance'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.accountDetailCurrentBalance,
            style: AppTypography.labelMd.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          MoneyText(
            quantity,
            key: const ValueKey('gold-detail-quantity'),
            language: language,
            style: AppTypography.currencyDisplay.copyWith(
              color: colors.onSurface,
            ),
          ),
          Text(
            value ?? l10n.goldDetailUnpriced,
            key: const ValueKey('gold-detail-value'),
            style: AppTypography.bodyLg.copyWith(color: colors.onSurface),
          ),
          if (units.length == 2) ...[
            const SizedBox(height: AppSpacing.space2xs),
            Text(
              l10n.goldDetailUnits(
                goldQuantityLine(units[0], language),
                goldQuantityLine(units[1], language),
              ),
              key: const ValueKey('gold-detail-units'),
              style: secondary,
            ),
          ],
          if (type != null && main != null) ...[
            const SizedBox(height: AppSpacing.spaceXs),
            _PriceFreshness(
              type: type,
              mainCurrency: main,
              language: language,
              style: secondary,
            ),
          ],
        ],
      ),
    );
  }
}

/// The conversion price of [type], where it came from and when it was set
/// (read only).
class _PriceFreshness extends StatelessWidget {
  const new({
    required this.type,
    required this.mainCurrency,
    required this.language,
    required this.style,
  });

  final GoldType type;
  final String mainCurrency;
  final AppLanguage language;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // One whole unit of the gold type, in money at the price.
    final one = Money(_tenPow(minorDigitsOf(type.code)), type.code);
    final price = switch (convertMoney(
      one,
      rate: goldRateOf(type),
      toCurrency: mainCurrency,
    )) {
      Ok(:final value) => formatMoney(value, language),
      _ => goldRateOf(type),
    };
    final source = switch (type.rateSource) {
      RateSource.manual => l10n.goldDetailPriceManual,
      RateSource.market => l10n.goldDetailPriceMarket,
    };
    final at = type.rateSourceAt?.toLocal();
    final parts = [
      l10n.goldDetailPrice(price, goldUnitSymbol(type.unit, language)),
      source,
      if (at != null)
        l10n.goldDetailPriceAt(formatDay(at.year, at.month, at.day, language)),
    ];
    return Text(
      parts.join(' · '),
      key: const ValueKey('gold-price-freshness'),
      style: style,
    );
  }
}

int _tenPow(int digits) {
  var result = 1;
  for (var i = 0; i < digits; i++) {
    result *= 10;
  }
  return result;
}
