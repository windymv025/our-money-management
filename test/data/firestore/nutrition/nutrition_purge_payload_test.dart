import 'package:cloud_functions/cloud_functions.dart' hide Result;
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/nutrition/firestore_nutrition_backend.dart';
import 'package:our_money/data/firestore/sync/sync_marks.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/nutrition/nutrition_repository.dart';

class _FakeResult<T> extends Fake implements HttpsCallableResult<T>;

/// A callable that fails with [error] (or succeeds) and keeps every payload.
class _FakeCallable extends Fake implements HttpsCallable {
  new(this.error);

  final Object? error;
  final List<Object?> payloads = [];

  @override
  Future<HttpsCallableResult<T>> call<T>([Object? parameters]) {
    payloads.add(parameters);
    final failure = error;
    if (failure != null) return Future.error(failure);
    return Future.value(_FakeResult<T>());
  }
}

class _FakeFunctions extends Fake implements FirebaseFunctions {
  new(this.callable);

  final _FakeCallable callable;
  final List<String> names = [];

  @override
  HttpsCallable httpsCallable(String name, {HttpsCallableOptions? options}) {
    names.add(name);
    return callable;
  }
}

void main() {
  const scope = NutritionScope(householdId: 'h1', uid: 'u1');

  test('the Command name and the request keys', () {
    expect(purgeNutritionProfileCommand, 'purgeNutritionProfile');
    expect(purgeNutritionProfilePayload(householdId: 'h1', profileId: 'p1'), {
      'household_id': 'h1',
      'profile_id': 'p1',
    });
  });

  Future<(Result<void, Failure>, _FakeFunctions)> call(Object? error) async {
    final functions = _FakeFunctions(_FakeCallable(error));
    final backend = FirestoreNutritionBackend(
      marks: MemorySyncMarks(),
      functions: functions,
    );
    return (await backend.purgeProfile(scope, 'p1'), functions);
  }

  test(
    'calls the Command with exactly the household and the profile',
    () async {
      final (result, functions) = await call(null);
      expect(result, isA<Ok<void, Failure>>());
      expect(functions.names, ['purgeNutritionProfile']);
      expect(functions.callable.payloads, [
        {'household_id': 'h1', 'profile_id': 'p1'},
      ]);
    },
  );

  test('error codes become failures', () async {
    final expected = <String, Type>{
      'permission-denied': PermissionDeniedFailure,
      'not-found': NotFoundFailure,
      'unavailable': NetworkRequiredFailure,
      'deadline-exceeded': NetworkRequiredFailure,
      'internal': SyncRejectedFailure,
      'failed-precondition': SyncRejectedFailure,
    };
    for (final entry in expected.entries) {
      final (result, _) = await call(
        FirebaseFunctionsException(message: 'x', code: entry.key),
      );
      final error = (result as Err<void, Failure>).error;
      expect(error.runtimeType, entry.value, reason: entry.key);
    }
  });

  test('a surprise error is a rejected sync', () async {
    final (result, _) = await call(StateError('boom'));
    expect((result as Err<void, Failure>).error, isA<SyncRejectedFailure>());
  });
}
