// The sync core shared by the Firestore and memory ledger sources (AD-4,
// AD-21). No SDK import here: the memory adapter uses it too.

import 'dart:async';

import 'package:meta/meta.dart';
import 'package:our_money/data/firestore/ledger_writer/account_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/account_group_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/category_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/ledger_writer/transaction_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/transfer_side_dto.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_group.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/services/error_reporter.dart';

/// The collection a [LedgerChannel] reads.
String channelCollection(LedgerChannel channel) => switch (channel) {
  LedgerChannel.sharedAccounts ||
  LedgerChannel.privateAccounts => accountsCollection,
  LedgerChannel.sharedTransactions ||
  LedgerChannel.privateTransactions => transactionsCollection,
  LedgerChannel.privateTransferSides => transferSidesCollection,
  LedgerChannel.sharedAccountGroups => accountGroupsCollection,
  LedgerChannel.sharedCategories => categoriesCollection,
};

/// The collection path of [channel] in [scope], from the database root.
String channelPath(LedgerScope scope, LedgerChannel channel) {
  final zone = channel.isPrivate ? scope.membershipId : null;
  return '${ledgerZonePath(scope.householdId, zone)}/'
      '${channelCollection(channel)}';
}

/// Fixed `reason` of every [LedgerReadError] report.
const String ledgerReadErrorReason = 'ledger document unreadable';

/// Reported once per ledger document the sync cannot read. Holds only the
/// [collection] name: never the document ID or content (AD-15).
@immutable
final class LedgerReadError implements Exception {
  /// Creates the report for a document of [collection].
  const new(this.collection);

  /// `accounts`, `transactions`, `transfer_sides`, `account_groups` or
  /// `categories`.
  final String collection;

  @override
  String toString() => 'LedgerReadError($collection)';
}

/// One ledger document as a channel delivered it.
@immutable
final class RawLedgerDoc {
  /// Creates the document [id] with [data].
  const new(this.id, this.data, {this.serverMicros});

  /// The document ID.
  final String id;

  /// The fields, moments as UTC `DateTime`s.
  final Map<String, Object?> data;

  /// `server_updated_at` in microseconds since the epoch, exact; `null`
  /// while the write is still on its way to the server.
  final int? serverMicros;
}

/// What one channel delivered at once.
@immutable
final class ChannelSnapshot {
  /// Creates a snapshot of [docs].
  const new(
    this.docs, {
    this.fromCache = false,
    this.hasPendingWrites = false,
    this.replaceAll = false,
    this.base = false,
  });

  /// The documents: every document of a listener snapshot, or of a full
  /// read.
  final List<RawLedgerDoc> docs;

  /// Whether the documents came from the cache and not from the server.
  final bool fromCache;

  /// Whether the documents include writes not yet on the server.
  final bool hasPendingWrites;

  /// Whether [docs] is the whole channel (a full read from the server),
  /// replacing what the channel had.
  final bool replaceAll;

  /// Whether [docs] is the base read from the cache before the listener:
  /// it fills the channel but is not its first load.
  final bool base;
}

/// The pure Dart core of a ledger source (AD-21), for one [LedgerScope]:
///
/// - takes each channel's snapshots ([apply]), skipping a document it has
///   at the same `(id, server_updated_at)`;
/// - keeps each channel's mark: the highest `server_updated_at` of a
///   snapshot neither from the cache nor with pending writes, never going
///   back;
/// - turns the documents into entities (AD-4): accounts of the shared book
///   are [SharedVisibility], those of the private zone
///   `PrivateVisibility(me)`; a shared-book side `pf:me` is the fund of
///   `transfer_sides/{txId}` when that is known, `PrivateFundOf(me)` until
///   then; any other `pf:{m}` is `PrivateFundOf(m)`;
/// - sends a [LedgerSourceState] on [states] whenever something changed.
///
/// A document it cannot read is left out and reported once to [reporter]
/// with its collection name only.
final class LedgerFeed {
  /// Creates the feed of [scope].
  new(this.scope, {this.reporter});

