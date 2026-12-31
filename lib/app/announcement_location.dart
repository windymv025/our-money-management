import 'package:our_money/app/router.dart';
import 'package:our_money/domain/announcements/announcement_route.dart';

/// Whether the paid-plan screen (FR-33, P3) exists in the app. Until it does,
/// `/plan` opens the book.
const bool planScreenExists = false;

/// The location the app opens for [route], asked for by an announcement (the
/// banner's button, or a tap on the push): the single check of AD-29, next to
/// the quick-record one of AD-28 (`allowedQuickRecordLocation`).
///
/// Only the routes of [parseAnnouncementRoute] pass: `/home`, `/book`,
/// `/reports`, `/accounts` and `/plan` with an optional `offering=<id>`.
/// Anything else, or none, gives the book, and so does `/plan` while there is
/// no [planScreenExists]. The router's `redirect` then applies the sign-in,
/// consent and household gates to the result. Never an address outside the
/// app.
String allowedAnnouncementLocation(String? route) {
  final parsed = parseAnnouncementRoute(route);
  if (parsed == null) return AppRoutes.home;
  if (parsed.startsWith(announcementPlanPath) && !planScreenExists) {
    return AppRoutes.home;
  }
  return parsed;
}
