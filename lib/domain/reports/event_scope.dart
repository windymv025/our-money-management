// Which transactions the reports count by their event (Story 15.3, FR-63):
// all of them (the default), all but those linked to an event, or only those
// of one event. Never written on a transaction.

import 'package:meta/meta.dart';
import 'package:our_money/domain/events/event_link.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/transaction.dart';

/// The choice "Đám tiệc" of the reports: [EventScope.all] ("Tất cả"),
/// [EventScope.excluded] ("Không tính Đám tiệc") or [EventScope.only] (one
/// event).
@immutable
final class EventScope {
  const new _(this.eventId, this._excluded);

  /// Only the transactions linked to event [id] count.
  const factory only(String id) = _OnlyScope;

  /// Every transaction counts, linked to an event or not.
  static const EventScope all = EventScope._(null, false);

  /// Transactions linked to an event do not count.
  static const EventScope excluded = EventScope._(null, true);

  /// The one event that counts, or `null`.
  final String? eventId;

  final bool _excluded;

  /// Whether every transaction counts.
  bool get isAll => eventId == null && !_excluded;

  /// Whether transactions of events are left out.
  bool get isExcluded => _excluded;

  /// Whether the transaction [transaction] counts under this scope.
  bool keeps(Transaction transaction) {
    if (isAll) return true;
    final linked = eventIdOf(transaction);
    return _excluded ? linked == null : linked == eventId;
  }

  @override
  bool operator ==(Object other) =>
      other is EventScope &&
      other.eventId == eventId &&
      other._excluded == _excluded;

  @override
  int get hashCode => Object.hash(eventId, _excluded);

  // An event ID only: no name.
  @override
  String toString() => isAll
      ? 'EventScope.all'
      : _excluded
      ? 'EventScope.excluded'
      : 'EventScope.only($eventId)';
}

final class _OnlyScope extends EventScope {
  const new(String id) : super._(id, false);
}

/// How many transactions of [snapshot] from [from] to [to] that show
/// ([ledgerVisibility]) are linked to an event: what "Không tính Đám tiệc"
/// leaves out, for the note of the reports.
int eventTransactionCount(
  LedgerSnapshot snapshot, {
  required CalendarDay from,
  required CalendarDay to,
}) {
  var count = 0;
  for (final transaction in snapshot.transactions) {
    if (eventIdOf(transaction) == null) continue;
    final day = transaction.occurredOn;
    if (day.compareTo(from) < 0 || day.compareTo(to) > 0) continue;
    if (!ledgerVisibility(transaction, snapshot).isShown) continue;
    count++;
  }
  return count;
}
