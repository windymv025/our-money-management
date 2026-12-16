import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/admin/usage_marker.dart';
import 'package:our_money/domain/admin/usage_marker_ports.dart';
import 'package:our_money/domain/admin/usage_marker_recorder.dart';

/// Records every write and can leave one pending, like an offline device.
class _FakeRepository implements UsageMarkerRepository {
  final List<String> writes = [];
  bool fail = false;

  @override
  Future<void> writeActive({
    required String uid,
    required String day,
    required UsagePlatform platform,
  }) {
    writes.add('active $uid $day ${platform.wireName}');
    return fail ? Future.error(StateError('refused')) : Future.value();
  }

  @override
  Future<void> writeRecorded({required String uid, required String day}) {
    writes.add('recorded $uid $day');
    return fail ? Future.error(StateError('refused')) : Future.value();
  }
}

void main() {
  late DateTime now;
  late String? uid;
  late bool enabled;
  late MemoryUsageMarkerStore store;
  late _FakeRepository repository;
  late UsageMarkerRecorder recorder;

  setUp(() {
    // 10:00 in Vietnam on 16 December 2026, with the device in UTC-5.
    now = DateTime.utc(2026, 12, 16, 3);
    uid = 'u1';
    enabled = true;
    store = MemoryUsageMarkerStore();
    repository = _FakeRepository();
    recorder = UsageMarkerRecorder(
      store: store,
      repository: repository,
      clock: () => now,
      platform: UsagePlatform.web,
      uid: () => uid,
      enabled: () => enabled,
    );
  });

  group('foreground', () {
    test('writes once on a new day, with the day and the platform', () async {
      await recorder.onForeground();

      expect(repository.writes, ['active u1 2026-12-16 web']);
    });

    test('does not write again on the same day', () async {
      await recorder.onForeground();
      now = now.add(const Duration(hours: 5));
      await recorder.onForeground();
      await recorder.onForeground();

      expect(repository.writes, hasLength(1));
    });

    test(
      'changes day at 00:00 in Vietnam, not at the device midnight',
      () async {
        // 16:59 UTC is 23:59 in Vietnam; the device (UTC-5) is at 11:59.
        now = DateTime.utc(2026, 12, 15, 16, 59);
        await recorder.onForeground();
        now = DateTime.utc(2026, 12, 15, 17);
        await recorder.onForeground();

        expect(repository.writes, [
          'active u1 2026-12-15 web',
          'active u1 2026-12-16 web',
        ]);
      },
    );

    test('writes nothing with the flag off or nobody signed in', () async {
      enabled = false;
      await recorder.onForeground();
      enabled = true;
      uid = null;
      await recorder.onForeground();

      expect(repository.writes, isEmpty);
      // Turning the flag on later still writes.
      uid = 'u1';
      await recorder.onForeground();
      expect(repository.writes, hasLength(1));
    });

    test('a write that is pending offline is not repeated', () async {
      // The Firestore future would not complete offline; the recorder does
      // not wait for it and remembers the day at once.
      await recorder.onForeground();
      await recorder.onForeground();

      expect(repository.writes, hasLength(1));
      expect((await store.read('u1')).lastActiveDay, '2026-12-16');
    });

    test('a refused write never fails the caller', () async {
      repository.fail = true;

      await expectLater(recorder.onForeground(), completes);
      await expectLater(recorder.onLedgerWritten(), completes);
    });

    test('two quick events write once', () async {
      await Future.wait([recorder.onForeground(), recorder.onForeground()]);

      expect(repository.writes, hasLength(1));
    });

    test('keeps the state of each user apart', () async {
      await recorder.onForeground();
      uid = 'u2';
      await recorder.onForeground();

      expect(repository.writes, [
        'active u1 2026-12-16 web',
        'active u2 2026-12-16 web',
      ]);
    });
  });

  group('ledger written signal', () {
    test(
      'the first signal of the day adds the recorded day, the next none',
      () async {
        await recorder.onLedgerWritten();
        await recorder.onLedgerWritten();
        await recorder.onLedgerWritten();

        expect(repository.writes, ['recorded u1 2026-12-16']);
      },
    );

    test(
      'a write offline at 23:59 goes to that day, also when it syncs later',
      () async {
        // 23:59 in Vietnam.
        now = DateTime.utc(2026, 12, 15, 16, 59);
        await recorder.onLedgerWritten();

        expect(repository.writes, ['recorded u1 2026-12-15']);
      },
    );

    test('a user makes two marker writes a day at most', () async {
      await recorder.onForeground();
      await recorder.onLedgerWritten();
      await recorder.onLedgerWritten();
      await recorder.onForeground();

      expect(repository.writes, [
        'active u1 2026-12-16 web',
        'recorded u1 2026-12-16',
      ]);
      expect((await store.read('u1')).writesOn('2026-12-16'), 2);
    });

    test('writes again on the next day', () async {
      await recorder.onLedgerWritten();
      now = now.add(const Duration(days: 1));
      await recorder.onLedgerWritten();

      expect(repository.writes, [
        'recorded u1 2026-12-16',
        'recorded u1 2026-12-17',
      ]);
    });

    test('writes nothing with the flag off or nobody signed in', () async {
      enabled = false;
      await recorder.onLedgerWritten();
      enabled = true;
      uid = null;
      await recorder.onLedgerWritten();

      expect(repository.writes, isEmpty);
    });
  });
}
