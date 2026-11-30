import 'package:our_money/domain/household/household.dart';

/// The user's new role when the household shown went from [previous] to
/// [next] and only their role in it changed, for the "Vai trò của bạn giờ
/// là …" snackbar; otherwise `null`.
///
/// A change counts only when both are households (not `null`, which stands
/// for none, loading or an error), with the same ID, and different roles,
/// whatever the reason: the owner changed it, or the user received or
/// handed over ownership. Switching households, a household that loads,
/// and a change of anything else (`write_locked`, the name, the settings)
/// give `null`.
HouseholdRole? roleChangeOf(
  CurrentHousehold? previous,
  CurrentHousehold? next,
) {
  if (previous == null || next == null) return null;
  if (previous.id != next.id) return null;
  if (previous.role == next.role) return null;
  return next.role;
}
