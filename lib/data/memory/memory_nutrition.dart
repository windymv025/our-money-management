import 'dart:async';

import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_write_plan.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_feed.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_fields.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_write_plan.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart' show WriteOp;
import 'package:our_money/domain/nutrition/nutrition_repository.dart';
import 'package:our_money/domain/nutrition/nutrition_settings.dart';
import 'package:our_money/domain/nutrition/nutrition_writer.dart';

/// The nutrition documents of one household as a server keeps them, for the
/// memory backend and the contract tests. It applies a batch the way the
/// Rules do (AD-12): a create only when the document is not there, an update
/// only with a later `edited_at` (or the same write sent again), a delete
/// only on a live document, a restore only on a deleted one within 30 days;
/// a refused batch changes nothing.
final class MemoryNutritionServer {
  /// Creates an empty server.
  new();

  final Map<String, Map<String, Map<String, Object?>>> _docs = {
    for (final collection in nutritionCollections) collection: {},
  };
  final StreamController<void> _changes = StreamController<void>.broadcast();
  int _micros = DateTime.utc(2026, 12).microsecondsSinceEpoch;

  /// Fires after each batch the server takes.
  Stream<void> get changes => _changes.stream;

  /// The stored documents of [collection] by ID (copies).
  Map<String, Map<String, Object?>> documents(String collection) => {
    for (final entry in _docs[collection]!.entries)
      entry.key: Map.of(entry.value),
  };

  /// Applies [writes] as one batch, or refuses all of
  /// them. Returns whether the batch is taken: a create-only batch whose
  /// documents all exist counts as taken too (AD-7, AD-12).
  bool commit(List<PlannedWrite> writes) {
    var allExist = true;
    var onlyCreates = true;
    var ok = true;
    for (final write in writes) {
      final (collection, id) = _split(write.path);
      final stored = _docs[collection]?[id];
      if (!write.creates) onlyCreates = false;
      if (stored == null) allExist = false;
      if (!_allowed(write, stored)) ok = false;
    }
    if (!ok) return onlyCreates && allExist;
    _micros += 1000;
    final stamp = DateTime.fromMicrosecondsSinceEpoch(_micros, isUtc: true);
    for (final write in writes) {
      final (collection, id) = _split(write.path);
      final data = {
        for (final entry in write.data.entries)
          entry.key: entry.value is ServerTime ? stamp : entry.value,
      };
      final stored = _docs[collection]![id];
      _docs[collection]![id] = write.merge && stored != null
          ? {...stored, ...data}
          : data;
    }
    _changes.add(null);
    return true;
  }

  /// Deletes the profile [profileId] for good, with every plan item and
  /// weight of it, as the `purgeNutritionProfile` Command does (Story 23.4).
  /// Returns whether the profile was there.
  bool purgeProfile(String profileId) {
    final found = _docs[nutritionProfilesCollection]!.remove(profileId) != null;
    _docs[nutritionPlanItemsCollection]!.removeWhere(
      (_, data) => data[PlanItemFields.profileId] == profileId,
    );
    _docs[nutritionWeightsCollection]!.removeWhere(
      (_, data) => data[WeightFields.profileId] == profileId,
    );
    _changes.add(null);
    return found;
  }

  static (String, String) _split(String path) {
    final segments = path.split('/');
    return (segments[segments.length - 2], segments.last);
  }

  bool _allowed(PlannedWrite write, Map<String, Object?>? stored) {
    final op = WriteOp.fromWire(write.data[LedgerFields.writeOp]);
    if (op == WriteOp.create) return stored == null;
    if (stored == null) return false;
    final editedAt = write.data[LedgerFields.editedAt];
    final storedEditedAt = stored[LedgerFields.editedAt];
    final deletedAt = stored[LedgerFields.deletedAt];
    switch (op) {
      case WriteOp.update:
        final resent =
            stored[LedgerFields.writeId] == write.data[LedgerFields.writeId] &&
            storedEditedAt == editedAt;
        return deletedAt == null &&
            (resent ||
                (editedAt is DateTime &&
                    storedEditedAt is DateTime &&
                    editedAt.isAfter(storedEditedAt)));
      case WriteOp.delete:
        return deletedAt == null;
      case WriteOp.restore:
        return deletedAt is DateTime &&
            editedAt is DateTime &&
            editedAt.difference(deletedAt) <= nutritionRestoreWindow;
      case _:
        return false;
    }
  }
}

