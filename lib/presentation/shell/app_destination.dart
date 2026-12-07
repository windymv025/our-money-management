import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';

/// A place the navigation frame leads to.
///
/// [home], [book], [reports] and [household] are the roots of the four
/// bottom-bar tabs (one navigation branch each); the others are child
/// screens of [household] that the sidebar lists on expanded windows. Icons
/// are Material Symbols Rounded (UX-DR28): one [icon] per destination, drawn
/// with fill 0 at rest and fill 1 while selected (the nav items pass `fill`).
enum AppDestination {
  /// Home.
  home('/home', Symbols.home_rounded),

  /// The book.
  book('/book', Symbols.menu_book_rounded),

  /// Reports.
  reports('/reports', Symbols.pie_chart_rounded),

  /// The hub of the household branch.
  household('/household', Symbols.groups_rounded),

  /// Money accounts.
  moneyAccounts('/household/accounts', Symbols.account_balance_wallet_rounded),

  /// Funds.
  funds('/household/funds', Symbols.savings_rounded),

  /// Categories.
  categories('/household/categories', Symbols.category_rounded),

  /// Transaction templates (S31, Story 3.14). Not a sidebar item: on
  /// expanded windows it opens from Settings, like the trash.
  templates('/household/templates', Symbols.bolt_rounded),

  /// Recurring transactions (S32, Story 8.1). Not a sidebar item: on
  /// expanded windows it opens from Settings, like the templates.
  recurring('/household/recurring', Symbols.event_repeat_rounded),

  /// Household and members.
  householdMembers('/household/members', Symbols.people_rounded),

  /// Household settings (S23). Not a sidebar item: on expanded windows it
  /// opens from Household and members (UX-DR127).
  householdSettings('/household/household-settings', Symbols.tune_rounded),

  /// The trash (S33). Not a sidebar item: on expanded windows it opens
  /// from Settings (EXPERIENCE "Settings › Trash").
  trash('/household/trash', Symbols.delete_rounded),

  /// Settings.
  settings('/household/settings', Symbols.settings_rounded);

  new(this.path, this.icon);

  /// The full route path.
  final String path;

  /// The icon; fill 0 at rest, fill 1 while selected.
  final IconData icon;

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
    recurring => l10n.navRecurring,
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
    recurring => l10n.recurringEmptyTitle,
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
    recurring => l10n.recurringEmptyBody,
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
/// [AppDestination.householdMembers]; the trash, the templates and the
/// recurring transactions select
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
    AppDestination.trash ||
    AppDestination.templates ||
    AppDestination.recurring => AppDestination.settings,
    _ => best,
  };
}
