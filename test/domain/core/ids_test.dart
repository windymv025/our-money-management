import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/core/ids.dart';

final RegExp _uuidV7 = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
);
final RegExp _uuidV5 = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-5[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
);

int _timestampOf(String uuid) =>
    int.parse(uuid.replaceAll('-', '').substring(0, 12), radix: 16);

void main() {
  group('newId', () {
    test('returns distinct UUID v7 strings that increase', () {
      final first = newId();
      final second = newId();

      expect(first, matches(_uuidV7));
      expect(second, matches(_uuidV7));
      expect(first, isNot(second));
      expect(first.compareTo(second), lessThan(0));
    });

    test('many IDs in a row are unique and strictly increasing', () {
      final ids = List.generate(5000, (_) => newId());

      expect(ids.toSet(), hasLength(ids.length));
      for (var i = 1; i < ids.length; i++) {
        expect(ids[i - 1].compareTo(ids[i]), lessThan(0));
      }
    });

    test('embeds the current time in milliseconds', () {
      final before = DateTime.now().millisecondsSinceEpoch;
      final id = newId();
      final after = DateTime.now().millisecondsSinceEpoch;

      expect(_timestampOf(id), inInclusiveRange(before, after + 1));
    });
  });

  group('UuidV7Generator', () {
    test('stays increasing within one millisecond', () {
      final generator = UuidV7Generator(
        clock: () => 1700000000000,
        random: Random(1),
      );
      final ids = List.generate(10000, (_) => generator.next());

      expect(ids.every(_uuidV7.hasMatch), isTrue);
      for (var i = 1; i < ids.length; i++) {
        expect(ids[i - 1].compareTo(ids[i]), lessThan(0));
      }
    });

    test('stays increasing when the clock goes back', () {
      var now = 1700000000000;
      final generator = UuidV7Generator(clock: () => now, random: Random(2));
      final first = generator.next();
      now -= 5000;
      final second = generator.next();

      expect(first.compareTo(second), lessThan(0));
      expect(_timestampOf(second), 1700000000000);
    });

    test('uses the clock time when it moves forward', () {
      var now = 1700000000000;
      final generator = UuidV7Generator(clock: () => now, random: Random(3));
      final first = generator.next();
      now += 10;

      expect(_timestampOf(first), 1700000000000);
      expect(_timestampOf(generator.next()), 1700000000010);
    });
  });

  group('deterministic IDs (UUID v5)', () {
    test('same parameters give the same ID', () {
      expect(
        recurringOccurrenceId('rule-1', '2026-11-27'),
        recurringOccurrenceId('rule-1', '2026-11-27'),
      );
      expect(
        importRowId('hid-1', 'money_manager', 'abc'),
        importRowId('hid-1', 'money_manager', 'abc'),
      );
      expect(budgetId('cat-1', '2026-11'), budgetId('cat-1', '2026-11'));
      expect(companionId('tx-1', 'fee'), companionId('tx-1', 'fee'));
    });

    test('are UUID v5 strings', () {
      expect(recurringOccurrenceId('rule-1', '2026-11-27'), matches(_uuidV5));
      expect(importRowId('h', 's', 'f'), matches(_uuidV5));
      expect(budgetId('c', '2026-11'), matches(_uuidV5));
      expect(companionId('p', 'history:w'), matches(_uuidV5));
    });

    test('different parameters give different IDs', () {
      expect(
        recurringOccurrenceId('rule-1', '2026-11-27'),
        isNot(recurringOccurrenceId('rule-1', '2026-11-28')),
      );
      expect(
        companionId('tx-1', 'fee'),
        isNot(companionId('tx-1', 'history:w-1')),
      );
    });

    test('different kinds with the same parameters give different IDs', () {
      final ids = {
        recurringOccurrenceId('a', 'b'),
        budgetId('a', 'b'),
        companionId('a', 'b'),
      };

      expect(ids, hasLength(3));
    });

    test('parts cannot be shifted across the separator', () {
      expect(importRowId('a', 'b', 'c'), isNot(importRowId('a', 'bc', '')));
    });

    test('namespace and name format never change', () {
      // Changing either changes every deterministic ID in stored data.
      // Expected values cross-checked with Python's uuid.uuid5.
      expect(idNamespace, '5d57a763-6777-4327-8f42-2494495d8545');
      expect(
        budgetId('cat-1', '2026-11'),
        '4a9f94b8-6e1a-528e-81dc-f12240d7b705',
      );
      expect(
        companionId('tx-1', 'fee'),
        '1f8745fb-fe8e-5340-8da2-9aadffd23276',
      );
      expect(
        recurringOccurrenceId('rule-1', '2026-11-27'),
        'd4210234-071d-57b9-bf27-fb0f58ec6f7e',
      );
      expect(
        importRowId('hid-1', 'money_manager', 'abc'),
        '5d7c4603-6897-500a-b112-cb654213e8bf',
      );
    });
  });
}
