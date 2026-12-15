import 'dart:math';

import 'package:uuid/uuid.dart';

/// ID helpers (AD-7).
///
/// By default every ID is an app-generated UUID v7 ([newId]). A deterministic
/// UUID v5 is used only for the four cases AD-7 lists, so that two devices or
/// two runs that create the same thing produce the same ID.

/// Namespace for every deterministic ID in OurMoney.
///
/// Generated once. Never change it: a new namespace changes every
/// deterministic ID and breaks de-duplication against existing data.
const String idNamespace = '5d57a763-6777-4327-8f42-2494495d8545';

/// Separates the kind and the parts of a deterministic ID name. It never
/// appears in IDs, `YYYY-MM-DD` dates or period labels.
const String _separator = '\u001f';

const Uuid _uuid = Uuid();

/// Generates time-ordered UUID v7 strings.
///
/// IDs from one generator are strictly increasing, even within the same
/// millisecond or when the clock goes back: the 12-bit `rand_a` field holds a
/// counter (RFC 9562, method 1).
class UuidV7Generator {
  /// Creates a generator. [clock] returns Unix time in milliseconds.
  new({int Function()? clock, Random? random})
    : _clock = clock ?? _systemClock,
      _random = random ?? Random.secure();

  static int _systemClock() => DateTime.now().toUtc().millisecondsSinceEpoch;

  static const int _maxCounter = 0xfff;

  final int Function() _clock;
  final Random _random;
  int _lastMs = -1;
  int _counter = 0;

  /// Returns the next UUID v7 string.
  String next() {
    var ms = _clock();
    if (ms > _lastMs) {
      // Start the counter in the lower half to leave room for increments.
      _counter = _random.nextInt(0x800);
    } else {
      ms = _lastMs;
      _counter++;
      if (_counter > _maxCounter) {
        ms++;
        _counter = _random.nextInt(0x800);
      }
    }
    _lastMs = ms;

    final bytes = List<int>.filled(16, 0);
    for (var i = 0; i < 6; i++) {
      bytes[i] = (ms ~/ pow(2, 8 * (5 - i))) & 0xff;
    }
    bytes[6] = 0x70 | (_counter >> 8);
    bytes[7] = _counter & 0xff;
    bytes[8] = 0x80 | _random.nextInt(0x40);
    for (var i = 9; i < 16; i++) {
      bytes[i] = _random.nextInt(0x100);
    }
    return UuidValue.fromList(bytes).uuid;
  }
}

final UuidV7Generator _defaultGenerator = UuidV7Generator();

/// Returns a new UUID v7 string, the default ID for every document.
String newId() => _defaultGenerator.next();

String _deterministicId(String kind, List<String> parts) =>
    _uuid.v5(idNamespace, [kind, ...parts].join(_separator));

/// ID of the occurrence of a recurring rule on [occurredOn] (`YYYY-MM-DD`).
String recurringOccurrenceId(String ruleId, String occurredOn) =>
    _deterministicId('recurring_occurrence', [ruleId, occurredOn]);

/// ID of a row imported from a file.
String importRowId(String hid, String source, String rowFingerprint) =>
    _deterministicId('import_row', [hid, source, rowFingerprint]);

/// ID of the budget of [categoryId] for the period labelled [periodLabel].
String budgetId(String categoryId, String periodLabel) =>
    _deterministicId('budget', [categoryId, periodLabel]);

/// ID of a companion record of [primaryId].
///
/// [role] is for example `fee` or `history:{write_id}`.
String companionId(String primaryId, String role) =>
    _deterministicId('companion', [primaryId, role]);

/// ID of a food imported from the family workbook (Story 21.6, AD-35): the
/// household and the normalized name of the food.
String nutritionFoodImportId(String hid, String normalizedName) =>
    _deterministicId('nutrition_food', [hid, normalizedName]);

/// ID of a meal plan item imported from the workbook: the household, the
/// profile, the day (`YYYY-MM-DD`), the meal, the food and the position of the
/// row among those with the same four values.
String nutritionItemImportId(
  String hid,
  String profileId,
  String occurredOn,
  String meal,
  String foodId,
  int order,
) => _deterministicId('nutrition_item', [
  hid,
  profileId,
  occurredOn,
  meal,
  foodId,
  '$order',
]);

/// ID of a weight entry imported from the workbook: the household, the
/// profile, the day and the position among the weighings of that day.
String nutritionWeightImportId(
  String hid,
  String profileId,
  String occurredOn,
  int order,
) => _deterministicId('nutrition_weight', [
  hid,
  profileId,
  occurredOn,
  '$order',
]);

/// ID of a profile created from a workbook person: the household and the
/// normalized name of the sheet.
String nutritionProfileImportId(String hid, String normalizedSheetName) =>
    _deterministicId('nutrition_profile', [hid, normalizedSheetName]);

/// ID of the shopping tick ("Đã mua") of [foodId] in the shopping range
/// [rangeKey] (Story 22.2, AD-7): the household, the range and the food, so
/// two devices that tick the same row write the same document.
String nutritionTickId(String hid, String rangeKey, String foodId) =>
    _deterministicId('nutrition_tick', [hid, rangeKey, foodId]);

/// ID of the meal plan item a meal plan proposal creates at [index] (Story
/// 23.3, AD-36): the proposal ID and the position of the item, so applying
/// the same proposal twice writes the same documents.
String nutritionProposalItemId(String proposalId, int index) =>
    _deterministicId('nutrition_proposal_item', [proposalId, '$index']);
