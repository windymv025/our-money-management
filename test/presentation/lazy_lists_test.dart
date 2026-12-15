import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/categories/category_layout.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/reports/category_breakdown.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/presentation/record/record_pickers.dart';
import 'package:our_money/presentation/reports/category_breakdown_list.dart';
import 'package:our_money/presentation/reports/share_list.dart';

import '../support/account_picker_overrides.dart';
import '../support/fake_household_repository.dart';
import '../support/ledger_fixtures.dart';
import '../support/ledger_seed.dart';
import '../support/record_harness.dart' show pumpRecord;
import '../support/shell_harness.dart';
import '../support/theme_harness.dart';

/// A phone window, as the story's matrix asks (390 x 844).
const Size _phone = Size(390, 844);

/// How many items the lists below hold.
const int _count = 200;

/// How many widgets with a key that starts with [prefix] are built now.
int _built(String prefix) => find
    .byWidgetPredicate((widget) {
      final key = widget.key;
      return key is ValueKey<String> && key.value.startsWith(prefix);
    })
    .evaluate()
    .length;

Finder _key(String value) => find.byKey(ValueKey(value));

Future<void> _scrollTo(WidgetTester tester, Finder finder) =>
    tester.scrollUntilVisible(
      finder,
      400,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
      maxScrolls: 400,
    );

Future<void> _pumpShell(
  WidgetTester tester,
  MemoryLedgerServer server,
  String location,
) => pumpShell(
  tester,
  location: location,
  size: _phone,
  households: FakeHouseholdRepository.owner(testHousehold()),
  ledger: MemoryLedgerBackend(server),
);

