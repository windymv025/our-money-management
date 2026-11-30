import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart' hide Result;
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/firestore_consent_repository.dart';
import 'package:our_money/domain/consent/consent.dart';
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

  @override
  HttpsCallable httpsCallable(String name, {HttpsCallableOptions? options}) {
    names.add(name);
    return callable;
  }
}

FirebaseFunctionsException _functionsError(String code, String message) =>
    FirebaseFunctionsException(code: code, message: message);

/// The parts of the Firestore adapter that need no Firebase: error codes,
/// the request data and the record mapping. The Command itself is tested in
/// `functions/test/` and in the automation test on the Emulator.
void main() {
  group('consentFailureFromCode', () {
    test('a missing connection needs the network', () {
      for (final code in [
        'unavailable',
        'deadline-exceeded',
        'network-request-failed',
      ]) {
        expect(
          consentFailureFromCode(code),
          const NetworkRequiredFailure(),
          reason: code,
        );
        expect(isReportedConsentCode(code), isFalse, reason: code);
      }
    });

    test('changed terms need consent again', () {
      expect(
        consentFailureFromCode('failed-precondition'),
        const ConsentRequiredFailure(),
      );
      expect(isReportedConsentCode('failed-precondition'), isFalse);
    });

    test('anything else is rejected and reported', () {
      for (final code in [
        'internal',
        'not-found',
        'invalid-argument',
        'unauthenticated',
        'permission-denied',
        RecordConsentFailedError.unexpectedCode,
      ]) {
        expect(
          consentFailureFromCode(code),
          const SyncRejectedFailure(),
          reason: code,
        );
        expect(isReportedConsentCode(code), isTrue, reason: code);
      }
    });
  });

  test('RecordConsentFailedError prints only its code', () {
    expect(
      '${const RecordConsentFailedError('internal')}',
      'RecordConsentFailedError(internal)',
    );
  });

  group('appVersionLabel', () {
    test('joins the version and the build number', () {
      expect(appVersionLabel('0.1.0', '1'), '0.1.0+1');
      expect(appVersionLabel('1.2.3', ''), '1.2.3');
    });

    test('is unknown when it does not fit the Command', () {
      expect(appVersionLabel('0.1.0 beta', '1'), unknownAppVersion);
      expect(appVersionLabel('', ''), unknownAppVersion);
      expect(appVersionLabel('1' * 40, '1'), unknownAppVersion);
    });
  });

  group('consentPayload', () {
    test('sends the choices, with core always accepted', () {
      expect(
        consentPayload(
          choices: const ConsentChoices(errorReports: true),
          policyVersion: 2,
          locale: 'en',
          isWeb: false,
          appVersion: '0.1.0+1',
        ),
        {
          'policy_version': 2,
          'locale': 'en',
          'platform': 'android',
          'app_version': '0.1.0+1',
          'choices': {'core': true, 'analytics': false, 'error_reports': true},
        },
      );
    });

    test('names the web platform', () {
      final payload = consentPayload(
        choices: const ConsentChoices(analytics: true),
        policyVersion: 1,
        locale: 'vi',
        isWeb: true,
        appVersion: unknownAppVersion,
      );
      expect(payload['platform'], 'web');
      expect(payload['choices'], {
        'core': true,
        'analytics': true,
        'error_reports': false,
      });
    });
  });

  group('consentRecordFrom', () {
    test('reads a record written by the Command', () {
      final time = DateTime.utc(2026, 11, 29, 10);
      expect(
        consentRecordFrom('c1', {
          'id': 'c1',
          'uid': 'u1',
          'purpose': 'error_reports',
          'accepted': true,
          'policy_version': 2,
          'server_time': Timestamp.fromDate(time),
        }),
        ConsentRecord(
          id: 'c1',
          purpose: ConsentPurpose.errorReports,
          accepted: true,
          policyVersion: 2,
          serverTime: time,
        ),
      );
    });

    test('keeps a record without a server time, with none', () {
      final record = consentRecordFrom('c1', {
        'purpose': 'core',
        'accepted': true,
        'policy_version': 1,
      });
      expect(record?.serverTime, isNull);
    });

    test('drops data that is not a record', () {
      for (final data in <Map<String, Object?>>[
        {},
        {'purpose': 'ads', 'accepted': true, 'policy_version': 1},
        {'purpose': 'core', 'accepted': 'yes', 'policy_version': 1},
        {'purpose': 'core', 'accepted': true, 'policy_version': '1'},
      ]) {
        expect(consentRecordFrom('c1', data), isNull, reason: '$data');
      }
    });
  });

  test('policyInfoFrom reads config/app with the shared rules', () {
    expect(policyInfoFrom(null), const PolicyInfo());
    expect(
      policyInfoFrom({
        'policy_version': 3,
        'privacy_policy_url': 'https://ourmoney.example/privacy',
      }),
      PolicyInfo(
        version: 3,
        privacyPolicyUrl: Uri.parse('https://ourmoney.example/privacy'),
      ),
    );
    expect(
      policyInfoFrom({'policy_version': '3', 'privacy_policy_url': 'http://x'}),
      const PolicyInfo(),
    );
  });

  group('record', () {
    Future<(Result<void, Failure>, RecordingErrorReporter, _FakeFunctions)>
    recordWith(
      Object? error, {
      bool isWeb = false,
      FakeConnectivityService? connectivity,
    }) async {
      final reporter = RecordingErrorReporter();
      final functions = _FakeFunctions(_FakeCallable(error));
      final repository = FirestoreConsentRepository(
        reporter: reporter,
        functions: functions,
        isWeb: isWeb,
        appVersion: () async => '0.1.0+1',
        connectivity: connectivity,
      );
      final result = await repository.record(
        choices: const ConsentChoices(errorReports: true),
        policyVersion: 2,
        locale: 'vi',
      );
      await pumpEventQueue();
      return (result, reporter, functions);
    }

    test('offline, it fails at once with the network, calls nothing and '
        'reports nothing (Story 2.8)', () async {
      final connectivity = FakeConnectivityService.offline();
      final (result, reporter, functions) = await recordWith(
        null,
        connectivity: connectivity,
      );

      expect(result, const Err<void, Failure>(NetworkRequiredFailure()));
      expect(connectivity.checks, 1);
      expect(functions.names, isEmpty);
      expect(reporter.recorded, isEmpty);
    });

    test('online, recordConsent is called as before', () async {
      final (result, _, functions) = await recordWith(
        null,
        connectivity: FakeConnectivityService(),
      );

      expect(result, const Ok<void, Failure>(null));
      expect(functions.names, [recordConsentCommand]);
    });

    test('success calls recordConsent with the payload', () async {
      final (result, reporter, functions) = await recordWith(null);

      expect(result, const Ok<void, Failure>(null));
      expect(functions.names, [recordConsentCommand]);
      expect(functions.callable.payloads.single, {
        'policy_version': 2,
        'locale': 'vi',
        'platform': 'android',
        'app_version': '0.1.0+1',
        'choices': {'core': true, 'analytics': false, 'error_reports': true},
      });
      expect(reporter.recorded, isEmpty);
    });

    test('unavailable needs the network and is not reported', () async {
      final (result, reporter, _) = await recordWith(
        _functionsError('unavailable', 'UNAVAILABLE'),
      );

      expect(result, const Err<void, Failure>(NetworkRequiredFailure()));
      expect(reporter.recorded, isEmpty);
    });

    test(
      'failed-precondition needs consent again and is not reported',
      () async {
        final (result, reporter, _) = await recordWith(
          _functionsError('failed-precondition', 'The terms changed.'),
        );

        expect(result, const Err<void, Failure>(ConsentRequiredFailure()));
        expect(reporter.recorded, isEmpty);
      },
    );

    test('an internal error of the Command is rejected and reported once, '
        'with only its code', () async {
      final (result, reporter, _) = await recordWith(
        _functionsError('internal', 'Internal error.'),
      );

      expect(result, const Err<void, Failure>(SyncRejectedFailure()));
      final report = reporter.recorded.single;
      expect(report.error, isA<RecordConsentFailedError>());
      expect((report.error as RecordConsentFailedError).code, 'internal');
      expect('${report.error}', 'RecordConsentFailedError(internal)');
      expect(report.reason, recordConsentFailedReason);
    });

    test('on web, internal/internal is the SDK being offline: network, '
        'not reported', () async {
      final (result, reporter, _) = await recordWith(
        _functionsError('internal', 'internal'),
        isWeb: true,
      );

      expect(result, const Err<void, Failure>(NetworkRequiredFailure()));
      expect(reporter.recorded, isEmpty);
    });

    test('on Android, internal/internal stays rejected', () async {
      final (result, reporter, _) = await recordWith(
        _functionsError('internal', 'internal'),
      );

      expect(result, const Err<void, Failure>(SyncRejectedFailure()));
      expect(reporter.recorded, hasLength(1));
    });
  });

  group('FirestoreConsentRepository without Firebase', () {
    test('record fails as rejected and reports only the code', () async {
      final reporter = RecordingErrorReporter();
      final repository = FirestoreConsentRepository(
        reporter: reporter,
        isWeb: false,
        appVersion: () async => '0.1.0+1',
      );

      final result = await repository.record(
        choices: const ConsentChoices(),
        policyVersion: 1,
        locale: 'vi',
      );
      await pumpEventQueue();

      // No Firebase app exists in unit tests: the SDK fails with `no-app`.
      expect(result, const Err<void, Failure>(SyncRejectedFailure()));
      final report = reporter.recorded.single;
      expect(report.error, isA<RecordConsentFailedError>());
      expect(report.reason, recordConsentFailedReason);
      final code = (report.error as RecordConsentFailedError).code;
      expect([
        'no-app',
        RecordConsentFailedError.unexpectedCode,
      ], contains(code));
      expect('${report.error}', 'RecordConsentFailedError($code)');
    });

    test('watch fails as a stream error instead of throwing', () async {
      final repository = FirestoreConsentRepository(isWeb: false);

      await expectLater(
        repository.watch('u1'),
        emitsError(anyOf(isA<FirebaseException>(), isA<Object>())),
      );
    });
  });
}
