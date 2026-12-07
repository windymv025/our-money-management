import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/funds_screen.dart';
import 'package:our_money/presentation/accounts/money_accounts_screen.dart';
import 'package:our_money/presentation/categories/categories_screen.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/household/household_hub.dart';
import 'package:our_money/presentation/household/household_settings_screen.dart';
import 'package:our_money/presentation/household/members_screen.dart';
import 'package:our_money/presentation/settings/settings_screen.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/app_sidebar_nav.dart';
import 'package:our_money/presentation/shell/app_top_bar.dart';
import 'package:our_money/presentation/shell/destination_page.dart';

import '../../support/shell_harness.dart';

void main() {
  late AppLocalizations vi;
  late AppLocalizations en;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });

  List<String> rowLabels(WidgetTester tester) => [
    for (final row in tester.widgetList<HubLinkRow>(find.byType(HubLinkRow)))
      row.destination.compactLabel(vi),
  ];

  test('lists the screens that exist, in the UX-DR121 order', () {
    expect(householdHubItems, [
      AppDestination.householdMembers,
      AppDestination.householdSettings,
      AppDestination.moneyAccounts,
      AppDestination.funds,
      AppDestination.categories,
      AppDestination.templates,
      AppDestination.recurring,
      AppDestination.trash,
      AppDestination.settings,
    ]);
  });

  testWidgets('compact: "Thành viên & Lời mời", "Cài đặt Hộ", "Tài khoản '
      'tiền", "Quỹ", "Danh mục", "Mẫu giao dịch", "Giao dịch định kỳ", '
      '"Thùng rác", "Cài đặt"', (tester) async {
    await pumpShell(tester, location: '/household');

    expect(find.byType(HouseholdHub), findsOneWidget);
    expect(find.byType(EmptyState), findsNothing);
    expect(rowLabels(tester), [
      vi.membersAndInvitesTitle,
      vi.navHouseholdSettings,
      vi.navMoneyAccounts,
      vi.navFunds,
      vi.navCategories,
      vi.navTemplates,
      vi.navRecurring,
      vi.navTrash,
      vi.navSettings,
    ]);
    final tops = [
      for (final label in [
        vi.membersAndInvitesTitle,
        vi.navHouseholdSettings,
        vi.navMoneyAccounts,
        vi.navFunds,
        vi.navCategories,
        vi.navTemplates,
        vi.navTrash,
        vi.navSettings,
      ])
        tester.getTopLeft(find.text(label)).dy,
    ];
    for (var i = 1; i < tops.length; i++) {
      expect(tops[i - 1], lessThan(tops[i]));
    }
    for (final row in tester.widgetList(find.byType(HubLinkRow))) {
      expect(
        tester.getSize(find.byWidget(row)).height,
        greaterThanOrEqualTo(hubLinkRowMinHeight),
      );
    }
  });

  testWidgets('each row opens its screen, with a way back to the hub', (
    tester,
  ) async {
    final router = await pumpShell(tester, location: '/household');

    await tester.tap(find.text(vi.membersAndInvitesTitle));
    await tester.pumpAndSettle();
    expect(currentPath(router), '/household/members');
    expect(find.byType(MembersScreenBody), findsOneWidget);
    expect(find.byType(BackButton), findsOneWidget);
    // The phone top bar names S21 as the hub does.
    expect(
      find.descendant(
        of: find.byType(AppTopBar),
        matching: find.text(vi.membersAndInvitesTitle),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(currentPath(router), '/household');

    await tester.tap(find.text(vi.navMoneyAccounts));
    await tester.pumpAndSettle();
    expect(currentPath(router), '/household/accounts');
    expect(find.byType(MoneyAccountsBody), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(currentPath(router), '/household');

    await tester.tap(find.text(vi.navFunds));
    await tester.pumpAndSettle();
    expect(currentPath(router), '/household/funds');
    expect(find.byType(FundsBody), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(currentPath(router), '/household');

    await tester.tap(find.text(vi.navHouseholdSettings));
    await tester.pumpAndSettle();
    expect(currentPath(router), '/household/household-settings');
    expect(find.byType(HouseholdSettingsBody), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(currentPath(router), '/household');

    await tester.tap(find.text(vi.navCategories));
    await tester.pumpAndSettle();
    expect(currentPath(router), '/household/categories');
    expect(find.byType(CategoriesBody), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(currentPath(router), '/household');

    await tester.tap(find.text(vi.navSettings));
    await tester.pumpAndSettle();
    expect(currentPath(router), '/household/settings');
    expect(find.byType(SettingsScreen), findsOneWidget);
  });

  testWidgets('in English', (tester) async {
    await pumpShell(tester, location: '/household', locale: const Locale('en'));
    expect(find.text(en.membersAndInvitesTitle), findsOneWidget);
    expect(find.text(en.navMoneyAccounts), findsOneWidget);
    expect(find.text(en.navFunds), findsOneWidget);
    expect(find.text(en.navHouseholdSettings), findsOneWidget);
    expect(find.text(en.navCategories), findsOneWidget);
    expect(find.text(en.navSettings), findsOneWidget);
  });

  testWidgets('expanded: the sidebar item "Hộ & Thành viên" opens S21', (
    tester,
  ) async {
    final router = await pumpShell(tester, size: expandedSize);

    await tester.tap(
      find.descendant(
        of: find.byType(AppSidebarNav),
        matching: find.text(vi.navHouseholdMembers),
      ),
    );
    await tester.pumpAndSettle();

    expect(currentPath(router), '/household/members');
    expect(
      tester.widget<DestinationPage>(find.byType(DestinationPage)).destination,
      AppDestination.householdMembers,
    );
    expect(find.byType(MembersScreenBody), findsOneWidget);
    expect(find.text(vi.membersHeading), findsOneWidget);
    // The expanded page heading keeps the sidebar name.
    expect(
      find.descendant(
        of: find.byType(DestinationPage),
        matching: find.text(vi.navHouseholdMembers),
      ),
      findsOneWidget,
    );
    expect(find.text(vi.membersAndInvitesTitle), findsNothing);
  });

  testWidgets('expanded: S21 links to household settings at the top; '
      'compact S21 has no such row', (tester) async {
    final router = await pumpShell(
      tester,
      size: expandedSize,
      location: '/household/members',
    );
    final link = find.descendant(
      of: find.byType(MembersScreenBody),
      matching: find.byType(HubLinkRow),
    );
    expect(link, findsOneWidget);
    expect(
      tester.widget<HubLinkRow>(link).destination,
      AppDestination.householdSettings,
    );
    expect(
      tester.getTopLeft(link).dy,
      lessThan(tester.getTopLeft(find.text(vi.membersHeading)).dy),
    );

    await tester.tap(link);
    await tester.pumpAndSettle();
    expect(currentPath(router), '/household/household-settings');
    expect(find.byType(HouseholdSettingsBody), findsOneWidget);
    // Household settings keep "Hộ & Thành viên" selected in the sidebar.
    expect(
      sidebarDestinationFor('/household/household-settings'),
      AppDestination.householdMembers,
    );

    await pumpShell(tester, location: '/household/members');
    expect(
      find.descendant(
        of: find.byType(MembersScreenBody),
        matching: find.byType(HubLinkRow),
      ),
      findsNothing,
    );
  });

  testWidgets('200% text at 360: no overflow', (tester) async {
    for (final locale in AppLocalizations.supportedLocales) {
      await pumpShell(
        tester,
        location: '/household',
        locale: locale,
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(HubLinkRow), findsNWidgets(householdHubItems.length));
    }
  });
}
