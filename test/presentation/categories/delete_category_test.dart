import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/categories/category_layout.dart';
import 'package:our_money/domain/categories/category_resolution.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/categories/categories_screen.dart';
import 'package:our_money/presentation/categories/category_form_screen.dart';
import 'package:our_money/presentation/categories/delete_category_screen.dart';
import 'package:our_money/presentation/common/write_access_gate.dart';

import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/shell_harness.dart';

const Set<String> goldenPlatforms = {'linux', 'windows'};

const String _categories = '/household/categories';

Finder _key(String key) => find.byKey(ValueKey(key));

/// Seeds "Ăn uống" (F) with "Cà phê" (C) and "Đi chợ" (M), "Nhà cửa" (H)
/// with no transaction, "Du lịch" (T), the hidden "Xe cộ" (X), and the
/// system category of balance adjustments; "Cà phê" has two expenses, "Ăn
/// uống" has one.
MemoryLedgerServer _seeded() {
  final server = MemoryLedgerServer();
  seedAccount(server, account('A'));
  for (final item in [
    category('F', name: 'Ăn uống'),
    category('C', name: 'Cà phê', parentId: 'F'),
    category('M', name: 'Đi chợ', parentId: 'F', sortOrder: 1),
    category('H', name: 'Nhà cửa', sortOrder: 1),
    category('T', name: 'Du lịch', sortOrder: 2),
    category('X', name: 'Xe cộ', sortOrder: 3, hidden: true),
    category(
      adjustmentCategoryId(testHouseholdId, CategoryKind.expense),
      name: 'Điều chỉnh số dư',
      sortOrder: 4,
      hidden: true,
    ),
    category('S', name: 'Lương', kind: CategoryKind.income),
  ]) {
    seedCategory(server, item);
  }
  for (final transaction in [
    expense('t1', amount: vnd(100000), categoryId: 'C'),
    expense('t2', amount: vnd(50000), categoryId: 'C'),
    expense('t3', amount: vnd(70000), categoryId: 'F'),
  ]) {
    seedTransaction(server, transaction);
  }
  return server;
}

Map<String, Object?>? _doc(MemoryLedgerServer server, String id) =>
    server.document('households/$testHouseholdId/categories/$id');

Future<GoRouter> _pump(
  WidgetTester tester,
  MemoryLedgerServer server, {
  String location = _categories,
  HouseholdRole role = HouseholdRole.owner,
  Size size = compactSize,
  double textScale = 1,
  Locale locale = fallbackLocale,
  Brightness brightness = Brightness.light,
}) => pumpShell(
  tester,
  location: location,
  size: size,
  textScale: textScale,
  locale: locale,
  brightness: brightness,
  households: FakeHouseholdRepository.owner(testHousehold(role: role)),
  ledger: MemoryLedgerBackend(server),
);

Future<void> _openMenu(WidgetTester tester, String id) async {
  await tester.tap(_key('category-menu-$id'));
  await tester.pumpAndSettle();
  await tester.tap(_key('category-menu-delete-$id'));
  await tester.pumpAndSettle();
}

