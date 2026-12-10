import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/firestore_reminder_settings_repository.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/reminders/reminder_settings.dart';

import '../../support/fake_error_reporter.dart';
import '../../support/fake_settings_firestore.dart';

// Firestore marks its references sealed; a fake is fine in tests.
// ignore: subtype_of_sealed_class
/// `users/{uid}` whose `devices` sub-collection is [devices].
class _FakeUserDoc extends Fake
    implements DocumentReference<Map<String, dynamic>> {
  new(this.devices);

  final FakeSettingsCollection devices;
  final List<String> collections = [];

  @override
  CollectionReference<Map<String, dynamic>> collection(String path) {
    collections.add(path);
    return devices;
  }
}

// Sealed too, see above.
// ignore: subtype_of_sealed_class
class _FakeUsers extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  new(this.user);

  final _FakeUserDoc user;
  final List<String> ids = [];

  @override
  DocumentReference<Map<String, dynamic>> doc([String? path]) {
    ids.add(path!);
    return user;
  }
}

class _FakeFirestore extends Fake implements FirebaseFirestore {
  new(this.users);

  final _FakeUsers users;
  final List<String> paths = [];

  @override
  CollectionReference<Map<String, dynamic>> collection(String collectionPath) {
    paths.add(collectionPath);
    return users;
  }
}

