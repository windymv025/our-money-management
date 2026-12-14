import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_collapsed_groups_repository.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/categories/category_layout.dart';
import 'package:our_money/domain/categories/category_use_cases.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/categories/categories_screen.dart';
import 'package:our_money/presentation/categories/category_form_screen.dart';
import 'package:our_money/presentation/common/empty_state.dart';

import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/shell_harness.dart';

const String _path = '/household/categories';

/// The platforms whose golden files are kept: Windows (local) and Linux
/// (CI).
const Set<String> goldenPlatforms = {'linux', 'windows'};

Finder _row(String id) => find.byKey(ValueKey('category-row-$id'));

Finder _hiddenHeader([CategoryKind kind = CategoryKind.expense]) =>
    find.byKey(ValueKey('account-group-header-${hiddenCategoriesKeyOf(kind)}'));

/// A writer whose every write fails with [failure].
final class _FailingWriter implements LedgerWriter {
  const new(this.failure);

  final Failure failure;

  @override
  Future<Result<List<LedgerBatch>, Failure>> write(
    List<LedgerOperation> operations,
  ) async => Err(failure);
}

/// Seeds the household of most tests: expense "Ăn uống" (F) with "Đi chợ"
/// (M) and "Cà phê" (C), "Nhà cửa" (H), the hidden "Xe cộ" (X) with
/// "Xăng" (G), a deleted category, and income "Lương" (S) with the hidden
/// "Thưởng" (B).
MemoryLedgerServer _seeded() {
  final server = MemoryLedgerServer();
  for (final cat in [
    category('F', name: 'Ăn uống'),
    category('M', name: 'Đi chợ', parentId: 'F'),
    category('C', name: 'Cà phê', parentId: 'F', sortOrder: 1),
    category('H', name: 'Nhà cửa', sortOrder: 1),
    category('X', name: 'Xe cộ', sortOrder: 2, hidden: true),
    category('G', name: 'Xăng', parentId: 'X'),
    category('D', name: 'Đã xoá', sortOrder: 3, deletedAt: seededAt),
    category('S', name: 'Lương', kind: CategoryKind.income),
    category(
      'B',
      name: 'Thưởng',
      kind: CategoryKind.income,
      parentId: 'S',
      hidden: true,
    ),
  ]) {
    seedCategory(server, cat);
  }
  return server;
}

Future<GoRouter> _pump(
  WidgetTester tester,
  MemoryLedgerServer server, {
  HouseholdRole role = HouseholdRole.owner,
  bool subcategoriesEnabled = true,
  Size size = compactSize,
  double textScale = 1,
  Locale locale = fallbackLocale,
  MemoryCollapsedGroupsRepository? collapsed,
  CategoryUseCases? useCases,
}) => pumpShell(
  tester,
  location: _path,
  size: size,
  textScale: textScale,
  locale: locale,
  households: FakeHouseholdRepository.owner(
    testHousehold(role: role, subcategoriesEnabled: subcategoriesEnabled),
  ),
  ledger: MemoryLedgerBackend(server),
  collapsedGroups: collapsed,
  overrides: [
    if (useCases != null) categoryUseCasesProvider.overrideWithValue(useCases),
  ],
);

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

double _top(WidgetTester tester, Finder finder) => tester.getTopLeft(finder).dy;

