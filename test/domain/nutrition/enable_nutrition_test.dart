import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/memory/memory_nutrition.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/nutrition/enable_nutrition.dart';
import 'package:our_money/domain/nutrition/nutrition_repository.dart';
import 'package:our_money/domain/nutrition/nutrition_settings.dart';

const _scope = NutritionScope(householdId: 'h1', uid: 'u1');

NutritionSettings _settings({bool enabled = false, String? consentId}) =>
    NutritionSettings(
      editedAt: DateTime.utc(2026, 12, 14),
      enabled: enabled,
      consentId: consentId,
    );

void main() {
  late MemoryNutritionBackend backend;
  late List<NutritionSettings> seen;

  setUp(() {
    backend = MemoryNutritionBackend(MemoryNutritionServer());
    seen = [];
    backend.watchSettings(_scope).listen(seen.add);
  });

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('consent is needed until a consent id is kept', () {
    expect(needsNutritionConsent(null), isTrue);
    expect(needsNutritionConsent(_settings()), isTrue);
    expect(needsNutritionConsent(_settings(consentId: 'c1')), isFalse);
    // Turning off keeps the consent, so turning on again does not ask.
    expect(
      needsNutritionConsent(_settings(enabled: true, consentId: 'c1')),
      isFalse,
    );
  });

  test('the first enable records the consent, then writes its ID', () async {
    final result = await enableNutrition(
      backend,
      _scope,
      settings: null,
      policyVersion: 3,
      locale: 'vi',
    );
    await settle();
    expect(result, isA<Ok<void, Failure>>());
    expect(backend.consents, [(policyVersion: 3, locale: 'vi')]);
    expect(seen.single.enabled, isTrue);
    expect(seen.single.consentId, 'consent-1');
  });

  test('a kept consent is reused: nothing is recorded again', () async {
    final result = await enableNutrition(
      backend,
      _scope,
      settings: _settings(consentId: 'c1'),
      policyVersion: 3,
      locale: 'en',
    );
    await settle();
    expect(result, isA<Ok<void, Failure>>());
    expect(backend.consents, isEmpty);
    expect(seen.single.consentId, 'c1');
    expect(seen.single.enabled, isTrue);
  });

  test(
    'offline the consent cannot be recorded and nothing is enabled',
    () async {
      backend.setOnline(online: false);
      final result = await enableNutrition(
        backend,
        _scope,
        settings: null,
        policyVersion: 3,
        locale: 'vi',
      );
      await settle();
      expect(result, isA<Err<void, Failure>>());
      expect(
        (result as Err<void, Failure>).error,
        isA<NetworkRequiredFailure>(),
      );
      expect(seen, isEmpty);
    },
  );

  test('offline, even a kept consent cannot turn it on', () async {
    backend.setOnline(online: false);
    final result = await enableNutrition(
      backend,
      _scope,
      settings: _settings(consentId: 'c1'),
      policyVersion: 3,
      locale: 'vi',
    );
    expect((result as Err<void, Failure>).error, isA<NetworkRequiredFailure>());
  });

  test('a refused settings write is returned', () async {
    backend.failure = const PermissionDeniedFailure();
    final result = await enableNutrition(
      backend,
      _scope,
      settings: _settings(consentId: 'c1'),
      policyVersion: 3,
      locale: 'vi',
    );
    expect(
      (result as Err<void, Failure>).error,
      isA<PermissionDeniedFailure>(),
    );
  });

  test('turning off changes only the switch and keeps the consent', () async {
    await enableNutrition(
      backend,
      _scope,
      settings: null,
      policyVersion: 3,
      locale: 'vi',
    );
    final result = await disableNutrition(backend, _scope);
    await settle();
    expect(result, isA<Ok<void, Failure>>());
    expect(seen.last.enabled, isFalse);
    expect(seen.last.consentId, 'consent-1');
  });

  test('the AI switch changes only ai_enabled', () async {
    await enableNutrition(
      backend,
      _scope,
      settings: null,
      policyVersion: 3,
      locale: 'vi',
    );
    final on = await setNutritionAi(backend, _scope, enabled: true);
    await settle();
    expect(on, isA<Ok<void, Failure>>());
    expect(seen.last.aiEnabled, isTrue);
    expect(seen.last.enabled, isTrue);
    expect(seen.last.consentId, 'consent-1');

    await setNutritionAi(backend, _scope, enabled: false);
    await settle();
    expect(seen.last.aiEnabled, isFalse);
    expect(seen.last.enabled, isTrue);
  });

  test('a refused AI switch write is returned', () async {
    backend.failure = const PermissionDeniedFailure();
    final result = await setNutritionAi(backend, _scope, enabled: true);
    expect(
      (result as Err<void, Failure>).error,
      isA<PermissionDeniedFailure>(),
    );
  });
}
