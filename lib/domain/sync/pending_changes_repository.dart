/// Counts the changes made on this device that are not on the server yet
/// (FR-1).
///
/// Sign-out (S36) waits for the count to reach 0 before it signs out, so it
/// never drops unsynced changes, and the sidebar footer shows it as "N thay
/// đổi chờ đồng bộ". Until the outbox exists (Epic 3 connects it), the app
/// uses a repository that always counts 0.
abstract interface class PendingChangesRepository {
  /// The current count, then every change. Never errors.
  Stream<int> watchCount();
}
