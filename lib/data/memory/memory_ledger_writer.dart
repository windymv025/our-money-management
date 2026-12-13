import 'dart:async';

import 'package:our_money/data/firestore/firestore_currency_rates_repository.dart'
    show currenciesCollection;
import 'package:our_money/data/firestore/ledger_writer/gold_type_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_write_plan.dart';
import 'package:our_money/data/firestore/ledger_writer/private_zone_dto.dart';
import 'package:our_money/data/firestore/outbox/ledger_outbox.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/currency_rates.dart';
import 'package:our_money/domain/money/gold_type.dart';

/// A ledger server held in memory, for tests (AD-14): documents by path,
/// each batch applied whole or not at all, with the checks of the write
/// protocol the Firestore rules make (AD-12):
///
/// - `create` only on a missing document, every other operation only on an
///   existing one; `id`, `created_by`, `created_at` and `kind` never change;
/// - `updated_by` and `created_by` are the caller, `schema_version` never
///   goes back and is at least [minWriteSchema];
/// - `edited_at` at most 5 minutes after the server time, and for `update`
///   later than the stored one;
/// - a write sent again (same `write_id`, `edited_at` and `write_op`) is
///   taken when it changes nothing but `server_updated_at`;
/// - `delete` only on a live document and `restore` only on a deleted one,
///   within 30 days (accounts: any time), both changing only `deleted_at`
///   and the protocol fields;
/// - history entries are created once; a transfer side is created once,
///   then changed only by a `repin` that keeps its `side` (Story 6.3);
/// - a move of a transaction between zones (AD-22, Story 6.5): `move_out`
///   turns a live transaction its caller created into a tombstone
///   (`moved: true`, only the tombstone fields, `deleted_at` equal to
///   `edited_at`, a later `edited_at`), and only when the same batch leaves
///   the transaction alive in the other zone (the caller's private zone
///   for one leaving the shared book, the shared book for one leaving the
///   private zone) with the batch's `write_id` and `write_op` `create` or
///   `move_in`; `move_in` writes a live transaction over a tombstone its
///   caller created, only when the same batch leaves a `move_out`
///   tombstone of it with the batch's `write_id` in the other zone; a
///   tombstone takes nothing else (no create, update,
///   delete or restore), and no other write sets `moved`;
/// - account groups and categories live in the shared book only;
/// - a caller writes only their own private zone, and its zone document
///   (Story 6.1) changes only in `default_receiving_fund_id` and the
///   protocol fields.
///
/// A caller whose member document `households/{hid}/members/{uid}` exists
/// writes only while it is active, as an owner or editor, with writes not
/// locked ([memberCanWrite]); a caller without one may write (most tests
/// have none). The account references of the shared book and the content
/// checks (`kind`, a history entry's `transaction_id`, a transfer side's
/// `side` and `fund_id`) are not checked: the rules tests cover them.
///
/// Every stored change is announced on [changes]. While [reachable] is
/// false, the device cannot reach the server: writers queue their batches
/// ([whenReachable]) and sources deliver nothing; setting it back to true
/// applies the queued batches in order. The queue plays the Firestore SDK's
/// queue of pending writes, kept in its cache: [dropQueue] plays losing the
/// cache.
final class MemoryLedgerServer {
  /// Creates an empty server whose time comes from [clock].
  new({DateTime Function()? clock}) : clock = clock ?? DateTime.now;

  /// The server time, `request.time` of the rules. The time the server
  /// stamps (`server_updated_at`) always moves forward, by a microsecond at
  /// least, so two writes never share it.
  DateTime Function() clock;

  /// The lowest `schema_version` the server takes (`config/app`).
  int minWriteSchema = 1;

  final Map<String, Map<String, Object?>> _documents = {};
  final StreamController<String> _changes =
      StreamController<String>.broadcast();
  final StreamController<bool> _reachability =
      StreamController<bool>.broadcast();
  final List<void Function()> _queue = [];
  final List<Completer<void>> _drainWaiters = [];
  bool _reachable = true;
  DateTime? _lastStamp;

