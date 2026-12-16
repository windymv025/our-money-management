import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:our_money/domain/ads/ad_analytics.dart';
import 'package:our_money/domain/ads/ad_placement.dart';
import 'package:our_money/services/analytics_service.dart';

/// [AnalyticsService] on Firebase Analytics, for Android only.
///
/// Collection starts off: the Android manifest sets
/// `firebase_analytics_collection_enabled=false` for the first launch, and
/// because the SDK keeps the last `setAnalyticsCollectionEnabled` value
/// across launches (overriding the manifest), the backend initializer turns
/// it off again at every start. Only the consent state turns it on, through
/// this service. No Advertising ID and no ad personalization signals. The
/// SDK is read only when needed, and a failure is swallowed (the switch
/// stays as it was).
class FirebaseAnalyticsService implements AnalyticsService {
  /// Creates the service. [analytics] defaults to the instance of the
  /// default Firebase app.
  new({FirebaseAnalytics? analytics}) : _analyticsOverride = analytics;

  final FirebaseAnalytics? _analyticsOverride;

  @override
  Future<void> setCollectionEnabled({required bool enabled}) async {
    try {
      final analytics = _analyticsOverride ?? FirebaseAnalytics.instance;
      await analytics.setAnalyticsCollectionEnabled(enabled);
    } on Object {
      // Firebase did not start, or the SDK failed: nothing to switch.
    }
  }

  @override
  Future<void> logAnnouncementEvent(
    AnnouncementEvent event, {
    required String announcementId,
  }) async {
    try {
      final analytics = _analyticsOverride ?? FirebaseAnalytics.instance;
      await analytics.logEvent(
        name: event.eventName,
        parameters: {announcementIdParameter: announcementId},
      );
    } on Object {
      // Statistics never get in the way of the app.
    }
  }

  @override
  Future<void> logShoppingShared({required int rowCount}) async {
    try {
      final analytics = _analyticsOverride ?? FirebaseAnalytics.instance;
      await analytics.logEvent(
        name: shoppingSharedEventName,
        parameters: {shoppingRowCountParameter: rowCount},
      );
    } on Object {
      // Statistics never get in the way of the app.
    }
  }

  @override
  Future<void> logAdEvent(
    AdEvent event, {
    required AdPlacement placement,
    String? reason,
  }) async {
    try {
      final analytics = _analyticsOverride ?? FirebaseAnalytics.instance;
      await analytics.logEvent(
        name: event.eventName,
        parameters: adEventParameters(placement: placement, reason: reason),
      );
    } on Object {
      // Statistics never get in the way of the app.
    }
  }
}

/// [AnalyticsService] for web, which has no Analytics (no `measurementId`):
/// does nothing and never touches `FirebaseAnalytics`.
class NoopAnalyticsService implements AnalyticsService {
  /// Creates the service.
  const new();

  @override
  Future<void> setCollectionEnabled({required bool enabled}) async {}

  @override
  Future<void> logAnnouncementEvent(
    AnnouncementEvent event, {
    required String announcementId,
  }) async {}

  @override
  Future<void> logShoppingShared({required int rowCount}) async {}

  @override
  Future<void> logAdEvent(
    AdEvent event, {
    required AdPlacement placement,
    String? reason,
  }) async {}
}
