import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_feed.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_fields.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_weight_dto.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart' show WriteOp;
import 'package:our_money/domain/nutrition/weight_entry.dart';
import 'package:our_money/domain/period/calendar_day.dart';

const String _collection = nutritionWeightsCollection;

RawNutritionDoc _doc(String id, {int? micros, bool pending = false}) {
  final entry = WeightEntry(
    id: id,
    profileId: 'p1',
    occurredOn: CalendarDay(2026, 12, 2),
    weightKg: 64,
    editedAt: DateTime.utc(2026, 12, 2),
  );
  final data = WeightEntryDto.fromEntry(
    entry,
    stamp: WriteStamp(
      writeOp: WriteOp.create,
      writeId: 'w',
      editedAt: DateTime.utc(2026, 12, 2),
      updatedBy: 'u1',
    ),
  ).toMap();
  return RawNutritionDoc(
    id,
    data,
    serverMicros: micros,
    hasPendingWrites: pending,
  );
}

void main() {
  late NutritionFeed feed;

  setUp(() => feed = NutritionFeed());

  test('a cache, pending or base snapshot moves no mark and marks no sync', () {
    feed
      ..apply(
        _collection,
        NutritionSnapshot([_doc('a', micros: 100)], fromCache: true),
      )
      ..apply(
        _collection,
        NutritionSnapshot([_doc('b', micros: 200)], hasPendingWrites: true),
      )
      ..apply(
        _collection,
        NutritionSnapshot([_doc('c', micros: 300)], base: true),
      );
    expect(feed.mark(_collection), 0);
    expect(feed.isServerSynced(_collection), isFalse);
    expect(feed.count(_collection), 3);
  });

  test('a server snapshot moves the mark to the highest server time', () {
    feed.apply(
      _collection,
      NutritionSnapshot([_doc('a', micros: 100), _doc('b', micros: 300)]),
    );
    expect(feed.mark(_collection), 300);
    expect(feed.isServerSynced(_collection), isTrue);
    // A lower one later never moves the mark back.
    feed.apply(_collection, NutritionSnapshot([_doc('c', micros: 200)]));
    expect(feed.mark(_collection), 300);
    expect(feed.isServerSynced('nutrition_foods'), isFalse);
  });

  test('startFrom sets the mark the listener starts at', () {
    feed.startFrom(_collection, 500);
    expect(feed.mark(_collection), 500);
  });

  test('removedIds drop entries', () async {
    feed.apply(
      _collection,
      NutritionSnapshot([_doc('a', micros: 1), _doc('b', micros: 2)]),
    );
    expect(feed.count(_collection), 2);
    feed.apply(_collection, const NutritionSnapshot([], removedIds: ['a']));
    expect(feed.count(_collection), 1);
    final state = await feed.watch().first;
    expect(state.weights.keys, ['b']);
  });

  test('replaceAll clears what the feed held first', () async {
    feed
      ..apply(
        _collection,
        NutritionSnapshot([_doc('a', micros: 1), _doc('b', micros: 2)]),
      )
      ..apply(
        _collection,
        NutritionSnapshot([_doc('c', micros: 3)], replaceAll: true),
      );
    expect(feed.count(_collection), 1);
    final state = await feed.watch().first;
    expect(state.weights.keys, ['c']);
  });
}