  /// Whose ledger this is.
  final LedgerScope scope;

  /// Receives a [LedgerReadError] once per unreadable document.
  final ErrorReporter? reporter;

  final Map<LedgerChannel, Map<String, RawLedgerDoc>> _docs = {
    for (final channel in LedgerChannel.values) channel: {},
  };
  final Map<LedgerChannel, int> _marks = {};
  final Set<LedgerChannel> _loaded = {};
  final Set<LedgerChannel> _serverSynced = {};
  final Set<String> _reported = {};

  final Map<String, Account> _accounts = {};
  final Map<String, EntryStamp> _accountStamps = {};
  final Map<String, TransactionDto> _sharedDtos = {};
  final Map<String, Transaction> _sharedTransactions = {};
  final Map<String, Transaction> _privateTransactions = {};
  final Map<String, EntryStamp> _sharedStamps = {};
  final Map<String, EntryStamp> _privateStamps = {};
  final Map<String, String> _sideFunds = {};
  final Map<String, AccountGroup> _groups = {};
  final Map<String, EntryStamp> _groupStamps = {};
  final Map<String, Category> _categories = {};
  final Map<String, EntryStamp> _categoryStamps = {};

  final StreamController<LedgerSourceState> _states =
      StreamController<LedgerSourceState>.broadcast();
  LedgerSourceState _state = LedgerSourceState.empty;
  bool _closed = false;

  /// The state now.
  LedgerSourceState get state => _state;

  /// Every new state.
  Stream<LedgerSourceState> get states => _states.stream;

  /// [state] first, then every new state.
  Stream<LedgerSourceState> watch() {
    late final StreamController<LedgerSourceState> controller;
    StreamSubscription<LedgerSourceState>? changes;
    controller = StreamController<LedgerSourceState>(
      onListen: () {
        controller.add(_state);
        if (_closed) {
          unawaited(controller.close());
          return;
        }
        changes = _states.stream.listen(
          controller.add,
          onDone: controller.close,
        );
      },
      onCancel: () => changes?.cancel(),
    );
    return controller.stream;
  }

  /// The mark of [channel] in microseconds; 0 before any.
  int mark(LedgerChannel channel) => _marks[channel] ?? 0;

  /// Starts [channel] from [micros], a mark saved earlier. Never lowers the
  /// mark.
  void startFrom(LedgerChannel channel, int micros) {
    if (micros > mark(channel)) _marks[channel] = micros;
  }

  /// How many documents [channel] holds, unreadable ones included.
  int count(LedgerChannel channel) => _docs[channel]!.length;

  /// Whether [channel] delivered a snapshot from the server.
  bool isServerSynced(LedgerChannel channel) => _serverSynced.contains(channel);

  /// Takes [snapshot] of [channel]; returns whether the state changed.
  bool apply(LedgerChannel channel, ChannelSnapshot snapshot) {
    if (_closed) return false;
    final docs = _docs[channel]!;
    var changed = false;
    if (snapshot.replaceAll) {
      changed = _replace(channel, snapshot.docs) || changed;
    } else {
      for (final doc in snapshot.docs) {
        final known = docs[doc.id];
        if (known != null && _sameVersion(known, doc)) continue;
        docs[doc.id] = doc;
        _read(channel, doc);
        changed = true;
      }
    }
    if (!snapshot.base && _loaded.add(channel)) changed = true;
    if (!snapshot.fromCache && !snapshot.hasPendingWrites) {
      if (_serverSynced.add(channel)) changed = true;
      var highest = mark(channel);
      for (final doc in snapshot.docs) {
        final micros = doc.serverMicros;
        if (micros != null && micros > highest) highest = micros;
      }
      _marks[channel] = highest;
    }
    if (changed) _publish();
    return changed;
  }

