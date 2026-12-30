import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb, visibleForTesting;
import 'package:flutter/semantics.dart' show SemanticsBinding, SemanticsHandle;

SemanticsHandle? _handle;

/// Turns the semantics tree on for the life of the app in a computer's
/// browser, so a screen reader finds the app without the user first looking
/// for Flutter's hidden "Enable accessibility" button (Story 1.9, UX-DR302).
///
/// In the browser of a phone or tablet it stays off until the user presses
/// that button, which a screen reader reads first: the tree is a second copy
/// of the screen in the DOM, which made scrolling about 2.6 times slower,
/// held back each tap for up to 200 ms and could keep the keyboard closed,
/// because the engine focuses a field only after the next frame (31/12/2026).
///
/// Does nothing outside the web, where the platform turns semantics on when a
/// screen reader runs, and nothing when called again.
///
/// Call it after `WidgetsFlutterBinding.ensureInitialized()`.
void keepSemanticsOn({bool isWeb = kIsWeb}) {
  final isMobile =
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
  if (!isWeb || isMobile || _handle != null) return;
  _handle = SemanticsBinding.instance.ensureSemantics();
}

/// Releases the handle taken by [keepSemanticsOn], so a test ends without
/// an active semantics handle.
@visibleForTesting
void releaseSemanticsForTest() {
  _handle?.dispose();
  _handle = null;
}
