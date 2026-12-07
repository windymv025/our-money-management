import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/firestore_household_settings_repository.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';

import '../../support/fake_error_reporter.dart';
import '../../support/fake_settings_firestore.dart';

// Firestore marks its references sealed; a fake is fine in tests.
// ignore: subtype_of_sealed_class
/// A document whose sub-collections all hold itself, so
/// `households/{hid}/settings/display` ends on it; keeps every path part.
class _Doc extends FakeSettingsDoc {
  new(super.error);

  final List<String> parts = [];

  @override
  CollectionReference<Map<String, dynamic>> collection(String path) {
    parts.add(path);
    return _Collection(this);
  }
}

// Sealed too, see above.
// ignore: subtype_of_sealed_class
class _Collection extends FakeSettingsCollection {
  new(_Doc super.ref);

  @override
  DocumentReference<Map<String, dynamic>> doc([String? path]) {
    (ref as _Doc).parts.add(path!);
    return ref;
  }
}

({
  FirestoreHouseholdSettingsRepository repository,
  FakeSettingsFirestore firestore,
  _Doc doc,
  RecordingErrorReporter reporter,
})
_setUp({Object? error}) {
  final doc = _Doc(error);
  final firestore = FakeSettingsFirestore(_Collection(doc));
  final reporter = RecordingErrorReporter();
  return (
    repository: FirestoreHouseholdSettingsRepository(
      reporter: reporter,
      firestore: firestore,
    ),
    firestore: firestore,
    doc: doc,
    reporter: reporter,
  );
}

