/// Asks the server whether the web app may load ads for a household (AD-32).
///
/// The ad script of the web app stays in the page once it is loaded, so what
/// the device remembers is not enough: a household that got a paid plan, or
/// turned Ăn uống on, since the last visit must not load it.
abstract interface class WebAdsCheck {
  /// Whether the server now says that household [householdId] has no paid
  /// plan and Ăn uống off. `false` when it cannot tell (offline, no access,
  /// data this app cannot read). Never throws.
  Future<bool> isClear(String householdId);
}

/// [WebAdsCheck] that never allows ads: the default.
final class NoWebAdsCheck implements WebAdsCheck {
  /// Creates the check.
  const new();

  @override
  Future<bool> isClear(String householdId) async => false;
}
