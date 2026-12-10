import 'package:our_money/domain/announcements/announcement.dart';
import 'package:our_money/domain/announcements/announcement_ports.dart';

/// The [HouseholdPlanReader] of P1 and P2: every household is on the Free
/// plan, because no plan can be bought yet (like `FreeThemeEntitlement`). A
/// later phase replaces it.
class FreeHouseholdPlanReader implements HouseholdPlanReader {
  /// Creates the adapter.
  const new();

  @override
  Stream<HouseholdPlanTier> watch(String householdId) =>
      Stream.value(HouseholdPlanTier.free);
}