  /// The path of every document the server stores a change of.
  Stream<String> get changes => _changes.stream;

  /// Every change of [reachable].
  Stream<bool> get reachabilityChanges => _reachability.stream;

  /// Whether the device reaches the server.
  bool get reachable => _reachable;

  set reachable(bool value) {
    if (value == _reachable) return;
    _reachable = value;
    _reachability.add(value);
    while (_reachable && _queue.isNotEmpty) {
      _queue.removeAt(0)();
    }
    _tellDrained();
  }

  /// Whether some batch waits for the server to be reachable.
  bool get hasQueued => _queue.isNotEmpty;

  /// Completes once no batch waits any more ([hasQueued] is false).
  Future<void> whenQueueEmpty() {
    if (_queue.isEmpty) return Future.value();
    final done = Completer<void>();
    _drainWaiters.add(done);
    return done.future;
  }

  /// Drops every queued batch, as when the cache that held the SDK's
  /// pending writes is lost. Their writers never hear back.
  void dropQueue() {
    _queue.clear();
    _tellDrained();
  }

  void _tellDrained() {
    if (_queue.isNotEmpty) return;
    for (final waiter in _drainWaiters) {
      waiter.complete();
    }
    _drainWaiters.clear();
  }

  /// Runs [action] now when [reachable], otherwise once it is again, in
  /// the order of the calls.
  Future<T> whenReachable<T>(T Function() action) {
    if (_reachable && _queue.isEmpty) return Future.value(action());
    final done = Completer<T>();
    _queue.add(() => done.complete(action()));
    return done.future;
  }

  /// The time the server stamps now: [clock], moved past the last stamp.
  DateTime _stampNow() {
    var now = clock().toUtc();
    final last = _lastStamp;
    if (last != null && !now.isAfter(last)) {
      now = last.add(const Duration(microseconds: 1));
    }
    return _lastStamp = now;
  }

  /// Merges [fields] into the document at [path] without any check and
  /// stamps `server_updated_at` with the server time, as another device or
  /// a Command would.
  void serverWrite(String path, Map<String, Object?> fields) =>
      patch(path, {...fields, LedgerFields.serverUpdatedAt: _stampNow()});

  /// The stored document at [path], or `null`.
  Map<String, Object?>? document(String path) {
    final stored = _documents[path];
    return stored == null ? null : Map.unmodifiable(stored);
  }

  /// Every stored path.
  Iterable<String> get paths => _documents.keys;

  /// Merges [fields] into the document at [path] without any check, as a
  /// Command or a test would.
  void patch(String path, Map<String, Object?> fields) {
    _documents[path] = {...?_documents[path], ...fields};
    _changes.add(path);
  }