/// The parts of the adapter that need no Firebase, through fake references.
/// The rules are tested in `test/rules/`, the real document in the
/// automation test on the Emulator.
void main() {
  test('merges subcategories_enabled and the server time into '
      'households/{hid}/settings/display', () async {
    final (:repository, :firestore, :doc, :reporter) = _setUp();

    expect(
      await repository.setSubcategoriesEnabled('h1', enabled: false),
      const Ok<void, Failure>(null),
    );

    expect(firestore.collections, ['households']);
    expect(doc.parts, ['h1', 'settings', 'display']);
    final (data, options) = doc.writes.single;
    expect(data.keys.toSet(), {subcategoriesEnabledField, 'server_updated_at'});
    expect(data[subcategoriesEnabledField], isFalse);
    expect(data['server_updated_at'], isA<FieldValue>());
    expect(options?.merge, isTrue);
    expect(reporter.recorded, isEmpty);
  });

  test('merges carry_over_enabled and the server time into '
      'households/{hid}/settings/display (Story 8.4)', () async {
    final (:repository, :firestore, :doc, :reporter) = _setUp();

    expect(
      await repository.setCarryOverEnabled('h1', enabled: true),
      const Ok<void, Failure>(null),
    );

    expect(doc.parts, ['h1', 'settings', 'display']);
    final (data, options) = doc.writes.single;
    expect(data.keys.toSet(), {carryOverEnabledField, 'server_updated_at'});
    expect(data[carryOverEnabledField], isTrue);
    expect(options?.merge, isTrue);
    expect(reporter.recorded, isEmpty);
  });

  test('merges start_day and the server time into '
      'households/{hid}/settings/period', () async {
    final (:repository, :firestore, :doc, :reporter) = _setUp();

    expect(
      await repository.setPeriodStartDay('h1', day: 25),
      const Ok<void, Failure>(null),
    );

    expect(firestore.collections, ['households']);
    expect(doc.parts, ['h1', 'settings', 'period']);
    final (data, options) = doc.writes.single;
    expect(data.keys.toSet(), {periodStartDayField, 'server_updated_at'});
    expect(data[periodStartDayField], 25);
    expect(data['server_updated_at'], isA<FieldValue>());
    expect(options?.merge, isTrue);
    expect(reporter.recorded, isEmpty);
  });

  test('merges week_start_day and the server time into '
      'households/{hid}/settings/period', () async {
    final (:repository, :firestore, :doc, :reporter) = _setUp();

    expect(
      await repository.setWeekStartDay('h1', day: DateTime.sunday),
      const Ok<void, Failure>(null),
    );

    expect(doc.parts, ['h1', 'settings', 'period']);
    final (data, options) = doc.writes.single;
    expect(data.keys.toSet(), {weekStartDayField, 'server_updated_at'});
    expect(data[weekStartDayField], 7);
    expect(options?.merge, isTrue);
    expect(reporter.recorded, isEmpty);
  });

  test('the first and last days of each range are saved', () async {
    final (:repository, firestore: _, :doc, reporter: _) = _setUp();
    for (final day in [1, 28]) {
      expect((await repository.setPeriodStartDay('h1', day: day)).isOk, isTrue);
    }
    for (final day in [DateTime.monday, DateTime.sunday]) {
      expect((await repository.setWeekStartDay('h1', day: day)).isOk, isTrue);
    }
    expect(doc.writes.map((write) => write.$1.values.first), [1, 28, 1, 7]);
  });

  test('a day out of range is invalid and writes nothing', () async {
    final (:repository, :firestore, :doc, :reporter) = _setUp();
    for (final day in [0, 29, -1]) {
      expect(
        await repository.setPeriodStartDay('h1', day: day),
        const Err<void, Failure>(InvalidDataFailure()),
      );
    }
    for (final day in [0, 8]) {
      expect(
        await repository.setWeekStartDay('h1', day: day),
        const Err<void, Failure>(InvalidDataFailure()),
      );
    }
    expect(firestore.collections, isEmpty);
    expect(doc.writes, isEmpty);
    expect(reporter.recorded, isEmpty);
  });

  test('a refused period write fails as rejected and reports only the '
      'code', () async {
    final (:repository, firestore: _, doc: _, :reporter) = _setUp(
      error: FirebaseException(
        plugin: 'cloud_firestore',
        code: 'permission-denied',
        message: 'households/h1/settings/period',
      ),
    );

    expect(
      await repository.setPeriodStartDay('h1', day: 5),
      const Err<void, Failure>(SyncRejectedFailure()),
    );
    expect(
      await repository.setWeekStartDay('h1', day: 7),
      const Err<void, Failure>(SyncRejectedFailure()),
    );
    await pumpEventQueue();
    expect(reporter.recorded.map((report) => '${report.error}'), [
      'SaveHouseholdSettingsFailedError(permission-denied)',
      'SaveHouseholdSettingsFailedError(permission-denied)',
    ]);
  });

  test('a refused write fails as rejected and reports only the code', () async {
    final (:repository, firestore: _, doc: _, :reporter) = _setUp(
      error: FirebaseException(
        plugin: 'cloud_firestore',
        code: 'permission-denied',
        message: 'households/h1/settings/display',
      ),
    );

    final result = await repository.setSubcategoriesEnabled(
      'h1',
      enabled: true,
    );
    await pumpEventQueue();

    expect(result, const Err<void, Failure>(SyncRejectedFailure()));
    final report = reporter.recorded.single;
    expect(report.error, isA<SaveHouseholdSettingsFailedError>());
    expect(
      '${report.error}',
      'SaveHouseholdSettingsFailedError(permission-denied)',
    );
    expect(report.reason, saveHouseholdSettingsFailedReason);
    expect('${report.error} ${report.reason}', isNot(contains('h1')));
  });

  test('any other error is reported as unexpected; nothing throws', () async {
    final (:repository, firestore: _, doc: _, :reporter) = _setUp(
      error: StateError('boom'),
    );
    expect(
      await repository.setSubcategoriesEnabled('h1', enabled: true),
      const Err<void, Failure>(SyncRejectedFailure()),
    );
    await pumpEventQueue();
    expect(
      '${reporter.recorded.single.error}',
      'SaveHouseholdSettingsFailedError(unexpected)',
    );
  });

  test(
    'without Firebase, a save fails as rejected instead of throwing',
    () async {
      final reporter = RecordingErrorReporter();
      final repository = FirestoreHouseholdSettingsRepository(
        reporter: reporter,
      );
      expect(
        await repository.setSubcategoriesEnabled('h1', enabled: false),
        const Err<void, Failure>(SyncRejectedFailure()),
      );
      await pumpEventQueue();
      expect(
        reporter.recorded.single.error,
        isA<SaveHouseholdSettingsFailedError>(),
      );
    },
  );
}
