/// Removes the app data kept on this device (AD-15).
///
/// Sign-out calls it after the user is signed out, so the next person on a
/// shared or sold device finds nothing of the previous user's.
abstract interface class LocalDataRepository {
  /// Removes every piece of app data kept on this device, such as the
  /// Firestore cache. Never throws: a failure is reported by the adapter
  /// and sign-out goes on.
  Future<void> clear();

  /// Removes what an earlier [clear] could not, such as a web cache another
  /// tab still held. Called once at start, before anything reads the data.
  ///
  /// Returns `true` when it just removed such leftovers and the app must
  /// start again (on web, reload the page); `false` when there was nothing
  /// left or removing failed again (reported by the adapter). Never throws.
  Future<bool> clearLeftovers();
}