  /// Applies [writes] of the caller [uid], holding [membershipId], as one
  /// batch. Returns whether the server took it; when not, nothing changed.
  bool apply(
    List<PlannedWrite> writes, {
    required String uid,
    required String membershipId,
  }) {
    final now = _stampNow();
    if (writes.isNotEmpty) {
      final segments = writes.first.path.split('/');
      final member = segments.length > 1
          ? _documents['$householdsPath/${segments[1]}/members/$uid']
          : null;
      if (member != null && !memberCanWrite(member)) return false;
    }
    final staged = <String, Map<String, Object?>>{};
    // The tombstones of moves, each checked against the batch once it is
    // all staged, as the rules' `getAfter` does.
    final movedOut = <String>[];
    final movedIn = <String>[];
    // The receivers named by deleted categories (`replaced_by`, Story 3.18),
    // each checked against the batch once it is all staged.
    final receivers = <(String, String)>[];
    for (final write in writes) {
      final stored = staged[write.path] ?? _documents[write.path];
      final data = {
        for (final entry in write.data.entries)
          entry.key: entry.value is ServerTime ? now : entry.value,
      };
      final next = write.merge ? {...?stored, ...data} : data;
      final allowed = _allows(
        write.path,
        write.data,
        stored,
        next,
        now: now,
        uid: uid,
        membershipId: membershipId,
        movedOut: movedOut,
        movedIn: movedIn,
        receivers: receivers,
      );
      if (!allowed) return false;
      staged[write.path] = next;
    }
    for (final path in movedIn) {
      final written = staged[path]!;
      final other = _otherZonePath(path, membershipId);
      final left = other == null ? null : staged[other] ?? _documents[other];
      if (left == null ||
          left[LedgerFields.moved] != true ||
          left[LedgerFields.writeId] != written[LedgerFields.writeId] ||
          left[LedgerFields.writeOp] != WriteOp.moveOut.wireName) {
        return false;
      }
    }
    for (final (path, receiverId) in receivers) {
      final category = staged[path]!;
      final receiverPath = [
        ...path.split('/')..removeLast(),
        receiverId,
      ].join('/');
      final receiver = staged[receiverPath] ?? _documents[receiverPath];
      if (receiverId == category[LedgerFields.id] ||
          receiver == null ||
          receiver[LedgerFields.deletedAt] != null ||
          receiver['kind'] != category['kind']) {
        return false;
      }
    }
    for (final path in movedOut) {
      final tombstone = staged[path]!;
      final other = _otherZonePath(path, membershipId);
      final moved = other == null ? null : staged[other] ?? _documents[other];
      if (moved == null ||
          moved[LedgerFields.deletedAt] != null ||
          moved[LedgerFields.moved] != null ||
          moved[LedgerFields.writeId] != tombstone[LedgerFields.writeId] ||
          !_movedInOps.contains(moved[LedgerFields.writeOp])) {
        return false;
      }
    }
    _documents.addAll(staged);
    staged.keys.forEach(_changes.add);
    return true;
  }

  /// The rules of `private/{membershipId}/currencies/{code}`: a well-formed
  /// gold type, `kind` and `unit` unchanged, and only the editable fields
  /// changed.
  bool _allowsGoldType(
    String code,
    Map<String, Object?> sent,
    Map<String, Object?>? stored,
    Map<String, Object?> next,
  ) {
    if (sent[GoldTypeFields.serverUpdatedAt] is! ServerTime) return false;
    const editable = {
      GoldTypeFields.label,
      GoldTypeFields.priceKey,
      GoldTypeFields.fxToMain,
      GoldTypeFields.rateSource,
      GoldTypeFields.rateSourceAt,
      GoldTypeFields.serverUpdatedAt,
    };
    const known = {...editable, GoldTypeFields.kind, GoldTypeFields.unit};
    if (!next.keys.every(known.contains)) return false;
    if (stored != null &&
        !_changedKeys(stored, next).every(editable.contains)) {
      return false;
    }
    final parsed = goldTypeFromMap(
      code,
      next,
      const GoldTypeVisibility.private(''),
    );
    if (parsed is! Ok<GoldType, Failure>) return false;
    final type = parsed.value;
    return type.label.trim().isNotEmpty &&
        type.label.runes.length <= maxGoldLabelLength &&
        normalizeRateInput(type.fxToMain) == type.fxToMain;
  }