  /// Stops sending states.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _states.close();
  }

  /// Replaces the documents of [channel] with [docs], a full read from the
  /// server, keeping what is newer than it: a pending write, a version with
  /// a later `server_updated_at`, and a document missing from the read but
  /// written after the newest one in it.
  bool _replace(LedgerChannel channel, List<RawLedgerDoc> docs) {
    final current = _docs[channel]!;
    var newest = 0;
    for (final doc in docs) {
      final micros = doc.serverMicros;
      if (micros != null && micros > newest) newest = micros;
    }
    var changed = false;
    final incoming = {for (final doc in docs) doc.id: doc};
    for (final id in current.keys.toList()) {
      if (incoming.containsKey(id)) continue;
      final micros = current[id]!.serverMicros;
      if (micros == null || micros > newest) continue;
      current.remove(id);
      _forget(channel, id);
      changed = true;
    }
    for (final doc in docs) {
      final known = current[doc.id];
      if (known != null) {
        if (_sameVersion(known, doc)) continue;
        final knownMicros = known.serverMicros;
        final micros = doc.serverMicros;
        if (knownMicros == null) continue;
        if (micros != null && knownMicros > micros) continue;
      }
      current[doc.id] = doc;
      _read(channel, doc);
      changed = true;
    }
    return changed;
  }

  /// Whether [a] and [b] are the same version: the same
  /// `server_updated_at`, or both pending with the same `write_id`.
  static bool _sameVersion(RawLedgerDoc a, RawLedgerDoc b) =>
      a.serverMicros == b.serverMicros &&
      (a.serverMicros != null ||
          a.data[LedgerFields.writeId] == b.data[LedgerFields.writeId]);

  /// Turns [doc] of [channel] into its entity.
  void _read(LedgerChannel channel, RawLedgerDoc doc) {
    final id = doc.id;
    final data = doc.data;
    final sameId = data[LedgerFields.id] == id;
    switch (channel) {
      case LedgerChannel.sharedAccounts || LedgerChannel.privateAccounts:
        final dto = sameId ? AccountDto.fromMap(data) : null;
        if (dto case Ok(value: final account)) {
          _accounts[id] = account.toAccount(
            channel.isPrivate
                ? AccountVisibility.private(scope.membershipId)
                : const AccountVisibility.shared(),
          );
          _accountStamps[id] = EntryStamp(
            account.stamp.writeId,
            account.stamp.editedAt,
          );
        } else {
          _forget(channel, id);
          _report(channel, id);
        }
      case LedgerChannel.sharedTransactions:
        final dto = sameId ? TransactionDto.fromMap(data) : null;
        if (dto case Ok(:final value)) {
          _sharedDtos[id] = value;
          _resolveShared(id);
        } else {
          _forget(channel, id);
          _report(channel, id);
        }
      case LedgerChannel.privateTransactions:
        final dto = sameId ? TransactionDto.fromMap(data) : null;
        if (dto case Ok(value: final stored)) {
          // A private zone holds real account IDs only, never an alias.
          final transaction = stored.toTransaction(AccountRef.owned);
          if (transaction case Ok(:final value)) {
            _privateTransactions[id] = value;
            _privateStamps[id] = EntryStamp(
              stored.stamp.writeId,
              stored.stamp.editedAt,
            );
            return;
          }
        }
        _forget(channel, id);
        _report(channel, id);
      case LedgerChannel.privateTransferSides:
        final dto = sameId ? TransferSideDto.fromMap(data) : null;
        if (dto case Ok(:final value)) {
          _sideFunds[id] = value.fundId;
        } else {
          _forget(channel, id);
          _report(channel, id);
        }
        // A side that comes after its transfer resolves it again.
        if (_sharedDtos.containsKey(id)) _resolveShared(id);
      case LedgerChannel.sharedAccountGroups:
        final dto = sameId ? AccountGroupDto.fromMap(data) : null;
        if (dto case Ok(value: final group)) {
          _groups[id] = group.toGroup();
          _groupStamps[id] = EntryStamp(
            group.stamp.writeId,
            group.stamp.editedAt,
          );
        } else {
          _forget(channel, id);
          _report(channel, id);
        }
      case LedgerChannel.sharedCategories:
        final dto = sameId ? CategoryDto.fromMap(data) : null;
        if (dto case Ok(value: final category)) {
          _categories[id] = category.toCategory();
          _categoryStamps[id] = EntryStamp(
            category.stamp.writeId,
            category.stamp.editedAt,
          );
        } else {
          _forget(channel, id);
          _report(channel, id);
        }
    }
  }

  /// Removes the entity of document [id] of [channel].
  void _forget(LedgerChannel channel, String id) {
    switch (channel) {
      case LedgerChannel.sharedAccounts || LedgerChannel.privateAccounts:
        _accounts.remove(id);
        _accountStamps.remove(id);
      case LedgerChannel.sharedTransactions:
        _sharedDtos.remove(id);
        _sharedTransactions.remove(id);
        _sharedStamps.remove(id);
      case LedgerChannel.privateTransactions:
        _privateTransactions.remove(id);
        _privateStamps.remove(id);
      case LedgerChannel.privateTransferSides:
        _sideFunds.remove(id);
        if (_sharedDtos.containsKey(id)) _resolveShared(id);
      case LedgerChannel.sharedAccountGroups:
        _groups.remove(id);
        _groupStamps.remove(id);
      case LedgerChannel.sharedCategories:
        _categories.remove(id);
        _categoryStamps.remove(id);
    }
  }

  /// Builds the shared-book transaction [id] from its DTO, its `pf:` sides
  /// resolved (AD-4).
  void _resolveShared(String id) {
    final dto = _sharedDtos[id]!;
    final me = scope.membershipId;
    AccountRef resolve(String stored) {
      if (!stored.startsWith(privateFundPrefix)) {
        return AccountRef.owned(stored);
      }
      final membershipId = stored.substring(privateFundPrefix.length);
      if (membershipId != me) return AccountRef.privateFundOf(membershipId);
      final fundId = _sideFunds[id];
      return fundId == null
          ? AccountRef.privateFundOf(me)
          : AccountRef.owned(fundId);
    }

    final transaction = dto.toTransaction(resolve);
    switch (transaction) {
      case Ok(:final value):
        _sharedTransactions[id] = value;
        _sharedStamps[id] = EntryStamp(dto.stamp.writeId, dto.stamp.editedAt);
      case Err():
        _sharedDtos.remove(id);
        _sharedTransactions.remove(id);
        _sharedStamps.remove(id);
        _report(LedgerChannel.sharedTransactions, id);
    }
  }

  void _report(LedgerChannel channel, String id) {
    final sink = reporter;
    if (sink == null || !_reported.add('${channel.name}/$id')) return;
    try {
      unawaited(
        sink
            .recordError(
              LedgerReadError(channelCollection(channel)),
              StackTrace.current,
              reason: ledgerReadErrorReason,
            )
            .catchError((Object _) {}),
      );
    } on Object {
      // Reporting must never break the sync.
    }
  }

  void _publish() {
    // The same ID in both zones (a transaction moved, AD-22): the live one
    // wins.
    final transactions = <String, Transaction>{..._sharedTransactions};
    final stamps = <String, EntryStamp>{..._sharedStamps};
    for (final MapEntry(key: id, value: transaction)
        in _privateTransactions.entries) {
      final shared = transactions[id];
      if (shared != null &&
          shared.deletedAt == null &&
          transaction.deletedAt != null) {
        continue;
      }
      transactions[id] = transaction;
      stamps[id] = _privateStamps[id]!;
    }
    _state = LedgerSourceState(
      accounts: _accounts,
      transactions: transactions,
      accountStamps: _accountStamps,
      transactionStamps: stamps,
      accountGroups: _groups,
      accountGroupStamps: _groupStamps,
      categories: _categories,
      categoryStamps: _categoryStamps,
      loadedChannels: _loaded,
      serverSyncedChannels: _serverSynced,
    );
    if (!_closed) _states.add(_state);
  }
}
