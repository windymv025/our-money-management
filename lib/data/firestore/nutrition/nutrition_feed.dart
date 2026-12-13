// The sync core shared by the Firestore and memory nutrition repositories
// (AD-21, AD-35). No SDK import here: the memory adapter uses it too.

import 'dart:async';

import 'package:meta/meta.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_fields.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_food_dto.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_plan_item_dto.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_profile_dto.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_weight_dto.dart';
import 'package:our_money/data/firestore/nutrition/shopping_tick_dto.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/nutrition_food.dart';
import 'package:our_money/domain/nutrition/nutrition_profile.dart';
import 'package:our_money/domain/nutrition/nutrition_repository.dart';
import 'package:our_money/domain/nutrition/shopping_tick.dart';
import 'package:our_money/domain/nutrition/weight_entry.dart';

/// One document of a snapshot, as the listener read it.
@immutable
final class RawNutritionDoc {
  /// Creates a raw document: [data] has `DateTime`s for moments;
  /// [serverMicros] is its `server_updated_at` in microseconds, or `null`
  /// while a write of this device has not reached the server;
  /// [hasPendingWrites] is the document's own pending state.
  const new(
    this.id,
    this.data, {
    this.serverMicros,
    this.hasPendingWrites = false,
  });

  /// The document ID.
  final String id;

  /// The fields.
  final Map<String, Object?> data;

  /// The `server_updated_at` in microseconds since the epoch, if known.
  final int? serverMicros;

  /// Whether this device has a write to it that the server has not taken.
  final bool hasPendingWrites;
}

/// One snapshot of one collection.
@immutable
final class NutritionSnapshot {
  /// Creates a snapshot.
  const new(
    this.docs, {
    this.fromCache = false,
    this.hasPendingWrites = false,
    this.replaceAll = false,
    this.base = false,
    this.removedIds = const [],
  });

  /// The documents that are new or changed (the whole collection when
  /// [replaceAll] or [base]).
  final List<RawNutritionDoc> docs;

  /// Whether the SDK served it from its cache.
  final bool fromCache;

  /// Whether the snapshot holds a write the server has not taken.
  final bool hasPendingWrites;

  /// Whether the snapshot is the whole collection and replaces what the
  /// feed holds.
  final bool replaceAll;

  /// Whether the snapshot is the base read from the cache before the
  /// listener starts; it never moves the mark.
  final bool base;

  /// IDs of documents removed from the collection (a hard delete by a
  /// Command).
  final List<String> removedIds;
}

final class _Entry {
  const new(this.entity, this.serverMicros, this.pending);

  final Object entity;
  final int? serverMicros;
  final bool pending;
}

/// Merges the snapshots of the five collections into one [NutritionState]
/// and keeps each collection's sync mark (AD-21): the highest
/// `server_updated_at` of a snapshot from the server that had no pending
/// writes.
final class NutritionFeed {
  /// Creates a feed with nothing in it.
  new();

  final Map<String, Map<String, _Entry>> _entries = {
    for (final collection in nutritionCollections) collection: {},
  };
  final Map<String, int> _marks = {
    for (final collection in nutritionCollections) collection: 0,
  };
  final Set<String> _synced = {};
  final StreamController<NutritionState> _controller =
      StreamController<NutritionState>.broadcast();
  NutritionState _state = const NutritionState();
  bool _closed = false;

  /// The state now, then every change.
  Stream<NutritionState> watch() => Stream.multi((listener) {
    // Subscribed at once, so no change between the first state and the
    // first event is lost.
    listener.add(_state);
    final subscription = _controller.stream.listen(listener.add);
    listener.onCancel = subscription.cancel;
  });

