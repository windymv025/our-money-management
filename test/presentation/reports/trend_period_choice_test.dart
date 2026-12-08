// The tests step one at a time and read the result between steps.
// ignore_for_file: cascade_invocations

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/presentation/reports/trend_providers.dart';

import '../../support/fake_household_repository.dart';

/// A container with a household stream, today at [now], and the trend view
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
  container.listen(trendViewProvider, (_, _) {});
  households.add(testHousehold(periodStartDay: periodStartDay));
  await pumpEventQueue();
  return (container, households);
}

String? _label(ProviderContainer container) =>
    container.read(trendViewProvider)?.selected.label;

void main() {
  test(
    'stepping back across the year, then forward to today, follows today',
    () async {
      final (container, _) = await _open(
        now: DateTime(2026, 1, 10),
        periodStartDay: 1,
      );
      final choice = container.read(trendPeriodChoiceProvider.notifier);
      expect(container.read(trendPeriodChoiceProvider), isNull);
      choice.step(-1);
      expect(_label(container), '2025-12');
      expect(container.read(trendPeriodChoiceProvider), isNotNull);
      expect(container.read(trendViewProvider)!.points.first.label, '2025-07');
      choice.step(1);
      expect(_label(container), '2026-01');
      expect(container.read(trendPeriodChoiceProvider), isNull);
    },
  );

  test('another household resets the window and the category filter', () async {
    final (container, households) = await _open(
      now: DateTime(2026, 3, 10),
      periodStartDay: 1,
    );
    container.read(trendPeriodChoiceProvider.notifier).step(-2);
    container.read(reportsTrendCategoryProvider.notifier).select('cat-food');
    expect(container.read(trendPeriodChoiceProvider), isNotNull);
    expect(container.read(reportsTrendCategoryProvider), 'cat-food');
    households.add(testHousehold(id: 'other-household'));
    await pumpEventQueue();
    expect(container.read(trendPeriodChoiceProvider), isNull);
    expect(container.read(reportsTrendCategoryProvider), isNull);
  });
}
