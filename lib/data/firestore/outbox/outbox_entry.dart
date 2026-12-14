import 'package:meta/meta.dart';
import 'package:our_money/data/firestore/firestore_currency_rates_repository.dart'
    show currenciesCollection;
import 'package:our_money/data/firestore/ledger_writer/history_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_write_plan.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/sync/sync_issues.dart';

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

  /// The ID of the changed document: the last segment of [path].
  String get documentId => path.substring(path.lastIndexOf('/') + 1);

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
/// server's `server_updated_at` (AD-20); and, once another edit overwrote
/// it (Story 3.12), when the user saw that and was told.
@immutable
final class OutboxReceipt {
  /// Creates a receipt.
  const new({
    required this.path,
    required this.editedAt,
    this.serverUpdatedAt,
    this.seenAt,
    this.announcedAt,
  });

  /// The path of the document.
  final String path;

  /// The `edited_at` of the batch, UTC.
  final DateTime editedAt;

  /// The `server_updated_at` of the batch's write, UTC, or `null` when not
  /// known.
  final DateTime? serverUpdatedAt;

  /// When the user opened the details of the document since (device time),
  /// or `null`.
  final DateTime? seenAt;

  /// When the user was told another edit overwrote it (device time), or
  /// `null`.
  final DateTime? announcedAt;

  /// The ID of the document: the last segment of [path].
  String get documentId => path.substring(path.lastIndexOf('/') + 1);

  /// This receipt, seen by the user at [at].
  OutboxReceipt seen(DateTime at) => OutboxReceipt(
    path: path,
    editedAt: editedAt,
    serverUpdatedAt: serverUpdatedAt,
    seenAt: at.toUtc(),
    announcedAt: announcedAt,
  );

  /// This receipt, told to the user at [at].
  OutboxReceipt announced(DateTime at) => OutboxReceipt(
    path: path,
    editedAt: editedAt,
    serverUpdatedAt: serverUpdatedAt,
    seenAt: seenAt,
    announcedAt: at.toUtc(),
  );

  @override
  bool operator ==(Object other) =>
      other is OutboxReceipt &&
      other.path == path &&
      other.editedAt == editedAt &&
      other.serverUpdatedAt == serverUpdatedAt &&
      other.seenAt == seenAt &&
      other.announcedAt == announcedAt;

  @override
  int get hashCode =>
      Object.hash(path, editedAt, serverUpdatedAt, seenAt, announcedAt);

  @override
  String toString() => 'OutboxReceipt($editedAt, $serverUpdatedAt)';
}

