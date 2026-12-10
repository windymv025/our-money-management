/// The places an announcement may send the user to (AD-29): the single
/// allow-list behind the banner's button and a tap on the push.
///
/// Pure Dart; `lib/app/announcement_location.dart` turns the result into a
/// location of the router.
library;

/// The paths an announcement may open.
const Set<String> announcementPaths = {
  '/home',
  '/book',
  '/reports',
  '/accounts',
  '/plan',
};

/// The path of the paid-plan screen (FR-33, P3), the only one that takes a
/// query parameter.
const String announcementPlanPath = '/plan';

/// The one query parameter of [announcementPlanPath]: the ID of the offering
/// to show.
const String announcementOfferingParameter = 'offering';

/// An offering ID: letters, digits, `_` and `-`, 1 to 64.
final RegExp _offering = RegExp(r'^[A-Za-z0-9_-]{1,64}$');

/// The route written in [route], in its normal form, or `null` when it is
/// not allowed.
///
/// Allowed: `/home`, `/book`, `/reports`, `/accounts` and `/plan`, the last
/// with at most one `offering=<id>`. A missing route, another path, a scheme
/// or host, `//x`, a backslash, a fragment, a percent sign in the path, and
/// any other or repeated query parameter give `null`.
String? parseAnnouncementRoute(String? route) {
  if (route == null ||
      !route.startsWith('/') ||
      route.startsWith('//') ||
      route.contains(r'\')) {
    return null;
  }
  final uri = Uri.tryParse(route);
  if (uri == null ||
      uri.hasScheme ||
      uri.hasAuthority ||
      uri.hasFragment ||
      route.split('?').first.contains('%') ||
      !announcementPaths.contains(uri.path)) {
    return null;
  }
  if (!uri.hasQuery) return route.contains('?') ? null : uri.path;
  if (uri.path != announcementPlanPath) return null;
  final all = uri.queryParametersAll;
  final offerings = all[announcementOfferingParameter];
  if (all.length != 1 ||
      offerings == null ||
      offerings.length != 1 ||
      !_offering.hasMatch(offerings.single)) {
    return null;
  }
  return Uri(
    path: announcementPlanPath,
    queryParameters: {announcementOfferingParameter: offerings.single},
  ).toString();
}
