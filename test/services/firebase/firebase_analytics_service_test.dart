import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/services/impl/firebase/firebase_analytics_service.dart';

/// Records every collection switch and throws when [fail] is set.
class _FakeAnalytics extends Fake implements FirebaseAnalytics {
  final List<bool> switches = [];
  bool fail = false;

  @override
  Future<void> setAnalyticsCollectionEnabled(bool enabled) async {
    if (fail) throw StateError('analytics failed');
    switches.add(enabled);
  }
}

void main() {
  group('FirebaseAnalyticsService', () {
    test('passes the switch to the SDK as given', () async {
      final analytics = _FakeAnalytics();
      final service = FirebaseAnalyticsService(analytics: analytics);

      await service.setCollectionEnabled(enabled: true);
      await service.setCollectionEnabled(enabled: false);

      expect(analytics.switches, [true, false]);
    });

    test('swallows an SDK failure', () async {
      final analytics = _FakeAnalytics()..fail = true;
      final service = FirebaseAnalyticsService(analytics: analytics);

      await expectLater(service.setCollectionEnabled(enabled: true), completes);
      expect(analytics.switches, isEmpty);
    });
  });

  test('NoopAnalyticsService does nothing and never throws', () async {
    await expectLater(
      const NoopAnalyticsService().setCollectionEnabled(enabled: true),
      completes,
    );
  });
}
