// The tests step one at a time and read the result between steps.
// ignore_for_file: cascade_invocations

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/presentation/budgets/budget_providers.dart';

import '../../support/fake_household_repository.dart';

/// A container with a household stream, today at [now], and the budget view
/// kept alive.
Future<(ProviderContainer, StreamController<CurrentHousehold?>)> _open({
  required DateTime now,
  required int periodStartDay,
}) async {
  final households = StreamController<CurrentHousehold?>();
  final container = ProviderContainer(
    overrides: [
      appClockProvider.overrideWithValue(() => now),
      currentHouseholdProvider.overrideWith((_) => households.stream),
      ledgerStateProvider.overrideWith((_) => Stream.value(null)),
    ],
  );
  addTearDown(() async {
    container.dispose();
    await households.close();
  });
  container.listen(budgetViewProvider, (_, _) {});
  households.add(testHousehold(periodStartDay: periodStartDay));
  await pumpEventQueue();
  return (container, households);
}

String? _label(ProviderContainer container) =>
    container.read(budgetViewProvider)?.label;

void main() {
  test('starts on the period of today', () async {
    final (container, _) = await _open(
      now: DateTime(2026, 1, 10),
      periodStartDay: 1,
    );
    expect(container.read(budgetPeriodChoiceProvider), isNull);
    expect(_label(container), '2026-01');
  });

  test('two steps back from January cross the year boundary', () async {
    final (container, _) = await _open(
      now: DateTime(2026, 1, 10),
      periodStartDay: 1,
    );
    final choice = container.read(budgetPeriodChoiceProvider.notifier);
    choice.step(-1);
    expect(_label(container), '2025-12');
    choice.step(-1);
    expect(_label(container), '2025-11');
    final view = container.read(budgetViewProvider)!;
    expect(view.range.first.iso, '2025-11-01');
    expect(view.range.last.iso, '2025-11-30');
    choice.step(2);
    expect(_label(container), '2026-01');
  });

  test('periods from day 5: stepping follows the 5th to the 4th', () async {
    // 3 Mar 2026 is still in the period that began on 5 Feb.
    final (container, _) = await _open(
      now: DateTime(2026, 3, 3),
      periodStartDay: 5,
    );
    expect(_label(container), '2026-02');
    final choice = container.read(budgetPeriodChoiceProvider.notifier);
    choice.step(-1);
    expect(_label(container), '2026-01');
    var view = container.read(budgetViewProvider)!;
    expect(view.range.first.iso, '2026-01-05');
    expect(view.range.last.iso, '2026-02-04');
    choice.step(-1);
    view = container.read(budgetViewProvider)!;
    expect(view.range.first.iso, '2025-12-05');
    expect(view.range.last.iso, '2026-01-04');
    choice.step(1);
    choice.step(1);
    expect(_label(container), '2026-02');
    view = container.read(budgetViewProvider)!;
    expect(view.range.first.iso, '2026-02-05');
    expect(view.range.last.iso, '2026-03-04');
  });

  test('stepping forward to the period of today goes back to the default '
      '(null)', () async {
    final (container, _) = await _open(
      now: DateTime(2026, 11, 24),
      periodStartDay: 1,
    );
    final choice = container.read(budgetPeriodChoiceProvider.notifier);
    choice.step(-1);
    expect(container.read(budgetPeriodChoiceProvider), isNotNull);
    choice.step(1);
    expect(container.read(budgetPeriodChoiceProvider), isNull);
    expect(_label(container), '2026-11');
  });

  test('another household opens: back to the period of today', () async {
    final (container, households) = await _open(
      now: DateTime(2026, 11, 24),
      periodStartDay: 1,
    );
    container.read(budgetPeriodChoiceProvider.notifier).step(-1);
    expect(_label(container), '2026-10');
    households.add(testHousehold(id: 'other-household'));
    await pumpEventQueue();
    expect(container.read(budgetPeriodChoiceProvider), isNull);
    expect(_label(container), '2026-11');
  });
}