  bool _allows(
    String path,
    Map<String, Object?> sent,
    Map<String, Object?>? stored,
    Map<String, Object?> next, {
    required DateTime now,
    required String uid,
    required String membershipId,
    required List<String> movedOut,
    required List<String> movedIn,
    required List<(String, String)> receivers,
  }) {
    final segments = path.split('/');
    final zoneDocument =
        segments.length == 4 && segments[2] == privateCollection;
    final private =
        zoneDocument ||
        (segments.length == 6 && segments[2] == privateCollection);
    if (segments.length != 4 && !private) return false;
    if (segments.first != householdsPath) return false;
    if (private && segments[3] != membershipId) return false;
    final collection = segments[segments.length - 2];
    final id = segments.last;
    if (zoneDocument &&
        stored != null &&
        !_changedKeys(stored, next).every(
          (key) =>
              key == PrivateZoneFields.defaultReceivingFundId ||
              LedgerFields.protocol.contains(key),
        )) {
      return false;
    }
    // A private gold type has no protocol fields (Story 16.1); the rules
    // check it on its own.
    if (collection == currenciesCollection) {
      return private &&
          !zoneDocument &&
          _allowsGoldType(id, sent, stored, next);
    }
    if (collection == transferSidesCollection && !private) return false;
    if (collection == accountGroupsCollection && private) return false;
    if (collection == categoriesCollection && private) return false;
    if (collection == installmentPlansCollection && private) return false;
    if (collection == budgetsCollection && private) return false;
    if (collection == dayNotesCollection && private) return false;
    if (collection == eventsCollection && private) return false;
    if (collection == eventGuestsCollection && private) return false;
    if (!_collections.contains(collection) && !zoneDocument) return false;

    // `event_id` of an income or expense (Story 15.1): a string of at most 36
    // characters or null, and not on a transfer or a fee. No event is looked
    // up.
    if (collection == transactionsCollection) {
      final eventId = next[_eventId];
      if (eventId != null &&
          (eventId is! String ||
              eventId.isEmpty ||
              eventId.length > 36 ||
              next['kind'] == 'transfer' ||
              next[_feeOf] != null ||
              next[_origin] == 'fee')) {
        return false;
      }
    }

    // Every write.
    final editedAt = next[LedgerFields.editedAt];
    final schema = next[LedgerFields.schemaVersion];
    if (sent[LedgerFields.serverUpdatedAt] is! ServerTime) return false;
    if (next[LedgerFields.updatedBy] != uid) return false;
    if (editedAt is! DateTime || editedAt.isAfter(now.add(_maxSkew))) {
      return false;
    }
    if (schema is! int || schema < minWriteSchema) return false;
    final op = next[LedgerFields.writeOp];

    // `replaced_by` of a category (Story 3.18): null on create and restore,
    // unchanged by an update, set only by a delete, naming a live category
    // of the same kind (checked once the batch is staged).
    if (collection == categoriesCollection) {
      final to = next[_replacedBy];
      final storedTo = stored?[_replacedBy];
      final resend =
          stored != null &&
          next[LedgerFields.writeId] == stored[LedgerFields.writeId] &&
          editedAt == stored[LedgerFields.editedAt] &&
          op == stored[LedgerFields.writeOp];
      if (stored == null || op == WriteOp.restore.wireName) {
        if (to != null) return false;
      } else if (resend || op == WriteOp.update.wireName) {
        if (to != storedTo) return false;
      } else if (op == WriteOp.delete.wireName && to != null) {
        if (to is! String || to.contains('/')) return false;
        receivers.add((path, to));
      }
    }

    if (stored == null) {
      final opOk = collection == historyCollection
          ? _historyOps.contains(op)
          : op == WriteOp.create.wireName;
      return opOk &&
          next[LedgerFields.id] == id &&
          _validCreator(collection, next, uid) &&
          next[LedgerFields.createdAt] is DateTime &&
          (next[LedgerFields.deletedAt] == null ||
              (collection == transactionsCollection &&
                  next[_origin] == 'recurring' &&
                  next[LedgerFields.deletedAt] == editedAt)) &&
          next[LedgerFields.moved] == null;
    }

    if (collection == transactionsCollection) {
      final resend =
          next[LedgerFields.writeId] == stored[LedgerFields.writeId] &&
          editedAt == stored[LedgerFields.editedAt] &&
          op == stored[LedgerFields.writeOp] &&
          _changedKeys(
            stored,
            next,
          ).every((key) => key == LedgerFields.serverUpdatedAt);
      final keepsIdentity = _immutable.every(
        (key) => _deepEquals(stored[key], next[key]),
      );
      final storedSchema = stored[LedgerFields.schemaVersion];
      final schemaKept = storedSchema is! int || schema >= storedSchema;
      final storedEditedAt = stored[LedgerFields.editedAt];
      if (stored[LedgerFields.moved] == true) {
        // A tombstone takes only a move back in (or itself sent again).
        if (resend) return true;
        final ok =
            op == WriteOp.moveIn.wireName &&
            uid == stored[LedgerFields.createdBy] &&
            keepsIdentity &&
            schemaKept &&
            next[LedgerFields.moved] == null &&
            next[LedgerFields.deletedAt] == null;
        if (ok) movedIn.add(path);
        return ok;
      }
      if (op == WriteOp.moveOut.wireName) {
        if (resend) return true;
        final ok =
            stored[LedgerFields.deletedAt] == null &&
            uid == stored[LedgerFields.createdBy] &&
            keepsIdentity &&
            schemaKept &&
            next.keys.every(LedgerFields.tombstoneKeys.contains) &&
            next[LedgerFields.moved] == true &&
            next[LedgerFields.deletedAt] == editedAt &&
            storedEditedAt is DateTime &&
            editedAt.isAfter(storedEditedAt);
        if (ok) movedOut.add(path);
        return ok;
      }
      // A `move_in` over a live document is only its own write sent again.
      if (op == WriteOp.moveIn.wireName) return resend;
      if (next[LedgerFields.moved] != null) return false;
    }

    if (collection == transferSidesCollection) {
      // Only a repin changes a stored side (Story 6.3), keeping who made
      // it, when, and its side; a later edit, or the same repin sent again.
      final storedEditedAt = stored[LedgerFields.editedAt];
      final resend =
          next[LedgerFields.writeId] == stored[LedgerFields.writeId] &&
          editedAt == stored[LedgerFields.editedAt];
      return op == WriteOp.repin.wireName &&
          next[LedgerFields.id] == stored[LedgerFields.id] &&
          next[LedgerFields.createdBy] == stored[LedgerFields.createdBy] &&
          next[LedgerFields.createdAt] == stored[LedgerFields.createdAt] &&
          next[_side] == stored[_side] &&
          (resend ||
              (storedEditedAt is DateTime && editedAt.isAfter(storedEditedAt)));
    }
    if (collection == historyCollection) {
      return _changedKeys(
        stored,
        next,
      ).every((key) => key == LedgerFields.serverUpdatedAt);
    }
    if (collection == transactionsCollection) {
      // `origin` and `fee_of` never change (epic 3 retro, A5d).
      for (final key in const [_origin, _feeOf]) {
        if (stored[key] != next[key]) return false;
      }
      // A fee created again over its stored document (B2): taken when the
      // stored fee is deleted or this is the later edit; the caller becomes
      // its creator.
      if (op == WriteOp.create.wireName) {
        final storedEditedAt = stored[LedgerFields.editedAt];
        return stored[_origin] == 'fee' &&
            next[LedgerFields.id] == stored[LedgerFields.id] &&
            next['kind'] == stored['kind'] &&
            next[LedgerFields.createdBy] == uid &&
            next[LedgerFields.createdAt] is DateTime &&
            next[LedgerFields.deletedAt] == null &&
            (stored[LedgerFields.deletedAt] != null ||
                (next[LedgerFields.writeId] == stored[LedgerFields.writeId] &&
                    _changedKeys(
                      stored,
                      next,
                    ).every((key) => key == LedgerFields.serverUpdatedAt)) ||
                (storedEditedAt is DateTime &&
                    editedAt.isAfter(storedEditedAt)));
      }
    }
    for (final key in _immutable) {
      if (!_deepEquals(stored[key], next[key])) return false;
    }
    final storedSchema = stored[LedgerFields.schemaVersion];
    if (storedSchema is int && schema < storedSchema) return false;
    if (!_existingOps.contains(op)) return false;
    final resend =
        next[LedgerFields.writeId] == stored[LedgerFields.writeId] &&
        editedAt == stored[LedgerFields.editedAt] &&
        op == stored[LedgerFields.writeOp];
    // The same write sent again is taken only unchanged; otherwise it is
    // checked as any other write, like the rules do.
    final unchanged = _changedKeys(
      stored,
      next,
    ).every((key) => key == LedgerFields.serverUpdatedAt);
    if (resend && unchanged) return true;

    final wasDeleted = stored[LedgerFields.deletedAt] != null;
    final onlyDeletion = _changedKeys(stored, next).every(
      (key) =>
          _deletionKeys.contains(key) ||
          (collection == categoriesCollection && key == _replacedBy),
    );
    if (op == WriteOp.update.wireName) {
      final storedEditedAt = stored[LedgerFields.editedAt];
      return !wasDeleted &&
          next[LedgerFields.deletedAt] == null &&
          storedEditedAt is DateTime &&
          editedAt.isAfter(storedEditedAt);
    }
    if (op == WriteOp.delete.wireName) {
      return !wasDeleted &&
          next[LedgerFields.deletedAt] is DateTime &&
          onlyDeletion;
    }
    // Restore.
    final deletedOn = stored[LedgerFields.serverUpdatedAt];
    final inTime =
        collection == accountsCollection ||
        (deletedOn is DateTime && now.isBefore(deletedOn.add(_restoreWindow)));
    return wasDeleted &&
        next[LedgerFields.deletedAt] == null &&
        inTime &&
        onlyDeletion;
  }

