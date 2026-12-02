import 'package:our_money/domain/accounts/collapsed_groups_repository.dart';

/// [CollapsedGroupsRepository] in memory: for tests, and for a shared
/// computer, where nothing is kept on the device.
final class MemoryCollapsedGroupsRepository
    implements CollapsedGroupsRepository {
  /// Creates an empty repository.
  new();

  /// The stored keys, by `{uid}/{householdId}`.
  final Map<String, Set<String>> stored = {};

  @override
  Future<Set<String>> read(String uid, String householdId) async => {
    ...?stored['$uid/$householdId'],
  };

  @override
  Future<void> save(String uid, String householdId, Set<String> keys) async {
    stored['$uid/$householdId'] = {...keys};
  }
}
