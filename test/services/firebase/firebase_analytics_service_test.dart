import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/services/analytics_service.dart';
import 'package:our_money/services/impl/firebase/firebase_analytics_service.dart';

/// Records every collection switch and throws when [fail] is set.
class _FakeAnalytics extends Fake implements FirebaseAnalytics {
  final List<bool> switches = [];
  final List<({String name, Map<String, Object>? parameters})> events = [];
  bool fail = false;

  @override
  Future<void> logEvent({
    required String name,
    Map<String, Object>? parameters,
    List<AnalyticsEventItem>? items,
    AnalyticsCallOptions? callOptions,
  }) async {
    if (fail) throw StateError('analytics failed');
    events.add((name: name, parameters: parameters));
  }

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

  group('shopping list event', () {
    test('carries the row count and nothing else', () async {
      final analytics = _FakeAnalytics();
      final service = FirebaseAnalyticsService(analytics: analytics);

      await service.logShoppingShared(rowCount: 4);

      expect(analytics.events.single.name, 'shopping_list_shared');
      expect(analytics.events.single.parameters, {'row_count': 4});
    });

    test('swallows an SDK failure', () async {
      final analytics = _FakeAnalytics()..fail = true;
      final service = FirebaseAnalyticsService(analytics: analytics);

      await expectLater(service.logShoppingShared(rowCount: 1), completes);
    });
  });

  group('announcement events', () {
    test('carry the announcement_id and nothing else', () async {
      final analytics = _FakeAnalytics();
      final service = FirebaseAnalyticsService(analytics: analytics);

      for (final event in AnnouncementEvent.values) {
        await service.logAnnouncementEvent(event, announcementId: 'sale_1');
      }

      expect(analytics.events.map((e) => e.name), [
        'announcement_banner_shown',
        'announcement_banner_dismissed',
        'announcement_cta_tapped',
        'announcement_push_opened',
      ]);
      for (final event in analytics.events) {
        expect(event.parameters, {'announcement_id': 'sale_1'});
      }
    });

    test('swallow an SDK failure', () async {
      final analytics = _FakeAnalytics()..fail = true;
      final service = FirebaseAnalyticsService(analytics: analytics);

      await expectLater(
        service.logAnnouncementEvent(
          AnnouncementEvent.bannerShown,
          announcementId: 'x',
        ),
        completes,
      );
    });

    test('the web service logs nothing', () async {
      await expectLater(
        const NoopAnalyticsService().logAnnouncementEvent(
          AnnouncementEvent.ctaTapped,
          announcementId: 'x',
        ),
        completes,
      );
    });
  });

  test('NoopAnalyticsService does nothing and never throws', () async {
    await expectLater(
      const NoopAnalyticsService().setCollectionEnabled(enabled: true),
      completes,
    );
  });
}
