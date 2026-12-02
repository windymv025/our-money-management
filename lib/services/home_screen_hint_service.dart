/// What S5, the "Thêm vào màn hình chính" hint, needs to know about the
/// browser (Story 1.9, FR-56).
///
/// S5 shows only in Safari on an iPhone, in a browser tab (not opened from
/// the Home Screen), and only once per device: Safari may delete data that
/// is not synced yet after 7 days without a visit, and reminders work only
/// once the app is on the Home Screen. Outside the web the app uses
/// [NoHomeScreenHintService], which never shows it.
abstract interface class HomeScreenHintService {
  /// Whether the app runs in a Safari tab on an iPhone or iPod touch.
  bool get inIphoneSafariTab;

  /// Whether the app runs in Safari on an iPhone or iPod touch, in a tab or
  /// opened from the Home Screen: where Safari may delete data that is not
  /// synced yet (the long-unsynced warning, AD-18).
  bool get onIphoneSafari;

  /// Whether S5 was shown on this device already.
  bool get wasShown;

  /// Remembers that S5 was shown. Never throws: when the browser cannot
  /// store it, it is remembered until the page closes.
  void markShown();
}

/// Whether S5 should show now: in a Safari tab on an iPhone, and never
/// before on this device.
bool shouldShowHomeScreenHint(HomeScreenHintService service) =>
    service.inIphoneSafariTab && !service.wasShown;

final RegExp _otherIosBrowser = RegExp(
  'CriOS|FxiOS|EdgiOS|OPiOS|OPT/|GSA/|DuckDuckGo|YaBrowser',
);

/// Whether [userAgent] is Safari on an iPhone or iPod touch.
///
/// Other iOS browsers (Chrome, Firefox, Edge, Opera, the Google app,
/// DuckDuckGo, Yandex) and in-app browsers (Zalo, Facebook) use the same
/// engine but have their own way to add to the Home Screen, or none, so the
/// steps of S5 do not apply there. An iPad says "iPad" or, by default,
/// "Macintosh", so it never matches.
bool isIphoneSafari(String userAgent) =>
    (userAgent.contains('iPhone') || userAgent.contains('iPod')) &&
    userAgent.contains('Version/') &&
    userAgent.contains('Safari/') &&
    !_otherIosBrowser.hasMatch(userAgent);

/// [HomeScreenHintService] outside the web: S5 never shows.
class NoHomeScreenHintService implements HomeScreenHintService {
  /// Creates the service.
  const new();

  @override
  bool get inIphoneSafariTab => false;

  @override
  bool get onIphoneSafari => false;

  @override
  bool get wasShown => false;

  @override
  void markShown() {}
}