final class _Pending {
  new(this.batch);

  final NutritionPlannedBatch batch;
  final Completer<bool> taken = Completer<bool>();
}

/// A device on a [MemoryNutritionServer]: the [NutritionBackend] of the
/// memory adapter. While the device is offline its writes show at once (as
/// pending) and wait; going online sends them, and the server's changes
/// reach the device again.
final class MemoryNutritionBackend implements NutritionBackend {
  /// Creates a device on [server]; [clock] defaults to the device clock.
  new(this.server, {DateTime Function()? clock, String Function()? newWriteId})
    : _clock = clock ?? DateTime.now,
      _newWriteId = newWriteId ?? newId {
    server.changes.listen((_) => _refresh());
    _refresh();
  }

  /// The server the device is connected to.
  final MemoryNutritionServer server;

  final DateTime Function() _clock;
  final String Function() _newWriteId;
  final StreamController<void> _view = StreamController<void>.broadcast();
  final List<_Pending> _pending = [];
  final StreamController<NutritionSettings> _settings =
      StreamController<NutritionSettings>.broadcast();
  Map<String, Map<String, Map<String, Object?>>> _known = {};
  bool _online = true;

  /// Whether the device reaches the server.
  bool get online => _online;

  /// Takes the device offline or back online; going online sends the
  /// waiting batches in order.
  void setOnline({required bool online}) {
    if (_online == online) return;
    _online = online;
    if (online) {
      final waiting = List.of(_pending);
      _pending.clear();
      for (final pending in waiting) {
        pending.taken.complete(server.commit(pending.batch.writes));
      }
      _refresh();
    }
  }

  void _refresh() {
    if (_online) {
      _known = {
        for (final collection in nutritionCollections)
          collection: server.documents(collection),
      };
    }
    _view.add(null);
  }

  /// The snapshot the device shows for [collection]: what it knows of the
  /// server, with its waiting writes on top.
  NutritionSnapshot _snapshot(String collection) {
    final docs = <String, RawNutritionDoc>{
      for (final entry in (_known[collection] ?? {}).entries)
        entry.key: RawNutritionDoc(
          entry.key,
          entry.value,
          serverMicros: switch (entry.value[LedgerFields.serverUpdatedAt]) {
            final DateTime stamp => stamp.microsecondsSinceEpoch,
            _ => null,
          },
        ),
    };
    for (final pending in _pending) {
      for (final write in pending.batch.writes) {
        final segments = write.path.split('/');
        if (segments[segments.length - 2] != collection) continue;
        final id = segments.last;
        final stored = docs[id]?.data;
        docs[id] = RawNutritionDoc(id, {
          if (write.merge && stored != null) ...stored,
          ...write.data,
        }, hasPendingWrites: true);
      }
    }
    return NutritionSnapshot(
      docs.values.toList(),
      replaceAll: true,
      fromCache: !_online,
      hasPendingWrites: _pending.isNotEmpty,
    );
  }

  @override
  NutritionRepository repository(NutritionScope scope) =>
      _MemoryNutritionRepository(this);

  @override
  NutritionWriter writer(NutritionScope scope) =>
      _MemoryNutritionWriter(this, scope);

  @override
  Stream<NutritionSettings> watchSettings(NutritionScope scope) =>
      _settings.stream;

  /// Shows [settings] as the household's `settings/nutrition` (tests).
  void setSettings(NutritionSettings settings) {
    _current = settings;
    _settings.add(settings);
  }

  /// The `nutrition` consents recorded so far, newest last (tests).
  final List<({int policyVersion, String locale})> consents = [];

  /// The `nutrition_profile` consents recorded so far, newest last (tests).
  final List<
    ({
      int policyVersion,
      String locale,
      String subjectProfileId,
      bool subjectIsSelf,
    })
  >
  profileConsents = [];

