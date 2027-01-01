import 'package:our_money/app/router.dart';

/// The location a surface outside the app (the reminder notification, and
/// later the widgets, the ongoing notification, the Quick Settings tile and
/// the shortcuts, Story 12.2, AD-28) asks the app to open for a quick
/// record: the expense form, from the reminder.
const String reminderRecordLocation =
    '/transaction/new/expense?source=reminder';

/// The value of `source` for a tap on the Android quick-record widget
/// (Story 12.4).
const String widgetRecordSource = 'widget';

/// The value of `source` for a tap on the ongoing quick-record notification
/// (Story 12.6).
const String notificationRecordSource = 'notification';

/// The value of `source` for a tap on the Quick Settings tile (Story 12.7).
const String tileRecordSource = 'tile';

/// The value of `source` for a tap on a shortcut of the app icon (Story 12.8).
const String shortcutRecordSource = 'shortcut';

/// The value of `source` for the shortcuts of the installed web app, set in
/// `web/manifest.json` (Story 12.8).
const String pwaRecordSource = 'pwa';

/// The location a shortcut of the app icon sends for a record of [kind]
/// (`expense`, `income` or `transfer`).
String shortcutRecordLocation(String kind) => Uri(
  path: '/transaction/new/$kind',
  queryParameters: {quickRecordSourceParameter: shortcutRecordSource},
).toString();

/// The location the Quick Settings tile sends: the expense form.
final String tileRecordLocation = Uri(
  path: '/transaction/new/expense',
  queryParameters: {quickRecordSourceParameter: tileRecordSource},
).toString();

/// The location the ongoing notification sends for a record of [kind]
/// (`expense`, `income` or `transfer`).
String notificationRecordLocation(String kind) => Uri(
  path: '/transaction/new/$kind',
  queryParameters: {quickRecordSourceParameter: notificationRecordSource},
).toString();

/// The location the widget sends for a record of [kind] (`expense`,
/// `income` or `transfer`), prefilled from the Mẫu [templateId] when given.
String widgetRecordLocation(String kind, {String? templateId}) => Uri(
  path: '/transaction/new/$kind',
  queryParameters: {
    AppRoutes.transactionTemplateParameter: ?templateId,
    quickRecordSourceParameter: widgetRecordSource,
  },
).toString();

/// Query parameter that names the surface a quick record came from.
const String quickRecordSourceParameter = AppRoutes.transactionSourceParameter;

/// The kinds of transaction a quick record may open.
const Set<String> _kinds = {'expense', 'income', 'transfer'};

/// The query parameters a quick record location may carry.
const Set<String> _parameters = {
  AppRoutes.transactionTemplateParameter,
  quickRecordSourceParameter,
};

/// A value of `template` or `source`: letters, digits, `_` and `-`, 1 to 64.
final RegExp _value = RegExp(r'^[A-Za-z0-9_-]{1,64}$');

/// The location the app opens for [location], asked for by a surface
/// outside the app: the single gate of AD-28.
///
/// Only `/transaction/new/<expense|income|transfer>` passes, with at most
/// the query parameters `template` and `source`, each once with a plain
/// value; it is returned in that normal form. Anything else (any other
/// path, a host or scheme, `//x`, a backslash, a fragment, another or a
/// repeated parameter) gives the book. The router's `redirect` then applies the
/// sign-in, consent, household and role gates to the result.
String allowedQuickRecordLocation(String? location) {
  final home = AppRoutes.home;
  if (location == null ||
      !location.startsWith('/') ||
      location.startsWith('//') ||
      location.contains(r'\')) {
    return home;
  }
  final uri = Uri.tryParse(location);
  if (uri == null ||
      uri.hasScheme ||
      uri.hasAuthority ||
      uri.hasFragment ||
      location.split('?').first.contains('%')) {
    return home;
  }
  final segments = uri.pathSegments;
  if (segments.length != 3 ||
      segments[0] != 'transaction' ||
      segments[1] != 'new' ||
      !_kinds.contains(segments[2])) {
    return home;
  }
  final query = <String, String>{};
  for (final entry in uri.queryParametersAll.entries) {
    if (!_parameters.contains(entry.key) ||
        entry.value.length != 1 ||
        !_value.hasMatch(entry.value.single)) {
      return home;
    }
    query[entry.key] = entry.value.single;
  }
  return Uri(
    path: '/transaction/new/${segments[2]}',
    queryParameters: query.isEmpty ? null : query,
  ).toString();
}
