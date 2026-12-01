import 'package:meta/meta.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_write_plan.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';

/// Where one batch of the outbox stands (AD-20).
enum OutboxStatus {
  /// Not known to be on the server yet.
  pending,

  /// On the server: kept 30 days as a receipt.
  confirmed,

  /// Refused by the server: never sent again, kept until the user drops it
  /// or signs out.
  rejected;

  /// The status stored as [value], or `null` when [value] is not one.
  static OutboxStatus? fromName(Object? value) {
    for (final status in values) {
      if (status.name == value) return status;
    }
    return null;
  }
}

/// The trace one change of a batch leaves on the server (AD-20): its
/// operation, the path of its document and, for an operation with an edit
/// history entry, the path of that entry (`history:{write_id}`).
@immutable
final class OutboxMark {
  /// Creates a mark.
  const new({required this.op, required this.path, this.historyPath});

  /// What the change does.
  final WriteOp op;

  /// The path of the changed document from the database root.
  final String path;

  /// The path of the edit history entry the batch writes for the change,
  /// or `null` (a create, an account).
  final String? historyPath;

  @override
  bool operator ==(Object other) =>
      other is OutboxMark &&
      other.op == op &&
      other.path == path &&
      other.historyPath == historyPath;

  @override
  int get hashCode => Object.hash(op, path, historyPath);

  @override
  String toString() => 'OutboxMark(${op.wireName})';
}

/// What the device knows of one document of a batch the server took: its
/// path, the batch's `edited_at` and, when it was cheap to learn, the
/// server's `server_updated_at` (AD-20).
@immutable
final class OutboxReceipt {
  /// Creates a receipt.
  const new({required this.path, required this.editedAt, this.serverUpdatedAt});

  /// The path of the document.
  final String path;

  /// The `edited_at` of the batch, UTC.
  final DateTime editedAt;

  /// The `server_updated_at` of the batch's write, UTC, or `null` when not
  /// known.
  final DateTime? serverUpdatedAt;

  @override
  bool operator ==(Object other) =>
      other is OutboxReceipt &&
      other.path == path &&
      other.editedAt == editedAt &&
      other.serverUpdatedAt == serverUpdatedAt;

  @override
  int get hashCode => Object.hash(path, editedAt, serverUpdatedAt);

  @override
  String toString() => 'OutboxReceipt($editedAt, $serverUpdatedAt)';
}

/// One batch of `LedgerWriter` kept on the device, outside the Firestore
/// cache, until the server took or refused it (AD-20). Never leaves the
/// device: it holds the batch's content.
@immutable
final class OutboxEntry {
  /// Creates an entry.
  new({
    required this.writeId,
    required this.householdId,
    required this.uid,
    required this.editedAt,
    required this.cacheEpoch,
    required this.status,
    required List<PlannedWrite> writes,
    required List<OutboxMark> marks,
    required this.changeCount,
    this.confirmedAt,
    this.rejectedAt,
    List<OutboxReceipt> receipts = const [],
  }) : writes = List.unmodifiable(writes),
       marks = List.unmodifiable(marks),
       receipts = List.unmodifiable(receipts);

  /// The pending entry of [batch], written by [uid] in household
  /// [householdId] while the cache was at [cacheEpoch].
  factory fromPlanned(
    PlannedBatch batch, {
    required String householdId,
    required String uid,
    required int cacheEpoch,
  }) => OutboxEntry(
    writeId: batch.writeId,
    householdId: householdId,
    uid: uid,
    editedAt: batch.editedAt,
    cacheEpoch: cacheEpoch,
    status: OutboxStatus.pending,
    writes: batch.writes,
    marks: marksOf(batch),
    changeCount: batch.changes.length,
  );

  /// The batch's UUID v7, its `write_id`.
  final String writeId;

  /// The household written to.
  final String householdId;

  /// The uid of the writer.
  final String uid;

  /// The device time of the batch, UTC: its `edited_at`.
  final DateTime editedAt;

  /// The cache epoch when the batch went into the Firestore write queue
  /// (`CacheEpoch`).
  final int cacheEpoch;

  /// Where the batch stands.
  final OutboxStatus status;

  /// Every document write of the batch, as planned; none once confirmed:
  /// a receipt keeps no content (AD-15).
  final List<PlannedWrite> writes;

  /// The trace of each change of the batch.
  final List<OutboxMark> marks;