  /// What the next [recordConsent] or [setEnabled] answers instead of
  /// success; `null` for success (tests).
  Failure? failure;

  NutritionSettings _current = NutritionSettings(editedAt: DateTime.utc(1970));

  @override
  Future<Result<String, Failure>> recordConsent(
    NutritionScope scope, {
    required int policyVersion,
    required String locale,
    String? subjectProfileId,
    bool subjectIsSelf = false,
  }) async {
    if (!_online) return const Err(NetworkRequiredFailure());
    final error = failure;
    if (error != null) return Err(error);
    if (subjectProfileId != null) {
      profileConsents.add((
        policyVersion: policyVersion,
        locale: locale,
        subjectProfileId: subjectProfileId,
        subjectIsSelf: subjectIsSelf,
      ));
      return Ok('profile-consent-${profileConsents.length}');
    }
    consents.add((policyVersion: policyVersion, locale: locale));
    return Ok('consent-${consents.length}');
  }

  @override
  Future<Result<void, Failure>> setEnabled(
    NutritionScope scope, {
    required bool enabled,
    String? consentId,
  }) async {
    if (enabled && !_online) return const Err(NetworkRequiredFailure());
    final error = failure;
    if (error != null) return Err(error);
    _current = NutritionSettings(
      editedAt: _clock().toUtc(),
      enabled: enabled,
      consentId: consentId ?? _current.consentId,
      aiEnabled: _current.aiEnabled,
      createdBy: scope.uid,
    );
    _settings.add(_current);
    return const Ok(null);
  }

  @override
  Future<Result<void, Failure>> setAiEnabled(
    NutritionScope scope, {
    required bool enabled,
  }) async {
    final error = failure;
    if (error != null) return Err(error);
    _current = _current.copyWith(
      editedAt: _clock().toUtc(),
      aiEnabled: enabled,
    );
    _settings.add(_current);
    return const Ok(null);
  }

  @override
  Future<Result<void, Failure>> purgeProfile(
    NutritionScope scope,
    String profileId,
  ) async {
    if (!_online) return const Err(NetworkRequiredFailure());
    final error = failure;
    if (error != null) return Err(error);
    if (!server.purgeProfile(profileId)) return const Err(NotFoundFailure());
    return const Ok(null);
  }

  Future<bool> _submit(NutritionPlannedBatch batch) {
    if (_online) {
      final taken = server.commit(batch.writes);
      return Future.value(taken);
    }
    final pending = _Pending(batch);
    _pending.add(pending);
    _refresh();
    return pending.taken.future;
  }
}

final class _MemoryNutritionRepository implements NutritionRepository {
  new(this._device);

  final MemoryNutritionBackend _device;
  final NutritionFeed _feed = NutritionFeed();
  StreamSubscription<void>? _subscription;

  @override
  Stream<NutritionState> watch() {
    if (_subscription == null) {
      _subscription = _device._view.stream.listen((_) => _push());
      _push();
    }
    return _feed.watch();
  }

  void _push() {
    for (final collection in nutritionCollections) {
      _feed.apply(collection, _device._snapshot(collection));
    }
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    await _feed.close();
  }
}

final class _MemoryNutritionWriter implements NutritionWriter {
  new(this._device, NutritionScope scope)
    : _planner = NutritionWritePlanner(
        householdId: scope.householdId,
        uid: scope.uid,
        clock: _device._clock,
        newWriteId: _device._newWriteId,
      );

  final MemoryNutritionBackend _device;
  final NutritionWritePlanner _planner;

  @override
  Future<Result<List<NutritionBatch>, Failure>> write(
    List<NutritionChange> changes,
  ) async {
    switch (_planner.plan(changes)) {
      case Err(:final error):
        return Err(error);
      case Ok(value: final planned):
        return Ok([
          for (final batch in planned)
            NutritionBatch(
              writeId: batch.writeId,
              editedAt: batch.editedAt,
              changes: batch.changes,
              confirmed: _device
                  ._submit(batch)
                  .then<Result<void, Failure>>(
                    (taken) => taken
                        ? const Ok(null)
                        : const Err(SyncRejectedFailure()),
                  ),
            ),
        ]);
    }
  }
}