  /// Stops delivering.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _controller.close();
  }

  /// The mark of [collection].
  int mark(String collection) => _marks[collection] ?? 0;

  /// How many documents [collection] holds.
  int count(String collection) => _entries[collection]?.length ?? 0;

  /// Whether [collection] had a snapshot from the server.
  bool isServerSynced(String collection) => _synced.contains(collection);

  /// Starts [collection] from [mark] (the saved mark, or 0).
  void startFrom(String collection, int mark) => _marks[collection] = mark;

  /// Merges [snapshot] of [collection].
  void apply(String collection, NutritionSnapshot snapshot) {
    if (_closed) return;
    final entries = _entries[collection];
    if (entries == null) return;
    if (snapshot.replaceAll) entries.clear();
    var highest = _marks[collection] ?? 0;
    for (final raw in snapshot.docs) {
      final entity = _decode(collection, raw.data);
      if (entity == null) continue;
      final stored = entries[raw.id];
      final micros = raw.serverMicros;
      // The same version, already shown: nothing changes.
      if (stored != null &&
          micros != null &&
          stored.serverMicros == micros &&
          stored.pending == raw.hasPendingWrites) {
        continue;
      }
      entries[raw.id] = _Entry(entity, micros, raw.hasPendingWrites);
      if (micros != null && micros > highest) highest = micros;
    }
    snapshot.removedIds.forEach(entries.remove);
    if (!snapshot.fromCache && !snapshot.hasPendingWrites && !snapshot.base) {
      _marks[collection] = highest;
      _synced.add(collection);
    }
    _state = _rebuild(collection);
    if (!_controller.isClosed) _controller.add(_state);
  }

  NutritionState _rebuild(String collection) {
    final entries = _entries[collection]!;
    final pending = {
      for (final entry in entries.entries)
        if (entry.value.pending) entry.key,
    };
    final others = {
      for (final other in nutritionCollections)
        if (other != collection)
          for (final entry in _entries[other]!.entries)
            if (entry.value.pending) entry.key,
    };
    final pendingIds = Set<String>.unmodifiable({...pending, ...others});
    final fromServer = _synced.length == nutritionCollections.length;
    return switch (collection) {
      nutritionFoodsCollection => _state.copyWith(
        foods: _typed<NutritionFood>(entries),
        pendingIds: pendingIds,
        fromServer: fromServer,
      ),
      nutritionProfilesCollection => _state.copyWith(
        profiles: _typed<NutritionProfile>(entries),
        pendingIds: pendingIds,
        fromServer: fromServer,
      ),
      nutritionPlanItemsCollection => _state.copyWith(
        items: _typed<MealPlanItem>(entries),
        pendingIds: pendingIds,
        fromServer: fromServer,
      ),
      nutritionWeightsCollection => _state.copyWith(
        weights: _typed<WeightEntry>(entries),
        pendingIds: pendingIds,
        fromServer: fromServer,
      ),
      _ => _state.copyWith(
        ticks: _typed<ShoppingTick>(entries),
        pendingIds: pendingIds,
        fromServer: fromServer,
      ),
    };
  }

  static Map<String, T> _typed<T>(Map<String, _Entry> entries) =>
      Map.unmodifiable({
        for (final entry in entries.entries) entry.key: entry.value.entity as T,
      });

  static Object? _decode(String collection, Map<String, Object?> data) =>
      _valueOf<Object>(switch (collection) {
        nutritionFoodsCollection => NutritionFoodDto.fromMap(
          data,
        ).map((dto) => dto.food),
        nutritionProfilesCollection => NutritionProfileDto.fromMap(
          data,
        ).map((dto) => dto.profile),
        nutritionPlanItemsCollection => MealPlanItemDto.fromMap(
          data,
        ).map((dto) => dto.item),
        nutritionWeightsCollection => WeightEntryDto.fromMap(
          data,
        ).map((dto) => dto.entry),
        _ => ShoppingTickDto.fromMap(data).map((dto) => dto.tick),
      });

  static T? _valueOf<T>(Result<T, Failure> result) =>
      result is Ok<T, Failure> ? result.value : null;
}
