import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';

/// A place the navigation frame leads to.
///
/// [home], [book], [reports] and [accounts] are the roots of the four
/// bottom-bar tabs (one navigation branch each); [funds] is the second
/// segment of [accounts] (S29 next to S24). [householdHub] is the hub "Hộ và
/// Cài đặt" (S20), opened from the ⚙ button, with the other destinations as
/// its child screens; it is outside the tab branches and has no bottom bar.
/// Icons are Material Symbols Rounded (UX-DR28): one [icon] per destination,
/// drawn with fill 0 at rest and fill 1 while selected (the nav items pass
/// `fill`).
enum AppDestination {
  /// Home.
  home('/home', Symbols.home_rounded),

  /// The book.
  book('/book', Symbols.menu_book_rounded),

  /// Reports.
  reports('/reports', Symbols.pie_chart_rounded),

  /// Accounts: the money accounts (S24), with the funds ([funds]) as its
  /// second segment (UX-DR442).
  accounts('/accounts', Symbols.account_balance_wallet_rounded),

  /// Funds (S29), the second segment of [accounts].
  funds('/accounts/funds', Symbols.savings_rounded),

  /// The household and settings hub (S20), outside the tab branches.
  householdHub('/household', Symbols.settings_rounded),

  /// Categories.
  categories('/household/categories', Symbols.category_rounded),

  /// Transaction templates (S31, Story 3.14).
  templates('/household/templates', Symbols.bolt_rounded),

  /// Recurring transactions (S32, Story 8.1).
  recurring('/household/recurring', Symbols.event_repeat_rounded),

  /// Household and members.
  householdMembers('/household/members', Symbols.people_rounded),

  /// Household settings (S23, UX-DR127).
  householdSettings('/household/household-settings', Symbols.tune_rounded),

  /// Đám tiệc (S48), the events of the household (Story 15.2).
  events('/household/events', Symbols.celebration_rounded),

  /// Ăn uống (S70, UX-DR510), the meals module of the household (Story
  /// 21.3): the owner's switch while it is off, the module frame once on.
  meals('/household/meals', Symbols.restaurant_rounded),

  /// The trash (S33).
  trash('/household/trash', Symbols.delete_rounded),

  /// Settings.
  settings('/household/settings', Symbols.display_settings_rounded);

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
    accounts,
  ];

  /// The five sidebar items, in DESIGN order.
  static const List<AppDestination> sidebarItems = [
    home,
    book,
    reports,
    accounts,
    householdHub,
  ];

  /// The tab root this destination belongs to: itself for a tab root,
  /// [accounts] for [funds], [householdHub] for the hub and its children
  /// (which are outside the tab branches).
  AppDestination get tab {
    if (isTabRoot) return this;
    return this == funds ? accounts : householdHub;
  }

  /// Whether this destination is the root of a bottom-bar tab.
  bool get isTabRoot => bottomTabs.contains(this);

  /// Whether this destination is the hub or one of its child screens, which
  /// have no bottom bar.
  bool get isInHub => tab == householdHub;

  /// Whether this screen is a root of its tab as far as the top bar goes: a
  /// tab root, or [funds] (a segment of the Accounts tab), which show the
  /// household switcher and the ⚙ button and no back button.
  bool get showsAsTabRoot => isTabRoot || this == funds;

  /// Index of [tab] in [bottomTabs], which is also its branch index; -1 for
  /// the hub and its children.
  int get branchIndex => bottomTabs.indexOf(tab);

  /// The path relative to [tab], for a child screen (`funds` for
  /// `/accounts/funds`, `members` for `/household/members`).
  String get childSegment {
    assert(!isTabRoot && this != householdHub, 'a tab root has no parent');
    return path.substring(tab.path.length + 1);
  }

  /// The navigation label, also the title of a child screen.
  String label(AppLocalizations l10n) => switch (this) {
    home => l10n.navHome,
    book => l10n.navBook,
    reports => l10n.navReports,
    accounts => l10n.navAccounts,
    funds => l10n.navFunds,
    householdHub => l10n.navHouseholdAndSettings,
    categories => l10n.navCategories,
    templates => l10n.navTemplates,
    recurring => l10n.navRecurring,
    householdMembers => l10n.navHouseholdMembers,
    householdSettings => l10n.navHouseholdSettings,
    events => l10n.navEvents,
    meals => l10n.navMeals,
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
    accounts => l10n.emptyMoneyAccountsTitle,
    funds => l10n.emptyFundsTitle,
    householdHub => l10n.emptyHouseholdTitle,
    categories => l10n.emptyCategoriesTitle,
    templates => l10n.templatesEmptyTitle,
    recurring => l10n.recurringEmptyTitle,
    householdMembers => l10n.emptyHouseholdMembersTitle,
    householdSettings => l10n.emptyHouseholdSettingsTitle,
    events => l10n.eventsEmptyTitle,
    meals => l10n.mealsEmptyTitle,
    trash => l10n.trashEmptyTitle,
    settings => l10n.emptySettingsTitle,
  };

  /// Text of the empty state shown until the feature exists.
  String emptyBody(AppLocalizations l10n) => switch (this) {
    home => l10n.emptyHomeBody,
    book => l10n.emptyBookBody,
    reports => l10n.emptyReportsBody,
    accounts => l10n.emptyMoneyAccountsBody,
    funds => l10n.emptyFundsBody,
    householdHub => l10n.emptyHouseholdBody,
    categories => l10n.emptyCategoriesBody,
    templates => l10n.templatesEmptyBody,
    recurring => l10n.recurringEmptyBody,
    householdMembers => l10n.emptyHouseholdMembersBody,
    householdSettings => l10n.emptyHouseholdSettingsBody,
    events => l10n.eventsEmptyBody,
    meals => l10n.mealsEmptyBody,
    trash => l10n.trashEmptyBody,
    settings => l10n.emptySettingsBody,
  };
}

/// The sidebar item to show as selected for the route [location] (a path):
/// the destination whose path is the longest prefix of [location], whole
/// segments only. The hub "Hộ và Cài đặt" and every screen below it select
/// [AppDestination.householdHub]; [AppDestination.funds] selects
/// [AppDestination.accounts]. `null` when no destination matches (such as the
/// splash route).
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
    null => null,
    AppDestination.funds => AppDestination.accounts,
    _ when best.isInHub => AppDestination.householdHub,
    _ => best,
  };
}
