import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/data/memory/memory_pending_changes_repository.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/funds_screen.dart';
import 'package:our_money/presentation/accounts/money_accounts_screen.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/book/book_screen.dart';
import 'package:our_money/presentation/categories/categories_screen.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/summary_strip.dart';
import 'package:our_money/presentation/home/home_body.dart';
import 'package:our_money/presentation/household/household_hub.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/household/household_settings_screen.dart';
import 'package:our_money/presentation/household/members_screen.dart';
import 'package:our_money/presentation/nutrition/nutrition_settings_screen.dart';
import 'package:our_money/presentation/record/record_form_screen.dart';
import 'package:our_money/presentation/reports/reports_screen.dart';
import 'package:our_money/presentation/settings/settings_screen.dart';
import 'package:our_money/presentation/shell/app_bottom_nav.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/app_shell.dart';
import 'package:our_money/presentation/shell/app_sidebar_nav.dart';
import 'package:our_money/presentation/shell/app_top_bar.dart';
import 'package:our_money/presentation/shell/destination_page.dart';
import 'package:our_money/presentation/shell/fab_record.dart';
import 'package:our_money/presentation/shell/full_screen_page.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';
import 'package:our_money/presentation/theme/motion.dart';

import '../../support/fake_auth_service.dart';
import '../../support/fake_household_repository.dart';
import '../../support/shell_harness.dart';
import '../../support/theme_harness.dart';

final Finder _bottomNav = find.byType(AppBottomNav);
final Finder _sidebar = find.byType(AppSidebarNav);
final Finder _topBar = find.byType(AppTopBar);

Finder _inBottomNav(Finder matching) =>
    find.descendant(of: _bottomNav, matching: matching);

Finder _inSidebar(Finder matching) =>
    find.descendant(of: _sidebar, matching: matching);

/// The destination of the visible [DestinationPage].
AppDestination _shownDestination(WidgetTester tester) =>
    tester.widget<DestinationPage>(find.byType(DestinationPage)).destination;

/// The text of the visible [AppTopBar] title.
String _topBarTitle(WidgetTester tester) => tester
    .widget<Text>(find.descendant(of: _topBar, matching: find.byType(Text)))
    .data!;

/// Expects the household switcher ("Nhà Minh") and the role chip ("Chủ
/// hộ") of a tab root in the top bar, instead of the app name.
void _expectHouseholdInTopBar() {
  expect(
    find.descendant(of: _topBar, matching: find.byType(HouseholdSwitcher)),
    findsOneWidget,
  );
  expect(
    find.descendant(of: _topBar, matching: find.text(testHouseholdName)),
    findsOneWidget,
  );
  expect(
    find.descendant(of: _topBar, matching: find.byType(RoleChip)),
    findsOneWidget,
  );
  expect(
    find.descendant(of: _topBar, matching: find.text('Chủ hộ')),
    findsOneWidget,
  );
  expect(
    find.descendant(of: _topBar, matching: find.text('OurMoney')),
    findsNothing,
  );
}

/// Matches [label] alone (the sidebar) or with its place in the bottom bar
/// ("Tài khoản, tab 5 trên 5").
RegExp _navLabel(String label) =>
    RegExp('^${RegExp.escape(label)}(, tab \\d+ trên \\d+)?\$');

/// Expects the semantics node labelled [label] inside [container] to be a
/// button that is [selected] or not.
void _expectSelected(
  WidgetTester tester,
  Finder container,
  String label, {
  bool selected = true,
}) {
  final node = tester.getSemantics(
    find.descendant(
      of: container,
      matching: find.bySemanticsLabel(_navLabel(label)),
    ),
  );
  expect(node.label, matches(_navLabel(label)));
  expect(
    node,
    isSemantics(
      label: node.label,
      isButton: true,
      hasTapAction: true,
      isSelected: selected,
    ),
    reason: '$label selected: $selected',
  );
}