Future<void> _pickTarget(WidgetTester tester, String id) async {
  await tester.tap(_key('category-delete-target'));
  await tester.pumpAndSettle();
  await tester.tap(_key('category-delete-choice-$id'));
  await tester.pumpAndSettle();
}

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
  });

  group('S30 menu', () {
    testWidgets('the owner has a menu on every row but the system category', (
      tester,
    ) async {
      await _pump(tester, _seeded());
      for (final id in ['F', 'C', 'M', 'H', 'T']) {
        expect(_key('category-menu-$id'), findsOneWidget, reason: id);
      }
      // The hidden section: "Xe cộ" has a menu, the system category none.
      await tester.tap(
        _key(
          'account-group-header-${hiddenCategoriesKeyOf(CategoryKind.expense)}',
        ),
      );
      await tester.pumpAndSettle();
      expect(_key('category-row-X'), findsOneWidget);
      expect(_key('category-menu-X'), findsOneWidget);
      final systemId = adjustmentCategoryId(
        testHouseholdId,
        CategoryKind.expense,
      );
      expect(_key('category-row-$systemId'), findsOneWidget);
      expect(_key('category-menu-$systemId'), findsNothing);
    });

    for (final role in [HouseholdRole.editor, HouseholdRole.viewer]) {
      testWidgets('${role.name} has no menu', (tester) async {
        await _pump(tester, _seeded(), role: role);
        expect(find.byType(CategoriesBody), findsOneWidget);
        expect(_key('category-menu-F'), findsNothing);
        expect(_key('category-menu-H'), findsNothing);
      });
    }
  });

  group('a category with no transaction', () {
    testWidgets('asks first; "Huỷ" writes nothing and has the focus', (
      tester,
    ) async {
      final server = _seeded();
      await _pump(tester, server);
      await _openMenu(tester, 'H');
      expect(find.text(vi.categoryDeleteTitle('Nhà cửa')), findsOneWidget);
      expect(find.text(vi.categoryDeleteEmptyBody), findsOneWidget);
      final cancel = tester.widget<TextButton>(_key('category-delete-cancel'));
      expect(cancel.autofocus, isTrue);
      await tester.tap(_key('category-delete-cancel'));
      await tester.pumpAndSettle();
      expect(_doc(server, 'H')!['deleted_at'], isNull);
      expect(_key('category-row-H'), findsOneWidget);
    });

    testWidgets('deletes with no receiver, says so, and "Hoàn tác" brings it '
        'back', (tester) async {
      final server = _seeded();
      await _pump(tester, server);
      await _openMenu(tester, 'H');
      await tester.tap(_key('category-delete-confirm'));
      await tester.pumpAndSettle();
      expect(_doc(server, 'H')!['deleted_at'], isNotNull);
      expect(_doc(server, 'H')!['replaced_by'], isNull);
      expect(_key('category-row-H'), findsNothing);
      expect(_key('category-deleted-snackbar'), findsOneWidget);
      expect(find.text(vi.categoryDeleted('Nhà cửa')), findsOneWidget);
      await tester.tap(_key('category-delete-undo'));
      await tester.pumpAndSettle();
      expect(_doc(server, 'H')!['deleted_at'], isNull);
      expect(_key('category-row-H'), findsOneWidget);
      expect(find.text(vi.categoryRestored('Nhà cửa')), findsOneWidget);
    });

    testWidgets('a parent with no transaction under it or its children names '
        'the subcategories deleted with it', (tester) async {
      final server = MemoryLedgerServer();
      seedAccount(server, account('A'));
      seedCategory(server, category('P', name: 'Cha'));
      seedCategory(server, category('K1', name: 'Con 1', parentId: 'P'));
      seedCategory(
        server,
        category('K2', name: 'Con 2', parentId: 'P', sortOrder: 1),
      );
      await _pump(tester, server);
      await _openMenu(tester, 'P');
      expect(
        find.text(vi.categoryDeleteWithChildren(2, 'Con 1, Con 2')),
        findsOneWidget,
      );
      await tester.tap(_key('category-delete-confirm'));
      await tester.pumpAndSettle();
      for (final id in ['P', 'K1', 'K2']) {
        expect(_doc(server, id)!['deleted_at'], isNotNull, reason: id);
      }
      expect(
        _doc(server, 'K1')!['deleted_at'],
        _doc(server, 'P')!['deleted_at'],
      );
    });
  });

  group('the delete screen', () {
    testWidgets('a category with transactions opens it; the button is off '
        'until a category is chosen', (tester) async {
      final server = _seeded();
      final router = await _pump(tester, server);
      await _openMenu(tester, 'F');
      expect(find.byType(DeleteCategoryScreen), findsOneWidget);
      expect(router.state.uri.toString(), AppRoutes.deleteCategory('F'));
      expect(
        find.text(vi.categoryDeleteScreenTitle('Ăn uống')),
        findsOneWidget,
      );
      expect(find.text(vi.categoryDeleteTransactions(3)), findsOneWidget);
      expect(
        find.text(vi.categoryDeleteChildrenNote('Cà phê, Đi chợ')),
        findsOneWidget,
      );
      expect(_key('category-delete-reason'), findsOneWidget);
      final submit = find.byKey(const ValueKey('category-delete-submit'));
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      await _pickTarget(tester, 'T');
      expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
      expect(_key('category-delete-reason'), findsNothing);
    });

    testWidgets('only the allowed categories are offered', (tester) async {
      final server = _seeded();
      await _pump(tester, server, location: AppRoutes.deleteCategory('F'));
      await tester.tap(_key('category-delete-target'));
      await tester.pumpAndSettle();
      // Not itself, its children, the hidden one, the system one, or income.
      for (final id in ['F', 'C', 'M', 'X', 'S']) {
        expect(_key('category-delete-choice-$id'), findsNothing, reason: id);
      }
      expect(
        _key(
          'category-delete-choice-'
          '${adjustmentCategoryId(testHouseholdId, CategoryKind.expense)}',
        ),
        findsNothing,
        reason: 'the system category is hidden',
      );
      expect(_key('category-delete-choice-H'), findsOneWidget);
      expect(_key('category-delete-choice-T'), findsOneWidget);
    });

    testWidgets('a subcategory starts with its parent as the receiver', (
      tester,
    ) async {
      await _pump(tester, _seeded(), location: AppRoutes.deleteCategory('C'));
      expect(find.text('Ăn uống'), findsWidgets);
      final submit = find.byKey(const ValueKey('category-delete-submit'));
      expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
      expect(_key('category-delete-reason'), findsNothing);
    });

    testWidgets('moves and deletes in one batch: the category and its '
        'children name the receiver, no transaction is written, the snackbar '
        'undoes it', (tester) async {
      final server = _seeded();
      final tx = server.document('households/$testHouseholdId/transactions/t1');
      final router = await _pump(
        tester,
        server,
        location: AppRoutes.deleteCategory('F'),
      );
      await _pickTarget(tester, 'T');
      await tester.tap(_key('category-delete-submit'));
      await tester.pumpAndSettle();
      for (final id in ['F', 'C', 'M']) {
        expect(_doc(server, id)!['deleted_at'], isNotNull, reason: id);
        expect(_doc(server, id)!['replaced_by'], 'T', reason: id);
      }
      expect(
        server.document('households/$testHouseholdId/transactions/t1'),
        tx,
      );
      expect(find.byType(CategoriesBody), findsOneWidget);
      expect(router.state.uri.path, _categories);
      expect(
        find.text(vi.categoryDeletedMoved('Ăn uống', 'Du lịch')),
        findsOneWidget,
      );
      await tester.tap(_key('category-delete-undo'));
      await tester.pumpAndSettle();
      for (final id in ['F', 'C', 'M']) {
        expect(_doc(server, id)!['deleted_at'], isNull, reason: id);
        expect(_doc(server, id)!['replaced_by'], isNull, reason: id);
      }
    });

    testWidgets('a viewer who opens it by link cannot delete', (tester) async {
      await _pump(
        tester,
        _seeded(),
        location: AppRoutes.deleteCategory('F'),
        role: HouseholdRole.viewer,
      );
      expect(find.byType(WriteAccessLostBand), findsOneWidget);
      final submit = find.byKey(const ValueKey('category-delete-submit'));
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
    });

    testWidgets('a category that is gone says so', (tester) async {
      await _pump(
        tester,
        _seeded(),
        location: AppRoutes.deleteCategory('nope'),
      );
      expect(find.text(vi.failureNotFound), findsOneWidget);
    });

    testWidgets('no category to move to says so', (tester) async {
      final server = MemoryLedgerServer();
      seedAccount(server, account('A'));
      seedCategory(server, category('only', name: 'Duy nhất'));
      seedTransaction(server, expense('t', amount: vnd(5), categoryId: 'only'));
      await _pump(tester, server, location: AppRoutes.deleteCategory('only'));
      expect(_key('category-delete-no-choices'), findsOneWidget);
      expect(_key('category-delete-target'), findsNothing);
    });
  });

  group('the category form', () {
    testWidgets('the owner has "Xoá Danh mục" when editing, not when '
        'creating', (tester) async {
      await _pump(tester, _seeded(), location: AppRoutes.editCategory('H'));
      expect(find.byType(CategoryFormScreen), findsOneWidget);
      expect(_key('category-form-delete'), findsOneWidget);
      expect(find.text(vi.categoryDelete), findsOneWidget);
    });

    testWidgets('no button for a new category or the system category', (
      tester,
    ) async {
      await _pump(
        tester,
        _seeded(),
        location: AppRoutes.newCategory(CategoryKind.expense),
      );
      expect(_key('category-form-delete'), findsNothing);
      await _pump(
        tester,
        _seeded(),
        location: AppRoutes.editCategory(
          adjustmentCategoryId(testHouseholdId, CategoryKind.expense),
        ),
      );
      expect(_key('category-form-name'), findsOneWidget);
      expect(_key('category-form-delete'), findsNothing);
    });

    testWidgets('a viewer who opens it by link has no button', (tester) async {
      await _pump(
        tester,
        _seeded(),
        location: AppRoutes.editCategory('H'),
        role: HouseholdRole.viewer,
      );
      expect(_key('category-form-delete'), findsNothing);
    });

    testWidgets('deleting from the form goes back to S30 with the snackbar', (
      tester,
    ) async {
      final server = _seeded();
      await _pump(tester, server, location: AppRoutes.editCategory('H'));
      await tester.tap(_key('category-form-delete'));
      await tester.pumpAndSettle();
      await tester.tap(_key('category-delete-confirm'));
      await tester.pumpAndSettle();
      expect(_doc(server, 'H')!['deleted_at'], isNotNull);
      expect(find.byType(CategoriesBody), findsOneWidget);
      expect(_key('category-deleted-snackbar'), findsOneWidget);
    });

    testWidgets('with transactions the form opens the delete screen', (
      tester,
    ) async {
      await _pump(tester, _seeded(), location: AppRoutes.editCategory('F'));
      await tester.tap(_key('category-form-delete'));
      await tester.pumpAndSettle();
      expect(find.byType(DeleteCategoryScreen), findsOneWidget);
    });
  });

  group('what shows after a delete', () {
    testWidgets('transactions of a deleted category show under the receiver, '
        'with the suffix when nobody took over', (tester) async {
      final server = _seeded();
      seedCategory(
        server,
        category('old', name: 'Cũ', deletedAt: seededAt, replacedBy: 'T'),
      );
      seedCategory(server, category('lost', name: 'Mất', deletedAt: seededAt));
      seedTransaction(server, expense('t9', amount: vnd(9), categoryId: 'old'));
      seedTransaction(
        server,
        expense('t8', amount: vnd(8), categoryId: 'lost'),
      );
      await _pump(tester, server);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(CategoriesBody)),
      );
      final snapshot = container
          .read(ledgerStateProvider)
          .requireValue!
          .snapshot;
      expect((snapshot.transaction('t9')! as Expense).categoryId, 'T');
      expect((snapshot.transaction('t8')! as Expense).categoryId, 'lost');
    });
  });

  group('goldens', () {
    for (final (name, size) in [
      ('compact', compactSize),
      ('expanded', expandedSize),
    ]) {
      testWidgets('the delete dialog, $name light', (tester) async {
        await _pump(tester, _seeded(), size: size);
        await _openMenu(tester, 'H');
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile(
            'goldens/${Platform.operatingSystem}/'
            'delete_category_dialog_$name.png',
          ),
        );
      }, skip: !goldenPlatforms.contains(Platform.operatingSystem));

      for (final brightness in Brightness.values) {
        testWidgets('the delete screen, $name ${brightness.name}', (
          tester,
        ) async {
          await _pump(
            tester,
            _seeded(),
            size: size,
            brightness: brightness,
            location: AppRoutes.deleteCategory('F'),
          );
          await _pickTarget(tester, 'T');
          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile(
              'goldens/${Platform.operatingSystem}/'
              'delete_category_${name}_${brightness.name}.png',
            ),
          );
        }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
      }
    }
  });
}
