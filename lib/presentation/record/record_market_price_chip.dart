import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/money/market_rates.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/gold/price_freshness.dart';
import 'package:our_money/presentation/record/record_fields.dart'
    show recordTagChipIconSize;
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';

/// Key of the chip.
const ValueKey<String> recordMarketPriceChipKey = ValueKey(
  'record-market-price-chip',
);

/// DESIGN `input-chip` "Dùng giá thị trường 8.600.000 ₫" of the record form
/// (Story 16.4): shown for an income or expense in a secondary currency or in
/// gold when the market price of [currency] differs from the rate in the
/// field ([currentRate]) and the snapshot is at most 72 hours old. A tap
/// calls [onUse] with the market rate; it sets the rate of this transaction
/// only, never the household's.
class RecordMarketPriceChip extends ConsumerWidget {
  /// Creates the chip for [currency] (an ISO code or a gold code).
  const new({
    super.key,
    required this.currency,
    required this.currentRate,
    required this.onUse,
  });

  /// The currency of the transaction.
  final String currency;

  /// The rate now in the field, normalized, or `null` when it is not a rate.
  final String? currentRate;

  /// Sets the rate of the transaction to the given market rate; `null`
  /// when the form is not editable.
  final ValueChanged<String>? onUse;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quote = ref.watch(marketQuoteProvider(currency));
    final main = ref.watch(
      currentHouseholdProvider.select((state) => state.value?.mainCurrency),
    );
    final use = onUse;
    if (quote == null ||
        main == null ||
        use == null ||
        quote.rate == currentRate ||
        priceFreshness(quote.fetchedAt, ref.watch(appClockProvider)()) ==
            PriceFreshness.expired) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final price = unitPriceText(
      currency,
      quote.rate,
      main,
      ref.watch(appLanguageProvider),
    );
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: ActionChip(
        key: recordMarketPriceChipKey,
        avatar: Icon(
          Symbols.sell_rounded,
          size: recordTagChipIconSize,
          color: colors.primary,
        ),
        label: Text(
          l10n.recordUseMarketPrice(price),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.labelMd.copyWith(color: colors.onSurface),
        ),
        backgroundColor: colors.surfaceContainerLow,
        side: BorderSide(color: colors.outline),
        shape: const StadiumBorder(),
        materialTapTargetSize: MaterialTapTargetSize.padded,
        onPressed: () => use(quote.rate),
      ),
    );
  }
}
