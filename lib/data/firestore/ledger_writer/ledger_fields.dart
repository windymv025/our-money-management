// Field and collection names of the ledger documents, shared by the DTOs,
// the write plan and both adapters (AD-12, AD-20). No SDK import here: the
// memory adapter uses it too.

import 'package:meta/meta.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/period/calendar_day.dart';

/// The `schema_version` every document written by this app carries. Raise
/// it only together with `config/app.min_write_schema` (AD-12).
const int ledgerSchemaVersion = 1;

/// Stands for the server time in a planned write; the Firestore adapter
/// turns it into `FieldValue.serverTimestamp()`, the memory server into its
/// own clock.
final class ServerTime {
  const new _();

  @override
  String toString() => 'serverTime';
}

/// The server time placeholder of `server_updated_at`.
const ServerTime serverTime = ServerTime._();

/// Collection of the households.
const String householdsPath = 'households';

/// Collection under a household that holds the private zones (AD-3).
const String privateCollection = 'private';

/// Ledger collection of transactions.
const String transactionsCollection = 'transactions';

/// Ledger collection of accounts.
const String accountsCollection = 'accounts';

/// Ledger collection of account groups (shared book only, Story 3.4).
const String accountGroupsCollection = 'account_groups';

/// Ledger collection of categories (shared book only, Story 3.6).
const String categoriesCollection = 'categories';

/// Ledger collection of transaction templates (shared book only, Story
/// 3.14).
const String templatesCollection = 'templates';

/// Ledger collection of recurring rules (shared book or private zone, Story
/// 8.1).
const String recurringRulesCollection = 'recurring_rules';

/// Ledger collection of budgets (shared book only, Story 10.1).
const String budgetsCollection = 'budgets';

/// Ledger collection of day notes (shared book only, Story 11.3).
const String dayNotesCollection = 'day_notes';

/// Ledger collection of events, Đám tiệc (shared book only, Story 15.1).
const String eventsCollection = 'events';

/// Ledger collection of event guests, Khách mời (shared book only, Story
/// 15.1).
const String eventGuestsCollection = 'event_guests';

/// Ledger collection of receipt photos (both zones, Story 11.4).
const String attachmentsCollection = 'attachments';

/// Ledger collection of installment plans (shared book only, Story 7.3).
const String installmentPlansCollection = 'installment_plans';

/// Ledger collection of edit history entries.
const String historyCollection = 'history';

/// Ledger collection of the private side of mixed transfers (private zone
/// only).
const String transferSidesCollection = 'transfer_sides';

/// The prefix of the private fund alias `pf:{membership_id}` (AD-4).
const String privateFundPrefix = 'pf:';

/// The alias of the private fund of [membershipId].
String privateFundAlias(String membershipId) =>
    '$privateFundPrefix$membershipId';

/// The document path of the zone: the shared book `households/{hid}` when
/// [membershipId] is `null`, otherwise the private zone
/// `households/{hid}/private/{membershipId}`.
String ledgerZonePath(String householdId, String? membershipId) =>
    membershipId == null
    ? '$householdsPath/$householdId'
    : '$householdsPath/$householdId/$privateCollection/$membershipId';

/// Names of the fields of the write protocol and of the identity fields.
abstract final class LedgerFields {
  /// The document ID, equal to the last path segment.
  static const String id = 'id';

  /// What the last write did (`WriteOp.wireName`).
  static const String writeOp = 'write_op';

  /// The UUID v7 of the batch of the last write.
  static const String writeId = 'write_id';

  /// The device time of the last write.
  static const String editedAt = 'edited_at';

  /// The uid of the last writer.
  static const String updatedBy = 'updated_by';

  /// The schema version the last writer knew.
  static const String schemaVersion = 'schema_version';

  /// The server time of the last write.
  static const String serverUpdatedAt = 'server_updated_at';

  /// The uid of the creator; never changes.
  static const String createdBy = 'created_by';

  /// When the document was created; never changes.
  static const String createdAt = 'created_at';

  /// When the document was soft-deleted, or `null`.
  static const String deletedAt = 'deleted_at';

  /// `true` on the tombstone a transaction leaves in the zone it moved out
  /// of (`write_op: move_out`, AD-22, Story 6.5); absent otherwise. A
  /// tombstone holds only `id`, `kind`, `created_by`, `created_at`, this,
  /// `deleted_at` and the protocol fields ([tombstoneKeys]), and is never
  /// restored.
  static const String moved = 'moved';

  /// Every field of a `move_out` tombstone.
  static const List<String> tombstoneKeys = [
    id,
    'kind',
    createdBy,
    createdAt,
    moved,
    deletedAt,
    ...protocol,
  ];

  /// The fields every write sets (AD-12). A history entry keeps a
  /// transaction's content without them.
  static const List<String> protocol = [
    writeOp,
    writeId,
    editedAt,
    updatedBy,
    schemaVersion,
    serverUpdatedAt,
  ];
}

/// The fields of the write protocol on one document (AD-12).
@immutable
final class WriteStamp {
  /// Creates a stamp. A stamp built for a write has no [serverUpdatedAt]:
  /// the server sets it.
  const new({
    required this.writeOp,
    required this.writeId,
    required this.editedAt,
    required this.updatedBy,
    this.schemaVersion = ledgerSchemaVersion,
    this.serverUpdatedAt,
  });

