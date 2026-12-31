import 'package:meta/meta.dart';
import 'package:our_money/domain/transactions/transaction.dart';

/// The changes made on this device that are not on the server yet (FR-1,
/// AD-20): how many wait in each household, since when the oldest one
/// waits, and which documents they change.
@immutable
final class PendingChanges {
  /// Creates a count; households with 0 are left out of [byHousehold],
  /// and households with no ID out of [pendingIdsByHousehold].
  new({
    Map<String, int> byHousehold = const {},
    this.oldestPendingAt,
    Map<String, Set<String>> pendingIdsByHousehold = const {},
  }) : byHousehold = Map.unmodifiable({
         for (final MapEntry(:key, :value) in byHousehold.entries)
           if (value > 0) key: value,
       }),
       pendingIdsByHousehold = Map.unmodifiable({
         for (final MapEntry(:key, :value) in pendingIdsByHousehold.entries)
           if (value.isNotEmpty) key: Set<String>.unmodifiable(value),
       });

  /// Nothing waiting.
  static final PendingChanges none = PendingChanges();

  /// How many changes wait, by household ID; only households above 0.
  final Map<String, int> byHousehold;

  /// When the oldest waiting change was made (device time), or `null` when
  /// nothing waits.
  final DateTime? oldestPendingAt;

  /// The IDs of the documents the waiting changes write, by household ID;
  /// only households with at least one. A document written on another
  /// device is never in it (Story 3.10: the `pending-pill` of a row).
  final Map<String, Set<String>> pendingIdsByHousehold;

  /// How many changes wait in every household together.
  int get total => byHousehold.values.fold(0, (sum, count) => sum + count);

  /// How many changes wait in household [householdId].
  int of(String householdId) => byHousehold[householdId] ?? 0;

  /// The IDs of the documents waiting to sync in household [householdId].
  Set<String> pendingIdsOf(String householdId) =>
      pendingIdsByHousehold[householdId] ?? const {};

  /// Whether a change of document [documentId] of household [householdId]
  /// waits to sync.
  bool isPending(String householdId, String documentId) =>
      pendingIdsByHousehold[householdId]?.contains(documentId) ?? false;

  @override
  bool operator ==(Object other) =>
      other is PendingChanges &&
      other.oldestPendingAt == oldestPendingAt &&
      other.byHousehold.length == byHousehold.length &&
      byHousehold.entries.every(
        (entry) => other.byHousehold[entry.key] == entry.value,
      ) &&
      other.pendingIdsByHousehold.length == pendingIdsByHousehold.length &&
      pendingIdsByHousehold.entries.every((entry) {
        final ids = other.pendingIdsByHousehold[entry.key];
        return ids != null &&
            ids.length == entry.value.length &&
            ids.containsAll(entry.value);
      });

  @override
  int get hashCode => Object.hash(
    oldestPendingAt,
    Object.hashAllUnordered([
      for (final MapEntry(:key, :value) in byHousehold.entries)
        Object.hash(key, value),
    ]),
    Object.hashAllUnordered([
      for (final MapEntry(:key, :value) in pendingIdsByHousehold.entries)
        Object.hash(key, Object.hashAllUnordered(value)),
    ]),
  );

  @override
  String toString() => 'PendingChanges($total)';
}

/// The changes made on this device that are not on the server yet (FR-1),
/// kept by the outbox (AD-20).
///
/// The book shows the count of the household open ("N Giao dịch chờ đồng bộ"),
/// the sidebar and sign-out (S36) the count of every household; sign-out
/// waits for 0 before it signs out, so it never drops unsynced changes.
abstract interface class PendingChangesRepository {
  /// The current changes first, then every change. Never errors.
  Stream<PendingChanges> watch();

  /// [PendingChanges.total] of [watch]: the current count first, then
  /// every change. Never errors.
  Stream<int> watchCount();

  /// Drops every change still waiting, and every change the server
  /// refused, of household [householdId]: the user chose to drop them when
  /// leaving it. Never throws.
  Future<void> discard(String householdId);

  /// The transactions of every change of household [householdId] that is
  /// not on the server: those still waiting and those the server refused,
  /// as this device wrote them, one per change (so a transaction changed
  /// twice is in it twice), oldest change first. "Xuất ra file" of the
  /// leave screen exports them (Story 5.1). Never throws: empty when they
  /// cannot be read.
  Future<List<Transaction>> unsyncedTransactionsOf(String householdId);

  /// Checks, once the device is online, which changes made in an earlier
  /// session reached the server, and sends again those the device lost
  /// with its cache (AD-20). Never throws.
  Future<void> settle();

  /// Forgets everything, at sign-out once nothing waits. Never throws.
  Future<void> clear();
}
