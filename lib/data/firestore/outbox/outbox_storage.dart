import 'dart:async';
import 'dart:convert';

import 'package:meta/meta.dart';
import 'package:our_money/data/firestore/outbox/outbox_entry.dart';
import 'package:our_money/services/error_reporter.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The start of every outbox key.
const String outboxKeyPrefix = 'ourmoney.outbox.';

/// The key of the batch [writeId] of household [householdId]:
/// `ourmoney.outbox.{hid}.{writeId}`.
String outboxKey(String householdId, String writeId) =>
    '$outboxKeyPrefix$householdId.$writeId';

/// Fixed `reason` of every [OutboxStorageError] report.
const String outboxStorageErrorReason = 'outbox storage failed';

/// Reported when the outbox cannot keep or read a batch on the device.
/// Holds only what failed ([action]), never a key or any content (AD-15).
@immutable
final class OutboxStorageError implements Exception {
  /// Creates the report.
  const new(this.action);

  /// `write` (a batch not kept) or `broken` (a record that is not a
  /// batch).
  final String action;

  @override
  String toString() => 'OutboxStorageError($action)';
}

/// Where the outbox keeps its batches on the device, outside the Firestore
/// cache (AD-20), one record per batch. No method throws.
abstract interface class OutboxStorage {
  /// Every batch kept; a broken record is left out.
  Future<List<OutboxEntry>> readAll();

  /// Keeps [entry], replacing the one with its household and `write_id`;
  /// returns whether it was kept.
  Future<bool> write(OutboxEntry entry);

  /// Forgets the batch [writeId] of household [householdId].
  Future<void> remove(String householdId, String writeId);

  /// Forgets every batch.
  Future<void> removeAll();
}

/// [OutboxStorage] in memory, for tests: [entries] by key. With
/// [failWrites], [write] keeps nothing and returns `false`.
final class MemoryOutboxStorage implements OutboxStorage {
  /// Creates an empty storage.
  new();

  /// The batches kept, by [outboxKey].
  final Map<String, OutboxEntry> entries = {};

  /// Whether [write] fails.
  bool failWrites = false;

  /// How many times [write] was called.
  int writes = 0;

  @override
  Future<List<OutboxEntry>> readAll() async => entries.values.toList();

  @override
  Future<bool> write(OutboxEntry entry) async {
    writes++;
    if (failWrites) return false;
    entries[outboxKey(entry.householdId, entry.writeId)] = entry;
    return true;
  }

  @override
  Future<void> remove(String householdId, String writeId) async =>
      entries.remove(outboxKey(householdId, writeId));

  @override
  Future<void> removeAll() async => entries.clear();
}

/// [OutboxStorage] that keeps batches in [_device] only while
/// [_keepOnDevice] says so, checked at each write and removal; otherwise in
/// memory only, gone with the page: on a shared computer ("Máy dùng
/// chung", the Firestore cache in memory) nothing is kept on the device
/// (AD-15). [readAll] reads both.
final class SessionAwareOutboxStorage implements OutboxStorage {
  /// Creates the storage over [_device].
  new(this._device, {required this._keepOnDevice});

  final OutboxStorage _device;
  final bool Function() _keepOnDevice;
  final MemoryOutboxStorage _memory = MemoryOutboxStorage();

  bool _keeps() {
    try {
      return _keepOnDevice();
    } on Object {
      return true;
    }
  }

  @override
  Future<List<OutboxEntry>> readAll() async => [
    ...await _device.readAll(),
    ...await _memory.readAll(),
  ];

  @override
  Future<bool> write(OutboxEntry entry) =>
      _keeps() ? _device.write(entry) : _memory.write(entry);

  @override
  Future<void> remove(String householdId, String writeId) async {
    await _memory.remove(householdId, writeId);
    await _device.remove(householdId, writeId);
  }

  @override
  Future<void> removeAll() async {
    await _memory.removeAll();
    await _device.removeAll();
  }
}

/// [OutboxStorage] in `shared_preferences` (`localStorage` on web), one
/// key per batch ([outboxKey]) holding its JSON. Nothing is ever sent out
/// of the device.
///
/// Never throws: a failed write returns `false` (the outbox reports it); a
/// failed read reads as no batch and a failed removal leaves the record,
/// silently, as the sync marks do; a record that is not a batch is left
/// out and reported once to `reporter`, with no key and no content.
final class SharedPreferencesOutboxStorage implements OutboxStorage {
  /// Creates the storage; [preferences] defaults to a
  /// `SharedPreferencesAsync`, created at the first use.
  new({SharedPreferencesAsync Function()? preferences, this._reporter})
    : _create = preferences ?? SharedPreferencesAsync.new;

  final SharedPreferencesAsync Function() _create;
  final ErrorReporter? _reporter;
  bool _reportedBroken = false;
  SharedPreferencesAsync? _preferences;

  SharedPreferencesAsync get _store => _preferences ??= _create();

  @override
  Future<List<OutboxEntry>> readAll() async {
    final Set<String> keys;
    try {
      keys = await _store.getKeys();
    } on Object {
      return const [];
    }
    final entries = <OutboxEntry>[];
    for (final key in keys) {
      if (!key.startsWith(outboxKeyPrefix)) continue;
      String? text;
      try {
        text = await _store.getString(key);
      } on Object {
        continue;
      }
      if (text == null) continue;
      OutboxEntry? entry;
      try {
        entry = OutboxEntry.fromJson(jsonDecode(text));
      } on Object {
        entry = null;
      }
      if (entry == null || outboxKey(entry.householdId, entry.writeId) != key) {
        _reportBroken();
        continue;
      }
      entries.add(entry);
    }
    return entries;
  }

  @override
  Future<bool> write(OutboxEntry entry) async {
    try {
      await _store.setString(
        outboxKey(entry.householdId, entry.writeId),
        jsonEncode(entry.toJson()),
      );
      return true;
    } on Object {
      return false;
    }
  }

  @override
  Future<void> remove(String householdId, String writeId) async {
    try {
      await _store.remove(outboxKey(householdId, writeId));
    } on Object {
      // Left behind: read again at the next start.
    }
  }

  @override
  Future<void> removeAll() async {
    try {
      final keys = await _store.getKeys();
      for (final key in keys) {
        if (key.startsWith(outboxKeyPrefix)) await _store.remove(key);
      }
    } on Object {
      // Left behind: read again at the next start.
    }
  }

  /// Reports a broken record, once per storage.
  void _reportBroken() {
    final sink = _reporter;
    if (sink == null || _reportedBroken) return;
    _reportedBroken = true;
    try {
      unawaited(
        sink
            .recordError(
              const OutboxStorageError('broken'),
              StackTrace.current,
              reason: outboxStorageErrorReason,
            )
            .catchError((Object _) {}),
      );
    } on Object {
      // Reporting must never break the outbox.
    }
  }
}
