import 'package:material_ui/material_ui.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';

/// A place the navigation frame leads to.
///
/// [home], [book], [reports] and [household] are the roots of the four
/// bottom-bar tabs (one navigation branch each); the others are child
/// screens of [household] that the sidebar lists on expanded windows. Icons
/// are the bundled Material Icons: [icon] (outlined) at rest and
/// [selectedIcon] (filled) while selected; DESIGN asks for Material Symbols,
/// which the stack has no package for, so they are kept here to change in
/// one place.
enum AppDestination {
  /// Home.
  home('/home', Icons.home_outlined, Icons.home),

  /// The book.
  book('/book', Icons.menu_book_outlined, Icons.menu_book),

  /// Reports.
  reports('/reports', Icons.pie_chart_outline, Icons.pie_chart),

  /// The hub of the household branch.
  household('/household', Icons.groups_outlined, Icons.groups),

  /// Money accounts.
  moneyAccounts(
    '/household/accounts',
    Icons.account_balance_wallet_outlined,
    Icons.account_balance_wallet,
  ),

  /// Funds.
  funds('/household/funds', Icons.savings_outlined, Icons.savings),

  /// Categories.
  categories('/household/categories', Icons.category_outlined, Icons.category),

  /// Transaction templates (S31, Story 3.14). Not a sidebar item: on
  /// expanded windows it opens from Settings, like the trash.
  templates('/household/templates', Icons.bolt_outlined, Icons.bolt),

  /// Household and members.
  householdMembers('/household/members', Icons.people_outline, Icons.people),

  /// Household settings (S23). Not a sidebar item: on expanded windows it
  /// opens from Household and members (UX-DR127).
  householdSettings(
    '/household/household-settings',
    Icons.tune_outlined,
    Icons.tune,
  ),

  /// The trash (S33). Not a sidebar item: on expanded windows it opens
  /// from Settings (EXPERIENCE "Settings › Trash").
  trash('/household/trash', Icons.delete_outline, Icons.delete),

  /// Settings.
  settings('/household/settings', Icons.settings_outlined, Icons.settings);

  new(this.path, this.icon, this.selectedIcon);

  /// The full route path.
  final String path;

  /// The icon at rest (outlined).
  final IconData icon;

  /// The icon while selected (filled).
  final IconData selectedIcon;

  /// The four bottom-bar tabs, in branch order. The `[+]` button sits between
  /// the second and the third.
  static const List<AppDestination> bottomTabs = [
    home,
    book,
    reports,
    household,
  ];

  /// The eight sidebar items, in DESIGN order.
  static const List<AppDestination> sidebarItems = [
    home,
    book,
    reports,
    moneyAccounts,
    funds,
    categories,
    householdMembers,
    settings,
  ];

  /// The tab root this destination belongs to: itself for a tab root,
  /// [household] for its child screens.
  AppDestination get tab => isTabRoot ? this : household;

  /// Whether this destination is the root of a bottom-bar tab.
  bool get isTabRoot => bottomTabs.contains(this);

  /// Index of [tab] in [bottomTabs], which is also its branch index.
  int get branchIndex => bottomTabs.indexOf(tab);

  /// The path relative to [tab], for a child screen (`funds` for
  /// `/household/funds`).
  String get childSegment {
    assert(!isTabRoot, 'a tab root has no parent');
    return path.substring(tab.path.length + 1);
  }

  /// The navigation label, also the title of a child screen.
  String label(AppLocalizations l10n) => switch (this) {
    home => l10n.navHome,
    book => l10n.navBook,
    reports => l10n.navReports,
    household => l10n.navHousehold,
    moneyAccounts => l10n.navMoneyAccounts,
    funds => l10n.navFunds,
    categories => l10n.navCategories,
    templates => l10n.navTemplates,
    householdMembers => l10n.navHouseholdMembers,
    householdSettings => l10n.navHouseholdSettings,
    trash => l10n.navTrash,
    settings => l10n.navSettings,
  };

  /// The name in the household hub and in the top bar of a child screen
  /// (compact and medium windows): "Thành viên & Lời mời" for
  /// [householdMembers] (EXPERIENCE S21), [label] for the others. The
  /// sidebar and the expanded page heading keep [label].
  String compactLabel(AppLocalizations l10n) =>
      this == householdMembers ? l10n.membersAndInvitesTitle : label(l10n);

  /// Title of the empty state shown until the feature exists.
  String emptyTitle(AppLocalizations l10n) => switch (this) {
    home => l10n.emptyHomeTitle,
    book => l10n.emptyBookTitle,
    reports => l10n.emptyReportsTitle,
    household => l10n.emptyHouseholdTitle,
    moneyAccounts => l10n.emptyMoneyAccountsTitle,
    funds => l10n.emptyFundsTitle,
    categories => l10n.emptyCategoriesTitle,
    templates => l10n.templatesEmptyTitle,
    householdMembers => l10n.emptyHouseholdMembersTitle,
    householdSettings => l10n.emptyHouseholdSettingsTitle,
    trash => l10n.trashEmptyTitle,
    settings => l10n.emptySettingsTitle,
  };

  /// Text of the empty state shown until the feature exists.
  String emptyBody(AppLocalizations l10n) => switch (this) {
    home => l10n.emptyHomeBody,
    book => l10n.emptyBookBody,
    reports => l10n.emptyReportsBody,
    household => l10n.emptyHouseholdBody,
    moneyAccounts => l10n.emptyMoneyAccountsBody,
    funds => l10n.emptyFundsBody,
    categories => l10n.emptyCategoriesBody,
    templates => l10n.templatesEmptyBody,
    householdMembers => l10n.emptyHouseholdMembersBody,
    householdSettings => l10n.emptyHouseholdSettingsBody,
    trash => l10n.trashEmptyBody,
    settings => l10n.emptySettingsBody,
  };
}

/// The sidebar item to show as selected for the route [location] (a path):
/// the destination whose path is the longest prefix of [location], whole
/// segments only. The household hub (`/household`) and household settings
/// have no sidebar item of their own and select
/// [AppDestination.householdMembers]; the trash and the templates select
/// [AppDestination.settings], where it opens from. `null` when no
/// destination matches (such as the splash route).
AppDestination? sidebarDestinationFor(String location) {
  AppDestination? best;
  for (final destination in AppDestination.values) {
    final path = destination.path;
    final matches =
        location == path ||
        (location.startsWith(path) && location[path.length] == '/');
    if (matches && (best == null || path.length > best.path.length)) {
      best = destination;
    }
  }
  return switch (best) {
    AppDestination.household ||
    AppDestination.householdSettings => AppDestination.householdMembers,
    AppDestination.trash || AppDestination.templates => AppDestination.settings,
    _ => best,
  };
}
