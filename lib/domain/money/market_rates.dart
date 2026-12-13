import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:our_money/domain/money/currency_code.dart';
import 'package:our_money/domain/money/currency_rates.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/money/market_snapshot.dart';

part 'market_rates.freezed.dart';

// From a market price to the rate in force (Story 16.4, AD-10, AD-31).
//
// A market price is only a suggestion. These pure functions turn it into a
// `fx_to_main` (a decimal string, half-even to 10 digits), judge how fresh
// the snapshot is, pick the rate in force and list what the owner could
// apply. Nothing here writes or stores anything.

/// A market price turned into a rate to the main currency, with the time its
/// price was fetched (`fetched_at`).
typedef MarketQuote = ({String rate, DateTime fetchedAt});

/// After this long a price shows "may be stale".
const Duration staleAfter = Duration(hours: 24);

/// After this long a price can no longer be applied, by hand or
/// automatically.
const Duration expiredAfter = Duration(hours: 72);

/// How old a price is, from its `fetched_at`.
enum PriceFreshness {
  /// At most 24 hours old.
  fresh,

  /// More than 24 and at most 72 hours old: still usable, tagged.
  stale,

  /// More than 72 hours old: it cannot be applied.
  expired,
}

/// The freshness of a price fetched at [fetchedAt] seen at [now]; `null`
/// when it was never fetched (nothing is shown then).
PriceFreshness? priceFreshness(DateTime? fetchedAt, DateTime now) {
  if (fetchedAt == null) return null;
  final age = now.difference(fetchedAt);
  if (age > expiredAfter) return PriceFreshness.expired;
  if (age > staleAfter) return PriceFreshness.stale;
  return PriceFreshness.fresh;
}

final RegExp _decimal = RegExp(r'^(\d+)(?:\.(\d+))?$');

const int _scale = 10;

(BigInt, int)? _parse(String text) {
  final match = _decimal.firstMatch(text);
  if (match == null) return null;
  final fraction = match.group(2) ?? '';
  return (BigInt.parse('${match.group(1)}$fraction'), fraction.length);
}

BigInt _tenPow(int exponent) => BigInt.from(10).pow(exponent);

/// [numerator] / [denominator] rounded half to even (both positive).
BigInt _divideHalfEven(BigInt numerator, BigInt denominator) {
  final quotient = numerator ~/ denominator;
  final twiceRest = (numerator - quotient * denominator) * BigInt.two;
  final order = twiceRest.compareTo(denominator);
  if (order > 0 || (order == 0 && quotient.isOdd)) return quotient + BigInt.one;
  return quotient;
}

/// The rate `numerator / denominator` where the numerator has
/// [numeratorScale] decimals and the denominator [denominatorScale], as the
/// canonical decimal string at 10 digits (half-even); `null` when it is
/// zero or too long for a rate.
String? _rate(
  BigInt numerator,
  int numeratorScale,
  BigInt denominator,
  int denominatorScale,
) {
  if (denominator == BigInt.zero) return null;
  final units = _divideHalfEven(
    numerator * _tenPow(denominatorScale + _scale),
    denominator * _tenPow(numeratorScale),
  );
  if (units == BigInt.zero) return null;
  final digits = units.toString().padLeft(_scale + 1, '0');
  final whole = digits.substring(0, digits.length - _scale);
  final fraction = digits
      .substring(digits.length - _scale)
      .replaceFirst(RegExp(r'0+$'), '');
  final text = fraction.isEmpty ? whole : '$whole.$fraction';
  return text.length > maxRateLength ? null : text;
}

/// How many chi are in one [unit] as a fraction `numerator / denominator`.
(int, int) _chiPerUnit(GoldUnit unit) => switch (unit) {
  GoldUnit.chi => (1, 1),
  GoldUnit.luong => (10, 1),
  // 1 g = 1 / 3.75 chi = 4 / 15 chi.
  GoldUnit.gram => (4, 15),
};

DateTime _older(DateTime a, DateTime b) => a.isBefore(b) ? a : b;

