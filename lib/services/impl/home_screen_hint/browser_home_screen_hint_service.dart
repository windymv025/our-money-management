import 'package:our_money/services/home_screen_hint_service.dart';

/// Key in the browser's `localStorage` that remembers S5 was shown.
const String homeScreenHintShownKey = 'ourmoney.home_screen_hint_shown';

/// [HomeScreenHintService] of the web build, over what the browser reports.
///
/// `readStored` and `writeStored` read and write `localStorage`; either may
/// throw (storage turned off, private mode, quota), in which case S5 counts
/// as not shown yet and is remembered in memory until the page closes.
class BrowserHomeScreenHintService implements HomeScreenHintService {
  /// Creates the service for a browser that reports `userAgent` and whether
  /// the page was opened from the Home Screen (`standalone`).
  new({
    required String userAgent,
    required bool standalone,
    required this._readStored,
    required this._writeStored,
  }) : onIphoneSafari = isIphoneSafari(userAgent),
       inIphoneSafariTab = !standalone && isIphoneSafari(userAgent);

  final String? Function(String key) _readStored;
  final void Function(String key, String value) _writeStored;
  bool _shownInMemory = false;

  @override
  final bool inIphoneSafariTab;

  @override
  final bool onIphoneSafari;

  @override
  bool get wasShown {
    if (_shownInMemory) return true;
    try {
      return _readStored(homeScreenHintShownKey) != null;
    } on Object {
      return false;
    }
  }

  @override
  void markShown() {
    _shownInMemory = true;
    try {
      _writeStored(homeScreenHintShownKey, '1');
    } on Object {
      // Remembered in memory only, see above.
    }
  }
}
