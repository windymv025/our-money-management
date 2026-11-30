import 'package:meta/meta.dart';

/// The changes made on this device that are not on the server yet (FR-1,
/// AD-20): how many wait in each household, and since when the oldest one
/// waits.
@immutable
final class PendingChanges {
  /// Creates a count; households with 0 are left out of [byHousehold].
  new({Map<String, int> byHousehold = const {}, this.oldestPendingAt})
    : byHousehold = Map.unmodifiable({
        for (final MapEntry(:key, :value) in byHousehold.entries)
          if (value > 0) key: value,
      });

  /// Nothing waiting.
  static final PendingChanges none = PendingChanges();

  /// How many changes wait, by household ID; only households above 0.
  final Map<String, int> byHousehold;

  /// When the oldest waiting change was made (device time), or `null` when
  /// nothing waits.
  final DateTime? oldestPendingAt;

  /// How many changes wait in every household together.
  int get total => byHousehold.values.fold(0, (sum, count) => sum + count);

  /// How many changes wait in household [householdId].
  int of(String householdId) => byHousehold[householdId] ?? 0;

  @override
  bool operator ==(Object other) =>
      other is PendingChanges &&
      other.oldestPendingAt == oldestPendingAt &&
      other.byHousehold.length == byHousehold.length &&
      byHousehold.entries.every(
        (entry) => other.byHousehold[entry.key] == entry.value,
      );

  @override
  int get hashCode => Object.hash(
    oldestPendingAt,
    Object.hashAllUnordered([
      for (final MapEntry(:key, :value) in byHousehold.entries)
        Object.hash(key, value),
    ]),
  );

  @override
  String toString() => 'PendingChanges($total)';
}

/// The changes made on this device that are not on the server yet (FR-1),
/// kept by the outbox (AD-20).
///
/// Home shows the count of the household open ("N Giao dịch chờ đồng bộ"),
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

  /// Checks, once the device is online, which changes made in an earlier
  /// session reached the server, and sends again those the device lost
  /// with its cache (AD-20). Never throws.
  Future<void> settle();

  /// Forgets everything, at sign-out once nothing waits. Never throws.
  Future<void> clear();
}
