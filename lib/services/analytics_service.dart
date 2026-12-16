import 'package:our_money/domain/ads/ad_analytics.dart';
import 'package:our_money/domain/ads/ad_placement.dart';

/// Usage statistics (AD-17).
///
/// Collection is turned off at every start (the Android SDK keeps the last
/// setting across launches, so the backend initializer turns it off again)
/// and is turned on only by the consent state, after the user consents to
/// usage statistics (Story 1.6). Android uses Firebase Analytics; web has no
/// Analytics, so its implementation does nothing.
///
/// Events never carry amounts, notes, or account, category or fund names
/// (AD-15). The only events so far are the four of the announcements
/// ([AnnouncementEvent]), each with the `announcement_id` and nothing else.
abstract interface class AnalyticsService {
  /// Turns collection on or off. Never throws.
  Future<void> setCollectionEnabled({required bool enabled});

  /// Logs [event] for the announcement [announcementId]: the one parameter
  /// `announcement_id`. Does nothing while collection is off (the SDK drops
  /// it), and on web. Never throws.
  Future<void> logAnnouncementEvent(
    AnnouncementEvent event, {
    required String announcementId,
  });

  /// Logs that the shopping list was shared (Story 22.2): the one parameter
  /// `row_count`, never a food name. Never throws.
  Future<void> logShoppingShared({required int rowCount});

  /// Logs the ad [event] (Epic 17): only the parameters `placement` and,
  /// when given, `reason`; never anything of the ledger. Does nothing while
  /// collection is off, and on web. Never throws.
  Future<void> logAdEvent(
    AdEvent event, {
    required AdPlacement placement,
    String? reason,
  });
}

/// The Analytics event of sharing the shopping list.
const String shoppingSharedEventName = 'shopping_list_shared';

/// The one parameter of [shoppingSharedEventName].
const String shoppingRowCountParameter = 'row_count';

/// The events about an announcement (Story 12.9, FR-61).
enum AnnouncementEvent {
  /// The banner showed (once per ID per session).
  bannerShown('announcement_banner_shown'),

  /// The user hid the banner.
  bannerDismissed('announcement_banner_dismissed'),

  /// The user tapped the banner's button.
  ctaTapped('announcement_cta_tapped'),

  /// The user opened the app from the push.
  pushOpened('announcement_push_opened');

  new(this.eventName);

  /// The Analytics event name.
  final String eventName;
}

/// The one parameter of an announcement event.
const String announcementIdParameter = 'announcement_id';