void main() {
  group('pickers', () {
    Future<void> pumpSheet(
      WidgetTester tester,
      Widget sheet, {
      List<Override> overrides = const [],
    }) async {
      setUpTestView(tester, size: _phone);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...overrides,
            categoryIconStyleProvider.overrideWithValue(
              CategoryIconStyle.byCategory,
            ),
          ],
          child: themedApp(home: Scaffold(body: sheet)),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('the category picker grid builds a few of 200 categories and '
        'reaches the last', (tester) async {
      final entries = [
        for (var i = 0; i < _count; i++)
          PickableCategory(category('c$i', name: 'Mục $i'), const []),
      ];
      await pumpSheet(
        tester,
        CategoryPickerSheet(
          entries: entries,
          kind: CategoryKind.expense,
          canManage: false,
          onOpenCategories: () {},
        ),
      );
      expect(_built('category-picker-c'), lessThan(_count ~/ 4));
      final last = _key('category-picker-c${_count - 1}');
      await _scrollTo(tester, last);
      expect(last, findsOneWidget);
      expect(last.hitTestable(), findsOneWidget);
    });

    testWidgets('the account picker builds a few of 200 accounts and reaches '
        'the last', (tester) async {
      final snapshot = LedgerSnapshot(
        accounts: [
          for (var i = 0; i < _count; i++)
            account('a$i', name: 'Ví $i', type: AccountType.cash),
        ],
      );
      await pumpSheet(
        tester,
        overrides: accountPickerOverrides(snapshot),
        const AccountPickerSheet(language: AppLanguage.vi, canCreate: false),
      );
      expect(_built('account-picker-a'), lessThan(_count ~/ 4));
      final last = _key('account-picker-a${_count - 1}');
      await _scrollTo(tester, last);
      expect(last, findsOneWidget);
    });

    testWidgets('a short picker keeps the plain column', (tester) async {
      await pumpSheet(
        tester,
        CategoryPickerSheet(
          entries: [
            for (var i = 0; i < 5; i++)
              PickableCategory(category('c$i', name: 'Mục $i'), const []),
          ],
          kind: CategoryKind.expense,
          canManage: false,
          onOpenCategories: () {},
        ),
      );
      expect(find.byType(CustomScrollView), findsNothing);
      expect(_built('category-picker-c'), 5);
    });
  });

  group('screens', () {
    testWidgets('S30 builds a few of 200 categories and reaches the last', (
      tester,
    ) async {
      final server = MemoryLedgerServer();
      for (var i = 0; i < _count; i++) {
        seedCategory(server, category('c$i', name: 'Mục $i', sortOrder: i));
      }
      await _pumpShell(tester, server, '/household/categories');
      expect(_built('category-row-c'), lessThan(_count ~/ 4));
      final last = _key('category-row-c${_count - 1}');
      await _scrollTo(tester, last);
      expect(last, findsOneWidget);
    });

    testWidgets('S31 builds a few of 200 templates and reaches the last', (
      tester,
    ) async {
      final server = MemoryLedgerServer();
      seedAccount(server, account('wallet', name: 'Ví'));
      seedCategory(server, category('food', name: 'Chợ'));
      for (var i = 0; i < _count; i++) {
        seedTemplate(server, template('t$i', name: 'Mẫu $i', sortOrder: i));
      }
      await _pumpShell(tester, server, '/household/templates');
      expect(_built('template-row-t'), lessThan(_count ~/ 4));
      final last = _key('template-row-t${_count - 1}');
      await _scrollTo(tester, last);
      expect(last, findsOneWidget);
    });

    testWidgets('S32 builds a few of 200 rules and reaches the last', (
      tester,
    ) async {
      final server = MemoryLedgerServer();
      seedAccount(server, account('wallet', name: 'Ví'));
      seedCategory(server, category('food', name: 'Chợ'));
      for (var i = 0; i < _count; i++) {
        seedRecurringRule(
          server,
          recurringRule('r${i.toString().padLeft(3, '0')}'),
        );
      }
      await _pumpShell(tester, server, '/household/recurring');
      expect(_built('recurring-row-r'), lessThan(_count ~/ 4));
      final last = _key(
        'recurring-row-r${(_count - 1).toString().padLeft(3, '0')}',
      );
      await _scrollTo(tester, last);
      expect(last, findsOneWidget);
    });
  });

  group('reports', () {
    testWidgets('the share list (Tài khoản / Người tạo) builds a few of 200 '
        'rows and reveal scrolls the last one into view', (tester) async {
      setUpTestView(tester, size: _phone);
      final breakdown = CategoryBreakdown(
        kind: CategoryKind.expense,
        rows: [
          for (var i = 0; i < _count; i++)
            CategoryShare(
              categoryId: 'a$i',
              amount: 1000 * (_count - i),
              slot: ChartSlot(i % 8),
              percent: 1,
            ),
        ],
      );
      final list = GlobalKey<ShareListState>();
      await tester.pumpWidget(
        themedApp(
          home: Scaffold(
            body: CustomScrollView(
              slivers: [
                ShareList(
                  key: list,
                  breakdown: breakdown,
                  keyPrefix: 'reports-account',
                  currency: 'VND',
                  language: AppLanguage.vi,
                  nameOf: (id) => 'Tài khoản $id',
                  heading: 'Chi tiết',
                  emptyText: 'Trống',
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_built('reports-account-a'), lessThan(_count ~/ 4));
      final last = _key('reports-account-a${_count - 1}');
      expect(last, findsNothing);

      list.currentState!.reveal('a${_count - 1}');
      await tester.pumpAndSettle();
      expect(last, findsOneWidget);
      final top = tester.getTopLeft(last).dy;
      expect(top, greaterThanOrEqualTo(0));
      expect(top, lessThan(tester.view.physicalSize.height));
    });

    testWidgets('the Ngân sách tab builds a few of 200 budget rows and '
        'reaches the last', (tester) async {
      final server = MemoryLedgerServer();
      for (var i = 0; i < _count; i++) {
        final id = 'b${i.toString().padLeft(3, '0')}';
        seedCategory(server, category(id, name: 'Mục $i', sortOrder: i));
        // Half have a budget (a bar), half have none (a "Chưa đặt" row).
        if (i.isEven) seedBudget(server, budget(id, '2026-11'));
      }
      await pumpRecord(tester, server, location: '/reports', size: _phone);
      await tester.tap(find.byKey(const ValueKey('reports-tab-budget')));
      await tester.pumpAndSettle();
      expect(_built('budget-row-b'), lessThan(_count ~/ 4));
      final last = _key(
        'budget-row-b${(_count - 1).toString().padLeft(3, '0')}',
      );
      await tester.scrollUntilVisible(
        last,
        400,
        scrollable: find
            .descendant(
              of: find.byKey(const ValueKey('reports-body')),
              matching: find.byType(Scrollable),
            )
            .first,
        maxScrolls: 400,
      );
      expect(last, findsOneWidget);
    });

    testWidgets('the breakdown builds a few of 200 rows and a tapped chart '
        'part scrolls the last one into view', (tester) async {
      setUpTestView(tester, size: _phone);
      final breakdown = CategoryBreakdown(
        kind: CategoryKind.expense,
        rows: [
          for (var i = 0; i < _count; i++)
            CategoryShare(
              categoryId: 'c$i',
              amount: 1000 * (_count - i),
              slot: ChartSlot(i % 8),
              percent: 1,
            ),
        ],
      );
      final list = GlobalKey<CategoryBreakdownListState>();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            categoryIconStyleProvider.overrideWithValue(
              CategoryIconStyle.byCategory,
            ),
          ],
          child: themedApp(
            home: Scaffold(
              body: CustomScrollView(
                slivers: [
                  CategoryBreakdownList(
                    key: list,
                    breakdown: breakdown,
                    currency: 'VND',
                    language: AppLanguage.vi,
                    nameOf: (id) => 'Danh mục $id',
                    heading: 'Chi tiết',
                    emptyText: 'Trống',
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_built('reports-category-c'), lessThan(_count ~/ 4));
      final last = _key('reports-category-c${_count - 1}');
      expect(last, findsNothing);

      // The last row is not built: the list scrolls to where it should be
      // and then shows it.
      list.currentState!.reveal('c${_count - 1}');
      await tester.pumpAndSettle();
      expect(last, findsOneWidget);
      final window = tester.view.physicalSize.height;
      final top = tester.getTopLeft(last).dy;
      expect(top, greaterThanOrEqualTo(0));
      expect(top, lessThan(window));
    });
  });
}
