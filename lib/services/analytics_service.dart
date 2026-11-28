/// Usage statistics (AD-17).
///
/// Collection is turned off at every start (the Android SDK keeps the last
/// setting across launches, so the backend initializer turns it off again)
/// and is turned on only by the consent state, after the user consents to
/// usage statistics (Story 1.6). Android uses Firebase Analytics; web has no
/// Analytics, so its implementation does nothing.
///
/// Events never carry amounts, notes, or account, category or fund names
/// (AD-15). No event is logged yet.
abstract interface class AnalyticsService {
  /// Turns collection on or off. Never throws.
  Future<void> setCollectionEnabled({required bool enabled});
}
