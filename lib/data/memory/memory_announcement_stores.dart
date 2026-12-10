import 'dart:async';

import 'package:our_money/domain/announcements/announcement.dart';
import 'package:our_money/domain/announcements/announcement_ports.dart';

/// [DismissedAnnouncementStore] in memory: the default of the app before
/// `bootstrap` overrides it, and for tests.
final class MemoryDismissedAnnouncementStore
    implements DismissedAnnouncementStore {
  /// Creates the store holding [ids].
  new([Iterable<String> ids = const []]) : stored = [...ids];

  /// The stored IDs, oldest first.
  List<String> stored;

  @override
  Future<List<String>> read() async => [...stored];

  @override
  Future<void> write(List<String> ids) async {
    stored = [...ids];
  }
}

/// [AnnouncementPreferenceStore] in memory: the default of the app before
/// `bootstrap` overrides it, and for tests. On by default.
final class MemoryAnnouncementPreferenceStore
    implements AnnouncementPreferenceStore {
  /// Creates the store with the setting [enabled].
  new({this.enabled = true});

  /// The setting now.
  bool enabled;

  final StreamController<bool> _changes = StreamController.broadcast(
    sync: true,
  );

  @override
  Stream<bool> watch() async* {
    yield enabled;
    yield* _changes.stream;
  }

  @override
  Future<void> save({required bool enabled}) async {
    this.enabled = enabled;
    _changes.add(enabled);
  }
}

/// [HouseholdPlanReader] that answers [tier] for every household; tests set
/// it. The app uses the Free adapter until a paid plan exists.
final class MemoryHouseholdPlanReader implements HouseholdPlanReader {
  /// Creates the reader answering [tier].
  const new([this.tier = HouseholdPlanTier.free]);

  /// The plan every household has.
  final HouseholdPlanTier tier;

  @override
  Stream<HouseholdPlanTier> watch(String householdId) => Stream.value(tier);
}
