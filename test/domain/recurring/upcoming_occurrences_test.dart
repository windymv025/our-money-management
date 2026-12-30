import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/recurring/generate_recurring.dart';
import 'package:our_money/domain/recurring/recurring_rule.dart';
import 'package:our_money/domain/recurring/upcoming_occurrences.dart';

import '../../support/ledger_fixtures.dart';

CalendarDay _day(int m, int d) => CalendarDay(2026, m, d);

/// A snapshot of [rules] and the transactions [made] (rule ID, day, deleted).
LedgerSnapshot _with(
  List<RecurringRule> rules, {
  List<(String, CalendarDay, bool)> made = const [],
}) => LedgerSnapshot(
  recurringRules: rules,
  transactions: [
    for (final (ruleId, day, deleted) in made)
      expense(
        recurringOccurrenceId(ruleId, day.iso),
        amount: vnd(1),
        occurredOn: day,
        account: owned('wallet'),
        deletedAt: deleted ? fixedMoment : null,
      ),
  ],
);

List<String> _shown(List<UpcomingOccurrence> list) => [
  for (final o in list) '${o.rule.id}@${o.day.iso}',
];

void main() {
  final march10 = _day(3, 10);

  group('upcomingOccurrences', () {
    test('the next three days of a monthly rule, from the first not made', () {
      final rule = recurringRule('r1', startOn: _day(1, 5));
      final snapshot = _with(
        [rule],
        made: [
          ('r1', _day(1, 5), false),
          ('r1', _day(2, 5), false),
          ('r1', _day(3, 5), false),
        ],
      );
      expect(_shown(upcomingOccurrences(snapshot, march10)), [
        'r1@2026-04-05',
        'r1@2026-05-05',
        'r1@2026-06-05',
      ]);
    });

    test('an occurrence that moved to a private fund is already made', () {
      final id = recurringOccurrenceId('r1', _day(4, 5).iso);
      final snapshot = LedgerSnapshot(
        recurringRules: [recurringRule('r1', startOn: _day(1, 5))],
        movedTransactionIds: {id},
      );
      expect(occurrenceExists(snapshot, id), isTrue);
      expect(
        _shown(upcomingOccurrences(snapshot, march10)),
        isNot(contains('r1@2026-04-05')),
      );
    });

    test('an occurrence made ahead (from the period start) is not listed', () {
      final daily = recurringRule(
        'r2',
        startOn: _day(3, 1),
        unit: RecurrenceUnit.day,
        interval: 15,
      );
      final snapshot = _with([daily], made: [('r2', _day(3, 16), false)]);
      expect(_shown(upcomingOccurrences(snapshot, march10)), [
        'r2@2026-03-31',
        'r2@2026-04-15',
        'r2@2026-04-30',
      ]);
    });

    test('a skipped or deleted occurrence is not listed', () {
      final rule = recurringRule('r1', startOn: _day(1, 5));
      final snapshot = _with(
        [rule],
        made: [('r1', _day(6, 5), true), ('r1', _day(4, 5), true)],
      );
      expect(_shown(upcomingOccurrences(snapshot, march10)), [
        'r1@2026-05-05',
        'r1@2026-07-05',
        'r1@2026-08-05',
      ]);
    });

    test('today counts; rules are mixed and sorted by day, then rule ID', () {
      final a = recurringRule('b', startOn: _day(3, 10));
      final b = recurringRule('a', startOn: _day(3, 10));
      final c = recurringRule(
        'c',
        startOn: _day(1, 1),
        unit: RecurrenceUnit.week,
      );
      final list = upcomingOccurrences(_with([a, b, c]), march10, perRule: 2);
      expect(_shown(list), [
        'a@2026-03-10',
        'b@2026-03-10',
        'c@2026-03-12',
        'c@2026-03-19',
        'a@2026-04-10',
        'b@2026-04-10',
      ]);
    });

    test('starts at the effective day and never before the start day', () {
      final changed = recurringRule(
        'r1',
        startOn: _day(1, 5),
        effectiveFrom: _day(5, 20),
        version: 2,
      );
      expect(_shown(upcomingOccurrences(_with([changed]), march10)), [
        'r1@2026-06-05',
        'r1@2026-07-05',
        'r1@2026-08-05',
      ]);
      final later = recurringRule('r2', startOn: _day(9, 1));
      expect(
        upcomingOccurrences(_with([later]), march10, perRule: 1).single.day,
        _day(9, 1),
      );
    });

    test('deleted rules have no occurrences', () {
      final rule = recurringRule('r1', deletedAt: fixedMoment);
      expect(upcomingOccurrences(_with([rule]), march10), isEmpty);
      expect(upcomingOccurrences(LedgerSnapshot(), march10), isEmpty);
    });

    test('stops looking five years ahead', () {
      final rare = recurringRule(
        'r1',
        startOn: _day(1, 1),
        unit: RecurrenceUnit.year,
        interval: 6,
      );
      expect(upcomingOccurrences(_with([rare]), march10), isEmpty);
    });

    test('the transaction ID of an occurrence is the one generation uses', () {
      final rule = recurringRule('r1', startOn: _day(4, 5));
      final first = upcomingOccurrences(_with([rule]), march10).first;
      expect(first.transactionId, recurringOccurrenceId('r1', '2026-04-05'));
    });
  });
}
