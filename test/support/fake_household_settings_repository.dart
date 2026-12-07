import 'dart:async';

import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/create_household.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/household_settings_repository.dart';
import 'package:our_money/domain/period/period.dart';

import 'fake_household_repository.dart';

/// One [FakeHouseholdSettingsRepository.setSubcategoriesEnabled] call.
typedef SubcategoriesCall = ({String householdId, bool enabled});

/// One [FakeHouseholdSettingsRepository.setPeriodStartDay] or
/// [FakeHouseholdSettingsRepository.setWeekStartDay] call.
typedef DayCall = ({String householdId, int day});

/// A [HouseholdSettingsRepository] for tests: keeps every call in [calls],
/// [periodStartDayCalls] and [weekStartDayCalls] and answers with [result]
/// (success by default). Like the Firestore cache, a call shows at once:
/// the household of [households] (when given) is emitted again with the new
/// value, and emitted back as it was when [result] is a failure. A day out
/// of range gives [InvalidDataFailure] and changes nothing, as the real
/// repository does.
class FakeHouseholdSettingsRepository implements HouseholdSettingsRepository {
  /// Creates the repository, changing the households of [households].
  new([this.households]);

  /// The households changed by each call, or `null`.
  final FakeHouseholdRepository? households;

  /// Every [setSubcategoriesEnabled] call, in order.
  final List<SubcategoriesCall> calls = [];

  /// Every [setCarryOverEnabled] call, in order.
  final List<SubcategoriesCall> carryOverCalls = [];

  /// Every [setPeriodStartDay] call, in order.
  final List<DayCall> periodStartDayCalls = [];

  /// Every [setWeekStartDay] call, in order.
  final List<DayCall> weekStartDayCalls = [];

  /// The answer of every call.
  Result<void, Failure> result = const Ok(null);

  @override
  Future<Result<void, Failure>> setSubcategoriesEnabled(
    String householdId, {
    required bool enabled,
  }) {
    calls.add((householdId: householdId, enabled: enabled));
    return _apply(
      householdId,
      (household) => _with(household, subcategoriesEnabled: enabled),
    );
  }

  @override
  Future<Result<void, Failure>> setCarryOverEnabled(
    String householdId, {
    required bool enabled,
  }) {
    carryOverCalls.add((householdId: householdId, enabled: enabled));
    return _apply(
      householdId,
      (household) => _with(household, carryOverEnabled: enabled),
    );
  }

  @override
  Future<Result<void, Failure>> setPeriodStartDay(
    String householdId, {
    required int day,
  }) {
    periodStartDayCalls.add((householdId: householdId, day: day));
    if (!isPeriodStartDay(day)) {
      return Future.value(const Err(InvalidDataFailure()));
    }
    return _apply(
      householdId,
      (household) => _with(household, periodStartDay: day),
    );
  }

  @override
  Future<Result<void, Failure>> setWeekStartDay(
    String householdId, {
    required int day,
  }) {
    weekStartDayCalls.add((householdId: householdId, day: day));
    if (!isWeekStartDay(day)) {
      return Future.value(const Err(InvalidDataFailure()));
    }
    return _apply(
      householdId,
      (household) => _with(household, weekStartDay: day),
    );
  }

  Future<Result<void, Failure>> _apply(
    String householdId,
    CurrentHousehold Function(CurrentHousehold household) change,
  ) async {
    final repository = households;
    final before = repository?.households;
    if (repository != null && before != null) {
      repository.emit([
        for (final household in before)
          if (household.id == householdId) change(household) else household,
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
    int? periodStartDay,
    int? weekStartDay,
    bool? subcategoriesEnabled,
    bool? carryOverEnabled,
  }) => CurrentHousehold(
    id: household.id,
    name: household.name,
    role: household.role,
    writeLocked: household.writeLocked,
    periodStartDay: periodStartDay ?? household.periodStartDay,
    weekStartDay: weekStartDay ?? household.weekStartDay,
    mainCurrency: household.mainCurrency,
    subcategoriesEnabled:
        subcategoriesEnabled ?? household.subcategoriesEnabled,
    carryOverEnabled: carryOverEnabled ?? household.carryOverEnabled,
  );
}
