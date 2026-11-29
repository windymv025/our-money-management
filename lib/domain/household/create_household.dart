import 'package:meta/meta.dart';
import 'package:our_money/domain/settings/user_settings.dart';

/// The longest household name, in characters (Unicode code points) after
/// trimming. The `createHousehold` Command checks the same limit.
const int householdNameMaxLength = 50;

/// The first day a period can start on.
const int minPeriodStartDay = 1;

/// The last day a period can start on: every month has it.
const int maxPeriodStartDay = 28;

/// The days a period can start on, in order: 1 to 28.
final List<int> periodStartDays = List.unmodifiable([
  for (var day = minPeriodStartDay; day <= maxPeriodStartDay; day++) day,
]);

/// The period start day S3 suggests.
const int defaultPeriodStartDay = 1;

/// The main currencies S3 offers, in order: the ones the app formats with
/// the right number of decimals.
const List<String> mainCurrencyChoices = ['VND', 'USD', 'EUR'];

/// The main currency S3 suggests.
const String defaultMainCurrency = 'VND';

/// Whether [day] can be a period start day.
bool isPeriodStartDay(int day) =>
    day >= minPeriodStartDay && day <= maxPeriodStartDay;

/// Why a household name cannot be used.
enum HouseholdNameError {
  /// Nothing but spaces was typed.
  empty,

  /// Longer than [householdNameMaxLength] characters.
  tooLong,
}

/// Why [name] cannot be the name of a household, or `null` when it can.
/// Spaces at both ends do not count.
HouseholdNameError? validateHouseholdName(String name) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) return HouseholdNameError.empty;
  if (trimmed.runes.length > householdNameMaxLength) {
    return HouseholdNameError.tooLong;
  }
  return null;
}

/// What S3 sends to create a household.
@immutable
final class CreateHouseholdRequest {
  /// Creates the request. [name] is trimmed.
  new({
    required this.householdId,
    required String name,
    required this.periodStartDay,
    required this.mainCurrency,
    required this.language,
  }) : name = name.trim();

  /// The new household's ID, a UUID v7 made once per visit of S3 so a
  /// repeated call never makes a second household.
  final String householdId;

  /// The household name, trimmed.
  final String name;

  /// The day of the month each period starts on, 1 to 28.
  final int periodStartDay;

  /// The ISO 4217 code of the main currency, one of [mainCurrencyChoices].
  final String mainCurrency;

  /// The language the app is shown in, which picks the language of the
  /// default categories.
  final AppLanguage language;

  @override
  bool operator ==(Object other) =>
      other is CreateHouseholdRequest &&
      other.householdId == householdId &&
      other.name == name &&
      other.periodStartDay == periodStartDay &&
      other.mainCurrency == mainCurrency &&
      other.language == language;

  @override
  int get hashCode =>
      Object.hash(householdId, name, periodStartDay, mainCurrency, language);

  // The name is user data: kept out of logs.
  @override
  String toString() =>
      'CreateHouseholdRequest($householdId, $periodStartDay, $mainCurrency, '
      '${language.code})';
}
