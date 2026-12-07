import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/money/fx.dart';

// Secondary currencies and their current rates (Story 7.8, FR-11, AD-10).
//
// A household has one main currency and any number of secondary ones, each
// with a current rate: a decimal string, how many major units of the main
// currency one major unit of the secondary one is worth (`fx_to_main`). The
// current rate changes only when the owner confirms it, and applies to new
// transactions and accounts; stored ones keep the rate they were saved with.

/// The currencies the household can use as a secondary currency, besides
/// the main one.
const List<String> secondaryCurrencyChoices = ['USD', 'EUR', 'VND'];

/// The longest rate string, and the most digits after the `.`: the limits
/// of the rules of `currencies/{code}`.
const int maxRateLength = 24;

/// See [maxRateLength].
const int maxRateDecimals = 10;

/// The currencies the owner can still add, in the order of
/// [secondaryCurrencyChoices]: not the [main] currency and none of
/// [existing].
List<String> addableCurrencies(String main, Iterable<String> existing) => [
  for (final code in secondaryCurrencyChoices)
    if (code != main && !existing.contains(code)) code,
];

/// The rate a person typed as the canonical decimal string, or `null` when
/// it is not a usable rate.
///
/// Spaces around it are dropped and `,` counts as the decimal mark. Leading
/// zeros are dropped, and so are trailing zeros after the mark (`25000.50`
/// gives `25000.5`, `25000.0` gives `25000`). The rate must be larger than
/// zero ([isValidRate]) and fit the limits of the rules ([maxRateLength],
/// [maxRateDecimals]).
String? normalizeRateInput(String input) {
  final text = input.trim().replaceAll(',', '.');
  if (!isValidRate(text)) return null;
  final parts = text.split('.');
  var whole = parts[0].replaceFirst(RegExp('^0+'), '');
  if (whole.isEmpty) whole = '0';
  final fraction = parts.length == 2
      ? parts[1].replaceFirst(RegExp(r'0+$'), '')
      : '';
  if (fraction.length > maxRateDecimals) return null;
  final result = fraction.isEmpty ? whole : '$whole.$fraction';
  return result.length > maxRateLength ? null : result;
}

/// Reads and saves the current rates of a household (`currencies/{code}`).
abstract interface class CurrencyRatesRepository {
  /// The current rate of every secondary currency of household
  /// [householdId], by currency code, on every change; empty when it has
  /// none. The device cache gives the first answer, offline too.
  Stream<Map<String, String>> watchRates(String householdId);

  /// Saves [rates] (currency code to rate) as the current rates of
  /// household [householdId], all or none. Only the owner may; the caller
  /// has the owner confirm first. A code that is not one of
  /// [secondaryCurrencyChoices] or a rate that [normalizeRateInput] does not
  /// give back unchanged gives [InvalidDataFailure] and writes nothing; a
  /// refused write gives [SyncRejectedFailure]. Never throws.
  Future<Result<void, Failure>> saveRates(
    String householdId,
    Map<String, String> rates,
  );
}

/// A [CurrencyRatesRepository] with no rates that saves nothing: what the
/// app uses until Firestore is wired in, and what tests get by default.
final class UnavailableCurrencyRates implements CurrencyRatesRepository {
  /// Creates the repository.
  const new();

  @override
  Stream<Map<String, String>> watchRates(String householdId) =>
      Stream.value(const {});

  @override
  Future<Result<void, Failure>> saveRates(
    String householdId,
    Map<String, String> rates,
  ) async => const Err(SyncRejectedFailure());
}
