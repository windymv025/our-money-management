import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/money/fx.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/money/market_rates.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/account_card.dart'
    show AccountTag;
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

// The price lines of Story 16.4: where a price came from and how fresh it
// is (`price-freshness`), and the banner that offers a newer market price
// (`price-update-banner`).

final DateFormat _timeFormat = DateFormat('HH:mm dd/MM');

/// [at] on the device's clock as "10:15 08/12".
String priceTimeText(DateTime at) => _timeFormat.format(at.toLocal());

/// What one whole unit of [code] (1 USD, 1 chi, 1 g) is worth at [rate] in
/// [mainCurrency], such as "8.600.000 ₫"; the rate itself when it cannot be
/// worked out.
String unitPriceText(
  String code,
  String rate,
  String mainCurrency,
  AppLanguage language,
) {
  var unit = 1;
  for (var i = 0; i < minorDigitsOf(code); i++) {
    unit *= 10;
  }
  return switch (convertMoney(
    Money(unit, code),
    rate: rate,
    toCurrency: mainCurrency,
  )) {
    Ok(:final value) => formatMoney(value, language),
    _ => rate,
  };
}

/// The line that says where a price came from and when: an optional
/// [priceText], the source, the time, and a "Có thể đã cũ" `row-tag` when the
/// market snapshot behind it is stale ([freshness]). A screen reader hears
/// the whole line as one sentence.
class PriceFreshnessLine extends StatelessWidget {
  /// Creates the line. With [autoApplied] the market price in force at
  /// [at] is named; otherwise [source] says how the stored price was set,
  /// and [at] is when it was taken from the market, if it was.
  const new({
    super.key,
    required this.source,
    this.priceText,
    this.at,
    this.autoApplied = false,
    this.freshness,
    this.textKey,
    this.style,
  });

  /// How the stored price was set.
  final RateSource source;

  /// The price with its unit, or `null` when the row shows it elsewhere.
  final String? priceText;

  /// When the price was taken from the market, or `null`.
  final DateTime? at;

  /// Whether auto-apply puts a market price in force.
  final bool autoApplied;

  /// The freshness of the market snapshot behind the price; `null` shows no
  /// tag (never fetched, or the item follows no price).
  final PriceFreshness? freshness;

  /// The key of the text.
  final Key? textKey;

  /// The text style; by default `body-sm` on `on-surface-variant`.
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final time = at == null ? null : priceTimeText(at!);
    final parts = [
      ?priceText,
      if (autoApplied && time != null)
        l10n.priceLineAutoApplied(time)
      else if (source == RateSource.market && time != null)
        l10n.priceLineMarketAt(time)
      else if (source == RateSource.market)
        l10n.goldDetailPriceMarket
      else
        l10n.goldDetailPriceManual,
    ];
    final text = parts.join(' · ');
    final stale =
        freshness == PriceFreshness.stale ||
        freshness == PriceFreshness.expired;
    return Semantics(
      container: true,
      label: stale ? '$text, ${l10n.priceStaleTag}' : text,
      child: ExcludeSemantics(
        child: Wrap(
          key: const ValueKey('price-freshness'),
          spacing: AppSpacing.spaceXs,
          runSpacing: AppSpacing.space2xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              text,
              key: textKey,
              style:
                  style ??
                  AppTypography.bodySm.copyWith(color: colors.onSurfaceVariant),
            ),
            if (stale)
              AccountTag(
                l10n.priceStaleTag,
                key: const ValueKey('price-freshness-stale'),
              ),
          ],
        ),
      ),
    );
  }
}

/// The banner of S52 that offers a newer market price: "Có giá thị trường
/// mới: 8.600.000 ₫ / chỉ" and, when [onApply] is given, "Áp dụng". Without
/// [onApply] (a member who is not the owner of the type) it only informs.
class PriceUpdateBanner extends StatelessWidget {
  /// Creates the banner for the market price [priceText] per [unitText].
  const new({
    super.key,
    required this.priceText,
    required this.unitText,
    this.onApply,
  });

  /// The market price of one unit, such as "8.600.000 ₫".
  final String priceText;

  /// The unit, such as "chỉ".
  final String unitText;

  /// Called by "Áp dụng"; `null` hides the button.
  final VoidCallback? onApply;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final title = Text(
      l10n.priceBannerTitle(priceText, unitText),
      style: AppTypography.bodyMd.copyWith(color: colors.onSurface),
    );
    final apply = onApply;
    return DecoratedBox(
      key: const ValueKey('price-update-banner'),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.base)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.spaceSm),
        child: Wrap(
          spacing: AppSpacing.spaceSm,
          runSpacing: AppSpacing.spaceXs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: title,
            ),
            if (apply != null)
              TonalButton(
                key: const ValueKey('price-update-banner-apply'),
                onPressed: apply,
                child: Text(l10n.priceBannerApply),
              ),
          ],
        ),
      ),
    );
  }
}
