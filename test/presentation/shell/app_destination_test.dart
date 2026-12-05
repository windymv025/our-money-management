import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/shell/app_destination.dart';

void main() {
  test('bottom tabs are Home, Book, Reports, Household in branch order', () {
    expect(AppDestination.bottomTabs, [
      AppDestination.home,
      AppDestination.book,
      AppDestination.reports,
      AppDestination.household,
    ]);
    for (final (index, tab) in AppDestination.bottomTabs.indexed) {
      expect(tab.isTabRoot, isTrue);
      expect(tab.branchIndex, index);
    }
  });

  test('sidebar lists the eight items in DESIGN order', () {
    expect(AppDestination.sidebarItems, [
      AppDestination.home,
      AppDestination.book,
      AppDestination.reports,
      AppDestination.moneyAccounts,
      AppDestination.funds,
      AppDestination.categories,
      AppDestination.householdMembers,
      AppDestination.settings,
    ]);
  });

  test('child screens live under the household tab', () {
    for (final destination in AppDestination.values) {
      if (destination.isTabRoot) continue;
      expect(destination.tab, AppDestination.household);
      expect(destination.branchIndex, 3);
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
    expect(AppRoutes.moneyAccounts, '/household/accounts');
    expect(AppRoutes.funds, '/household/funds');
    expect(AppRoutes.categories, '/household/categories');
    expect(AppRoutes.householdMembers, '/household/members');
    expect(AppRoutes.settings, '/household/settings');
    expect(AppRoutes.householdSettings, '/household/household-settings');
    expect(AppRoutes.trash, '/household/trash');
    expect(AppRoutes.editTransaction('tx/1'), '/transaction/edit/tx%2F1');
    expect(AppRoutes.deletedMoneyAccounts, '/money-account/deleted');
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

  test('the trash is a child of Hộ, not a sidebar item', () {
    expect(AppDestination.trash.tab, AppDestination.household);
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
      expect(sidebarDestinationFor('/household/funds'), AppDestination.funds);
      expect(
        sidebarDestinationFor('/household/accounts'),
        AppDestination.moneyAccounts,
      );
      expect(
        sidebarDestinationFor('/household/categories'),
        AppDestination.categories,
      );
      expect(
        sidebarDestinationFor('/household/settings'),
        AppDestination.settings,
      );
      expect(
        sidebarDestinationFor('/household/members'),
        AppDestination.householdMembers,
      );
    });

    test('matches deeper paths by whole segments only', () {
      expect(
        sidebarDestinationFor('/household/funds/abc'),
        AppDestination.funds,
      );
      expect(sidebarDestinationFor('/book/2026-11'), AppDestination.book);
      expect(sidebarDestinationFor('/bookmarks'), isNull);
      // Under the household branch but no sidebar item of its own.
      expect(
        sidebarDestinationFor('/household/fundsx'),
        AppDestination.householdMembers,
      );
    });

    test('the household hub selects Hộ & Thành viên', () {
      expect(
        sidebarDestinationFor('/household'),
        AppDestination.householdMembers,
      );
    });

    test('household settings select Hộ & Thành viên (UX-DR127)', () {
      expect(
        sidebarDestinationFor('/household/household-settings'),
        AppDestination.householdMembers,
      );
    });

    test('the trash selects Cài đặt, where it opens from on expanded '
        'windows', () {
      expect(
        sidebarDestinationFor('/household/trash'),
        AppDestination.settings,
      );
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
      'Tài khoản tiền',
      'Quỹ',
      'Danh mục',
      'Hộ & Thành viên',
      'Cài đặt',
    ]);
    expect(AppDestination.household.label(l10n), 'Hộ');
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
