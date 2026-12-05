/// Tells whether the user may use the paid colour themes (Story 1.11).
///
/// A port: the adapter decides where the answer comes from. In P1 and P2
/// there is no paid plan to buy, so the adapter always answers `false`
/// (`FreeThemeEntitlement`); a later phase replaces it.
abstract interface class ThemeEntitlement {
  /// Whether the paid colour themes are unlocked, then every change.
  Stream<bool> watchPaidThemes();
}
