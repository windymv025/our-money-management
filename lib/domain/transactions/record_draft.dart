// The unsaved record form, kept on this device so it survives the app being
// stopped (Story 3.8, EXPERIENCE S11 "Bản nháp").

import 'package:meta/meta.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/transaction.dart';

/// What the record form holds before it is saved: the values as the user
/// left them, not checked.
@immutable
final class RecordDraft {
  /// Creates a draft.
  const new({
    required this.kind,
    required this.expression,
    required this.occurredOn,
    required this.minuteOfDay,
    this.categoryId,
    this.accountId,
    this.note = '',
    this.tags = const [],
    this.toAccountId,
    this.feeText = '',
    this.feeCategoryId,
    this.eventId,
  });

  /// The tab of the form: income, expense or transfer.
  final TransactionKind kind;

  /// The amount expression as typed (`350000+42000`).
  final String expression;

  /// The chosen category, or `null`.
  final String? categoryId;

  /// The chosen account (the source of a transfer), or `null`.
  final String? accountId;

  /// The chosen destination of a transfer, or `null`.
  final String? toAccountId;

  /// The transfer fee as typed in its field (`3.300`), or empty.
  final String feeText;

  /// The chosen category of the transfer fee, or `null`.
  final String? feeCategoryId;

  /// The chosen day.
  final CalendarDay occurredOn;

  /// The chosen time of day, in minutes after midnight (0 to 1439), device
  /// time.
  final int minuteOfDay;

  /// The note as typed.
  final String note;

  /// The tags as chosen.
  final List<String> tags;

  /// The chosen Đám tiệc (Story 15.3), or `null`.
  final String? eventId;

  @override
  bool operator ==(Object other) =>
      other is RecordDraft &&
      other.kind == kind &&
      other.expression == expression &&
      other.categoryId == categoryId &&
      other.accountId == accountId &&
      other.occurredOn == occurredOn &&
      other.minuteOfDay == minuteOfDay &&
      other.note == note &&
      _sameList(other.tags, tags) &&
      other.toAccountId == toAccountId &&
      other.feeText == feeText &&
      other.feeCategoryId == feeCategoryId &&
      other.eventId == eventId;

  @override
  int get hashCode => Object.hash(
    kind,
    expression,
    categoryId,
    accountId,
    occurredOn,
    minuteOfDay,
    note,
    Object.hashAll(tags),
    toAccountId,
    feeText,
    feeCategoryId,
    eventId,
  );

  @override
  String toString() =>
      'RecordDraft(${kind.wireName}, ${occurredOn.iso}, $minuteOfDay)';
}

bool _sameList(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Where the record form keeps its draft: on this device, one draft per
/// user and household, never on the server.
///
/// Every method never throws: a draft that cannot be read reads as none.
abstract interface class RecordDraftRepository {
  /// The draft of [uid] in [householdId], or `null` when there is none or
  /// it cannot be read.
  Future<RecordDraft?> read(String uid, String householdId);

  /// Keeps [draft] for [uid] in [householdId], replacing the one before.
  Future<void> save(String uid, String householdId, RecordDraft draft);

  /// Drops the draft of [uid] in [householdId].
  Future<void> clear(String uid, String householdId);

  /// Drops every draft on this device (at sign-out).
  Future<void> clearAll();
}
