import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/shell/app_destination.dart';

void main() {
  test('bottom tabs are Home, Book, Reports, Accounts in branch order', () {
    expect(AppDestination.bottomTabs, [
      AppDestination.home,
      AppDestination.book,
      AppDestination.reports,
      AppDestination.accounts,
    ]);
    for (final (index, tab) in AppDestination.bottomTabs.indexed) {
      expect(tab.isTabRoot, isTrue);
      expect(tab.branchIndex, index);
    }
  });

  test('sidebar lists the five items in DESIGN order', () {
    expect(AppDestination.sidebarItems, [
      AppDestination.home,
      AppDestination.book,
      AppDestination.reports,
      AppDestination.accounts,
      AppDestination.householdHub,
    ]);
  });

  test('the funds are a segment of the Accounts tab', () {
    expect(AppDestination.funds.tab, AppDestination.accounts);
    expect(AppDestination.funds.branchIndex, 3);
    expect(AppDestination.funds.childSegment, 'funds');
    expect(AppDestination.funds.path, '/accounts/funds');
    expect(AppDestination.funds.showsAsTabRoot, isTrue);
    expect(AppDestination.funds.isInHub, isFalse);
  });

  test('the hub and its screens are outside the tab branches', () {
    for (final destination in AppDestination.values) {
      if (!destination.isInHub) continue;
      expect(destination.tab, AppDestination.householdHub);
      expect(destination.branchIndex, -1);
      expect(destination.isTabRoot, isFalse);
      if (destination == AppDestination.householdHub) continue;
      expect(destination.path, '/household/${destination.childSegment}');
    }
  });

  test('paths are unique and match AppRoutes', () {
    final paths = AppDestination.values.map((d) => d.path).toList();
    expect(paths.toSet(), hasLength(AppDestination.values.length));
    expect(AppRoutes.home, '/home');
    expect(AppRoutes.book, '/book');
    expect(AppRoutes.reports, '/reports');
    expect(AppRoutes.household, '/household');
    expect(AppRoutes.accounts, '/accounts');
    expect(AppRoutes.funds, '/accounts/funds');
    expect(AppRoutes.categories, '/household/categories');
    expect(AppRoutes.householdMembers, '/household/members');
    expect(AppRoutes.settings, '/household/settings');
    expect(AppRoutes.householdSettings, '/household/household-settings');
    expect(AppRoutes.trash, '/household/trash');
    expect(AppRoutes.editTransaction('tx/1'), '/transaction/edit/tx%2F1');
    expect(AppRoutes.deletedMoneyAccounts, '/money-account/deleted');
  });

  test('S26 is below Accounts or Home', () {
    expect(
      AppRoutes.accountDetail(AppDestination.accounts, 'a/1'),
      '/accounts/a%2F1',
    );
    expect(
      AppRoutes.accountDetail(AppDestination.home, 'a1'),
      '/home/account/a1',
    );
    expect(AppRoutes.isAccountDetailPath('/accounts/a1'), isTrue);
    expect(AppRoutes.isAccountDetailPath('/home/account/a1'), isTrue);
    expect(AppRoutes.isAccountDetailPath('/accounts/funds'), isFalse);
    expect(
      AppRoutes.isAccountDetailPath('/accounts/a1/transaction/t'),
      isFalse,
    );
    expect(AppRoutes.isAccountDetailPath('/accounts'), isFalse);
  });

  test('category form routes', () {
    expect(
      AppRoutes.newCategory(CategoryKind.expense),
      '/category/new/expense',
    );
    expect(
      AppRoutes.newCategory(CategoryKind.income, parentId: 'p 1'),
      '/category/new/income?parent=p+1',
    );
    expect(AppRoutes.editCategory('c/1'), '/category/edit/c%2F1');
  });

  test('household settings is not a sidebar item', () {
    expect(
      AppDestination.sidebarItems,
      isNot(contains(AppDestination.householdSettings)),
    );
  });

  test('the trash is a child of the hub, not a sidebar item', () {
    expect(AppDestination.trash.tab, AppDestination.householdHub);
    expect(AppDestination.trash.childSegment, 'trash');
    expect(AppDestination.sidebarItems, isNot(contains(AppDestination.trash)));
  });

  test('each destination has its own Material Symbols Rounded icon', () {
    final icons = AppDestination.values.map((d) => d.icon).toSet();
    expect(icons, hasLength(AppDestination.values.length));
    expect(AppDestination.home.icon, Symbols.home_rounded);
  });

  group('sidebarDestinationFor', () {
    test('picks the destination with the longest matching path', () {
      expect(sidebarDestinationFor('/home'), AppDestination.home);
      expect(sidebarDestinationFor('/book'), AppDestination.book);
      expect(sidebarDestinationFor('/reports'), AppDestination.reports);
      expect(sidebarDestinationFor('/accounts'), AppDestination.accounts);
      expect(sidebarDestinationFor('/accounts/funds'), AppDestination.accounts);
    });

    test('matches deeper paths by whole segments only', () {
      expect(sidebarDestinationFor('/accounts/a1'), AppDestination.accounts);
      expect(
        sidebarDestinationFor('/accounts/funds/abc'),
        AppDestination.accounts,
      );
      expect(sidebarDestinationFor('/book/2026-11'), AppDestination.book);
      expect(sidebarDestinationFor('/bookmarks'), isNull);
      expect(sidebarDestinationFor('/accountsx'), isNull);
    });

    test('the hub and every screen below it select Hộ và Cài đặt', () {
      for (final path in [
        '/household',
        '/household/members',
        '/household/members/uid-1',
        '/household/household-settings',
        '/household/categories',
        '/household/templates',
        '/household/recurring',
        '/household/trash',
        '/household/settings',
        '/household/settings/color-theme',
        '/household/fundsx',
      ]) {
        expect(
          sidebarDestinationFor(path),
          AppDestination.householdHub,
          reason: path,
        );
      }
    });

    test('routes outside the shell select nothing', () {
      expect(sidebarDestinationFor('/'), isNull);
      expect(sidebarDestinationFor('/test-edit'), isNull);
      expect(sidebarDestinationFor('/transaction/edit/tx-1'), isNull);
    });
  });

  for (final locale in AppLocalizations.supportedLocales) {
    test('every destination has a label and empty state in $locale', () async {
      final l10n = await AppLocalizations.delegate.load(locale);
      for (final destination in AppDestination.values) {
        expect(destination.label(l10n), isNotEmpty);
        expect(destination.emptyTitle(l10n), isNotEmpty);
        expect(destination.emptyBody(l10n), isNotEmpty);
      }
      final labels = AppDestination.values.map((d) => d.label(l10n)).toSet();
      expect(labels, hasLength(AppDestination.values.length));
    });
  }

  test('Vietnamese labels use the AGENTS.md terms', () async {
    final l10n = await AppLocalizations.delegate.load(const Locale('vi'));
    expect(AppDestination.sidebarItems.map((d) => d.label(l10n)), [
      'Trang chủ',
      'Sổ',
      'Báo cáo',
      'Tài khoản',
      'Hộ và Cài đặt',
    ]);
    expect(AppDestination.funds.label(l10n), 'Tài khoản riêng');
    expect(l10n.navTabPosition('Tài khoản', 5, 5), 'Tài khoản, tab 5 trên 5');
    expect(l10n.recordTransaction, 'Ghi Giao dịch');
    expect(l10n.pendingSyncCount(3), '3 thay đổi chờ đồng bộ');
  });

  test('English pending count has singular and plural', () async {
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    expect(l10n.pendingSyncCount(1), '1 change pending sync');
    expect(l10n.pendingSyncCount(3), '3 changes pending sync');
  });

  test('S12 is below Home and the book; the sidebar keeps the tab', () {
    expect(
      AppRoutes.transactionDetail(AppDestination.book, 'tx-1'),
      '/book/transaction/tx-1',
    );
    expect(
      AppRoutes.transactionDetail(AppDestination.home, 'a b'),
      '/home/transaction/a%20b',
    );
    expect(AppRoutes.transactionDetailSegment, 'transaction/:transactionId');
    expect(
      sidebarDestinationFor('/book/transaction/tx-1'),
      AppDestination.book,
    );
    expect(
      sidebarDestinationFor('/home/transaction/tx-1'),
      AppDestination.home,
    );
  });
}