void main() {
  late AppLocalizations vi;
  late AppLocalizations en;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });

  testWidgets('leaving the book clears its search; staying keeps it', (
    tester,
  ) async {
    await pumpShell(
      tester,
      location: '/book',
      ledger: MemoryLedgerBackend(MemoryLedgerServer()),
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(AppShell)),
    );
    container.read(bookFilterProvider.notifier).setQuery('an');

    await tester.tap(_inBottomNav(find.byIcon(Symbols.menu_book_rounded)));
    await tester.pumpAndSettle();
    expect(container.read(bookFilterProvider).hasQuery, isTrue);

    await tester.tap(_inBottomNav(find.byIcon(Symbols.home_rounded)));
    await tester.pumpAndSettle();
    expect(container.read(bookFilterProvider).hasQuery, isFalse);
  });

  group('compact', () {
    testWidgets('top bar and five-slot bottom bar, Home selected', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpShell(tester);

      expect(_topBar, findsOneWidget);
      _expectHouseholdInTopBar();
      expect(find.byType(BackButton), findsNothing);
      expect(_bottomNav, findsOneWidget);
      expect(_sidebar, findsNothing);
      expect(_shownDestination(tester), AppDestination.home);

      // Trang chủ · Sổ · [+] · Báo cáo · Tài khoản, left to right.
      final xs = [
        tester.getCenter(_inBottomNav(find.text('Trang chủ'))).dx,
        tester.getCenter(_inBottomNav(find.text('Sổ'))).dx,
        tester.getCenter(find.byType(FabRecord)).dx,
        tester.getCenter(_inBottomNav(find.text('Báo cáo'))).dx,
        tester.getCenter(_inBottomNav(find.text('Tài khoản'))).dx,
      ];
      expect(xs, orderedEquals([...xs]..sort()));
      expect(xs[2], closeTo(compactSize.width / 2, 0.01));

      _expectSelected(tester, _bottomNav, 'Trang chủ');
      for (final label in ['Sổ', 'Báo cáo', 'Tài khoản']) {
        _expectSelected(tester, _bottomNav, label, selected: false);
      }
      semantics.dispose();
    });

    testWidgets('screen readers go Trang chủ, Sổ, [+], Báo cáo, Tài khoản', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpShell(tester);

      const bar = [
        'Trang chủ, tab 1 trên 5',
        'Sổ, tab 2 trên 5',
        'Ghi Giao dịch',
        'Báo cáo, tab 4 trên 5',
        'Tài khoản, tab 5 trên 5',
      ];
      final order = [
        for (final node in tester.semantics.simulatedAccessibilityTraversal())
          if (bar.contains(node.label) &&
              node.getSemanticsData().hasAction(SemanticsAction.tap))
            node.label,
      ];
      expect(order, bar);
      semantics.dispose();
    });

    testWidgets('selected tab has the pill, filled icon and bold label', (
      tester,
    ) async {
      await pumpShell(tester);
      final colors = AppColors.defaultLight;

      final selectedIcon = _inBottomNav(find.byIcon(Symbols.home_rounded));
      expect(selectedIcon, findsOneWidget);
      expect(tester.widget<Icon>(selectedIcon).fill, 1);
      expect(tester.widget<Icon>(selectedIcon).color, colors.onPrimary);
      expect(tester.widget<Icon>(selectedIcon).size, bottomNavIconSize);
      final pill = find
          .ancestor(of: selectedIcon, matching: find.byType(DecoratedBox))
          .first;
      final decoration =
          tester.widget<DecoratedBox>(pill).decoration as BoxDecoration;
      expect(decoration.color, colors.primary);
      expect(tester.getSize(pill), bottomNavIndicatorSize);
      final selectedLabel = tester.widget<Text>(
        _inBottomNav(find.text('Trang chủ')),
      );
      expect(selectedLabel.style!.fontWeight, FontWeight.w700);
      expect(selectedLabel.style!.color, colors.onSurface);

      final restingIcon = _inBottomNav(find.byIcon(Symbols.menu_book_rounded));
      expect(restingIcon, findsOneWidget);
      expect(tester.widget<Icon>(restingIcon).fill, 0);
      expect(tester.widget<Icon>(restingIcon).color, colors.onSurfaceVariant);
      final restingLabel = tester.widget<Text>(_inBottomNav(find.text('Sổ')));
      expect(restingLabel.style!.fontWeight, FontWeight.w600);
      expect(restingLabel.style!.color, colors.onSurfaceVariant);
    });

    testWidgets('content uses the 16 margin', (tester) async {
      await pumpShell(tester, location: '/accounts/funds');

      final emptyState = tester.widget<EmptyState>(find.byType(EmptyState));
      expect(emptyState.padding.left, AppSpacing.margin);
      expect(emptyState.padding.right, AppSpacing.margin);
      // The segments sit clear of the top bar, the content clear of the
      // bottom bar at rest.
      expect(
        tester
            .getTopLeft(find.byKey(const ValueKey('accounts-segment-funds')))
            .dy,
        greaterThan(tester.getSize(_topBar).height),
      );
      expect(
        emptyState.padding.bottom,
        moreOrLessEquals(tester.getSize(_bottomNav).height),
      );
    });

    testWidgets('record button rises 20 above the items', (tester) async {
      await pumpShell(tester);

      final fab = find.byType(FabRecord);
      expect(
        tester.getSize(
          find.descendant(of: fab, matching: find.byType(InkWell)),
        ),
        const Size.square(fabRecordSize),
      );
      final itemTop = tester
          .getTopLeft(
            find
                .ancestor(
                  of: _inBottomNav(find.text('Sổ')),
                  matching: find.byType(InkWell),
                )
                .first,
          )
          .dy;
      final fabTop = tester
          .getTopLeft(find.descendant(of: fab, matching: find.byType(InkWell)))
          .dy;
      expect(fabTop, moreOrLessEquals(itemTop + fabRecordOffsetY));
      expect(
        tester
            .widget<Icon>(find.descendant(of: fab, matching: find.byType(Icon)))
            .size,
        fabRecordIconSize,
      );
    });

    testWidgets('tapping [+] opens S11 on the expense tab; ✕ comes back '
        'Home with the focus on [+]', (tester) async {
      final router = await pumpShell(
        tester,
        ledger: MemoryLedgerBackend(MemoryLedgerServer()),
      );

      await tester.tap(find.byType(FabRecord));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(currentPath(router), '/transaction/new/expense');
      expect(find.byType(RecordFormScreen), findsOneWidget);
      expect(find.byType(AppBottomNav), findsNothing);

      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      expect(currentPath(router), '/home');
      expect(_shownDestination(tester), AppDestination.home);
      expect(
        tester.widget<FabRecord>(find.byType(FabRecord)).focusNode!.hasFocus,
        isTrue,
      );
    });

    testWidgets('record button is labelled and has a tooltip', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpShell(tester);

      expect(
        tester.getSemantics(find.bySemanticsLabel('Ghi Giao dịch')),
        isSemantics(label: 'Ghi Giao dịch', isButton: true, hasTapAction: true),
      );
      final tooltip = tester.widget<Tooltip>(
        find.descendant(
          of: find.byType(FabRecord),
          matching: find.byType(Tooltip),
        ),
      );
      expect(tooltip.message, 'Ghi Giao dịch');
      semantics.dispose();
    });

    testWidgets('nav items and [+] have the focus ring; [+] scales', (
      tester,
    ) async {
      await pumpShell(tester);

      expect(_inBottomNav(find.byType(FocusRing)), findsNWidgets(5));
      final fabRing = tester.widget<FocusRing>(
        find.descendant(
          of: find.byType(FabRecord),
          matching: find.byType(FocusRing),
        ),
      );
      expect(fabRing.borderRadius, BorderRadius.circular(AppRadius.full));
      expect(
        find.descendant(
          of: find.byType(FabRecord),
          matching: find.byType(PressScale),
        ),
        findsOneWidget,
      );
    });

    testWidgets('crossing 600 keeps the screen and switches the margin', (
      tester,
    ) async {
      final router = await pumpShell(tester, location: '/accounts/funds');
      final page = tester.element(find.byType(DestinationPage));
      double left() =>
          tester.widget<EmptyState>(find.byType(EmptyState)).padding.left;
      expect(left(), AppSpacing.margin);

      await resizeView(tester, const Size(700, 800));
      expect(left(), AppSpacing.marginTablet);
      expect(_bottomNav, findsOneWidget);
      expect(tester.element(find.byType(DestinationPage)), same(page));
      expect(currentPath(router), '/accounts/funds');

      await resizeView(tester, compactSize);
      expect(left(), AppSpacing.margin);
      expect(tester.element(find.byType(DestinationPage)), same(page));
    });

    testWidgets('medium centres 680 between the system insets', (tester) async {
      await pumpShell(
        tester,
        location: '/accounts/funds',
        size: const Size(800, 800),
      );
      tester.view
        ..padding = const FakeViewPadding(left: 48)
        ..viewPadding = const FakeViewPadding(left: 48);
      await tester.pumpAndSettle();

      final padding = tester
          .widget<EmptyState>(find.byType(EmptyState))
          .padding;
      const side = (800 - 48 - 680) / 2;
      expect(padding.left, 48 + side);
      expect(padding.right, side);
      expect(800 - padding.horizontal, 680);
    });

    testWidgets('medium limits the content to 680, centred, margin 24', (
      tester,
    ) async {
      await pumpShell(
        tester,
        location: '/accounts/funds',
        size: const Size(700, 800),
      );

      expect(_topBar, findsOneWidget);
      expect(_bottomNav, findsOneWidget);
      expect(_sidebar, findsNothing);
      var padding = tester.widget<EmptyState>(find.byType(EmptyState)).padding;
      expect(padding.left, AppSpacing.marginTablet);
      expect(padding.right, AppSpacing.marginTablet);

      await resizeView(tester, const Size(839, 800));
      padding = tester.widget<EmptyState>(find.byType(EmptyState)).padding;
      const side = (839 - 680) / 2;
      expect(padding.left, side);
      expect(padding.right, side);
      expect(839 - padding.horizontal, 680);
      expect(_bottomNav, findsOneWidget);
    });
  });

  group('expanded', () {
    testWidgets('sidebar with five items, no top or bottom bar', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpShell(tester, size: expandedSize);

      expect(_topBar, findsNothing);
      expect(_bottomNav, findsNothing);
      expect(_sidebar, findsOneWidget);
      expect(tester.getSize(_sidebar).width, sidebarNavWidth);
      expect(tester.getTopLeft(_sidebar).dx, 0);
      expect(_inSidebar(find.text('OurMoney')), findsOneWidget);

      final labels = AppDestination.sidebarItems.map((d) => d.label(vi));
      final ys = [
        for (final label in labels)
          tester.getCenter(_inSidebar(find.text(label))).dy,
      ];
      expect(ys, orderedEquals([...ys]..sort()));
      expect(ys.toSet(), hasLength(5));

      _expectSelected(tester, _sidebar, 'Trang chủ');
      for (final label in labels.skip(1)) {
        _expectSelected(tester, _sidebar, label, selected: false);
      }
      semantics.dispose();
    });

    testWidgets('sidebar is the navigation landmark, content the main one', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpShell(tester, size: expandedSize);

      SemanticsFinder withRole(SemanticsRole role) => find.semantics
          .byPredicate((node) => node.getSemanticsData().role == role);
      expect(withRole(SemanticsRole.navigation), findsOne);
      expect(withRole(SemanticsRole.main), findsOne);
      expect(
        tester.getSemantics(_sidebar).getSemanticsData().role,
        SemanticsRole.navigation,
      );
      final mainNode = tester.getSemantics(
        find.ancestor(
          of: find.byType(DestinationPage),
          matching: find.byWidgetPredicate(
            (w) => w is Semantics && w.properties.role == SemanticsRole.main,
          ),
        ),
      );
      expect(mainNode.getSemanticsData().role, SemanticsRole.main);
      semantics.dispose();
    });

    testWidgets('selected item has primary-container and filled icon', (
      tester,
    ) async {
      await pumpShell(tester, size: expandedSize);
      final colors = AppColors.defaultLight;

      final icon = _inSidebar(find.byIcon(Symbols.home_rounded));
      expect(icon, findsOneWidget);
      expect(tester.widget<Icon>(icon).fill, 1);
      expect(tester.widget<Icon>(icon).color, colors.onPrimaryContainer);
      final material = tester.widget<Material>(
        find.ancestor(of: icon, matching: find.byType(Material)).first,
      );
      expect(material.color, colors.primaryContainer);
      final label = tester.widget<Text>(_inSidebar(find.text('Trang chủ')));
      expect(label.style!.color, colors.onPrimaryContainer);

      final resting = _inSidebar(find.byIcon(Symbols.menu_book_rounded));
      expect(tester.widget<Icon>(resting).fill, 0);
      expect(tester.widget<Icon>(resting).color, colors.onSurfaceVariant);
      expect(
        tester
            .widget<Material>(
              find.ancestor(of: resting, matching: find.byType(Material)).first,
            )
            .color,
        Colors.transparent,
      );
      // The household switcher, "+ Ghi giao dịch", the five items and the
      // account menu button of the footer.
      expect(_inSidebar(find.byType(FocusRing)), findsNWidgets(8));
    });

    testWidgets('page has the destination heading and margin 32', (
      tester,
    ) async {
      await pumpShell(tester, size: expandedSize);

      final heading = find.descendant(
        of: find.byType(DestinationPage),
        matching: find.text('Trang chủ'),
      );
      expect(heading, findsOneWidget);
      expect(
        tester.getTopLeft(heading).dx,
        sidebarNavWidth + AppSpacing.marginDesktop,
      );
      expect(find.byType(BackButton), findsNothing);
    });

    testWidgets('the left system inset is applied once, by the sidebar', (
      tester,
    ) async {
      await pumpShell(tester, size: expandedSize);
      tester.view
        ..padding = const FakeViewPadding(left: 48)
        ..viewPadding = const FakeViewPadding(left: 48);
      await tester.pumpAndSettle();

      final heading = find.descendant(
        of: find.byType(DestinationPage),
        matching: find.text('Trang chủ'),
      );
      expect(
        tester.getTopLeft(heading).dx,
        sidebarNavWidth + AppSpacing.marginDesktop,
      );
    });

    testWidgets('footer shows the signed-in user and the pending count', (
      tester,
    ) async {
      final pending = MemoryPendingChangesRepository(
        householdId: testHouseholdId,
      );
      await pumpShell(tester, size: expandedSize, pendingChanges: pending);

      final footer = tester.widget<SidebarFooter>(find.byType(SidebarFooter));
      expect(footer.pendingCount, 0);
      expect(footer.account?.name, testUser.displayName);
      expect(footer.account?.role, 'Chủ hộ');
      expect(footer.onSignOut, isNotNull);
      expect(_inSidebar(find.text('L')), findsOneWidget);
      expect(_inSidebar(find.text('Lan')), findsOneWidget);
      expect(find.byIcon(Symbols.sync_rounded), findsNothing);

      pending.count = 2;
      await tester.pumpAndSettle();
      expect(_inSidebar(find.text(vi.pendingSyncCount(2))), findsOneWidget);
      expect(_inSidebar(find.byIcon(Symbols.sync_rounded)), findsOneWidget);
      // Home shows its own line (UX-DR384).
      expect(find.text(vi.homePendingSyncCount(2)), findsOneWidget);

      pending.count = 0;
      await tester.pumpAndSettle();
      expect(find.byIcon(Symbols.sync_rounded), findsNothing);
    });

    testWidgets('the account menu button is labelled, at least 48, and '
        'offers Đăng xuất', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpShell(tester, size: expandedSize);

      final button = _inSidebar(find.byIcon(Symbols.more_vert_rounded));
      expect(button, findsOneWidget);
      final size = tester.getSize(
        find.ancestor(of: button, matching: find.byType(InkWell)).first,
      );
      expect(size.width, greaterThanOrEqualTo(AppSpacing.minTouchTarget));
      expect(size.height, greaterThanOrEqualTo(AppSpacing.minTouchTarget));
      expect(
        tester
            .widget<Tooltip>(
              find.ancestor(of: button, matching: find.byType(Tooltip)),
            )
            .message,
        vi.accountMenuLabel,
      );
      expect(
        tester.getSemantics(button),
        isSemantics(
          label: vi.accountMenuLabel,
          isButton: true,
          hasTapAction: true,
        ),
      );

      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.text(vi.signOutAction), findsOneWidget);
      expect(find.byIcon(Symbols.logout_rounded), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('tapping Tài khoản and Hộ và Cài đặt opens them; Tài khoản '
        'stays selected on the funds segment', (tester) async {
      final router = await pumpShell(tester, size: expandedSize);

      await tester.tap(_inSidebar(find.text('Tài khoản')));
      await tester.pumpAndSettle();
      expect(currentPath(router), '/accounts');
      expect(_shownDestination(tester), AppDestination.accounts);

      await tester.tap(find.byKey(const ValueKey('accounts-segment-funds')));
      await tester.pumpAndSettle();
      expect(currentPath(router), '/accounts/funds');
      expect(_shownDestination(tester), AppDestination.funds);
      expect(find.byType(BackButton), findsNothing);

      await tester.tap(_inSidebar(find.text('Sổ')));
      await tester.pumpAndSettle();
      expect(currentPath(router), '/book');

      await tester.tap(_inSidebar(find.text('Hộ và Cài đặt')));
      await tester.pumpAndSettle();
      expect(currentPath(router), '/household');
      expect(_sidebar, findsOneWidget);
      expect(_topBar, findsNothing);
    });

    testWidgets('the top bar has no ⚙ (the sidebar has the item)', (
      tester,
    ) async {
      await pumpShell(tester, size: expandedSize);
      expect(find.byKey(const ValueKey('hub-button')), findsNothing);
      expect(find.byTooltip('Hộ và Cài đặt'), findsNothing);
    });
  });

  group('sidebar footer', () {
    testWidgets('shows the pending count and the user when given', (
      tester,
    ) async {
      setUpTestView(tester, size: const Size(288, 400));
      await tester.pumpWidget(
        themedApp(
          home: const Scaffold(
            body: Align(
              alignment: Alignment.bottomLeft,
              child: SizedBox(
                width: sidebarNavWidth,
                child: SidebarFooter(
                  pendingCount: 3,
                  account: SidebarAccount(name: 'minh', role: 'Chủ hộ'),
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text('3 thay đổi chờ đồng bộ'), findsOneWidget);
      expect(find.byIcon(Symbols.sync_rounded), findsOneWidget);
      expect(find.text('M'), findsOneWidget);
      expect(find.text('minh'), findsOneWidget);
      expect(find.text('Chủ hộ'), findsOneWidget);
    });

    testWidgets('hides both parts for 0 and null; role is optional', (
      tester,
    ) async {
      await tester.pumpWidget(
        themedApp(
          home: const Scaffold(
            body: Column(
              children: [
                SidebarFooter(
                  key: Key('empty'),
                  pendingCount: 0,
                  account: null,
                ),
                SidebarFooter(
                  key: Key('no-role'),
                  pendingCount: 0,
                  account: SidebarAccount(name: 'Lan'),
                ),
              ],
            ),
          ),
        ),
      );

      final empty = find.byKey(const Key('empty'));
      expect(
        find.descendant(of: empty, matching: find.byType(Text)),
        findsNothing,
      );
      expect(tester.getSize(empty).height, 0);
      final noRole = find.byKey(const Key('no-role'));
      expect(
        find.descendant(of: noRole, matching: find.byType(Text)),
        findsNWidgets(2), // initial and name
      );
      expect(find.text('L'), findsOneWidget);
    });
  });

  group('sidebar account', () {
    test('the trimmed display name, or the email when it is empty', () {
      expect(
        sidebarAccountOf(displayName: '  Minh ', email: 'a@b.c').name,
        'Minh',
      );
      for (final name in [null, '', '   ']) {
        expect(
          sidebarAccountOf(displayName: name, email: 'a@b.c').name,
          'a@b.c',
          reason: '$name',
        );
      }
      expect(sidebarAccountOf().name, '');
    });

    testWidgets('the footer has no menu button without onSignOut, and '
        'calls it from the menu', (tester) async {
      var signOuts = 0;
      Future<void> pumpFooter({VoidCallback? onSignOut}) => tester.pumpWidget(
        themedApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomLeft,
              child: SizedBox(
                width: sidebarNavWidth,
                child: SidebarFooter(
                  pendingCount: 0,
                  account: const SidebarAccount(name: 'Lan'),
                  onSignOut: onSignOut,
                ),
              ),
            ),
          ),
        ),
      );

      await pumpFooter();
      expect(find.byIcon(Symbols.more_vert_rounded), findsNothing);

      await pumpFooter(onSignOut: () => signOuts++);
      await tester.tap(find.byIcon(Symbols.more_vert_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text(vi.signOutAction));
      await tester.pumpAndSettle();
      expect(signOuts, 1);
      expect(find.text(vi.signOutAction), findsNothing);
    });
  });

  group('navigation', () {
    testWidgets('switching tabs keeps each branch stack', (tester) async {
      final router = await pumpShell(tester, location: '/accounts/funds');

      await tester.tap(_inBottomNav(find.text('Sổ')));
      await tester.pumpAndSettle();
      expect(currentPath(router), '/book');
      expect(_shownDestination(tester), AppDestination.book);

      await tester.tap(_inBottomNav(find.text('Tài khoản')));
      await tester.pumpAndSettle();
      expect(currentPath(router), '/accounts/funds');
      expect(_shownDestination(tester), AppDestination.funds);
    });

    testWidgets('tapping the selected tab returns to its root', (tester) async {
      final router = await pumpShell(tester, location: '/accounts/funds');

      await tester.tap(_inBottomNav(find.text('Tài khoản')));
      await tester.pumpAndSettle();

      expect(currentPath(router), '/accounts');
      expect(_shownDestination(tester), AppDestination.accounts);
    });

    testWidgets('funds segment: Tài khoản selected, no back button, the '
        'household in the top bar, the segments switch', (tester) async {
      final semantics = tester.ensureSemantics();
      final router = await pumpShell(tester, location: '/accounts/funds');

      expect(_bottomNav, findsOneWidget);
      _expectSelected(tester, _bottomNav, 'Tài khoản');
      expect(find.byType(BackButton), findsNothing);
      _expectHouseholdInTopBar();

      await tester.tap(find.byKey(const ValueKey('accounts-segment-accounts')));
      await tester.pumpAndSettle();

      expect(currentPath(router), '/accounts');
      expect(_shownDestination(tester), AppDestination.accounts);
      _expectHouseholdInTopBar();
      semantics.dispose();
    });

    testWidgets('full-screen page: no bottom bar, ✕ returns with state', (
      tester,
    ) async {
      final router = await pumpShell(tester, location: '/accounts/funds');
      final before = tester.element(find.byType(DestinationPage));

      unawaited(router.push(testEditPath));
      await tester.pumpAndSettle();

      expect(find.byType(FullScreenPage), findsOneWidget);
      expect(_bottomNav, findsNothing);
      expect(find.byType(CloseButton), findsOneWidget);
      expect(find.byType(BackButton), findsNothing);
      expect(_topBarTitle(tester), testEditTitle);

      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();

      expect(find.byType(FullScreenPage), findsNothing);
      expect(currentPath(router), '/accounts/funds');
      expect(_bottomNav, findsOneWidget);
      expect(tester.element(find.byType(DestinationPage)), same(before));
    });

    testWidgets('crossing 840 keeps the screen, its stack and selection', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final router = await pumpShell(
        tester,
        size: expandedSize,
        location: '/accounts/funds',
      );
      final page = tester.element(find.byType(DestinationPage));
      _expectSelected(tester, _sidebar, 'Tài khoản');

      await resizeView(tester, compactSize);

      expect(_sidebar, findsNothing);
      expect(_bottomNav, findsOneWidget);
      _expectSelected(tester, _bottomNav, 'Tài khoản');
      expect(tester.element(find.byType(DestinationPage)), same(page));
      expect(currentPath(router), '/accounts/funds');

      await resizeView(tester, expandedSize);
      _expectSelected(tester, _sidebar, 'Tài khoản');
      expect(tester.element(find.byType(DestinationPage)), same(page));
      semantics.dispose();
    });

    testWidgets('the hub on expanded selects Hộ và Cài đặt', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpShell(tester, location: '/household/trash');

      await resizeView(tester, expandedSize);

      _expectSelected(tester, _sidebar, 'Hộ và Cài đặt');
      expect(_shownDestination(tester), AppDestination.trash);
      semantics.dispose();
    });
  });

  group('the ⚙ button and the hub (Story 4.19)', () {
    const hubButton = ValueKey('hub-button');

    for (final (path, destination) in [
      ('/home', AppDestination.home),
      ('/book', AppDestination.book),
      ('/reports', AppDestination.reports),
      ('/accounts', AppDestination.accounts),
      ('/accounts/funds', AppDestination.funds),
    ]) {
      testWidgets('$path: ⚙ at the end of the top bar, opens the hub with '
          'no bottom bar, Back returns', (tester) async {
        final semantics = tester.ensureSemantics();
        final router = await pumpShell(tester, location: path);
        expect(_shownDestination(tester), destination);

        final button = find.descendant(
          of: _topBar,
          matching: find.byKey(hubButton),
        );
        expect(button, findsOneWidget);
        expect(find.byTooltip('Hộ và Cài đặt'), findsOneWidget);
        // The last button of the bar.
        final buttons = find.descendant(
          of: _topBar,
          matching: find.byType(IconButton),
        );
        expect(
          tester.getTopLeft(button).dx,
          tester.getTopLeft(buttons.last).dx,
        );

        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(currentPath(router), '/household');
        expect(_bottomNav, findsNothing);
        expect(find.byType(FabRecord), findsNothing);
        expect(find.byType(HouseholdHub), findsOneWidget);
        expect(find.byType(BackButton), findsOneWidget);

        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        expect(currentPath(router), path);
        expect(_bottomNav, findsOneWidget);
        semantics.dispose();
      });
    }

    testWidgets('a hub screen has no bottom bar and Back returns to the hub', (
      tester,
    ) async {
      final router = await pumpShell(tester, location: '/accounts');
      await tester.tap(find.byKey(hubButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text(vi.navCategories));
      await tester.pumpAndSettle();
      expect(currentPath(router), '/household/categories');
      expect(_bottomNav, findsNothing);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(currentPath(router), '/household');
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(currentPath(router), '/accounts');
    });

    testWidgets('Back with nothing below goes to Home, or to the hub', (
      tester,
    ) async {
      final router = await pumpShell(tester, location: '/household');
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(currentPath(router), '/home');

      router.go('/household/trash');
      await tester.pumpAndSettle();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(currentPath(router), '/household');
    });

    for (final (from, to) in [
      (compactSize, expandedSize),
      (expandedSize, compactSize),
    ]) {
      testWidgets('a snackbar on a hub screen stays single when the window '
          'goes from ${from.width} to ${to.width}, then the app leaves the '
          'hub', (tester) async {
        final router = await pumpShell(
          tester,
          size: from,
          location: '/household',
        );
        ScaffoldMessenger.of(tester.element(find.byType(DestinationPage)))
            .showSnackBar(const SnackBar(content: Text('Đã lưu')));
        await tester.pumpAndSettle();
        final snackBar = find.byType(SnackBar, skipOffstage: false);
        expect(snackBar, findsOneWidget);

        await resizeView(tester, to);
        expect(snackBar, findsOneWidget);

        // Two snackbars in the frame of the hub would share a Hero tag here.
        router.go('/book');
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(currentPath(router), '/book');

        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
        expect(snackBar, findsNothing);
      });
    }

    testWidgets('the ⚙ is there for every role', (tester) async {
      for (final role in HouseholdRole.values) {
        await pumpShell(
          tester,
          households: FakeHouseholdRepository.owner(testHousehold(role: role)),
        );
        expect(find.byKey(hubButton), findsOneWidget, reason: role.name);
      }
    });

    testWidgets('the ⚙ stays on screen at 200% text and 360 wide', (
      tester,
    ) async {
      for (final path in ['/home', '/book', '/reports', '/accounts']) {
        await pumpShell(tester, location: path, textScale: 2);
        expect(tester.takeException(), isNull, reason: path);
        final box = tester.getRect(find.byKey(hubButton));
        expect(box.right, lessThanOrEqualTo(compactSize.width), reason: path);
        expect(box.left, greaterThanOrEqualTo(0), reason: path);
      }
    });

    testWidgets('a viewer has four tabs: Tài khoản reads "tab 4 of 4"', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpShell(
        tester,
        households: FakeHouseholdRepository.owner(
          testHousehold(role: HouseholdRole.viewer),
        ),
      );
      expect(find.bySemanticsLabel('Tài khoản, tab 4 trên 4'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('a writer: Tài khoản reads "tab 5 of 5"', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpShell(tester);
      expect(find.bySemanticsLabel('Tài khoản, tab 5 trên 5'), findsOneWidget);
      expect(find.bySemanticsLabel('Trang chủ, tab 1 trên 5'), findsOneWidget);
      expect(find.bySemanticsLabel('Báo cáo, tab 4 trên 5'), findsOneWidget);
      semantics.dispose();
    });
  });

  group('every destination', () {
    for (final locale in AppLocalizations.supportedLocales) {
      for (final size in [compactSize, expandedSize]) {
        testWidgets(
          'shows its screen or empty state in $locale at ${size.width}',
          (tester) async {
            final l10n = locale.languageCode == 'en' ? en : vi;
            for (final destination in AppDestination.values) {
              await pumpShell(
                tester,
                location: destination.path,
                size: size,
                locale: locale,
              );
              expect(tester.takeException(), isNull);
              expect(_shownDestination(tester), destination);
              if (destination == AppDestination.settings) {
                // S34 has its own screen since Story 1.7.
                expect(find.byType(SettingsScreen), findsOneWidget);
                expect(find.byType(EmptyState), findsNothing);
                continue;
              }
              if (destination == AppDestination.book) {
                // The book since Story 3.10: no ledger here, so the totals
                // strip at 0 and the empty period.
                expect(find.byType(BookBody), findsOneWidget);
                expect(find.byType(SummaryStrip), findsOneWidget);
                expect(find.text(l10n.bookEmptyPeriodTitle), findsOneWidget);
                continue;
              }
              if (destination == AppDestination.reports) {
                // The reports since Story 4.6: no ledger here, so the
                // strip at 0 and "Không có Giao dịch trong khoảng này".
                expect(find.byType(ReportsBody), findsOneWidget);
                expect(find.byType(SummaryStrip), findsOneWidget);
                expect(find.text(l10n.reportsEmptyTitle), findsOneWidget);
                continue;
              }
              if (destination == AppDestination.home) {
                // Home of the household since Story 2.1.
                expect(find.byType(HomeBody), findsOneWidget);
                expect(
                  find.byKey(const ValueKey('period-card-eyebrow')),
                  findsOneWidget,
                );
                continue;
              }
              if (destination == AppDestination.householdHub) {
                // The hub since Story 2.3.
                expect(find.byType(HouseholdHub), findsOneWidget);
                expect(find.byType(EmptyState), findsNothing);
                continue;
              }
              if (destination == AppDestination.accounts) {
                // S24 since Story 3.4: no ledger here, so its own empty
                // state, with the owner's button.
                expect(find.byType(MoneyAccountsBody), findsOneWidget);
                expect(find.text(l10n.emptyMoneyAccountsTitle), findsOneWidget);
                continue;
              }
              if (destination == AppDestination.funds) {
                // S29 since Story 3.5: no ledger here, so its own empty
                // state, with the owner's button.
                expect(find.byType(FundsBody), findsOneWidget);
                expect(find.text(l10n.emptyFundsTitle), findsOneWidget);
                expect(find.text(l10n.emptyFundsOwnerBody), findsOneWidget);
                continue;
              }
              if (destination == AppDestination.categories) {
                // S30 since Story 3.6: no ledger here, so the empty state
                // of the expense tab, with the owner's button.
                expect(find.byType(CategoriesBody), findsOneWidget);
                expect(
                  find.text(l10n.emptyCategoriesExpenseTitle),
                  findsOneWidget,
                );
                continue;
              }
              if (destination == AppDestination.householdSettings) {
                // S23 since Story 3.6.
                expect(find.byType(HouseholdSettingsBody), findsOneWidget);
                expect(
                  find.text(l10n.householdSettingsSubcategories),
                  findsOneWidget,
                );
                continue;
              }
              if (destination == AppDestination.householdMembers) {
                // S21 since Story 2.3.
                expect(find.byType(MembersScreenBody), findsOneWidget);
                expect(find.text(l10n.membersHeading), findsOneWidget);
                continue;
              }
              if (destination == AppDestination.meals) {
                // Ăn uống while off, for the owner: S70 with its switch.
                expect(find.byType(NutritionSettingsBody), findsOneWidget);
                expect(find.text(l10n.mealsEnableLabel), findsOneWidget);
                continue;
              }
              final emptyState = find.byType(EmptyState);
              expect(emptyState, findsOneWidget);
              final widget = tester.widget<EmptyState>(emptyState);
              expect(widget.title, destination.emptyTitle(l10n));
              expect(widget.body, destination.emptyBody(l10n));
              expect(find.text(destination.emptyTitle(l10n)), findsOneWidget);
              expect(find.text(destination.emptyBody(l10n)), findsOneWidget);
            }
          },
        );
      }
    }
  });

  group('large text and contrast', () {
    for (final locale in AppLocalizations.supportedLocales) {
      testWidgets('200% text at 360 in $locale: labels capped, no overflow', (
        tester,
      ) async {
        final l10n = locale.languageCode == 'en' ? en : vi;
        for (final destination in AppDestination.values) {
          await pumpShell(
            tester,
            location: destination.path,
            locale: locale,
            textScale: 2,
          );
          expect(tester.takeException(), isNull);
        }
        await pumpShell(tester, locale: locale, textScale: 2);
        for (final tab in AppDestination.bottomTabs) {
          final label = _inBottomNav(find.text(tab.label(l10n)));
          expect(label, findsOneWidget);
          final text = tester.widget<Text>(label);
          final fontSize = AppTypography.labelMd.fontSize!;
          expect(
            text.textScaler!.scale(fontSize),
            lessThanOrEqualTo(fontSize * bottomNavLabelMaxScale + 0.001),
          );
          final paragraph = tester.renderObject<RenderParagraph>(label);
          expect(paragraph.didExceedMaxLines, isFalse);
          expect(paragraph.size.width, greaterThan(0));
          // Lines break only between words: every word fits the item.
          for (final word in tab.label(l10n).split(' ')) {
            final painter = TextPainter(
              text: TextSpan(text: word, style: paragraph.text.style),
              textScaler: paragraph.textScaler,
              textDirection: TextDirection.ltr,
              maxLines: 1,
            )..layout();
            expect(
              painter.width,
              lessThanOrEqualTo(paragraph.constraints.maxWidth + 0.5),
              reason: '"$word" fits its item',
            );
            painter.dispose();
          }
        }
      });
    }

    testWidgets('200% text at 360: a label keeps its size when selected', (
      tester,
    ) async {
      double accountsScale() => tester
          .widget<Text>(_inBottomNav(find.text(en.navAccounts)))
          .textScaler!
          .scale(1);

      await pumpShell(tester, locale: const Locale('en'), textScale: 2);
      final atRest = accountsScale();
      await pumpShell(
        tester,
        location: '/accounts',
        locale: const Locale('en'),
        textScale: 2,
      );
      expect(accountsScale(), atRest);
    });

    testWidgets('a word too wide for its item is scaled down to fit', (
      tester,
    ) async {
      const style = TextStyle(fontSize: 12, fontFamily: appFontFamily);
      final capped = const TextScaler.linear(2).clamp(maxScaleFactor: 1.3);
      final fitted = fitLongestWord(
        text: 'Household',
        style: style,
        textScaler: capped,
        maxWidth: 40,
        textDirection: TextDirection.ltr,
      );
      expect(fitted.scale(12), lessThan(capped.scale(12)));
      final painter = TextPainter(
        text: const TextSpan(text: 'Household', style: style),
        textScaler: fitted,
        textDirection: TextDirection.ltr,
      )..layout();
      expect(painter.width, lessThanOrEqualTo(40));
      painter.dispose();

      expect(
        fitLongestWord(
          text: 'Sổ',
          style: style,
          textScaler: capped,
          maxWidth: 72,
          textDirection: TextDirection.ltr,
        ),
        capped,
      );
    });

    testWidgets('bars are translucent and blurred by default', (tester) async {
      await pumpShell(tester, location: '/accounts/funds');
      _expectBar(tester, _topBar, opacity: topAppBarOpacity, blurred: true);
      _expectBar(tester, _bottomNav, opacity: bottomNavOpacity, blurred: true);
    });

    testWidgets('high contrast makes both bars solid surface, no blur', (
      tester,
    ) async {
      await pumpShell(tester, location: '/accounts/funds', highContrast: true);
      _expectBar(tester, _topBar, opacity: 1, blurred: false);
      _expectBar(tester, _bottomNav, opacity: 1, blurred: false);
    });
  });

  group('deep links', () {
    testWidgets('/reports opens with Báo cáo selected', (tester) async {
      final semantics = tester.ensureSemantics();
      tester.platformDispatcher.defaultRouteNameTestValue = '/reports';
      addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
      setUpTestView(tester, size: compactSize);

      await tester.pumpWidget(appWithAuth(FakeAuthService.signedIn()));
      await tester.pumpAndSettle();

      expect(_shownDestination(tester), AppDestination.reports);
      _expectSelected(tester, _bottomNav, 'Báo cáo');
      semantics.dispose();
    });

    testWidgets('an unknown path opens Home', (tester) async {
      tester.platformDispatcher.defaultRouteNameTestValue = '/bookmarks';
      addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
      setUpTestView(tester, size: compactSize);

      await tester.pumpWidget(appWithAuth(FakeAuthService.signedIn()));
      await tester.pumpAndSettle();

      expect(_shownDestination(tester), AppDestination.home);
      expect(tester.takeException(), isNull);
    });

    testWidgets('/ opens Home', (tester) async {
      tester.platformDispatcher.defaultRouteNameTestValue = '/';
      addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
      setUpTestView(tester, size: compactSize);

      await tester.pumpWidget(appWithAuth(FakeAuthService.signedIn()));
      await tester.pumpAndSettle();

      expect(_shownDestination(tester), AppDestination.home);
    });
  });

  group('touch targets', () {
    for (final (name, size) in [
      ('compact', compactSize),
      ('expanded', expandedSize),
    ]) {
      testWidgets('$name meets the tap target guidelines', (tester) async {
        final semantics = tester.ensureSemantics();
        await pumpShell(tester, location: '/accounts/funds', size: size);

        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        semantics.dispose();
      });
    }
  });

  group('record button by role (Story 2.2)', () {
    const tabLabels = ['Trang chủ', 'Sổ', 'Báo cáo', 'Tài khoản'];

    /// Expects the four-item bar of a member who may not record: every
    /// tab, no [+], nothing greyed out in its place.
    void expectFourItems() {
      expect(_bottomNav, findsOneWidget);
      expect(find.byType(FabRecord), findsNothing);
      for (final label in tabLabels) {
        expect(_inBottomNav(find.text(label)), findsOneWidget);
      }
      expect(_inBottomNav(find.byType(FocusRing)), findsNWidgets(4));
    }

    for (final (name, household) in [
      ('a viewer', testHousehold(role: HouseholdRole.viewer)),
      (
        'a locked editor',
        testHousehold(role: HouseholdRole.editor, writeLocked: true),
      ),
    ]) {
      for (final size in [compactSize, const Size(700, 800)]) {
        testWidgets('$name at ${size.width}: four items, no [+] on any tab', (
          tester,
        ) async {
          await pumpShell(
            tester,
            size: size,
            households: FakeHouseholdRepository.owner(household),
          );

          for (final label in tabLabels) {
            await tester.tap(_inBottomNav(find.text(label)));
            await tester.pumpAndSettle();
            expectFourItems();
          }
          await tester.tap(_inBottomNav(find.text('Trang chủ')));
          await tester.pumpAndSettle();
          expect(find.text(vi.homeNoMoneyAccountsOthersBody), findsOneWidget);
          expect(find.text(vi.homeCreateMoneyAccount), findsNothing);
        });
      }

      testWidgets(
        '$name: screen readers go Trang chủ, Sổ, Báo cáo, Tài khoản',
        (tester) async {
          final semantics = tester.ensureSemantics();
          await pumpShell(
            tester,
            households: FakeHouseholdRepository.owner(household),
          );

          final spoken = [
            for (final (index, label) in tabLabels.indexed)
              '$label, tab ${index + 1} trên 4',
          ];
          final order = [
            for (final node
                in tester.semantics.simulatedAccessibilityTraversal())
              if (spoken.contains(node.label) &&
                  node.getSemanticsData().hasAction(SemanticsAction.tap))
                node.label,
          ];
          expect(order, spoken);
          expect(find.bySemanticsLabel('Ghi Giao dịch'), findsNothing);
          semantics.dispose();
        },
      );
    }

    testWidgets('a locked editor keeps the "Người ghi" chip', (tester) async {
      await pumpShell(
        tester,
        households: FakeHouseholdRepository.owner(
          testHousehold(role: HouseholdRole.editor, writeLocked: true),
        ),
      );

      expect(
        find.descendant(of: _topBar, matching: find.text(vi.roleEditor)),
        findsOneWidget,
      );
    });

    for (final role in [HouseholdRole.owner, HouseholdRole.editor]) {
      for (final size in [compactSize, const Size(700, 800)]) {
        testWidgets('an ${role.wireName} at ${size.width}: five slots with '
            '[+]', (tester) async {
          await pumpShell(
            tester,
            size: size,
            households: FakeHouseholdRepository.owner(
              testHousehold(role: role),
            ),
          );

          expect(find.byType(FabRecord), findsOneWidget);
          expect(_inBottomNav(find.byType(FocusRing)), findsNWidgets(5));
        });
      }
    }

    testWidgets('while the household loads: no [+]', (tester) async {
      // Never answers.
      final pending = StreamController<CurrentHousehold?>();
      addTearDown(pending.close);
      await pumpShell(
        tester,
        households: FakeHouseholdRepository.owner()
          ..householdAnswer = () => pending.stream,
        settle: false,
      );

      expectFourItems();
    });

    testWidgets('while the memberships load: no [+]', (tester) async {
      await pumpShell(
        tester,
        households: FakeHouseholdRepository.loading(),
        settle: false,
      );

      expectFourItems();
    });

    for (final (name, answer) in [
      (
        'when the household cannot be read',
        () => Stream<CurrentHousehold?>.error(StateError('permission-denied')),
      ),
      (
        'when there is no household',
        () => Stream<CurrentHousehold?>.value(null),
      ),
    ]) {
      testWidgets('$name: no [+]', (tester) async {
        await pumpShell(
          tester,
          households: FakeHouseholdRepository.owner()..householdAnswer = answer,
        );

        expectFourItems();
      });
    }

    for (final size in [compactSize, const Size(700, 800)]) {
      testWidgets('at ${size.width}, the role changes while the app is open: '
          '[+] and the chip follow at once', (tester) async {
        final households = FakeHouseholdRepository.owner();
        final router = await pumpShell(
          tester,
          size: size,
          location: '/reports',
          households: households,
        );
        expect(find.byType(FabRecord), findsOneWidget);

        households.emit([testHousehold(role: HouseholdRole.viewer)]);
        await tester.pumpAndSettle();

        expectFourItems();
        expect(
          find.descendant(of: _topBar, matching: find.text(vi.roleViewer)),
          findsOneWidget,
        );
        expect(currentPath(router), '/reports');
        expect(_shownDestination(tester), AppDestination.reports);

        households.emit([testHousehold()]);
        await tester.pumpAndSettle();

        expect(find.byType(FabRecord), findsOneWidget);
        expect(
          find.descendant(of: _topBar, matching: find.text(vi.roleOwner)),
          findsOneWidget,
        );
        expect(currentPath(router), '/reports');
      });
    }

    testWidgets('a viewer meets the tap target guidelines', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpShell(
        tester,
        location: '/accounts/funds',
        households: FakeHouseholdRepository.owner(
          testHousehold(role: HouseholdRole.viewer),
        ),
      );

      expectFourItems();
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      semantics.dispose();
    });

    for (final locale in AppLocalizations.supportedLocales) {
      testWidgets('a viewer, 200% text at 360 in $locale: no overflow', (
        tester,
      ) async {
        final l10n = locale.languageCode == 'en' ? en : vi;
        for (final destination in AppDestination.bottomTabs) {
          await pumpShell(
            tester,
            location: destination.path,
            locale: locale,
            textScale: 2,
            households: FakeHouseholdRepository.owner(
              testHousehold(role: HouseholdRole.viewer),
            ),
          );
          expect(tester.takeException(), isNull);
          expect(find.byType(FabRecord), findsNothing);
        }
        for (final tab in AppDestination.bottomTabs) {
          final label = _inBottomNav(find.text(tab.label(l10n)));
          expect(label, findsOneWidget);
          final paragraph = tester.renderObject<RenderParagraph>(label);
          expect(paragraph.didExceedMaxLines, isFalse);
        }
      });
    }
  });

  testWidgets('dark mode uses the dark tokens', (tester) async {
    await pumpShell(tester, brightness: Brightness.dark);

    final icon = _inBottomNav(find.byIcon(Symbols.home_rounded));
    expect(tester.widget<Icon>(icon).color, AppColors.defaultDark.onPrimary);
    _expectBar(
      tester,
      _bottomNav,
      opacity: bottomNavOpacity,
      blurred: true,
      colors: AppColors.defaultDark,
    );
  });
}

void _expectBar(
  WidgetTester tester,
  Finder bar, {
  required double opacity,
  required bool blurred,
  AppColors? colors,
}) {
  final surface = (colors ?? AppColors.defaultLight).surface;
  final filter = tester.widget<BackdropFilter>(
    find.descendant(of: bar, matching: find.byType(BackdropFilter)),
  );
  expect(filter.enabled, blurred);
  final background = tester.widget<ColoredBox>(
    find
        .descendant(
          of: find.descendant(of: bar, matching: find.byType(BackdropFilter)),
          matching: find.byType(ColoredBox),
        )
        .first,
  );
  expect(background.color, surface.withValues(alpha: opacity));
}
