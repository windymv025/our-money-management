import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/categories/categories_screen.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/household/household_hub.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/household/household_settings_screen.dart';
import 'package:our_money/presentation/household/members_screen.dart';
import 'package:our_money/presentation/settings/settings_row.dart';
import 'package:our_money/presentation/settings/settings_screen.dart';
import 'package:our_money/presentation/shell/app_bottom_nav.dart';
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

  test('lists the screens that exist, in the UX-DR121 order (no accounts '
      'or funds: they are in the Accounts tab)', () {
    expect(householdHubItems, [
      AppDestination.householdMembers,
      AppDestination.householdSettings,
      AppDestination.events,
      AppDestination.meals,
      AppDestination.categories,
      AppDestination.templates,
      AppDestination.recurring,
      AppDestination.trash,
      AppDestination.settings,
    ]);
  });

  testWidgets(
    'compact: "Thành viên & Lời mời", "Cài đặt Hộ", "Đám tiệc", "Danh mục", '
    '"Mẫu giao dịch", "Giao dịch định kỳ", "Thùng rác", "Cài đặt", full '
    'screen without the bottom bar',
    (tester) async {
      await pumpShell(tester, location: '/household');

      expect(find.byType(HouseholdHub), findsOneWidget);
      expect(find.byType(EmptyState), findsNothing);
      expect(rowLabels(tester), [
        vi.membersAndInvitesTitle,
        vi.navHouseholdSettings,
        vi.navEvents,
        vi.navMeals,
        vi.navCategories,
        vi.navTemplates,
        vi.navRecurring,
        vi.navTrash,
        vi.navSettings,
      ]);
      // A tab since Story 24.15: the bar shows, and there is no way back.
      expect(find.byType(AppBottomNav), findsOneWidget);
      expect(find.byType(BackButton), findsNothing);
      expect(
        find.descendant(
          of: find.byType(AppTopBar),
          matching: find.byType(HouseholdSwitcher),
        ),
        findsOneWidget,
      );
      final tops = [
        for (final label in [
          vi.membersAndInvitesTitle,
          vi.navHouseholdSettings,
          vi.navEvents,
          vi.navMeals,
          vi.navCategories,
          vi.navTemplates,
          vi.navTrash,
          vi.navSettings,
        ])
          tester.getTopLeft(find.widgetWithText(SettingsRow, label)).dy,
      ];
      for (var i = 1; i < tops.length; i++) {
        expect(tops[i - 1], lessThan(tops[i]));
      }
      for (final row in tester.widgetList(find.byType(SettingsRow))) {
        expect(
          tester.getSize(find.byWidget(row)).height,
          greaterThanOrEqualTo(settingsRowMinHeight),
        );
      }
    },
  );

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

    await tester.tap(find.widgetWithText(HubLinkRow, vi.navSettings));
    await tester.pumpAndSettle();
    expect(currentPath(router), '/household/settings');
    expect(find.byType(SettingsScreen), findsOneWidget);
  });

  testWidgets('in English', (tester) async {
    await pumpShell(tester, location: '/household', locale: const Locale('en'));
    expect(find.text(en.membersAndInvitesTitle), findsOneWidget);
    expect(find.text(en.navHouseholdSettings), findsOneWidget);
    expect(find.text(en.navCategories), findsOneWidget);
    expect(find.widgetWithText(HubLinkRow, en.navSettings), findsOneWidget);
  });

  testWidgets(
    'expanded: the hub opens from the sidebar item "Hộ và Cài đặt" and '
    'row "Thành viên & Lời mời" opens S21',
    (tester) async {
      final router = await pumpShell(tester, size: expandedSize);

      await tester.tap(
        find.descendant(
          of: find.byType(AppSidebarNav),
          matching: find.text(vi.navHouseholdAndSettings),
        ),
      );
      await tester.pumpAndSettle();
      expect(currentPath(router), '/household');
      expect(find.byType(HouseholdHub), findsOneWidget);
      expect(find.byType(AppSidebarNav), findsOneWidget);
      expect(find.byType(AppTopBar), findsNothing);

      await tester.tap(find.text(vi.membersAndInvitesTitle));
      await tester.pumpAndSettle();

      expect(currentPath(router), '/household/members');
      expect(find.byType(AppSidebarNav), findsOneWidget);
      expect(
        tester
            .widget<DestinationPage>(find.byType(DestinationPage))
            .destination,
        AppDestination.householdMembers,
      );
      expect(find.byType(MembersScreenBody), findsOneWidget);
      expect(find.text(vi.membersHeading), findsOneWidget);
      // The expanded page heading is the long name.
      expect(
        find.descendant(
          of: find.byType(DestinationPage),
          matching: find.text(vi.navHouseholdMembers),
        ),
        findsOneWidget,
      );
      expect(find.text(vi.membersAndInvitesTitle), findsNothing);
    },
  );

  testWidgets('S21 has no household settings link on any window: the hub '
      'has the row', (tester) async {
    for (final size in [compactSize, expandedSize]) {
      await pumpShell(tester, size: size, location: '/household/members');
      expect(
        find.descendant(
          of: find.byType(MembersScreenBody),
          matching: find.byType(HubLinkRow),
        ),
        findsNothing,
      );
    }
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