  /// Reads the stamp of a stored document, or returns [InvalidDataFailure].
  ///
  /// `server_updated_at` may be `null` or [serverTime]: a write still on its
  /// way to the server.
  static Result<WriteStamp, Failure> fromMap(Map<String, Object?> map) {
    final reader = FieldReader(map);
    final writeOp = WriteOp.fromWire(map[LedgerFields.writeOp]);
    final stamp = WriteStamp(
      writeOp: writeOp ?? WriteOp.create,
      writeId: reader.string(LedgerFields.writeId),
      editedAt: reader.time(LedgerFields.editedAt),
      updatedBy: reader.string(LedgerFields.updatedBy),
      schemaVersion: reader.integer(LedgerFields.schemaVersion),
      serverUpdatedAt: map[LedgerFields.serverUpdatedAt] is ServerTime
          ? null
          : reader.optionalTime(LedgerFields.serverUpdatedAt),
    );
    if (writeOp == null || !reader.ok) return const Err(InvalidDataFailure());
    return Ok(stamp);
  }

  /// What the write did.
  final WriteOp writeOp;

  /// The UUID v7 of the batch.
  final String writeId;

  /// The device time of the batch, UTC.
  final DateTime editedAt;

  /// The uid of the writer.
  final String updatedBy;

  /// The schema version of the writer.
  final int schemaVersion;

  /// The server time of a stored write; `null` before the server has it.
  final DateTime? serverUpdatedAt;

  /// The protocol fields; `server_updated_at` is [serverTime] when
  /// [serverUpdatedAt] is `null`.
  Map<String, Object?> toMap() => {
    LedgerFields.writeOp: writeOp.wireName,
    LedgerFields.writeId: writeId,
    LedgerFields.editedAt: editedAt.toUtc(),
    LedgerFields.updatedBy: updatedBy,
    LedgerFields.schemaVersion: schemaVersion,
    LedgerFields.serverUpdatedAt: serverUpdatedAt?.toUtc() ?? serverTime,
  };
}

/// Reads typed fields of a document map for a DTO. A missing or wrong
/// field returns a placeholder and turns [ok] false, so a DTO reads every
/// field and then checks [ok] once.
final class FieldReader {
  /// Creates a reader of [map].
  new(this._map);

  final Map<String, Object?> _map;
  bool _ok = true;

  /// Whether every field read so far was present with the right type.
  bool get ok => _ok;

  T _fail<T>(T placeholder) {
    _ok = false;
    return placeholder;
  }

  /// A required string.
  String string(String key) => switch (_map[key]) {
    final String value => value,
    _ => _fail(''),
  };

  /// A string, or `null` when absent or `null`.
  String? optionalString(String key) => switch (_map[key]) {
    null => null,
    final String value => value,
    _ => _fail(null),
  };

  /// A required whole number.
  int integer(String key) => switch (_map[key]) {
    final int value => value,
    _ => _fail(0),
  };

  /// A whole number, or `null` when absent or `null`.
  int? optionalInteger(String key) => switch (_map[key]) {
    null => null,
    final int value => value,
    _ => _fail(null),
  };

  /// A required number, whole or not (Firestore may return a whole double
  /// as an `int`).
  double number(String key) => switch (_map[key]) {
    final num value => value.toDouble(),
    _ => _fail(0),
  };

  /// A number, or `null` when absent or `null`.
  double? optionalNumber(String key) => switch (_map[key]) {
    null => null,
    final num value => value.toDouble(),
    _ => _fail(null),
  };

  /// A required day written `YYYY-MM-DD`.
  CalendarDay day(String key) {
    final value = _map[key];
    final parsed = value is String ? CalendarDay.tryParse(value) : null;
    return parsed ?? _fail(CalendarDay(1970, 1, 1));
  }

  /// A required bool.
  bool boolean(String key) => switch (_map[key]) {
    final bool value => value,
    _ => _fail(false),
  };

  /// A bool, or `null` when absent or `null`.
  bool? optionalBoolean(String key) => switch (_map[key]) {
    null => null,
    final bool value => value,
    _ => _fail(null),
  };

  /// A required moment, in UTC.
  DateTime time(String key) => switch (_map[key]) {
    final DateTime value => value.toUtc(),
    _ => _fail(DateTime.utc(1970)),
  };

  /// A moment in UTC, or `null` when absent or `null`.
  DateTime? optionalTime(String key) => switch (_map[key]) {
    null => null,
    final DateTime value => value.toUtc(),
    _ => _fail(null),
  };

  /// A required list of strings.
  List<String> strings(String key) => switch (_map[key]) {
    final List<Object?> value when value.every((item) => item is String) =>
      List.unmodifiable(value.cast<String>()),
    _ => _fail(const []),
  };

  /// A map with string keys, or `null` when absent or `null`.
  Map<String, Object?>? optionalMap(String key) => switch (_map[key]) {
    null => null,
    final Map<Object?, Object?> value
        when value.keys.every((k) => k is String) =>
      Map.unmodifiable(value.cast<String, Object?>()),
    _ => _fail(null),
  };

  /// A required map with string keys.
  Map<String, Object?> map(String key) =>
      optionalMap(key) ?? _fail(const <String, Object?>{});

  /// The entries of the map whose keys are not in [known], to write back
  /// as they are.
  Map<String, Object?> extra(Iterable<String> known) {
    final knownKeys = known.toSet();
    return Map.unmodifiable({
      for (final entry in _map.entries)
        if (!knownKeys.contains(entry.key)) entry.key: entry.value,
    });
  }
}
