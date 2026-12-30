// The occurrences that are coming up (Story 8.3): derived from the rules and
// the ledger every time, never stored.

import 'package:meta/meta.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/recurring/generate_recurring.dart';
import 'package:our_money/domain/recurring/recurrence.dart';
import 'package:our_money/domain/recurring/recurring_rule.dart';
import 'package:our_money/domain/recurring/recurring_use_cases.dart';

/// How many years ahead [upcomingOccurrences] looks for a day.
const int upcomingLookAheadYears = 5;

/// One coming occurrence: the [rule] and the [day] it repeats on.
@immutable
final class UpcomingOccurrence {
  /// Creates the occurrence of [rule] on [day].
  const new(this.rule, this.day);

  /// The rule that repeats.
  final RecurringRule rule;

  /// The day of the occurrence.
  final CalendarDay day;

  /// The ID of the transaction this occurrence is, once it exists.
  String get transactionId => recurringOccurrenceId(rule.id, day.iso);

  @override
  bool operator ==(Object other) =>
      other is UpcomingOccurrence && other.rule == rule && other.day == day;

  @override
  int get hashCode => Object.hash(rule, day);
}

/// The next occurrences of the live rules of [snapshot] (which holds no rule
/// of another member's private fund), as of [today]: for each rule the first
/// [perRule] days on or after [today] (and on or after its effective day)
/// that have no transaction yet, a deleted one included (a skipped or deleted
/// occurrence is not coming back). Looks at most
/// [upcomingLookAheadYears] years ahead. Sorted by day, then by rule ID.
List<UpcomingOccurrence> upcomingOccurrences(
  LedgerSnapshot snapshot,
  CalendarDay today, {
  int perRule = 3,
}) {
  final through = CalendarDay(
    today.year + upcomingLookAheadYears,
    today.month,
    today.day,
  );
  final found = <UpcomingOccurrence>[];
  for (final rule in liveRecurringRules(snapshot)) {
    final from = rule.effectiveFrom.isAfter(today) ? rule.effectiveFrom : today;
    var count = 0;
    for (final day in occurrenceDays(
      rule.copyWith(effectiveFrom: from),
      through,
    )) {
      if (count >= perRule) break;
      if (occurrenceExists(snapshot, recurringOccurrenceId(rule.id, day.iso))) {
        continue;
      }
      found.add(UpcomingOccurrence(rule, day));
      count++;
    }
  }
  found.sort((a, b) {
    final byDay = a.day.compareTo(b.day);
    return byDay != 0 ? byDay : a.rule.id.compareTo(b.rule.id);
  });
  return List.unmodifiable(found);
}
