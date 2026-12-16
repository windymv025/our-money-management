import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/admin/usage_marker.dart';
import 'package:our_money/domain/admin/usage_marker_ports.dart';
import 'package:our_money/presentation/admin/usage_marker_gate.dart';

import '../../support/fake_auth_service.dart';

class _RecordingRepository implements UsageMarkerRepository {
  final List<String> writes = [];

  @override
  Future<void> writeActive({
    required String uid,
    required String day,
    required UsagePlatform platform,
  }) async => writes.add('active $uid $day');

  @override
  Future<void> writeRecorded({
    required String uid,
    required String day,
  }) async => writes.add('recorded $uid $day');
}

void main() {
  late _RecordingRepository repository;
  late DateTime now;

  setUp(() {
    repository = _RecordingRepository();
    now = DateTime.utc(2026, 12, 16, 3);
  });

  Future<void> pump(
    WidgetTester tester, {
    bool enabled = true,
    FakeAuthService? auth,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authServiceProvider.overrideWithValue(
            auth ?? FakeAuthService.signedIn(),
          ),
          usageMarkersEnabledProvider.overrideWithValue(enabled),
          usageMarkerRepositoryProvider.overrideWithValue(repository),
          usageMarkerStoreProvider.overrideWithValue(MemoryUsageMarkerStore()),
          appClockProvider.overrideWithValue(() => now),
        ],
        child: const Directionality(
          textDirection: TextDirection.ltr,
          child: UsageMarkerGate(child: SizedBox()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('writes the marker of the day when the app starts', (
    tester,
  ) async {
    await pump(tester);

    expect(repository.writes, ['active test-uid 2026-12-16']);
  });

  testWidgets('coming back to the foreground on the same day writes nothing', (
    tester,
  ) async {
    await pump(tester);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(repository.writes, hasLength(1));
  });

  testWidgets('coming back on the next day (Vietnam time) writes again', (
    tester,
  ) async {
    await pump(tester);

    now = now.add(const Duration(days: 1));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(repository.writes, [
      'active test-uid 2026-12-16',
      'active test-uid 2026-12-17',
    ]);
  });

  testWidgets('writes nothing with the flag off', (tester) async {
    await pump(tester, enabled: false);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(repository.writes, isEmpty);
  });

  testWidgets('writes nothing while nobody is signed in', (tester) async {
    await pump(tester, auth: FakeAuthService.signedOut());

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(repository.writes, isEmpty);
  });
}
