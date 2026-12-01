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