  /// How many changes the batch holds (`LedgerChange`s): what it adds to
  /// the pending count.
  final int changeCount;

  /// When the server took the batch (device time), for
  /// [OutboxStatus.confirmed].
  final DateTime? confirmedAt;

  /// When the server refused the batch (device time), for
  /// [OutboxStatus.rejected].
  final DateTime? rejectedAt;

  /// The receipts of a confirmed batch, one per mark.
  final List<OutboxReceipt> receipts;

  /// This entry, taken by the server at [at] with [receipts].
  /// Its writes (the content) are dropped: the receipt keeps only paths
  /// and times.
  OutboxEntry confirm(DateTime at, List<OutboxReceipt> receipts) => _with(
    status: OutboxStatus.confirmed,
    confirmedAt: at.toUtc(),
    receipts: receipts,
    writes: const [],
  );

  /// This entry, refused by the server at [at].
  OutboxEntry reject(DateTime at) =>
      _with(status: OutboxStatus.rejected, rejectedAt: at.toUtc());

  /// This entry, put in the write queue again while the cache was at
  /// [epoch].
  OutboxEntry inEpoch(int epoch) => _with(cacheEpoch: epoch);

  OutboxEntry _with({
    OutboxStatus? status,
    int? cacheEpoch,
    DateTime? confirmedAt,
    DateTime? rejectedAt,
    List<OutboxReceipt>? receipts,
    List<PlannedWrite>? writes,
  }) => OutboxEntry(
    writeId: writeId,
    householdId: householdId,
    uid: uid,
    editedAt: editedAt,
    cacheEpoch: cacheEpoch ?? this.cacheEpoch,
    status: status ?? this.status,
    writes: writes ?? this.writes,
    marks: marks,
    changeCount: changeCount,
    confirmedAt: confirmedAt ?? this.confirmedAt,
    rejectedAt: rejectedAt ?? this.rejectedAt,
    receipts: receipts ?? this.receipts,
  );

  /// The marks of [batch]: one per change, in order, with the path of its
  /// document and of its edit history entry when the batch writes one.
  static List<OutboxMark> marksOf(PlannedBatch batch) => [
    for (final change in batch.changes)
      () {
        final collection = switch (change) {
          TransactionChange() => transactionsCollection,
          AccountChange() => accountsCollection,
          AccountGroupChange() => accountGroupsCollection,
          CategoryChange() => categoriesCollection,
        };
        final historyId = companionId(change.id, 'history:${batch.writeId}');
        String? pathEndingWith(String suffix) {
          for (final write in batch.writes) {
            if (write.path.endsWith(suffix)) return write.path;
          }
          return null;
        }

        return OutboxMark(
          op: change.op,
          path:
              pathEndingWith('/$collection/${change.id}') ??
              '$collection/${change.id}',
          historyPath: pathEndingWith('/$historyCollection/$historyId'),
        );
      }(),
  ];

  /// The entry as JSON values: every moment and the server time tagged, so
  /// [fromJson] gives back the same writes.
  Map<String, Object?> toJson() => {
    'version': _version,
    'write_id': writeId,
    'household_id': householdId,
    'uid': uid,
    'edited_at': editedAt.microsecondsSinceEpoch,
    'cache_epoch': cacheEpoch,
    'status': status.name,
    'change_count': changeCount,
    'confirmed_at': confirmedAt?.microsecondsSinceEpoch,
    'rejected_at': rejectedAt?.microsecondsSinceEpoch,
    if (writes.isNotEmpty)
      'writes': [
        for (final write in writes)
          {
            'path': write.path,
            'merge': write.merge,
            'data': encodeOutboxValue(write.data),
          },
      ],
    'marks': [
      for (final mark in marks)
        {
          'op': mark.op.wireName,
          'path': mark.path,
          'history_path': mark.historyPath,
        },
    ],
    'receipts': [
      for (final receipt in receipts)
        {
          'path': receipt.path,
          'edited_at': receipt.editedAt.microsecondsSinceEpoch,
          'server_updated_at': receipt.serverUpdatedAt?.microsecondsSinceEpoch,
        },
    ],
  };

