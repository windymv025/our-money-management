import 'package:our_money/data/memory/memory_collapsed_groups_repository.dart';
import 'package:our_money/domain/accounts/collapsed_groups_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The key of the collapsed sections of [uid] in [householdId].
String collapsedGroupsKey(String uid, String householdId) =>
    'ourmoney.collapsed_groups.$uid.$householdId';

/// [CollapsedGroupsRepository] in `shared_preferences` (`localStorage` on
/// web), a string list at [collapsedGroupsKey]. Holds section keys only
/// (group IDs or fixed keys), never a name or an amount.
///
/// Never throws: a failed read reads as nothing stored (every section in
/// its default state), a failed save keeps nothing.
final class SharedPreferencesCollapsedGroupsRepository
    implements CollapsedGroupsRepository {
  /// Creates the repository; [preferences] defaults to a
  /// `SharedPreferencesAsync`, created at the first use.
  new({SharedPreferencesAsync Function()? preferences})
    : _create = preferences ?? SharedPreferencesAsync.new;

  final SharedPreferencesAsync Function() _create;
  SharedPreferencesAsync? _preferences;

  SharedPreferencesAsync get _store => _preferences ??= _create();

  @override
  Future<Set<String>> read(String uid, String householdId) async {
    try {
      final keys = await _store.getStringList(
        collapsedGroupsKey(uid, householdId),
      );
      return {...?keys};
    } on Object {
      return {};
    }
  }

  @override
  Future<void> save(String uid, String householdId, Set<String> keys) async {
    try {
      final key = collapsedGroupsKey(uid, householdId);
      if (keys.isEmpty) {
        await _store.remove(key);
      } else {
        await _store.setStringList(key, keys.toList()..sort());
      }
    } on Object {
      // Not kept: the sections open in their default state next time.
    }
  }
}

/// [CollapsedGroupsRepository] that keeps the state in [_device] only while
/// [_keepOnDevice] says so, checked at each call; otherwise in memory only,
/// gone with the page: on a shared computer ("Máy dùng chung", the
/// Firestore cache in memory) nothing is kept on the device (AD-15).
final class SessionAwareCollapsedGroupsRepository
    implements CollapsedGroupsRepository {
  /// Creates the repository over [_device].
  new(this._device, {required this._keepOnDevice});

  final CollapsedGroupsRepository _device;
  final bool Function() _keepOnDevice;
  final MemoryCollapsedGroupsRepository _memory =
      MemoryCollapsedGroupsRepository();

  bool _keeps() {
    try {
      return _keepOnDevice();
    } on Object {
      return true;
    }
  }

  @override
  Future<Set<String>> read(String uid, String householdId) => _keeps()
      ? _device.read(uid, householdId)
      : _memory.read(uid, householdId);

  @override
  Future<void> save(String uid, String householdId, Set<String> keys) =>
      _keeps()
      ? _device.save(uid, householdId, keys)
      : _memory.save(uid, householdId, keys);
}
