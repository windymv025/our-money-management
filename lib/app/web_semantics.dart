import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:flutter/semantics.dart' show SemanticsBinding, SemanticsHandle;

SemanticsHandle? _handle;

/// Turns the semantics tree on for the life of the app on web, so a screen
/// reader finds the app without the user first looking for Flutter's
/// hidden "Enable accessibility" button (Story 1.9, UX-DR302). Does nothing
/// outside the web, where the platform turns semantics on when a screen
/// reader runs, and nothing when called again.
///
/// Call it after `WidgetsFlutterBinding.ensureInitialized()`.
void keepSemanticsOn({bool isWeb = kIsWeb}) {
  if (!isWeb || _handle != null) return;
  _handle = SemanticsBinding.instance.ensureSemantics();
}

/// Releases the handle taken by [keepSemanticsOn], so a test ends without
/// an active semantics handle.
@visibleForTesting
void releaseSemanticsForTest() {
  _handle?.dispose();
  _handle = null;
}