/// One batch of `LedgerWriter` kept on the device, outside the Firestore
/// cache, until the server took or refused it (AD-20). Never leaves the
/// device: it holds the batch's content.
///
/// A refused batch also keeps why ([reason], Story 3.12), the device clock's
/// lead on the server when that was measured ([clockOffset]), whether its
/// version is in the edit history ([rejectedVersionWritten]), and when the
/// user saw it and was told about it.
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
    this.reason,
    this.clockOffset,
    this.rejectedVersionWritten = false,
    this.seenAt,
    this.announcedAt,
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

  /// Why the server refused the batch; `null` until the device could tell
  /// (and for a batch not refused).
  final RejectReason? reason;

  /// How far the device clock was ahead of the server when [reason] was
  /// worked out (device time − server time); `null` when not measured.
  final Duration? clockOffset;

  /// Whether the batch's version is in the edit history on the server
  /// (`rejected_version`, for [RejectReason.olderEdit]).
  final bool rejectedVersionWritten;

  /// When the user opened the details of one of the batch's transactions
  /// (device time), or `null`.
  final DateTime? seenAt;

  /// When the user was told the batch was refused (device time), or
  /// `null`.
  final DateTime? announcedAt;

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

  /// This refused entry with the [reason] the server refused it for, and
  /// the device clock's lead [clockOffset] measured then.
  OutboxEntry classified(RejectReason reason, {Duration? clockOffset}) =>
      _with(reason: reason, clockOffset: clockOffset);

  /// This entry, its version written to the edit history.
  OutboxEntry withRejectedVersion() => _with(rejectedVersionWritten: true);

  /// This entry, seen by the user at [at].
  OutboxEntry seen(DateTime at) => _with(seenAt: at.toUtc());

  /// This entry, told to the user at [at].
  OutboxEntry announced(DateTime at) => _with(announcedAt: at.toUtc());

  /// This entry with its receipts as [receipts].
  OutboxEntry withReceipts(List<OutboxReceipt> receipts) =>
      _with(receipts: receipts);

  /// The batch stamped again as the new batch [writeId] at [editedAt]
  /// (Story 3.12: a batch refused for a fast clock, sent again once the
  /// clock is right, with the real time of the edit): every write gets the
  /// new `write_id` and `edited_at`, a delete its new `deleted_at`, an edit
  /// history entry its new ID (`history:{writeId}`), `id` and `created_at`;
  /// the marks follow. It is pending again, its reason forgotten.
  OutboxEntry restamped({required String writeId, required DateTime editedAt}) {
    final at = editedAt.toUtc();
    final old = this.editedAt;
    final renamed = <String, String>{};
    Object? moved(Object? value) =>
        value is DateTime && value.isAtSameMomentAs(old) ? at : value;
    final writes = <PlannedWrite>[];
    for (final write in this.writes) {
      final data = <String, Object?>{...write.data};
      data[LedgerFields.writeId] = writeId;
      data[LedgerFields.editedAt] = at;
      for (final key in const [
        LedgerFields.deletedAt,
        LedgerFields.createdAt,
      ]) {
        if (data.containsKey(key)) data[key] = moved(data[key]);
      }
      var path = write.path;
      final segments = path.split('/');
      final transactionId = data['transaction_id'];
      if (segments.length >= 2 &&
          segments[segments.length - 2] == historyCollection &&
          transactionId is String) {
        final id = companionId(transactionId, 'history:$writeId');
        path = [...segments.take(segments.length - 1), id].join('/');
        renamed[write.path] = path;
        data[LedgerFields.id] = id;
        for (final side in const ['before', 'after']) {
          final content = data[side];
          if (content is Map<String, Object?> &&
              content.containsKey(LedgerFields.deletedAt)) {
            data[side] = {
              ...content,
              LedgerFields.deletedAt: moved(content[LedgerFields.deletedAt]),
            };
          }
        }
      }
      writes.add(PlannedWrite(path: path, data: data, merge: write.merge));
    }
    return OutboxEntry(
      writeId: writeId,
      householdId: householdId,
      uid: uid,
      editedAt: at,
      cacheEpoch: cacheEpoch,
      status: OutboxStatus.pending,
      writes: writes,
      marks: [
        for (final mark in marks)
          OutboxMark(
            op: mark.op,
            path: mark.path,
            historyPath: mark.historyPath == null
                ? null
                : renamed[mark.historyPath] ?? mark.historyPath,
          ),
      ],
      changeCount: changeCount,
    );
  }

  /// The writes that keep the versions of this batch, refused as an older
  /// edit, in the edit history (`rejected_version`, AD-20, Story 3.12): for
  /// each edit history entry of the batch, a new entry in the same zone
  /// with the ID `companionId(transactionId, 'rejected:{this.writeId}')`,
  /// the same `transaction_id`, `before`, `after` (aliased as written),
  /// `created_by` and `created_at` (the losing edit's `edited_at`), with
  /// `rejected_version: true`, `write_op: update` and a new stamp: the new
  /// batch [writeId] at device time [now]. Each is a create, so writing
  /// them again is taken as done (AD-12).
  List<PlannedWrite> rejectedVersionWrites({
    required String writeId,
    required DateTime now,
  }) {
    final stamp = WriteStamp(
      writeOp: WriteOp.update,
      writeId: writeId,
      editedAt: now.toUtc(),
      updatedBy: uid,
    );
    return [
      for (final write in writes)
        if (_inHistory(write.path))
          if (HistoryDto.fromMap(write.data) case Ok(value: final entry))
            () {
              final id = companionId(
                entry.transactionId,
                'rejected:${this.writeId}',
              );
              final parent = write.path.substring(
                0,
                write.path.lastIndexOf('/'),
              );
              return PlannedWrite(
                path: '$parent/$id',
                data: HistoryDto(
                  id: id,
                  transactionId: entry.transactionId,
                  before: entry.before,
                  after: entry.after,
                  via: entry.via,
                  createdBy: entry.createdBy,
                  createdAt: entry.createdAt,
                  stamp: stamp,
                  extra: {...entry.extra, HistoryFields.rejectedVersion: true},
                ).toMap(),
                merge: false,
              );
            }(),
    ];
  }

  /// Whether every transaction this batch writes has an edit history entry
  /// in the batch, so [rejectedVersionWrites] keeps every version of it.
  /// Never for a batch that moves a transaction between zones (Story 6.5):
  /// the zone it was moving into does not hold it, so the batch stays for
  /// the user to look at.
  bool get historyKeepsEveryTransaction {
    if (writes.any(
      (write) => write.data[LedgerFields.writeOp] == WriteOp.moveOut.wireName,
    )) {
      return false;
    }
    final kept = <String>{
      for (final write in writes)
        if (_inHistory(write.path))
          if (write.data[HistoryFields.transactionId] case final String id) id,
    };
    return writes.every((write) {
      final segments = write.path.split('/');
      return segments.length < 2 ||
          segments[segments.length - 2] != transactionsCollection ||
          kept.contains(segments.last);
    });
  }

  static bool _inHistory(String path) {
    final segments = path.split('/');
    return segments.length >= 2 &&
        segments[segments.length - 2] == historyCollection;
  }

  OutboxEntry _with({
    OutboxStatus? status,
    int? cacheEpoch,
    DateTime? confirmedAt,
    DateTime? rejectedAt,
    List<OutboxReceipt>? receipts,
    List<PlannedWrite>? writes,
    RejectReason? reason,
    Duration? clockOffset,
    bool? rejectedVersionWritten,
    DateTime? seenAt,
    DateTime? announcedAt,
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
    reason: reason ?? this.reason,
    clockOffset: clockOffset ?? this.clockOffset,
    rejectedVersionWritten:
        rejectedVersionWritten ?? this.rejectedVersionWritten,
    seenAt: seenAt ?? this.seenAt,
    announcedAt: announcedAt ?? this.announcedAt,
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
          TemplateChange() => templatesCollection,
          RecurringRuleChange() => recurringRulesCollection,
          InstallmentPlanChange() => installmentPlansCollection,
          BudgetChange() => budgetsCollection,
          DayNoteChange() => dayNotesCollection,
          EventChange() => eventsCollection,
          EventGuestChange() => eventGuestsCollection,
          AttachmentChange() => attachmentsCollection,
          // The zone document `private/{membershipId}` (Story 6.1).
          PrivateZoneChange() => privateCollection,
          // A private gold type (Story 16.1).
          PrivateGoldTypeChange() => currenciesCollection,
          // A pin or repin of a transfer side (Story 6.3): a create is on
          // the server once the side exists, a repin once it carries the
          // batch's `write_id`.
          TransferSideChange() => transferSidesCollection,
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
    'reason': reason?.name,
    'clock_offset': clockOffset?.inMicroseconds,
    'rejected_version_written': rejectedVersionWritten,
    'seen_at': seenAt?.microsecondsSinceEpoch,
    'announced_at': announcedAt?.microsecondsSinceEpoch,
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
          'seen_at': receipt.seenAt?.microsecondsSinceEpoch,
          'announced_at': receipt.announcedAt?.microsecondsSinceEpoch,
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
              seenAt: _time(map['seen_at']),
              announcedAt: _time(map['announced_at']),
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
        reason: RejectReason.fromName(json['reason']),
        clockOffset: switch (json['clock_offset']) {
          null => null,
          final int micros => Duration(microseconds: micros),
          _ => throw const FormatException(),
        },
        rejectedVersionWritten: json['rejected_version_written'] == true,
        seenAt: _time(json['seen_at']),
        announcedAt: _time(json['announced_at']),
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
