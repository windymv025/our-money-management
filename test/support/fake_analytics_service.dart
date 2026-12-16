import 'package:our_money/domain/ads/ad_analytics.dart';
import 'package:our_money/domain/ads/ad_placement.dart';
import 'package:our_money/services/analytics_service.dart';

/// An [AnalyticsService] that keeps the collection switch in
/// [isCollectionEnabled] and every change in [changes].
class FakeAnalyticsService implements AnalyticsService {
  /// Every value passed to [setCollectionEnabled], in order.
  final List<bool> changes = [];

  /// Whether collection is on now; off at start.
  bool get isCollectionEnabled => changes.isNotEmpty && changes.last;

  @override
  Future<void> setCollectionEnabled({required bool enabled}) async {
    changes.add(enabled);
  }

  /// Every announcement event logged, in order, with its parameters.
  final List<({AnnouncementEvent event, Map<String, Object> parameters})>
  announcementEvents = [];

  @override
  Future<void> logAnnouncementEvent(
    AnnouncementEvent event, {
    required String announcementId,
  }) async {
    announcementEvents.add((
      event: event,
      parameters: {announcementIdParameter: announcementId},
    ));
  }

  /// The row count of every shared shopping list, in order.
  final List<int> shoppingShares = [];

  @override
  Future<void> logShoppingShared({required int rowCount}) async {
    shoppingShares.add(rowCount);
  }

  /// Every ad event logged, in order, with its parameters.
  final List<({AdEvent event, Map<String, Object> parameters})> adEvents = [];

  @override
  Future<void> logAdEvent(
    AdEvent event, {
    required AdPlacement placement,
    String? reason,
  }) async {
    adEvents.add((
      event: event,
      parameters: adEventParameters(placement: placement, reason: reason),
    ));
  }
}