  /// The creator of a new document is the caller, except for a recurring
  /// transaction (Story 8.2): it names the rule's creator and the caller as
  /// `generated_by`.
  static bool _validCreator(
    String collection,
    Map<String, Object?> next,
    String uid,
  ) {
    if (collection == transactionsCollection && next[_origin] == 'recurring') {
      return next[_generatedBy] == uid &&
          next[_ruleId] is String &&
          next[_ruleVersion] is int &&
          next[LedgerFields.createdBy] is String;
    }
    return next[LedgerFields.createdBy] == uid &&
        (collection != transactionsCollection ||
            (next[_ruleId] == null &&
                next[_ruleVersion] == null &&
                next[_generatedBy] == null));
  }

  static const Duration _maxSkew = Duration(minutes: 5);
  static const Duration _restoreWindow = Duration(days: 30);

  static const Set<String> _collections = {
    transactionsCollection,
    accountsCollection,
    accountGroupsCollection,
    categoriesCollection,
    templatesCollection,
    recurringRulesCollection,
    installmentPlansCollection,
    budgetsCollection,
    dayNotesCollection,
    eventsCollection,
    eventGuestsCollection,
    attachmentsCollection,
    historyCollection,
    transferSidesCollection,
  };

  static const String _origin = 'origin';
  static const String _feeOf = 'fee_of';
  static const String _eventId = 'event_id';
  static const String _ruleId = 'rule_id';
  static const String _ruleVersion = 'rule_version';
  static const String _generatedBy = 'generated_by';
  static const String _side = 'side';

