import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/firestore_local_data_repository.dart';

import '../../support/fake_error_reporter.dart';

/// Records `terminate` and `clearPersistence`, in order, and throws the
/// error set for either.
class _FakeFirestore extends Fake implements FirebaseFirestore {
  final List<String> calls = [];
  Exception? terminateError;
  Exception? clearError;

  @override
  Future<void> terminate() async {
    calls.add('terminate');
    final error = terminateError;
    if (error != null) throw error;
  }

  @override
  Future<void> clearPersistence() async {
    calls.add('clearPersistence');
    final error = clearError;
    if (error != null) throw error;
  }
}

/// The real cache clearing runs on the Emulator in the automation test;
/// here, the order of the calls and the error handling.
void main() {
  late _FakeFirestore firestore;
  late RecordingErrorReporter reporter;
  late FirestoreLocalDataRepository repository;

  setUp(() {
    firestore = _FakeFirestore();
    reporter = RecordingErrorReporter();
    repository = FirestoreLocalDataRepository(
      reporter: reporter,
      firestore: firestore,
    );
  });

  test('terminates Firestore, then clears its cache', () async {
    await repository.clear();

    expect(firestore.calls, ['terminate', 'clearPersistence']);
    expect(reporter.recorded, isEmpty);
  });

  test('a Firebase error is reported once with its code only, and does not '
      'escape', () async {
    firestore.clearError = FirebaseException(
      plugin: 'cloud_firestore',
      code: 'failed-precondition',
      message: 'lan@example.com has another tab open',
    );

    await repository.clear();
    await pumpEventQueue();

    expect(firestore.calls, ['terminate', 'clearPersistence']);
    final report = reporter.recorded.single;
    expect(report.error, isA<ClearLocalDataFailedError>());
    expect(
      (report.error as ClearLocalDataFailedError).code,
      'failed-precondition',
    );
    expect(report.reason, clearLocalDataFailedReason);
    expect(report.reason, 'clear local data failed');
    expect('${report.error}', 'ClearLocalDataFailedError(failed-precondition)');
    expect('${report.error}', isNot(contains('lan@example.com')));
  });

  test('any other error, not a FirebaseException, is '
      'reported as unexpected, and the cache is not cleared', () async {
    firestore.terminateError = Exception('no app');

    await repository.clear();
    await pumpEventQueue();

    expect(firestore.calls, ['terminate']);
    expect(
      (reporter.recorded.single.error as ClearLocalDataFailedError).code,
      ClearLocalDataFailedError.unexpectedCode,
    );
  });

  test('a reporter that throws does not break sign-out', () async {
    firestore.clearError = FirebaseException(
      plugin: 'cloud_firestore',
      code: 'unavailable',
    );
    final broken = FirestoreLocalDataRepository(
      reporter: _ThrowingErrorReporter(),
      firestore: firestore,
    );

    await expectLater(broken.clear(), completes);
  });

  test('without a Firebase app nothing throws; the code is reported', () async {
    await expectLater(
      FirestoreLocalDataRepository(reporter: reporter).clear(),
      completes,
    );
    await pumpEventQueue();
    expect(
      (reporter.recorded.single.error as ClearLocalDataFailedError).code,
      'no-app',
    );
  });
}

class _ThrowingErrorReporter extends RecordingErrorReporter {
  @override
  Future<void> recordError(
    Object error,
    StackTrace stack, {
    bool fatal = false,
    String? reason,
  }) => throw StateError('reporter broken');
}