/// The `fx_to_main` a market price suggests, with its `fetched_at`, or
/// `null` when there is no usable suggestion.
///
/// - Gold ([priceKey] and [unit] given): the buy-in price per chi of the
///   snapshot, moved to [unit] (1 luong = 10 chi, 1 g = 4/15 chi). With a
///   main currency other than VND it goes through [vndRate], the household's
///   rate of VND in the main currency; without one the result is `null`.
/// - Currency ([code] given): the VND price of the snapshot (VND itself is
///   1), divided by the VND price of the main currency. A code or main
///   currency with no price, or the main currency itself, gives `null`.
MarketQuote? marketRateToMain(
  MarketSnapshot snapshot, {
  required String mainCurrency,
  String? code,
  String? priceKey,
  GoldUnit? unit,
  String? vndRate,
}) {
  if (priceKey != null && unit != null) {
    final price = snapshot.gold[priceKey];
    final buy = price == null ? null : _parse(price.buy);
    if (price == null || buy == null) return null;
    final (chiNum, chiDen) = _chiPerUnit(unit);
    if (mainCurrency == 'VND') {
      final rate = _rate(
        buy.$1 * BigInt.from(chiNum),
        buy.$2,
        BigInt.from(chiDen),
        0,
      );
      return rate == null ? null : (rate: rate, fetchedAt: price.fetchedAt);
    }
    final vnd = vndRate == null ? null : _parse(vndRate);
    if (vnd == null) return null;
    final rate = _rate(
      buy.$1 * BigInt.from(chiNum) * vnd.$1,
      buy.$2 + vnd.$2,
      BigInt.from(chiDen),
      0,
    );
    return rate == null ? null : (rate: rate, fetchedAt: price.fetchedAt);
  }
  if (code == null || code == mainCurrency) return null;
  final target = _vndPrice(snapshot, code);
  final main = _vndPrice(snapshot, mainCurrency);
  if (target == null || main == null) return null;
  final (a, b) = (_parse(target.$1), _parse(main.$1));
  if (a == null || b == null) return null;
  final rate = _rate(a.$1, a.$2, b.$1, b.$2);
  if (rate == null) return null;
  final fetchedAt = switch ((target.$2, main.$2)) {
    (final DateTime x, final DateTime y) => _older(x, y),
    (final DateTime x, null) => x,
    (null, final DateTime y) => y,
    _ => null,
  };
  // Both sides VND cannot happen: the code differs from the main currency.
  return fetchedAt == null ? null : (rate: rate, fetchedAt: fetchedAt);
}

/// The VND price of 1 [code] and when it was fetched; VND is 1, with no
/// time of its own.
(String, DateTime?)? _vndPrice(MarketSnapshot snapshot, String code) {
  if (code == 'VND') return ('1', null);
  final fx = snapshot.fx[code];
  return fx == null ? null : (fx.vndPerUnit, fx.fetchedAt);
}

/// The rate in force for the stored [doc], given the market [quote] of the
/// same currency (or gold type) seen at [now].
///
/// The quote wins only when [autoApply] is on, it is at most 72 hours old
/// and fetched later than the document last changed: a manual change wins
/// until a newer snapshot arrives. In every other case, and when the change
/// time of the document is unknown, it is the rate of [doc].
String effectiveRate(
  CurrencyRateDoc doc,
  MarketQuote? quote,
  DateTime now, {
  required bool autoApply,
}) {
  if (!autoApply || quote == null) return doc.rate;
  if (now.difference(quote.fetchedAt) > expiredAfter) return doc.rate;
  final changed = doc.changedAt;
  if (changed == null || !quote.fetchedAt.isAfter(changed)) return doc.rate;
  return quote.rate;
}

/// The rates in force of the secondary currencies in [docs]. Only an ISO
/// code that has a market price follows [effectiveRate]; the others keep
/// their document rate.
Map<String, String> effectiveRates(
  Map<String, CurrencyRateDoc> docs, {
  required MarketSnapshot snapshot,
  required String mainCurrency,
  required DateTime now,
  required bool autoApply,
}) => {
  for (final MapEntry(:key, :value) in docs.entries)
    key: effectiveRate(
      value,
      marketRateToMain(snapshot, mainCurrency: mainCurrency, code: key),
      now,
      autoApply: autoApply,
    ),
};