  static final Set<String> _historyOps = {
    WriteOp.create.wireName,
    WriteOp.moveIn.wireName,
    ..._existingOps,
  };

  /// The `write_op` of the transaction a move leaves alive in its new zone.
  static final Set<String> _movedInOps = {
    WriteOp.create.wireName,
    WriteOp.moveIn.wireName,
  };

  /// The path of the transaction at [path] in the other zone of a move:
  /// the caller's private zone ([membershipId]) for one of the shared book,
  /// the shared book for one of a private zone; `null` for any other path.
  static String? _otherZonePath(String path, String membershipId) {
    final segments = path.split('/');
    if (segments.length == 4) {
      return [
        segments[0],
        segments[1],
        privateCollection,
        membershipId,
        segments[2],
        segments[3],
      ].join('/');
    }
    if (segments.length == 6 && segments[2] == privateCollection) {
      return [segments[0], segments[1], segments[4], segments[5]].join('/');
    }
    return null;
  }

  static final Set<String> _existingOps = {
    WriteOp.update.wireName,
    WriteOp.delete.wireName,
    WriteOp.restore.wireName,
  };

  static const List<String> _immutable = [
    LedgerFields.id,
    LedgerFields.createdBy,
    LedgerFields.createdAt,
    'kind',
  ];

  static const String _replacedBy = 'replaced_by';

