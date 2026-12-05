import 'dart:async';

import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/outbox/ledger_outbox.dart';
import 'package:our_money/data/firestore/sync/ledger_feed.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/services/error_reporter.dart';

/// [LedgerSource] on a [MemoryLedgerServer], through the same [LedgerFeed]
/// as the Firestore source (AD-14).
///
/// There is no cache: while the server is not reachable it delivers
/// nothing. When it is, every channel is delivered whole, as a snapshot
/// from the server, then each change as it is stored.
final class MemoryLedgerSource implements LedgerSource {
  /// Creates the source of [scope] on [_server].
  new(this._server, this.scope, {ErrorReporter? reporter})
    : _feed = LedgerFeed(scope, reporter: reporter);

  final MemoryLedgerServer _server;
  final LedgerFeed _feed;

  /// Whose ledger this is.
  final LedgerScope scope;

  final List<StreamSubscription<Object?>> _subscriptions = [];
  bool _started = false;
  bool _closed = false;

  @override
  Stream<LedgerSourceState> watch() {
    _start();
    return _feed.watch();
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
    await _feed.close();
  }

  void _start() {
    if (_started || _closed) return;
    _started = true;
    _subscriptions
      ..add(_server.changes.listen(_onChange))
      ..add(
        _server.reachabilityChanges.listen((reachable) {
          if (reachable) _deliverAll();
        }),
      );
    if (_server.reachable) _deliverAll();
  }

  void _deliverAll() {
    if (_closed) return;
    for (final channel in LedgerChannel.values) {
      _feed.apply(
        channel,
        ChannelSnapshot([
          for (final path in _server.paths)
            if (_inChannel(path, channel)) _raw(path),
        ]),
      );
    }
  }

  void _onChange(String path) {
    if (_closed || !_server.reachable) return;
    for (final channel in LedgerChannel.values) {
      if (_inChannel(path, channel)) {
        _feed.apply(channel, ChannelSnapshot([_raw(path)]));
        return;
      }
    }
  }

  /// Whether [path] is a document of [channel]: a document of its
  /// collection, or, for the zone document, exactly its path.
  bool _inChannel(String path, LedgerChannel channel) {
    final channelAt = channelPath(scope, channel);
    if (channel == LedgerChannel.privateZone) return path == channelAt;
    final prefix = '$channelAt/';
    return path.startsWith(prefix) &&
        !path.substring(prefix.length).contains('/');
  }

  RawLedgerDoc _raw(String path) {
    final data = _server.document(path) ?? const {};
    final stamp = data[LedgerFields.serverUpdatedAt];
    return RawLedgerDoc(
      path.substring(path.lastIndexOf('/') + 1),
      data,
      serverMicros: stamp is DateTime ? stamp.microsecondsSinceEpoch : null,
    );
  }
}

/// [LedgerBackend] on a [MemoryLedgerServer], for tests (AD-14). Writers
/// keep their batches in [outbox] when there is one.
final class MemoryLedgerBackend implements LedgerBackend {
  /// Creates the backend on [server]; writers read the device time from
  /// `clock` (the real time by default).
  new(this.server, {this.reporter, this.outbox, this._clock});

  /// The server every source and writer of this backend uses.
  final MemoryLedgerServer server;

  /// Receives the sources' error reports.
  final ErrorReporter? reporter;

  /// Where writers keep their batches until the server answers.
  final LedgerOutbox? outbox;

  final DateTime Function()? _clock;

  @override
  LedgerSource source(LedgerScope scope) =>
      MemoryLedgerSource(server, scope, reporter: reporter);

  @override
  LedgerWriter writer(LedgerScope scope, AccountLookup accounts) =>
      MemoryLedgerWriter(
        server: server,
        householdId: scope.householdId,
        uid: scope.uid,
        membershipId: scope.membershipId,
        accountLookup: accounts,
        outbox: outbox,
        clock: _clock,
      );
}
