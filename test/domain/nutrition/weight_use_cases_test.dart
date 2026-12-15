import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_fields.dart';
import 'package:our_money/data/memory/memory_nutrition.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/nutrition/nutrition_repository.dart';
import 'package:our_money/domain/nutrition/weight_use_cases.dart';
import 'package:our_money/domain/period/calendar_day.dart';

const _scope = NutritionScope(householdId: 'h1', uid: 'u1');

T _ok<T extends Object>(Result<T, Failure> result) =>
    (result as Ok<T, Failure>).value;

Failure _failure<T extends Object>(Result<T, Failure> result) =>
    (result as Err<T, Failure>).error;

void main() {
  late MemoryNutritionServer server;
  late NutritionWeightUseCases useCases;
  var clock = DateTime.utc(2026, 12, 14, 8);
  var counter = 0;
  final day = CalendarDay(2026, 12, 14);

  setUp(() {
    clock = DateTime.utc(2026, 12, 14, 8);
    counter = 0;
    server = MemoryNutritionServer();
    final backend = MemoryNutritionBackend(
      server,
      clock: () => clock = clock.add(const Duration(minutes: 1)),
    );
    useCases = NutritionWeightUseCases(
      writer: backend.writer(_scope),
      newEntryId: () => 'w${++counter}',
    );
  });

  Map<String, Map<String, Object?>> stored() =>
      server.documents(nutritionWeightsCollection);

  test('add writes one rounded weight with a trimmed note', () async {
    final entry = _ok(
      await useCases.add(
        profileId: 'p1',
        day: day,
        weightKg: 64.26,
        note: '  sau tập  ',
      ),
    );
    expect(entry.id, 'w1');
    expect(entry.weightKg, 64.3);
    expect(entry.note, 'sau tập');
    expect(entry.createdBy, 'u1');
    expect(stored(), hasLength(1));
    expect(stored()['w1']!['weight_kg'], 64.3);
    expect(stored()['w1']!['occurred_on'], '2026-12-14');
  });

  test('add keeps an empty note out', () async {
    final entry = _ok(
      await useCases.add(profileId: 'p1', day: day, weightKg: 70, note: '   '),
    );
    expect(entry.note, isNull);
  });

  test('add refuses a weight out of range and a long note', () async {
    for (final kg in [19.9, 300.1, double.nan]) {
      expect(
        _failure(await useCases.add(profileId: 'p1', day: day, weightKg: kg)),
        isA<InvalidDataFailure>(),
      );
    }
    expect(
      _failure(
        await useCases.add(
          profileId: 'p1',
          day: day,
          weightKg: 70,
          note: 'x' * 201,
        ),
      ),
      isA<InvalidDataFailure>(),
    );
    expect(stored(), isEmpty);
  });

  test('edit changes the day, weight and note', () async {
    final first = _ok(
      await useCases.add(profileId: 'p1', day: day, weightKg: 70, note: 'a'),
    );
    final next = _ok(
      await useCases.edit(first, day: day.addDays(1), weightKg: 69.5),
    );
    expect(next.weightKg, 69.5);
    expect(next.occurredOn, day.addDays(1));
    expect(next.note, isNull);
    expect(next.editedAt.isAfter(first.editedAt), isTrue);
    expect(stored()['w1']!['weight_kg'], 69.5);
  });

  test('edit refuses a deleted entry and a bad weight', () async {
    final first = _ok(
      await useCases.add(profileId: 'p1', day: day, weightKg: 70),
    );
    expect(
      _failure(await useCases.edit(first, day: day, weightKg: 10)),
      isA<InvalidDataFailure>(),
    );
    final gone = _ok(await useCases.delete(first));
    expect(
      _failure(await useCases.edit(gone, day: day, weightKg: 70)),
      isA<NotFoundFailure>(),
    );
  });

  test('delete is soft and restore brings it back', () async {
    final first = _ok(
      await useCases.add(profileId: 'p1', day: day, weightKg: 70),
    );
    final gone = _ok(await useCases.delete(first));
    expect(gone.deletedAt, isNotNull);
    expect(stored()['w1']!['deleted_at'], isNotNull);
    final back = _ok(await useCases.restore(gone));
    expect(back.deletedAt, isNull);
    expect(stored()['w1']!['deleted_at'], isNull);
  });

  test('delete refuses an entry that is already deleted', () async {
    final first = _ok(
      await useCases.add(profileId: 'p1', day: day, weightKg: 70),
    );
    final gone = _ok(await useCases.delete(first));
    expect(_failure(await useCases.delete(gone)), isA<NotFoundFailure>());
  });

  test('restore refuses an entry that is not deleted', () async {
    final first = _ok(
      await useCases.add(profileId: 'p1', day: day, weightKg: 70),
    );
    expect(_failure(await useCases.restore(first)), isA<InvalidDataFailure>());
  });
}
