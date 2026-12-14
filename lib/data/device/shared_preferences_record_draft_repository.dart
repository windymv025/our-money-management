import 'dart:convert';

import 'package:our_money/data/memory/memory_record_draft_repository.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/record_draft.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The start of every key of a record draft.
const String recordDraftKeyPrefix = 'ourmoney.record_draft.';

/// The key of the record draft of [uid] in [householdId].
String recordDraftKey(String uid, String householdId) =>
    '$recordDraftKeyPrefix$uid.$householdId';

/// [draft] as the JSON object kept on the device.
Map<String, Object?> recordDraftToJson(RecordDraft draft) => {
  'kind': draft.kind.wireName,
  'expression': draft.expression,
  'category_id': draft.categoryId,
  'account_id': draft.accountId,
  'occurred_on': draft.occurredOn.iso,
  'minute_of_day': draft.minuteOfDay,
  'note': draft.note,
  'tags': draft.tags,
  'to_account_id': draft.toAccountId,
  'fee_text': draft.feeText,
  'fee_category_id': draft.feeCategoryId,
  'event_id': draft.eventId,
};

/// The draft kept as [json], or `null` when it is not one (any field
/// missing or of the wrong type, a day or time out of range). The fields of
/// a transfer (Story 3.9) may be missing, as in a draft kept before them:
/// they read as their defaults.
RecordDraft? recordDraftFromJson(Object? json) {
  if (json is! Map<String, Object?>) return null;
  final kind = TransactionKind.fromWire(json['kind']);
  final expression = json['expression'];
  final categoryId = json['category_id'];
  final accountId = json['account_id'];
  final occurredOn = json['occurred_on'];
  final minuteOfDay = json['minute_of_day'];
  final note = json['note'];
  final tags = json['tags'];
  final toAccountId = json['to_account_id'];
  final feeText = json['fee_text'] ?? '';
  final feeCategoryId = json['fee_category_id'];
  final eventId = json['event_id'];
  if (kind == null) return null;
  if (expression is! String || note is! String) return null;
  if (categoryId is! String? || accountId is! String?) return null;
  if (toAccountId is! String? || feeCategoryId is! String?) return null;
  if (feeText is! String || eventId is! String?) return null;
  final day = occurredOn is String ? CalendarDay.tryParse(occurredOn) : null;
  if (day == null) return null;
  if (minuteOfDay is! int || minuteOfDay < 0 || minuteOfDay >= 24 * 60) {
    return null;
  }
  if (tags is! List<Object?> || tags.any((tag) => tag is! String)) {
    return null;
  }
  return RecordDraft(
    kind: kind,
    expression: expression,
    categoryId: categoryId,
    accountId: accountId,
    occurredOn: day,
    minuteOfDay: minuteOfDay,
    note: note,
    tags: List.unmodifiable(tags.cast<String>()),
    toAccountId: toAccountId,
    feeText: feeText,
    feeCategoryId: feeCategoryId,
    eventId: eventId,
  );
}

/// [RecordDraftRepository] in `shared_preferences` (`localStorage` on web):
/// a JSON string at [recordDraftKey]. It holds what the user typed (amount,
/// note, tags) on this device only, never on the server, and only until the
/// form is saved or discarded, or the user signs out.
///
/// Never throws: a draft that cannot be read is dropped and reads as none,
/// a failed save keeps nothing.
final class SharedPreferencesRecordDraftRepository
    implements RecordDraftRepository {
  /// Creates the repository; [preferences] defaults to a
  /// `SharedPreferencesAsync`, created at the first use.
  new({SharedPreferencesAsync Function()? preferences})
    : _create = preferences ?? SharedPreferencesAsync.new;

  final SharedPreferencesAsync Function() _create;
  SharedPreferencesAsync? _preferences;

  SharedPreferencesAsync get _store => _preferences ??= _create();

  @override
  Future<RecordDraft?> read(String uid, String householdId) async {
    final key = recordDraftKey(uid, householdId);
    String? text;
    try {
      text = await _store.getString(key);
    } on Object {
      return null;
    }
    if (text == null) return null;
    RecordDraft? draft;
    try {
      draft = recordDraftFromJson(jsonDecode(text));
    } on FormatException {
      draft = null;
    }
    if (draft == null) {
      // Broken: dropped, so it is never read again.
      try {
        await _store.remove(key);
      } on Object {
        // Read as none anyway.
      }
    }
    return draft;
  }

  @override
  Future<void> save(String uid, String householdId, RecordDraft draft) async {
    try {
      await _store.setString(
        recordDraftKey(uid, householdId),
        jsonEncode(recordDraftToJson(draft)),
      );
    } on Object {
      // Not kept: the form is not restored after a restart.
    }
  }

  @override
  Future<void> clear(String uid, String householdId) async {
    try {
      await _store.remove(recordDraftKey(uid, householdId));
    } on Object {
      // Left behind; dropped at sign-out at the latest.
    }
  }

  @override
  Future<void> clearAll() async {
    try {
      final keys = await _store.getKeys();
      final drafts = {
        for (final key in keys)
          if (key.startsWith(recordDraftKeyPrefix)) key,
      };
      if (drafts.isEmpty) return;
      await _store.clear(allowList: drafts);
    } on Object {
      // Never throws by contract.
    }
  }
}

/// [RecordDraftRepository] that keeps drafts in [_device] only while
/// [_keepOnDevice] says so, checked at each call; otherwise in memory only,
/// gone with the page: on a shared computer ("Máy dùng chung", the
/// Firestore cache in memory) nothing is kept on the device (AD-15).
final class SessionAwareRecordDraftRepository implements RecordDraftRepository {
  /// Creates the repository over [_device].
  new(this._device, {required this._keepOnDevice});

  final RecordDraftRepository _device;
  final bool Function() _keepOnDevice;
  final MemoryRecordDraftRepository _memory = MemoryRecordDraftRepository();

  bool _keeps() {
    try {
      return _keepOnDevice();
    } on Object {
      return true;
    }
  }

  RecordDraftRepository get _target => _keeps() ? _device : _memory;

  @override
  Future<RecordDraft?> read(String uid, String householdId) =>
      _target.read(uid, householdId);

  @override
  Future<void> save(String uid, String householdId, RecordDraft draft) =>
      _target.save(uid, householdId, draft);

  @override
  Future<void> clear(String uid, String householdId) =>
      _target.clear(uid, householdId);

  @override
  Future<void> clearAll() async {
    await _memory.clearAll();
    await _device.clearAll();
  }
}
