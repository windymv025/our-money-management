import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/money/gold_quantity.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/money/market_rates.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/gold/gold_labels.dart';
import 'package:our_money/presentation/gold/price_freshness.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The head of S52, the detail of a gold account or a private gold fund
/// (Stories 16.2 and 16.4): the quantity large, "≈ value", the line with the
/// other units ("= 1,25 lượng = 46,88 g"), the `price-freshness` line (the
/// conversion price, where it came from, when, and "Có thể đã cũ" when the
/// market snapshot is stale) and, when a newer market price differs, the
/// `price-update-banner`.
///
/// "Áp dụng" is offered to the owner of a Household gold type and to the
/// owner of a private gold fund's type, never when the price is more than 72
/// hours old; everyone else sees the info only.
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
            _GoldPrice(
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

/// The price line of [type] and, under it, the banner of a newer market
/// price.
class _GoldPrice extends ConsumerWidget {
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

  Future<void> _apply(
    BuildContext context,
    WidgetRef ref,
    MarketQuote quote,
  ) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final useCases = ref.read(goldTypeUseCasesProvider);
    if (useCases == null) return;
    final price = (rate: quote.rate, at: quote.fetchedAt);
    final Result<Object?, Failure> result;
    if (type.visibility is PrivateGoldType) {
      result = await useCases.applyMarketPriceToPrivateType(type, price);
    } else {
      result = await useCases.applyMarketPrices([
        PriceSuggestion(
          code: type.code,
          isGold: true,
          currentRate: type.fxToMain,
          marketRate: quote.rate,
          fetchedAt: quote.fetchedAt,
        ),
      ], ref.read(currencyRatesRepositoryProvider));
    }
    final text = switch (result) {
      Ok() => l10n.priceBannerApplied,
      Err(:final error) => failureMessage(l10n, error),
    };
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quote = ref.watch(marketQuoteProvider(type.code));
    final now = ref.watch(appClockProvider)();
    final isOwner = ref.watch(currentUserIsOwnerProvider);
    final autoApply = ref.watch(autoApplyMarketPricesProvider).value ?? false;
    final shared = type.visibility is SharedGoldType;
    // The rate of the document, when auto-apply puts another one in force.
    final stored = shared
        ? ref.watch(
            householdGoldTypesProvider.select(
              (types) => types.value
                  ?.where((t) => t.code == type.code)
                  .firstOrNull
                  ?.fxToMain,
            ),
          )
        : null;
    final autoApplied =
        shared &&
        autoApply &&
        quote != null &&
        stored != null &&
        stored != type.fxToMain;
    final followsMarket = autoApplied || type.rateSource == RateSource.market;
    final freshness = priceFreshness(quote?.fetchedAt, now);
    final unit = goldUnitSymbol(type.unit, language);
    final showBanner =
        quote != null &&
        quote.rate != type.fxToMain &&
        freshness != PriceFreshness.expired;
    final canApply = showBanner && (isOwner || !shared);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PriceFreshnessLine(
          priceText: AppLocalizations.of(context).goldDetailPrice(
            unitPriceText(type.code, type.fxToMain, mainCurrency, language),
            unit,
          ),
          source: type.rateSource,
          at: autoApplied ? quote.fetchedAt : type.rateSourceAt,
          autoApplied: autoApplied,
          freshness: followsMarket ? freshness : null,
          textKey: const ValueKey('gold-price-freshness'),
          style: style,
        ),
        if (showBanner) ...[
          const SizedBox(height: AppSpacing.spaceSm),
          PriceUpdateBanner(
            priceText: unitPriceText(
              type.code,
              quote.rate,
              mainCurrency,
              language,
            ),
            unitText: unit,
            onApply: canApply
                ? () => unawaited(_apply(context, ref, quote))
                : null,
          ),
        ],
      ],
    );
  }
}
