import 'dart:async';

import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/household_settings_repository.dart';

import 'fake_household_repository.dart';

/// One [FakeHouseholdSettingsRepository.setSubcategoriesEnabled] call.
typedef SubcategoriesCall = ({String householdId, bool enabled});

/// A [HouseholdSettingsRepository] for tests: keeps every call in [calls]
/// and answers with [result] (success by default). Like the Firestore
/// cache, a call shows at once: the household of [households] (when given)
/// is emitted again with the new value, and emitted back as it was when
/// [result] is a failure.
class FakeHouseholdSettingsRepository implements HouseholdSettingsRepository {
  /// Creates the repository, changing the households of [households].
  new([this.households]);

  /// The households changed by each call, or `null`.
  final FakeHouseholdRepository? households;

  /// Every call, in order.
  final List<SubcategoriesCall> calls = [];

  /// The answer of every call.
  Result<void, Failure> result = const Ok(null);

  @override
  Future<Result<void, Failure>> setSubcategoriesEnabled(
    String householdId, {
    required bool enabled,
  }) async {
    calls.add((householdId: householdId, enabled: enabled));
    final repository = households;
    final before = repository?.households;
    if (repository != null && before != null) {
      repository.emit([
        for (final household in before)
          if (household.id == householdId)
            _with(household, enabled: enabled)
          else
            household,
      ]);
    }
    await Future<void>.delayed(Duration.zero);
    if (result.isErr && repository != null && before != null) {
      repository.emit(before);
    }
    return result;
  }

  static CurrentHousehold _with(
    CurrentHousehold household, {
    required bool enabled,
  }) => CurrentHousehold(
    id: household.id,
    name: household.name,
    role: household.role,
    writeLocked: household.writeLocked,
    periodStartDay: household.periodStartDay,
    mainCurrency: household.mainCurrency,
    subcategoriesEnabled: enabled,
  );
}
