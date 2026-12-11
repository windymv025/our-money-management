import 'package:cloud_functions/cloud_functions.dart' hide Result;
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/firestore_ai_connections_repository.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/integrations/ai_connections.dart';

import '../../support/fake_connectivity_service.dart';
import '../../support/fake_error_reporter.dart';

/// A callable that answers [data], or fails with [error], and keeps every
/// payload.
class _FakeCallable extends Fake implements HttpsCallable {
  new({this.data, this.error});

  final Object? data;
  final Object? error;
  final List<Object?> payloads = [];

  @override
  Future<HttpsCallableResult<T>> call<T>([Object? parameters]) {
    payloads.add(parameters);
    final failure = error;
    if (failure != null) return Future.error(failure);
    return Future.value(_FakeResult<T>(data as T));
  }
}

class _FakeResult<T> extends Fake implements HttpsCallableResult<T> {
  new(this.data);

  @override
  final T data;
}

/// [FirebaseFunctions] whose every callable is [callable].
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

({
  FirestoreAiConnectionsRepository repository,
  _FakeFunctions functions,
  RecordingErrorReporter reporter,
})
_setUp({Object? data, Object? error, bool online = true}) {
  final functions = _FakeFunctions(_FakeCallable(data: data, error: error));
  final reporter = RecordingErrorReporter();
  return (
    repository: FirestoreAiConnectionsRepository(
      functions: functions,
      reporter: reporter,
      appVersion: () async => '0.1.0+1',
      connectivity: online
          ? FakeConnectivityService()
          : FakeConnectivityService.offline(),
    ),
    functions: functions,
    reporter: reporter,
  );
}

/// The calls of the adapter to the callables, through a fake
/// `FirebaseFunctions`: the names, the request data and what each answer or
/// refusal becomes. The Commands are tested in `functions/test/`.
void main() {
  test('create calls createMcpToken and reads the code', () async {
    final fixture = _setUp(
      data: {
        'token_id': 't1',
        'token': 'om_pat_abc',
        'expires_at': '2027-03-11T01:00:00.000Z',
      },
    );

    final result = await fixture.repository.create(
      'h1',
      label: ' Laptop ',
      lifetimeDays: 30,
    );

    expect(fixture.functions.names, ['createMcpToken']);
    expect(fixture.functions.callable.payloads, [
      {'household_id': 'h1', 'label': 'Laptop', 'expires_in_days': 30},
    ]);
    expect(
      result,
      Ok<NewMcpToken, Failure>(
        NewMcpToken(
          id: 't1',
          token: 'om_pat_abc',
          expiresAt: DateTime.utc(2027, 3, 11, 1),
        ),
      ),
    );
    expect(fixture.reporter.recorded, isEmpty);
  });

  test('create refuses a bad name or lifetime without calling', () async {
    final fixture = _setUp();
    for (final (label, days) in [('  ', 90), ('Laptop', 60)]) {
      final result = await fixture.repository.create(
        'h1',
        label: label,
        lifetimeDays: days,
      );
      expect(result, const Err<NewMcpToken, Failure>(InvalidDataFailure()));
    }
    expect(fixture.functions.names, isEmpty);
  });

  test('create reports a wrong answer', () async {
    final fixture = _setUp(data: {'token_id': 't1'});
    final result = await fixture.repository.create(
      'h1',
      label: 'Laptop',
      lifetimeDays: 90,
    );
    expect(result, const Err<NewMcpToken, Failure>(SyncRejectedFailure()));
    expect(fixture.reporter.recorded, hasLength(1));
  });

  test('list calls listMcpTokens and skips entries that are wrong', () async {
    final fixture = _setUp(
      data: {
        'tokens': [
          {
            'token_id': 't1',
            'label': 'Laptop',
            'created_at': '2026-12-11T01:00:00.000Z',
            'expires_at': '2027-03-11T01:00:00.000Z',
            'last_used_at': null,
          },
          {'token_id': 'broken'},
        ],
      },
    );

    final result = await fixture.repository.list('h1');

    expect(fixture.functions.names, ['listMcpTokens']);
    expect(fixture.functions.callable.payloads, [
      {'household_id': 'h1'},
    ]);
    expect((result as Ok<List<McpConnection>, Failure>).value, hasLength(1));
  });

  test('list fails when the answer has no tokens', () async {
    final fixture = _setUp(data: {'items': <Object?>[]});
    expect(
      await fixture.repository.list('h1'),
      const Err<List<McpConnection>, Failure>(SyncRejectedFailure()),
    );
  });

  test('revoke calls revokeMcpToken with the ID only', () async {
    final fixture = _setUp(data: <String, Object?>{});
    expect(
      await fixture.repository.revoke('t1'),
      const Ok<void, Failure>(null),
    );
    expect(fixture.functions.names, ['revokeMcpToken']);
    expect(fixture.functions.callable.payloads, [
      {'token_id': 't1'},
    ]);
  });

  test('recordConsent sends the mcp purpose to recordConsent', () async {
    final fixture = _setUp(data: <String, Object?>{});
    final result = await fixture.repository.recordConsent(
      policyVersion: 2,
      locale: 'vi',
    );
    expect(result, const Ok<void, Failure>(null));
    expect(fixture.functions.names, ['recordConsent']);
    final payload =
        fixture.functions.callable.payloads.single! as Map<Object?, Object?>;
    expect(payload['purpose'], 'mcp');
    expect(payload['policy_version'], 2);
    expect(payload['app_version'], '0.1.0+1');
  });

  test('a refusal of the Command becomes its Failure', () async {
    for (final (code, details, failure) in <(String, Object?, Failure)>[
      ('resource-exhausted', null, const ConflictFailure()),
      ('failed-precondition', null, const ConsentRequiredFailure()),
      (
        'failed-precondition',
        mcpDisabledDetails,
        const PermissionDeniedFailure(),
      ),
      ('permission-denied', null, const PermissionDeniedFailure()),
    ]) {
      final fixture = _setUp(
        error: FirebaseFunctionsException(
          code: code,
          message: 'refused',
          details: details,
        ),
      );
      final result = await fixture.repository.create(
        'h1',
        label: 'Laptop',
        lifetimeDays: 90,
      );
      expect(result, Err<NewMcpToken, Failure>(failure), reason: code);
      expect(fixture.reporter.recorded, isEmpty, reason: code);
    }
  });

  test('an unexpected error is reported with its code only', () async {
    final fixture = _setUp(
      error: FirebaseFunctionsException(
        code: 'internal',
        message: 'Laptop om_pat_secret',
      ),
    );
    final result = await fixture.repository.revoke('t1');
    expect(result, const Err<void, Failure>(SyncRejectedFailure()));
    expect(fixture.reporter.recorded, hasLength(1));
    expect(
      '${fixture.reporter.recorded.single.error}',
      isNot(contains('secret')),
    );
  });

  test('offline it fails at once without calling', () async {
    final fixture = _setUp(online: false);
    expect(
      await fixture.repository.list('h1'),
      const Err<List<McpConnection>, Failure>(NetworkRequiredFailure()),
    );
    expect(fixture.functions.names, isEmpty);
  });
}
