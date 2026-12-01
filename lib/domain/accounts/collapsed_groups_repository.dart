import 'package:our_money/domain/accounts/account_layout.dart';
import 'package:our_money/domain/categories/category_layout.dart';

/// Where the collapsed state of the account and category sections lives
/// (FR-7, FR-12): on this device, for one user and one household, never on
/// the server, so it never reaches another member or another device.
///
/// It keeps only the section keys whose state differs from the default
/// ([isSectionCollapsed]): a group collapsed, or a hidden, archived funds
/// or hidden categories section opened.
abstract interface class CollapsedGroupsRepository {
  /// The keys stored for [uid] in [householdId]; empty when nothing is
  /// stored or it cannot be read. Never throws.
  Future<Set<String>> read(String uid, String householdId);

  /// Stores [keys] for [uid] in [householdId]. Never throws.
  Future<void> save(String uid, String householdId, Set<String> keys);
}

/// Whether section [key] is collapsed, given the [toggled] keys a
/// [CollapsedGroupsRepository] keeps: a group is open by default, the
/// hidden section ([hiddenSectionKey]), the archived funds section
/// ([archivedFundsSectionKey]) and the hidden categories sections
/// ([hiddenExpenseCategoriesKey], [hiddenIncomeCategoriesKey]) collapsed by
/// default.
bool isSectionCollapsed(String key, Set<String> toggled) =>
    _collapsedByDefault.contains(key)
    ? !toggled.contains(key)
    : toggled.contains(key);

const Set<String> _collapsedByDefault = {
  hiddenSectionKey,
  archivedFundsSectionKey,
  hiddenExpenseCategoriesKey,
  hiddenIncomeCategoriesKey,
};