  /// The entry [json] holds, or `null` when it is not one (a broken or
  /// unknown record).
  static OutboxEntry? fromJson(Object? json) {
    try {
      if (json is! Map || json['version'] != _version) return null;
      final status = OutboxStatus.fromName(json['status']);
      if (status == null) return null;
      final writes = [
        for (final write
            in (json['writes'] ?? const <Object?>[]) as List<Object?>)
          () {
            final map = write! as Map<Object?, Object?>;
            final data = decodeOutboxValue(map['data']);
            if (data is! Map<String, Object?>) throw const FormatException();
            return PlannedWrite(
              path: map['path']! as String,
              data: data,
              merge: map['merge']! as bool,
            );
          }(),
      ];
      final marks = [
        for (final mark in json['marks'] as List<Object?>)
          () {
            final map = mark! as Map<Object?, Object?>;
            final op = WriteOp.fromWire(map['op']);
            if (op == null) throw const FormatException();
            return OutboxMark(
              op: op,
              path: map['path']! as String,
              historyPath: map['history_path'] as String?,
            );
          }(),
      ];
      final receipts = [
        for (final receipt in json['receipts'] as List<Object?>)
          () {
            final map = receipt! as Map<Object?, Object?>;
            return OutboxReceipt(
              path: map['path']! as String,
              editedAt: _time(map['edited_at'])!,
              serverUpdatedAt: _time(map['server_updated_at']),
            );
          }(),
      ];
      return OutboxEntry(
        writeId: json['write_id']! as String,
        householdId: json['household_id']! as String,
        uid: json['uid']! as String,
        editedAt: _time(json['edited_at'])!,
        cacheEpoch: json['cache_epoch']! as int,
        status: status,
        writes: writes,
        marks: marks,
        changeCount: json['change_count']! as int,
        confirmedAt: _time(json['confirmed_at']),
        rejectedAt: _time(json['rejected_at']),
        receipts: receipts,
      );
    } on Object {
      return null;
    }
  }

  static const int _version = 1;

  static DateTime? _time(Object? micros) => switch (micros) {
    null => null,
    final int value => DateTime.fromMicrosecondsSinceEpoch(value, isUtc: true),
    _ => throw const FormatException(),
  };

  @override
  String toString() => 'OutboxEntry(${status.name}, $changeCount)';
}

/// The key that tags a value [encodeOutboxValue] cannot put in JSON as it
/// is.
const String _tag = r'$outbox';

/// [value] (a planned write's data) as JSON values: a `DateTime` becomes
/// `{"$outbox": "time", "micros": …}` (UTC), [serverTime]
/// `{"$outbox": "server_time"}`, and a map that has the tag key itself is
/// wrapped in `{"$outbox": "map", "value": …}`.
Object? encodeOutboxValue(Object? value) => switch (value) {
  null || String() || bool() || int() || double() => value,
  final DateTime moment => {
    _tag: 'time',
    'micros': moment.toUtc().microsecondsSinceEpoch,
  },
  ServerTime() => const {_tag: 'server_time'},
  final Map<Object?, Object?> map => () {
    final encoded = {
      for (final entry in map.entries)
        '${entry.key}': encodeOutboxValue(entry.value),
    };
    return map.containsKey(_tag) ? {_tag: 'map', 'value': encoded} : encoded;
  }(),
  final List<Object?> list => [
    for (final item in list) encodeOutboxValue(item),
  ],
  _ => throw ArgumentError.value(value.runtimeType, 'value', 'not storable'),
};

/// The value [encodeOutboxValue] made [json] from. Throws a
/// [FormatException] when [json] is not one.
Object? decodeOutboxValue(Object? json) {
  switch (json) {
    case null || String() || bool() || int() || double():
      return json;
    case final List<Object?> list:
      return [for (final item in list) decodeOutboxValue(item)];
    case final Map<Object?, Object?> map:
      final tag = map[_tag];
      if (tag == null) {
        return <String, Object?>{
          for (final entry in map.entries)
            '${entry.key}': decodeOutboxValue(entry.value),
        };
      }
      switch (tag) {
        case 'time':
          final micros = map['micros'];
          if (micros is! int) throw const FormatException();
          return DateTime.fromMicrosecondsSinceEpoch(micros, isUtc: true);
        case 'server_time':
          return serverTime;
        case 'map':
          final inner = map['value'];
          if (inner is! Map<Object?, Object?>) throw const FormatException();
          return <String, Object?>{
            for (final entry in inner.entries)
              '${entry.key}': decodeOutboxValue(entry.value),
          };
      }
      throw const FormatException();
  }
  throw const FormatException();
}
