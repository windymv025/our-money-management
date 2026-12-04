import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/firestore_private_receiving_publisher.dart';

import '../../support/fake_error_reporter.dart';
import '../../support/fake_settings_firestore.dart';

// Firestore marks its references sealed; a fake is fine in tests.
// ignore: subtype_of_sealed_class
/// A document whose sub-collections all hold itself, so
/// `households/{hid}/members/{uid}` ends on it; keeps every path part. A
/// write completes only when [done] does.
class _Doc extends FakeSettingsDoc {
  new(super.error);

  final List<String> parts = [];
  final Completer<void> done = Completer<void>();

  @override
  CollectionReference<Map<String, dynamic>> collection(String path) {
    parts.add(path);
    return _Collection(this);
  }

  @override
  Future<void> set(Map<String, dynamic> data, [SetOptions? options]) {
    writes.add((data, options));
    final failure = error;
    return done.future.then(
      (_) =>
          failure == null ? Future<void>.value() : Future<void>.error(failure),
    );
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

/// The adapter through fake references (Story 6.1). The rules of the self
/// fields are tested in `test/rules/firestore.test.ts`.
void main() {
  ({
    FirestorePrivateReceivingPublisher publisher,
    FakeSettingsFirestore firestore,
    _Doc doc,
    RecordingErrorReporter reporter,
  })
  setUpPublisher({Object? error}) {
    final doc = _Doc(error);
    final firestore = FakeSettingsFirestore(_Collection(doc));
    final reporter = RecordingErrorReporter();
    return (
      publisher: FirestorePrivateReceivingPublisher(
        householdId: 'h1',
        uid: 'u1',
        reporter: reporter,
        firestore: firestore,
      ),
      firestore: firestore,
      doc: doc,
      reporter: reporter,
    );
  }

  test(
    'merges the receiving fields and the server time into '
    'households/{hid}/members/{uid}, without waiting for the server',
    () async {
      final (:publisher, :firestore, :doc, :reporter) = setUpPublisher();
      // Completes although the server never answered (offline).
      await publisher.publish(accepts: true, currency: 'VND');
      expect(doc.done.isCompleted, isFalse);
      expect(firestore.collections, ['households']);
      expect(doc.parts, ['h1', 'members', 'u1']);
      final (data, options) = doc.writes.single;
      expect(data, {
        acceptsPrivateTransfersField: true,
        privateReceivingCurrencyField: 'VND',
        'server_updated_at': isA<FieldValue>(),
      });
      expect(options?.merge, isTrue);
      doc.done.complete();
      await pumpEventQueue();
      expect(reporter.recorded, isEmpty);
    },
  );

  test('no currency: only accepts_private_transfers changes', () async {
    final (:publisher, firestore: _, :doc, reporter: _) = setUpPublisher();
    await publisher.publish(accepts: false);
    final (data, _) = doc.writes.single;
    expect(data.keys.toSet(), {
      acceptsPrivateTransfersField,
      'server_updated_at',
    });
    expect(data[acceptsPrivateTransfersField], isFalse);
  });

  test(
    'a refused write is reported with its code only, and never thrown',
    () async {
      final (:publisher, firestore: _, :doc, :reporter) = setUpPublisher(
        error: FirebaseException(
          plugin: 'cloud_firestore',
          code: 'permission-denied',
          message: 'VND h1 u1',
        ),
      );
      await publisher.publish(accepts: true, currency: 'VND');
      doc.done.complete();
      await pumpEventQueue();
      final report = reporter.recorded.single;
      expect(report.reason, publishPrivateReceivingFailedReason);
      expect(
        '${report.error}',
        'PublishPrivateReceivingFailedError(permission-denied)',
      );
    },
  );
}