double _left(WidgetTester tester, Finder finder) =>
    tester.getTopLeft(finder).dx;

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
  });

  testWidgets('the expense tab first: parents in order, children indented '
      'under them; hidden ones collapsed at the end', (tester) async {
    await _pump(tester, _seeded());
    expect(find.byType(CategoriesBody), findsOneWidget);
    expect(find.text(vi.categoryKindExpense), findsOneWidget);
    expect(find.text(vi.categoryKindIncome), findsOneWidget);
    final order = ['F', 'M', 'C', 'H'];
    for (var i = 1; i < order.length; i++) {
      expect(
        _top(tester, _row(order[i - 1])),
        lessThan(_top(tester, _row(order[i]))),
      );
    }
    expect(
      _left(tester, find.text('Đi chợ')),
      greaterThan(_left(tester, find.text('Ăn uống'))),
    );
    // Hidden and deleted ones are not in the list; income is not here.
    expect(_row('X'), findsNothing);
    expect(_row('G'), findsNothing);
    expect(_row('D'), findsNothing);
    expect(_row('S'), findsNothing);
    expect(find.text(vi.accountSectionHidden(1)), findsOneWidget);
    expect(find.text(vi.categoriesSubcategoriesOff), findsNothing);
    // The owner's buttons.
    expect(find.text(vi.categoryCreate), findsOneWidget);
    expect(find.text(vi.moneyAccountsReorder), findsOneWidget);
    expect(
      find.bySemanticsLabel(vi.categoryAddChildLabel('Ăn uống')),
      findsOneWidget,
    );
    // A subcategory reads as "Parent › Child"; a parent as its name.
    expect(find.bySemanticsLabel('Ăn uống › Đi chợ'), findsOneWidget);
    expect(find.bySemanticsLabel('Ăn uống › Cà phê'), findsOneWidget);
    expect(find.bySemanticsLabel('Nhà cửa'), findsOneWidget);
  });

  testWidgets('the income tab shows the income categories; its hidden child '
      'reads "Parent › Child"', (tester) async {
    final collapsed = MemoryCollapsedGroupsRepository();
    await _pump(tester, _seeded(), collapsed: collapsed);
    await tester.tap(find.text(vi.categoryKindIncome));
    await tester.pumpAndSettle();
    expect(_row('S'), findsOneWidget);
    expect(_row('F'), findsNothing);
    await _tapVisible(tester, _hiddenHeader(CategoryKind.income));
    expect(find.text('Lương › Thưởng'), findsOneWidget);
    expect(collapsed.stored['test-uid/$testHouseholdId'], {
      hiddenIncomeCategoriesKey,
    });
  });

  testWidgets('"Đã ẩn" opens on the hidden parent with its children; '
      '"Bỏ ẩn" brings the parent and its children back', (tester) async {
    final server = _seeded();
    await _pump(tester, server);
    await _tapVisible(tester, _hiddenHeader());
    expect(_row('X'), findsOneWidget);
    expect(_row('G'), findsOneWidget);
    expect(find.bySemanticsLabel('Xe cộ › Xăng'), findsOneWidget);
    expect(
      find.bySemanticsLabel(vi.categoryUnhideLabel('Xe cộ')),
      findsOneWidget,
    );
    await _tapVisible(tester, find.byKey(const ValueKey('category-unhide-X')));
    expect(
      server.document('households/$testHouseholdId/categories/X')!['hidden'],
      isFalse,
    );
    expect(find.text(vi.accountSectionHidden(1)), findsNothing);
    expect(_row('X'), findsOneWidget);
    // The child is back under its parent, indented.
    expect(_top(tester, _row('G')), greaterThan(_top(tester, _row('X'))));
    expect(
      _left(tester, find.text('Xăng')),
      greaterThan(_left(tester, find.text('Xe cộ'))),
    );
  });

  testWidgets('hiding a child from its form moves it to "Đã ẩn (N)" with '
      'its "Parent › Child" label', (tester) async {
    final server = _seeded();
    await _pump(tester, server);
    await tester.tap(_row('M'));
    await tester.pumpAndSettle();
    expect(find.byType(CategoryFormScreen), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('category-form-hidden')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('category-form-save')));
    await tester.pumpAndSettle();
    expect(find.byType(CategoriesBody), findsOneWidget);
    expect(_row('M'), findsNothing);
    expect(find.text(vi.accountSectionHidden(2)), findsOneWidget);
    await _tapVisible(tester, _hiddenHeader());
    expect(find.text('Ăn uống › Đi chợ'), findsOneWidget);
    expect(
      server.document('households/$testHouseholdId/categories/M')!['hidden'],
      isTrue,
    );
  });

  testWidgets('"Thêm Danh mục con" opens the form for a child of that '
      'parent; "Tạo Danh mục" for a parent of the tab', (tester) async {
    await _pump(tester, _seeded());
    await tester.tap(find.byKey(const ValueKey('category-add-child-F')));
    await tester.pumpAndSettle();
    var form = tester.widget<CategoryFormScreen>(
      find.byType(CategoryFormScreen),
    );
    expect(form.initialKind, CategoryKind.expense);
    expect(form.initialParentId, 'F');
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();

    await tester.tap(find.text(vi.categoryKindIncome));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('categories-create')));
    await tester.pumpAndSettle();
    form = tester.widget<CategoryFormScreen>(find.byType(CategoryFormScreen));
    expect(form.initialKind, CategoryKind.income);
    expect(form.initialParentId, isNull);
  });

  testWidgets('creating a child shows it under its parent at once', (
    tester,
  ) async {
    final server = _seeded();
    await _pump(tester, server);
    await tester.tap(find.byKey(const ValueKey('category-add-child-H')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('category-form-name')),
      'Điện nước',
    );
    await tester.tap(find.byKey(const ValueKey('category-form-save')));
    await tester.pumpAndSettle();
    expect(find.byType(CategoriesBody), findsOneWidget);
    final added = find.text('Điện nước');
    expect(added, findsOneWidget);
    expect(tester.getTopLeft(added).dy, greaterThan(_top(tester, _row('H'))));
    expect(
      tester.getTopLeft(added).dx,
      greaterThan(_left(tester, find.text('Nhà cửa'))),
    );
  });

  group('reorder mode', () {
    testWidgets('"Lên" on the second parent and "Xuống" on the first child '
        'write only what moved', (tester) async {
      final server = _seeded();
      await _pump(tester, server);
      await tester.tap(find.byKey(const ValueKey('categories-reorder')));
      await tester.pumpAndSettle();
      expect(find.text(vi.moneyAccountsReorderDone), findsOneWidget);
      // Not the hidden ones.
      expect(find.byKey(const ValueKey('reorder-category-X')), findsNothing);

      await tester.tap(find.bySemanticsLabel(vi.reorderMoveUpLabel('Nhà cửa')));
      await tester.pumpAndSettle();
      Map<String, Object?> doc(String id) =>
          server.document('households/$testHouseholdId/categories/$id')!;
      expect(doc('H')['sort_order'], 0);
      expect(doc('F')['sort_order'], 1);
      expect(doc('X')['sort_order'], 2);

      await tester.tap(
        find.bySemanticsLabel(vi.reorderMoveDownLabel('Đi chợ')),
      );
      await tester.pumpAndSettle();
      expect(doc('C')['sort_order'], 0);
      expect(doc('M')['sort_order'], 1);

      await tester.tap(find.text(vi.moneyAccountsReorderDone));
      await tester.pumpAndSettle();
      expect(_top(tester, _row('H')), lessThan(_top(tester, _row('F'))));
      expect(_top(tester, _row('C')), lessThan(_top(tester, _row('M'))));
    });

    testWidgets('dragging a handle gives the same order as "Lên"', (
      tester,
    ) async {
      final server = _seeded();
      await _pump(tester, server);
      await tester.tap(find.byKey(const ValueKey('categories-reorder')));
      await tester.pumpAndSettle();

      // Drag "Nhà cửa" above "Ăn uống" by its handle.
      final handle = find
          .descendant(
            of: find.byKey(const ValueKey('reorder-category-H')),
            matching: find.byIcon(Symbols.drag_handle_rounded),
          )
          .first;
      final above = _top(
        tester,
        find.byKey(const ValueKey('reorder-category-F')),
      );
      final gesture = await tester.startGesture(tester.getCenter(handle));
      await tester.pump(const Duration(milliseconds: 50));
      // Past the touch slop first, then up in small steps.
      final distance = tester.getCenter(handle).dy - (above - 10);
      for (var i = 0; i < 20; i++) {
        await gesture.moveBy(Offset(0, -distance / 20));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await tester.pumpAndSettle();

      Map<String, Object?> doc(String id) =>
          server.document('households/$testHouseholdId/categories/$id')!;
      expect(doc('H')['sort_order'], 0);
      expect(doc('F')['sort_order'], 1);
    });
  });

  testWidgets('with subcategories off, a line says so', (tester) async {
    await _pump(tester, _seeded(), subcategoriesEnabled: false);
    expect(find.text(vi.categoriesSubcategoriesOff), findsOneWidget);
    // The children still show here.
    expect(_row('M'), findsOneWidget);
  });

  testWidgets('a failed "Bỏ ẩn" shows the failure in a snackbar', (
    tester,
  ) async {
    await _pump(
      tester,
      _seeded(),
      useCases: CategoryUseCases(
        const _FailingWriter(PermissionDeniedFailure()),
      ),
    );
    await _tapVisible(tester, _hiddenHeader());
    await _tapVisible(tester, find.byKey(const ValueKey('category-unhide-X')));
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.text(vi.failurePermissionDenied), findsOneWidget);
  });

  testWidgets('the owner with no category of the kind: the empty state with '
      '"Tạo Danh mục"', (tester) async {
    final server = MemoryLedgerServer();
    seedCategory(server, category('S', kind: CategoryKind.income));
    await _pump(tester, server);
    expect(find.text(vi.emptyCategoriesExpenseTitle), findsOneWidget);
    expect(find.text(vi.emptyCategoriesExpenseOwnerBody), findsOneWidget);
    expect(find.byType(EmptyState), findsOneWidget);
    await tester.tap(find.text(vi.categoryKindIncome));
    await tester.pumpAndSettle();
    expect(find.byType(EmptyState), findsNothing);
    expect(_row('S'), findsOneWidget);

    await _pump(tester, MemoryLedgerServer());
    await tester.tap(find.text(vi.categoryKindIncome));
    await tester.pumpAndSettle();
    expect(find.text(vi.emptyCategoriesIncomeTitle), findsOneWidget);
    expect(find.text(vi.emptyCategoriesIncomeOwnerBody), findsOneWidget);
    await tester.tap(find.text(vi.categoryCreate));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<CategoryFormScreen>(find.byType(CategoryFormScreen))
          .initialKind,
      CategoryKind.income,
    );
  });

  testWidgets('every category of the kind hidden: the line and "Đã ẩn (N)", '
      'not the empty state', (tester) async {
    final server = MemoryLedgerServer();
    seedCategory(
      server,
      category('S', kind: CategoryKind.income, hidden: true),
    );
    await _pump(tester, server);
    await tester.tap(find.text(vi.categoryKindIncome));
    await tester.pumpAndSettle();
    expect(find.byType(EmptyState), findsNothing);
    expect(find.text(vi.categoriesAllHiddenIncome), findsOneWidget);
    expect(find.text(vi.accountSectionHidden(1)), findsOneWidget);
    expect(find.text(vi.moneyAccountsReorder), findsNothing);
  });

  for (final role in [HouseholdRole.editor, HouseholdRole.viewer]) {
    testWidgets('${role.name}: reads the categories; no button, a tap does '
        'nothing, no "Bỏ ẩn"', (tester) async {
      await _pump(tester, _seeded(), role: role);
      expect(_row('F'), findsOneWidget);
      expect(_row('M'), findsOneWidget);
      expect(find.text(vi.categoryCreate), findsNothing);
      expect(find.text(vi.moneyAccountsReorder), findsNothing);
      expect(find.text(vi.categoryAddChild), findsNothing);
      await tester.tap(_row('F'));
      await tester.pumpAndSettle();
      expect(find.byType(CategoryFormScreen), findsNothing);
      await _tapVisible(tester, _hiddenHeader());
      expect(_row('X'), findsOneWidget);
      expect(find.text(vi.accountUnhide), findsNothing);
    });

    testWidgets('${role.name}: the empty state says the owner has not made '
        'one, with no button', (tester) async {
      await _pump(tester, MemoryLedgerServer(), role: role);
      expect(find.text(vi.emptyCategoriesExpenseTitle), findsOneWidget);
      expect(find.text(vi.emptyCategoriesOthersBody), findsOneWidget);
      expect(find.text(vi.categoryCreate), findsNothing);
    });
  }

  testWidgets('a progress ring until the ledger has loaded', (tester) async {
    final server = _seeded()..reachable = false;
    await pumpShell(
      tester,
      location: _path,
      households: FakeHouseholdRepository.owner(),
      ledger: MemoryLedgerBackend(server),
      settle: false,
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    server.reachable = true;
    await tester.pumpAndSettle();
    expect(_row('F'), findsOneWidget);
  });

  testWidgets('200% text at 360, in both languages: no overflow', (
    tester,
  ) async {
    for (final locale in AppLocalizations.supportedLocales) {
      await _pump(
        tester,
        _seeded(),
        textScale: 2,
        locale: locale,
        subcategoriesEnabled: false,
      );
      expect(tester.takeException(), isNull);
      await _tapVisible(tester, _hiddenHeader());
      expect(tester.takeException(), isNull);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 5000));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('categories-reorder')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await _pump(tester, MemoryLedgerServer(), textScale: 2, locale: locale);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('S30 compact light golden', (tester) async {
    await _pump(tester, _seeded());
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/categories_expense_compact.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
}
