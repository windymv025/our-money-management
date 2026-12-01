import 'package:our_money/domain/transactions/record_draft.dart';

/// [RecordDraftRepository] in memory: for tests, and for a shared computer,
/// where nothing is kept on the device.
final class MemoryRecordDraftRepository implements RecordDraftRepository {
  /// Creates an empty repository.
  new();

  /// The stored drafts, by `{uid}/{householdId}`.
  final Map<String, RecordDraft> stored = {};

  @override
  Future<RecordDraft?> read(String uid, String householdId) async =>
      stored['$uid/$householdId'];

  @override
  Future<void> save(String uid, String householdId, RecordDraft draft) async {
    stored['$uid/$householdId'] = draft;
  }

  @override
  Future<void> clear(String uid, String householdId) async {
    stored.remove('$uid/$householdId');
  }

  @override
  Future<void> clearAll() async => stored.clear();
}
