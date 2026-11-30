import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/cache_clear_marker.dart';
import 'package:our_money/data/firestore/firestore_local_data_repository.dart';
import 'package:our_money/data/firestore/outbox/cache_epoch.dart';
import 'package:our_money/data/firestore/sync/sync_marks.dart';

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

/// A [CacheClearMarker] in memory.
class _FakeMarker implements CacheClearMarker {
  @override
  bool isSet = false;

  @override
  void set() => isSet = true;

  @override
  void unset() => isSet = false;
}

/// A [CacheClearMarker] that is always set: removing it does nothing, as
/// when `localStorage` is blocked.
class _StuckMarker implements CacheClearMarker {
  @override
  bool get isSet => true;

  @override
  void set() {}

  @override
  void unset() {}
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

  group('ledger sync marks (AD-21)', () {
    test('clear removes every ledger mark before the cache', () async {
      final marks = _OrderedMarks(firestore.calls);
      await marks.write(
        ledgerMarkKey('h1', sharedZone, 'transactions'),
        const SyncMark(500, 3),
      );
      await marks.write(
        ledgerMarkKey('h1', 'm1', 'accounts'),
        const SyncMark(400, 1),
      );
      await FirestoreLocalDataRepository(
        reporter: reporter,
        firestore: firestore,
        marks: marks,
      ).clear();

      expect(firestore.calls, [
        'clearAllMarks',
        'terminate',
        'clearPersistence',
      ]);
      expect(marks.marks, isEmpty);
    });

    test('clear moves the cache epoch on before the cache goes', () async {
      final epoch = _OrderedEpoch(firestore.calls);
      await FirestoreLocalDataRepository(
        reporter: reporter,
        firestore: firestore,
        marks: _OrderedMarks(firestore.calls),
        epoch: epoch,
      ).clear();

      expect(firestore.calls, [
        'clearAllMarks',
        'bumpEpoch',
        'terminate',
        'clearPersistence',
      ]);
      expect(await epoch.read(), 1);
    });

    test('clearLeftovers moves the epoch on only when it clears', () async {
      final epoch = _OrderedEpoch(firestore.calls);
      final marker = _FakeMarker();
      final repository = FirestoreLocalDataRepository(
        reporter: reporter,
        firestore: firestore,
        marker: marker,
        epoch: epoch,
        isWeb: true,
      );
      expect(await repository.clearLeftovers(), isFalse);
      expect(await epoch.read(), 0);

      marker.set();
      expect(await repository.clearLeftovers(), isTrue);
      expect(firestore.calls, ['bumpEpoch', 'clearPersistence']);
      expect(await epoch.read(), 1);
    });

    test('an epoch that cannot move on does not stop the clearing', () async {
      await FirestoreLocalDataRepository(
        reporter: reporter,
        firestore: firestore,
        epoch: _ThrowingEpoch(),
      ).clear();

      expect(firestore.calls, ['terminate', 'clearPersistence']);
      expect(reporter.recorded, isEmpty);
    });

    test('marks that cannot be removed do not stop the clearing', () async {
      await FirestoreLocalDataRepository(
        reporter: reporter,
        firestore: firestore,
        marks: _ThrowingMarks(),
      ).clear();

      expect(firestore.calls, ['terminate', 'clearPersistence']);
      expect(reporter.recorded, isEmpty);
    });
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

  group('another tab holds the web cache', () {
    late _FakeMarker marker;

    FirestoreLocalDataRepository repositoryOn({required bool isWeb}) =>
        FirestoreLocalDataRepository(
          reporter: reporter,
          firestore: firestore,
          marker: marker,
          isWeb: isWeb,
        );

    setUp(() => marker = _FakeMarker());

    test(
      'a failed clear on web leaves the mark, and reports as before',
      () async {
        firestore.clearError = FirebaseException(
          plugin: 'cloud_firestore',
          code: 'failed-precondition',
        );

        await repositoryOn(isWeb: true).clear();
        await pumpEventQueue();

        expect(marker.isSet, isTrue);
        expect(
          (reporter.recorded.single.error as ClearLocalDataFailedError).code,
          'failed-precondition',
        );
      },
    );

    test('a failed clear outside the web leaves no mark', () async {
      firestore.clearError = FirebaseException(
        plugin: 'cloud_firestore',
        code: 'failed-precondition',
      );

      await repositoryOn(isWeb: false).clear();

      expect(marker.isSet, isFalse);
    });

    test('a clear that works leaves no mark', () async {
      await repositoryOn(isWeb: true).clear();

      expect(marker.isSet, isFalse);
    });

    test('clearLeftovers without a mark does nothing', () async {
      expect(await repositoryOn(isWeb: true).clearLeftovers(), isFalse);
      expect(firestore.calls, isEmpty);
      expect(reporter.recorded, isEmpty);
    });

    test(
      'clearLeftovers with a mark clears the cache (the instance has not '
      'run, so no terminate), removes the mark and asks for a reload',
      () async {
        marker.set();

        expect(await repositoryOn(isWeb: true).clearLeftovers(), isTrue);
        expect(firestore.calls, ['clearPersistence']);
        expect(marker.isSet, isFalse);
        expect(reporter.recorded, isEmpty);
      },
    );

    test('clearLeftovers that fails again keeps the mark, reports the code '
        'only and lets the app open', () async {
      marker.set();
      firestore.clearError = FirebaseException(
        plugin: 'cloud_firestore',
        code: 'failed-precondition',
        message: 'lan@example.com has another tab open',
      );

      expect(await repositoryOn(isWeb: true).clearLeftovers(), isFalse);
      await pumpEventQueue();

      expect(marker.isSet, isTrue);
      final report = reporter.recorded.single;
      expect(
        (report.error as ClearLocalDataFailedError).code,
        'failed-precondition',
      );
      expect(report.reason, clearLocalDataFailedReason);
      expect('${report.error}', isNot(contains('lan@example.com')));
    });

    test('clearLeftovers whose mark cannot be removed lets the app open '
        'without a reload, so it does not reload at every start', () async {
      final stuck = _StuckMarker();
      final repository = FirestoreLocalDataRepository(
        reporter: reporter,
        firestore: firestore,
        marker: stuck,
        isWeb: true,
      );

      expect(await repository.clearLeftovers(), isFalse);
      expect(firestore.calls, ['clearPersistence']);
      expect(stuck.isSet, isTrue);
    });

    test('clearLeftovers removes the ledger marks before the cache', () async {
      marker.set();
      final marks = _OrderedMarks(firestore.calls);
      await marks.write(
        ledgerMarkKey('h1', sharedZone, 'transactions'),
        const SyncMark(500, 3),
      );
      final repository = FirestoreLocalDataRepository(
        reporter: reporter,
        firestore: firestore,
        marker: marker,
        marks: marks,
        isWeb: true,
      );

      expect(await repository.clearLeftovers(), isTrue);
      expect(firestore.calls, ['clearAllMarks', 'clearPersistence']);
      expect(marks.marks, isEmpty);
    });

    test('outside the web, the default mark is never set', () async {
      final repository = FirestoreLocalDataRepository(firestore: firestore);
      expect(repository.marker.isSet, isFalse);
      repository.marker.set();
      expect(repository.marker.isSet, isFalse);
      expect(await repository.clearLeftovers(), isFalse);
      expect(firestore.calls, isEmpty);
    });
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

/// [SyncMarks] in memory that writes `clearAllMarks` into [calls] when
/// cleared, to check the order against Firestore.
class _OrderedMarks implements SyncMarks {
  new(this.calls);

  final List<String> calls;
  final MemorySyncMarks _inner = MemorySyncMarks();

  Map<String, SyncMark> get marks => _inner.marks;

  @override
  Future<SyncMark?> read(String key) => _inner.read(key);

  @override
  Future<void> write(String key, SyncMark mark) => _inner.write(key, mark);

  @override
  Future<void> clearAll() async {
    calls.add('clearAllMarks');
    await _inner.clearAll();
  }
}

/// [SyncMarks] whose clearing throws, against the contract.
class _ThrowingMarks implements SyncMarks {
  @override
  Future<SyncMark?> read(String key) async => null;

  @override
  Future<void> write(String key, SyncMark mark) async {}

  @override
  Future<void> clearAll() async => throw StateError('broken');
}

/// [CacheEpoch] in memory that writes `bumpEpoch` into [calls] when moved
/// on, to check the order against Firestore.
class _OrderedEpoch implements CacheEpoch {
  new(this.calls);

  final List<String> calls;
  final MemoryCacheEpoch _inner = MemoryCacheEpoch();

  @override
  Future<int> read() => _inner.read();

  @override
  Future<void> bump() async {
    calls.add('bumpEpoch');
    await _inner.bump();
  }
}

/// [CacheEpoch] whose bump throws, against the contract.
class _ThrowingEpoch implements CacheEpoch {
  @override
  Future<int> read() async => 0;

  @override
  Future<void> bump() async => throw StateError('broken');
}
