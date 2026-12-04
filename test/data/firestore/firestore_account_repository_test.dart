import 'package:cloud_functions/cloud_functions.dart' hide Result;
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/firestore_account_repository.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';

import '../../support/fake_connectivity_service.dart';
import '../../support/fake_error_reporter.dart';

/// A callable that fails with [error] and keeps every payload.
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

class _FakeResult<T> extends Fake implements HttpsCallableResult<T>;

/// [FirebaseFunctions] whose every callable is [callable].
class _FakeFunctions extends Fake implements FirebaseFunctions {
  new(this.callable);

  final _FakeCallable callable;
  final List<String> names = [];
  final List<HttpsCallableOptions?> options = [];

  @override
  HttpsCallable httpsCallable(String name, {HttpsCallableOptions? options}) {
    names.add(name);
    this.options.add(options);
    return callable;
  }
}

/// The parts of the Firestore adapter that need no Firebase: the Command
/// name, the request data, the wait and the error codes. The Command itself
/// is tested in `functions/test/delete_account.test.ts`.
void main() {
  const householdId = '019a0000-0000-7000-8000-000000000001';

  Future<(Result<void, Failure>, _FakeFunctions, RecordingErrorReporter)> call(
    Object? error, {
    bool isWeb = false,
  }) async {
    final functions = _FakeFunctions(_FakeCallable(error));
    final reporter = RecordingErrorReporter();
    final repository = FirestoreAccountRepository(
      functions: functions,
      reporter: reporter,
      isWeb: isWeb,
      connectivity: FakeConnectivityService(),
    );
    final result = await repository.deleteAccount({householdId: 'uid-lan'});
    await pumpEventQueue();
    return (result, functions, reporter);
  }

  test('calls deleteAccount with exactly {new_owners}, waiting longer than '
      'the server', () async {
    final (result, functions, reporter) = await call(null);

    expect(result, const Ok<void, Failure>(null));
    expect(functions.names, [deleteAccountCommand]);
    expect(deleteAccountCommand, 'deleteAccount');
    expect(functions.callable.payloads, [
      {
        'new_owners': {householdId: 'uid-lan'},
      },
    ]);
    expect(functions.options.single?.timeout, deleteAccountTimeout);
    expect(deleteAccountTimeout, const Duration(seconds: 600));
    expect(reporter.recorded, isEmpty);
  });

  test('the payload of no choice is an empty object, and a copy', () {
    final owners = <String, String>{};
    final payload = deleteAccountPayload(owners);
    owners['x'] = 'y';
    expect(payload, {'new_owners': <String, String>{}});
  });

  group('errors', () {
    for (final (code, failure, reported) in [
      ('unauthenticated', const RecentSignInRequiredFailure(), false),
      ('unavailable', const NetworkRequiredFailure(), false),
      ('deadline-exceeded', const NetworkRequiredFailure(), false),
      ('failed-precondition', const ConflictFailure(), true),
      ('permission-denied', const PermissionDeniedFailure(), true),
      ('internal', const SyncRejectedFailure(), true),
      ('invalid-argument', const SyncRejectedFailure(), true),
    ]) {
      test('$code: ${failure.name}${reported ? ', reported' : ''}', () async {
        final (result, _, reporter) = await call(
          FirebaseFunctionsException(code: code, message: 'Secret uid-lan'),
        );

        expect(result, Err<void, Failure>(failure));
        if (reported) {
          final report = reporter.recorded.single;
          expect(report.error, isA<AccountCommandFailedError>());
          expect(report.error.toString(), 'AccountCommandFailedError($code)');
          expect(report.reason, accountCommandFailedReason);
        } else {
          expect(reporter.recorded, isEmpty);
        }
      });
    }

    test('the web answer to a request that never left the device: the '
        'network, not reported', () async {
      final (result, _, reporter) = await call(
        FirebaseFunctionsException(code: 'internal', message: 'internal'),
        isWeb: true,
      );

      expect(result, const Err<void, Failure>(NetworkRequiredFailure()));
      expect(reporter.recorded, isEmpty);
    });

    test('an error that is not a FirebaseException: rejected, reported as '
        'unexpected', () async {
      final (result, _, reporter) = await call(StateError('boom uid-lan'));

      expect(result, const Err<void, Failure>(SyncRejectedFailure()));
      expect(
        reporter.recorded.single.error.toString(),
        'AccountCommandFailedError(unexpected)',
      );
    });
  });

  test('offline: fails at once with the network, calls nothing', () async {
    final functions = _FakeFunctions(_FakeCallable(null));
    final repository = FirestoreAccountRepository(
      functions: functions,
      isWeb: false,
      connectivity: FakeConnectivityService.offline(),
    );

    expect(
      await repository.deleteAccount(const {}),
      const Err<void, Failure>(NetworkRequiredFailure()),
    );
    expect(functions.names, isEmpty);
  });

  test('accountDeletedFrom: only a deleted_at with a value', () {
    expect(accountDeletedFrom(null), isFalse);
    expect(accountDeletedFrom(const {}), isFalse);
    expect(accountDeletedFrom(const {'locale': 'vi'}), isFalse);
    expect(accountDeletedFrom(const {'deleted_at': null}), isFalse);
    expect(accountDeletedFrom({'deleted_at': DateTime(2026)}), isTrue);
  });
}
