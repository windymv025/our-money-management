// Health data stays out of Analytics, logs and error reports (Story 23.4,
// AD-35, CR-12): no meal data (food or dish names, quantities, kcal,
// weights, body measurements, profile names) reaches them.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/nutrition/firestore_nutrition_repository.dart'
    show NutritionSyncError;
import 'package:our_money/domain/nutrition/nutrition_export.dart';
import 'package:our_money/domain/nutrition/weight_entry.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/services/analytics_service.dart';

import 'domain/nutrition/nutrition_fixtures.dart' as fixtures;

void main() {
  final secrets = ['Người A', 'Món thử', '65', '160', '61.5'];

  test('the text of an entity or an export holds no name or number', () {
    final profile = fixtures.profile();
    final food = fixtures.food();
    final item = fixtures.item();
    final weight = WeightEntry(
      id: 'w1',
      profileId: 'p1',
      occurredOn: CalendarDay(2026, 12, 2),
      weightKg: 61.5,
      editedAt: DateTime.utc(2026, 12, 2),
    );
    final export = NutritionExport(
      foods: [food],
      profiles: [profile],
      items: [item],
      weights: [weight],
    );
    final texts = [
      profile.toString(),
      food.toString(),
      item.toString(),
      weight.toString(),
      export.toString(),
    ];
    for (final text in texts) {
      for (final secret in secrets) {
        expect(text, isNot(contains(secret)), reason: text);
      }
    }
  });

  test('the one error report of the module holds a collection and a code', () {
    const error = NutritionSyncError('nutrition_weights', 'unavailable');
    expect(
      error.toString(),
      'NutritionSyncError(nutrition_weights, unavailable)',
    );
  });

  test('the Analytics events of the app carry only IDs and counts', () {
    // The whole surface: the parameters of every event.
    const parameters = [announcementIdParameter, shoppingRowCountParameter];
    for (final name in parameters) {
      expect(
        name,
        isNot(matches(RegExp('name|kcal|weight|food|profile|note'))),
      );
    }
    expect(shoppingSharedEventName, isNot(contains('food')));
  });

  test('the nutrition code never logs, prints or sends Analytics of data', () {
    final roots = [
      Directory('lib/domain/nutrition'),
      Directory('lib/data/firestore/nutrition'),
      Directory('lib/data/memory'),
      Directory('lib/presentation/nutrition'),
    ];
    // Calls that send something out of the app or to the console.
    final outgoing = RegExp(
      r'\b(debugPrint|print|log|logEvent|captureException)\(',
    );
    // The one allowed Analytics call: the number of rows of a shared list.
    final allowed = RegExp(r'logShoppingShared\(');
    final offenders = <String>[];
    for (final root in roots) {
      for (final file in root.listSync(recursive: true)) {
        if (file is! File || !file.path.endsWith('.dart')) continue;
        if (file.path.endsWith('.g.dart') ||
            file.path.endsWith('.freezed.dart')) {
          continue;
        }
        final lines = file.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final line = lines[i];
          if (line.trimLeft().startsWith('//')) continue;
          if (allowed.hasMatch(line)) continue;
          if (outgoing.hasMatch(line)) {
            offenders.add('${file.path}:${i + 1}');
          }
        }
      }
    }
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });
}