void main() {
  group('reminderSettingsFrom', () {
    test('a missing document is off at 20:00', () {
      expect(reminderSettingsFrom(null), ReminderSettings.off);
      expect(reminderSettingsFrom(const {}), ReminderSettings.off);
    });

    test('reads the three fields', () {
      expect(
        reminderSettingsFrom(const {
          reminderEnabledField: true,
          reminderHourField: 6,
          reminderMinuteField: 30,
        }),
        const ReminderSettings(
          enabled: true,
          time: ReminderTime(hour: 6, minute: 30),
        ),
      );
    });

    test('announcements_enabled: a bool is read, anything else is not set', () {
      expect(
        reminderSettingsFrom(const {announcementsEnabledField: false})
            .announcementsEnabled,
        isFalse,
      );
      expect(
        reminderSettingsFrom(const {announcementsEnabledField: true})
            .announcementsEnabled,
        isTrue,
      );
      for (final value in <Object?>['no', 0, null]) {
        final settings = reminderSettingsFrom({
          announcementsEnabledField: value,
        });
        expect(settings.announcementsEnabled, isNull);
        expect(settings.announcementsOn, isTrue);
      }
      expect(ReminderSettings.off.announcementsOn, isTrue);
    });

    test('an invalid time reads as 20:00, a non-true flag as off', () {
      final settings = reminderSettingsFrom(const {
        reminderEnabledField: 'yes',
        reminderHourField: 25,
        reminderMinuteField: 0,
      });
      expect(settings.enabled, isFalse);
      expect(settings.time, ReminderTime.defaultTime);
    });
  });

  group('save', () {
    ({
      FirestoreReminderSettingsRepository repository,
      FakeSettingsDoc doc,
      _FakeFirestore firestore,
      _FakeUsers users,
      _FakeUserDoc user,
      RecordingErrorReporter reporter,
    })
    setUp({Object? error}) {
      final doc = FakeSettingsDoc(error);
      final user = _FakeUserDoc(FakeSettingsCollection(doc));
      final users = _FakeUsers(user);
      final firestore = _FakeFirestore(users);
      final reporter = RecordingErrorReporter();
      return (
        repository: FirestoreReminderSettingsRepository(
          reporter: reporter,
          firestore: firestore,
        ),
        doc: doc,
        firestore: firestore,
        users: users,
        user: user,
        reporter: reporter,
      );
    }

    test(
      'merges exactly the three fields at users/{uid}/devices/{id}',
      () async {
        final t = setUp();
        final result = await t.repository.save(
          'u1',
          'device-1',
          const ReminderSettings(
            enabled: true,
            time: ReminderTime(hour: 7, minute: 15),
          ),
        );
        expect(result.isOk, isTrue);
        expect(t.firestore.paths, ['users']);
        expect(t.users.ids, ['u1']);
        expect(t.user.collections, ['devices']);
        expect(t.doc.writes, hasLength(1));
        expect(t.doc.writes.single.$1, {
          reminderEnabledField: true,
          reminderHourField: 7,
          reminderMinuteField: 15,
        });
        expect(t.doc.writes.single.$2?.merge, isTrue);
      },
    );

    test(
      'merges announcements_enabled only when it is set (Story 12.9)',
      () async {
        final t = setUp();
        await t.repository.save(
          'u1',
          'device-1',
          const ReminderSettings(announcementsEnabled: false),
        );
        expect(t.doc.writes.single.$1, {
          reminderEnabledField: false,
          reminderHourField: 20,
          reminderMinuteField: 0,
          announcementsEnabledField: false,
        });
        expect(announcementsEnabledField, 'announcements_enabled');
      },
    );

    test('merges the push token and time zone of the web when given', () async {
      final t = setUp();
      await t.repository.save(
        'u1',
        'device-1',
        const ReminderSettings(
          enabled: true,
          pushToken: 'tok',
          timeZone: 'Asia/Ho_Chi_Minh',
        ),
      );
      expect(t.doc.writes.single.$1, {
        reminderEnabledField: true,
        reminderHourField: 20,
        reminderMinuteField: 0,
        pushTokenField: 'tok',
        timeZoneField: 'Asia/Ho_Chi_Minh',
      });
      expect(t.doc.writes.single.$2?.merge, isTrue);
    });

    test('reads the push token and time zone, an empty one as none', () {
      final settings = reminderSettingsFrom(const {
        reminderEnabledField: true,
        pushTokenField: 'tok',
        timeZoneField: 'UTC',
      });
      expect(settings.pushToken, 'tok');
      expect(settings.timeZone, 'UTC');
      final empty = reminderSettingsFrom(const {
        pushTokenField: '',
        timeZoneField: 7,
      });
      expect(empty.pushToken, isNull);
      expect(empty.timeZone, isNull);
    });

    test('clearPushToken removes only the token field', () async {
      final t = setUp();
      final result = await t.repository.clearPushToken('u1', 'device-1');
      expect(result.isOk, isTrue);
      expect(t.doc.updates, hasLength(1));
      expect(t.doc.updates.single.keys, [pushTokenField]);
      expect(t.doc.writes, isEmpty);
    });

    test('clearPushToken on a device with no document is fine', () async {
      final t = setUp(
        error: FirebaseException(plugin: 'cloud_firestore', code: 'not-found'),
      );
      final result = await t.repository.clearPushToken('u1', 'device-1');
      expect(result.isOk, isTrue);
      expect(t.reporter.recorded, isEmpty);
    });

    test('clearPushToken refused fails and reports only the code', () async {
      final t = setUp(
        error: FirebaseException(
          plugin: 'cloud_firestore',
          code: 'permission-denied',
        ),
      );
      final result = await t.repository.clearPushToken('u1', 'device-1');
      expect(result, isA<Err<void, Failure>>());
      expect(
        t.reporter.recorded.single.error.toString(),
        contains('permission-denied'),
      );
    });

    test('a refused write fails and reports only the code', () async {
      final t = setUp(
        error: FirebaseException(
          plugin: 'cloud_firestore',
          code: 'permission-denied',
          message: 'amount 50000 for Ví',
        ),
      );
      final result = await t.repository.save(
        'u1',
        'device-1',
        ReminderSettings.off,
      );
      expect(result, isA<Err<void, Failure>>());
      expect((result as Err<void, Failure>).error, isA<SyncRejectedFailure>());
      expect(
        t.reporter.recorded.single.error.toString(),
        contains('permission-denied'),
      );
      expect(
        t.reporter.recorded.single.error.toString(),
        isNot(contains('50000')),
      );
    });

    test('an unexpected error fails too', () async {
      final t = setUp(error: StateError('boom'));
      final result = await t.repository.save(
        'u1',
        'device-1',
        ReminderSettings.off,
      );
      expect(result.isErr, isTrue);
      expect(t.reporter.recorded, hasLength(1));
    });
  });
}