  static const Set<String> _deletionKeys = {
    LedgerFields.deletedAt,
    ...LedgerFields.protocol,
  };

  static Iterable<String> _changedKeys(
    Map<String, Object?> before,
    Map<String, Object?> after,
  ) => {...before.keys, ...after.keys}.where(
    (key) =>
        before.containsKey(key) != after.containsKey(key) ||
        !_deepEquals(before[key], after[key]),
  );

  static bool _deepEquals(Object? a, Object? b) {
    if (a is Map && b is Map) {
      return a.length == b.length &&
          a.keys.every(
            (key) => b.containsKey(key) && _deepEquals(a[key], b[key]),
          );
    }
    if (a is List && b is List) {
      if (a.length != b.length) return false;
      for (var i = 0; i < a.length; i++) {
        if (!_deepEquals(a[i], b[i])) return false;
      }
      return true;
    }
    return a == b;
  }
}

/// [LedgerWriter] on a [MemoryLedgerServer], with the same write plan as
/// the Firestore writer (AD-14). Each batch reaches the server at once, or,
/// while the server is not reachable, once it is again, in order. With an
/// `outbox`, each batch is kept there before it is sent, and the outbox
/// learns how it ended, as with the Firestore writer.
final class MemoryLedgerWriter implements LedgerWriter {
  /// Creates the writer of `uid`, holding `membershipId`, in household
  /// [householdId] on `server`.
  new({
    required this._server,
    required String householdId,
    required this._uid,
    required this._membershipId,
    required AccountLookup accountLookup,
    this._outbox,
    DateTime Function()? clock,
    String Function()? newWriteId,
  }) : _householdId = householdId,
       _planner = LedgerWritePlanner(
         householdId: householdId,
         uid: _uid,
         membershipId: _membershipId,
         accountLookup: accountLookup,
         clock: clock ?? DateTime.now,
         newWriteId: newWriteId ?? newId,
       );

  final MemoryLedgerServer _server;
  final String _householdId;
  final String _uid;
  final String _membershipId;
  final LedgerOutbox? _outbox;
  final LedgerWritePlanner _planner;

  @override
  Future<Result<List<LedgerBatch>, Failure>> write(
    List<LedgerOperation> operations,
  ) async {
    final planned = _planner.plan(operations);
    switch (planned) {
      case Err(:final error):
        return Err(error);
      case Ok(value: final batches):
        final written = <LedgerBatch>[];
        final outbox = _outbox;
        for (final batch in batches) {
          if (outbox != null) await outbox.record(_householdId, _uid, batch);
          written.add(_apply(batch));
        }
        return Ok(written);
    }
  }

  LedgerBatch _apply(PlannedBatch planned) {
    final outcome = sendToMemoryServer(
      _server,
      planned.writes,
      uid: _uid,
      membershipId: _membershipId,
    );
    final outbox = _outbox;
    if (outbox != null) {
      unawaited(
        outcome.then((result) => outbox.committed(planned.writeId, result)),
      );
    }
    return LedgerBatch(
      writeId: planned.writeId,
      editedAt: planned.editedAt,
      changes: planned.changes,
      confirmed: outcome.then<Result<void, Failure>>(
        (result) => result == CommitOutcome.taken
            ? const Ok(null)
            : const Err(SyncRejectedFailure()),
      ),
    );
  }
}

/// Sends [writes] of [uid], holding [membershipId], to [server] as one
/// batch: at once, or once the server is reachable again, in order. A
/// batch refused because the server already has it counts as taken
/// ([PlannedWrite.isTakenIn], AD-12).
Future<CommitOutcome> sendToMemoryServer(
  MemoryLedgerServer server,
  List<PlannedWrite> writes, {
  required String uid,
  required String membershipId,
}) => server.whenReachable(() {
  final taken = server.apply(writes, uid: uid, membershipId: membershipId);
  final alreadyThere =
      !taken &&
      writes.every((write) => write.isTakenIn(server.document(write.path)));
  return taken || alreadyThere ? CommitOutcome.taken : CommitOutcome.refused;
});