/// The market quote of the Household gold [type], or `null` when it follows
/// no price or has none. [vndRate] is the household's rate of VND.
MarketQuote? goldMarketQuote(
  GoldType type,
  MarketSnapshot snapshot, {
  required String mainCurrency,
  String? vndRate,
}) {
  final key = type.priceKey;
  if (key == null) return null;
  return marketRateToMain(
    snapshot,
    mainCurrency: mainCurrency,
    priceKey: key,
    unit: type.unit,
    vndRate: vndRate,
  );
}

/// [types] with the rate in force as their price: only Household types
/// follow auto-apply, a private type keeps the price of its document.
List<GoldType> effectiveGoldTypes(
  Iterable<GoldType> types, {
  required MarketSnapshot snapshot,
  required String mainCurrency,
  required String? vndRate,
  required DateTime now,
  required bool autoApply,
}) => [
  for (final type in types)
    if (type.visibility is! SharedGoldType || !autoApply)
      type
    else
      type.copyWith(
        fxToMain: effectiveRate(
          CurrencyRateDoc(
            rate: type.fxToMain,
            fromMarket: type.rateSource == RateSource.market,
            rateSourceAt: type.rateSourceAt,
            changedAt: type.changedAt,
          ),
          goldMarketQuote(
            type,
            snapshot,
            mainCurrency: mainCurrency,
            vndRate: vndRate,
          ),
          now,
          autoApply: true,
        ),
      ),
];

/// Why a suggestion cannot be applied.
enum SuggestionBlock {
  /// The price is more than 72 hours old.
  expired,

  /// The snapshot has no usable price for it.
  noPrice,
}

/// One row of the price update sheet (S53): a Household currency or gold
/// type, its current rate and the market rate that differs from it.
@freezed
abstract class PriceSuggestion with _$PriceSuggestion {
  /// Creates a row. [marketRate] and [fetchedAt] are `null` for a row that
  /// has no price ([SuggestionBlock.noPrice]).
  const factory({
    required String code,
    required bool isGold,
    required String currentRate,
    String? marketRate,
    DateTime? fetchedAt,
    PriceFreshness? freshness,
    SuggestionBlock? blocked,
  }) = _PriceSuggestion;

  const new _();

  /// Whether the owner can select the row.
  bool get selectable => blocked == null;
}

/// The rows the owner could apply: every secondary currency in [docs] and
/// every Household gold type that follows a price, whose market rate differs
/// from the current one. A row with no price, or with one older than 72
/// hours, is listed but not selectable. A private type is never listed.
List<PriceSuggestion> priceSuggestions({
  required Map<String, CurrencyRateDoc> docs,
  required Iterable<GoldType> goldTypes,
  required MarketSnapshot snapshot,
  required String mainCurrency,
  required DateTime now,
  String? vndRate,
}) {
  final rows = <PriceSuggestion>[];
  void add(String code, bool isGold, String current, MarketQuote? quote) {
    if (quote == null) {
      rows.add(
        PriceSuggestion(
          code: code,
          isGold: isGold,
          currentRate: current,
          blocked: SuggestionBlock.noPrice,
        ),
      );
      return;
    }
    if (quote.rate == current) return;
    final freshness = priceFreshness(quote.fetchedAt, now);
    rows.add(
      PriceSuggestion(
        code: code,
        isGold: isGold,
        currentRate: current,
        marketRate: quote.rate,
        fetchedAt: quote.fetchedAt,
        freshness: freshness,
        blocked: freshness == PriceFreshness.expired
            ? SuggestionBlock.expired
            : null,
      ),
    );
  }

  if (snapshot.isEmpty) return const [];
  for (final code in secondaryCurrencyChoices) {
    final doc = docs[code];
    if (doc == null) continue;
    add(
      code,
      false,
      doc.rate,
      marketRateToMain(snapshot, mainCurrency: mainCurrency, code: code),
    );
  }
  final vnd = vndRate ?? docs['VND']?.rate;
  for (final type in goldTypes) {
    if (type.visibility is! SharedGoldType || type.priceKey == null) continue;
    add(
      type.code,
      true,
      type.fxToMain,
      goldMarketQuote(type, snapshot, mainCurrency: mainCurrency, vndRate: vnd),
    );
  }
  return List.unmodifiable(rows);
}
