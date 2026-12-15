import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/router.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/categories/categories_screen.dart';
import 'package:our_money/presentation/common/segmented_control.dart';
import 'package:our_money/presentation/record/record_fields.dart';
import 'package:our_money/presentation/record/record_form_screen.dart';
import 'package:our_money/presentation/record/record_pickers.dart';

import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/record_harness.dart';
import '../../support/shell_harness.dart';
import '../../support/theme_harness.dart';

// Story 20.1: the owner's "Sửa Danh mục" button in the category picker.

const ValueKey<String> _edit = ValueKey('category-picker-edit');

String _fieldValue(WidgetTester tester, Key key) {
  final field = tester.widget<RecordPickerField>(find.byKey(key));
  return field.value ?? field.placeholder;
}

CategoryKind _segment(WidgetTester tester) => tester
    .widget<SegmentedControl<CategoryKind>>(
      find.byType(SegmentedControl<CategoryKind>),
    )
    .selected;

void main() {
  late AppLocalizations vi;
  late MemoryLedgerServer server;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
  });

  setUp(() {
    server = MemoryLedgerServer();
    seedRecordLedger(server);
  });

  group('the button', () {
    testWidgets('the owner has it before "Đóng", with a tooltip and a big '
        'target', (tester) async {
      await pumpRecord(tester, server, location: '/transaction/new/expense');
      await tapShown(tester, find.byKey(recordCategory));

      expect(find.byKey(_edit), findsOneWidget);
      expect(find.byTooltip(vi.recordEditCategories), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(_edit),
          matching: find.byIcon(Symbols.edit_rounded),
        ),
        findsOneWidget,
      );
      final size = tester.getSize(find.byKey(_edit));
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
      expect(
        tester.getTopLeft(find.byKey(_edit)).dx,
        lessThan(tester.getTopLeft(find.text(vi.commonClose)).dx),
      );
    });

    testWidgets('it stays in the list of large text and in a subcategory '
        'list', (tester) async {
      await pumpRecord(
        tester,
        server,
        location: '/transaction/new/expense',
        textScale: 1.5,
      );
      await tapShown(tester, find.byKey(recordCategory));
      expect(find.byKey(_edit), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('category-picker-$foodId')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('category-picker-back')),
        findsOneWidget,
      );
      expect(find.byKey(_edit), findsOneWidget);
    });

    testWidgets('it is there in the empty state too', (tester) async {
      final empty = MemoryLedgerServer();
      seedAccount(empty, account(walletId, name: 'Ví'));
      await pumpRecord(tester, empty, location: '/transaction/new/income');
      await tapShown(tester, find.byKey(recordCategory));
      expect(find.byKey(_edit), findsOneWidget);
    });

    for (final role in [HouseholdRole.editor, HouseholdRole.viewer]) {
      testWidgets('${role.name}: no button', (tester) async {
        await pumpRecord(
          tester,
          server,
          role: role,
          location: '/transaction/new/expense',
        );
        if (role == HouseholdRole.viewer) return;
        await tapShown(tester, find.byKey(recordCategory));
        expect(find.byType(CategoryPickerSheet), findsOneWidget);
        expect(find.byKey(_edit), findsNothing);
      });
    }

    testWidgets('a picker without onEditCategories has none', (tester) async {
      await tester.pumpWidget(
        themedApp(
          home: Scaffold(
            body: CategoryPickerSheet(
              entries: const [],
              kind: CategoryKind.expense,
              canManage: true,
              onOpenCategories: () {},
            ),
          ),
        ),
      );
      expect(find.byKey(_edit), findsNothing);
    });
  });

  group('goldens', () {
    const platforms = {'linux', 'windows'};

    Future<void> golden(
      WidgetTester tester,
      String name, {
      HouseholdRole role = HouseholdRole.owner,
      Brightness brightness = Brightness.light,
      double textScale = 1,
    }) async {
      await pumpRecord(
        tester,
        server,
        role: role,
        brightness: brightness,
        textScale: textScale,
        location: '/transaction/new/expense',
      );
      await tapShown(tester, find.byKey(recordCategory));
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/${Platform.operatingSystem}/$name.png'),
      );
    }

    testWidgets(
      'owner, light',
      (tester) => golden(tester, 'category_picker_owner_edit_compact'),
      skip: !platforms.contains(Platform.operatingSystem),
    );

    testWidgets(
      'owner, dark',
      (tester) => golden(
        tester,
        'category_picker_owner_edit_compact_dark',
        brightness: Brightness.dark,
      ),
      skip: !platforms.contains(Platform.operatingSystem),
    );

    testWidgets(
      'owner, 200% text',
      (tester) => golden(
        tester,
        'category_picker_owner_edit_compact_200',
        textScale: 2,
      ),
      skip: !platforms.contains(Platform.operatingSystem),
    );

    testWidgets(
      'editor, no button',
      (tester) => golden(
        tester,
        'category_picker_editor_compact',
        role: HouseholdRole.editor,
      ),
      skip: !platforms.contains(Platform.operatingSystem),
    );
  });

  group('the flow', () {
    Future<void> openEdit(WidgetTester tester) async {
      await tapShown(tester, find.byKey(recordCategory));
      await tester.tap(find.byKey(_edit));
      await tester.pumpAndSettle();
    }

    testWidgets('S30 opens on the segment of the kind, over the form, and '
        'the picker comes back with the old choice and the form state', (
      tester,
    ) async {
      await pumpRecord(tester, server, location: '/transaction/new/income');
      await tester.enterText(find.byKey(recordNote), 'Ghi chú giữ');
      await chooseCategory(tester, salaryId);
      await openEdit(tester);

      expect(
        GoRouterState.of(tester.element(find.byType(CategoriesBody))).uri
            .toString(),
        AppRoutes.categoriesOf(CategoryKind.income),
      );
      expect(find.byType(CategoriesBody), findsOneWidget);
      expect(_segment(tester), CategoryKind.income);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(CategoryPickerSheet), findsOneWidget);
      expect(
        tester.getSemantics(
          find.byKey(const ValueKey('category-picker-$salaryId')),
        ),
        isSemantics(isSelected: true, isButton: true),
      );
      await tester.tap(find.text(vi.commonClose));
      await tester.pumpAndSettle();
      expect(find.byType(RecordFormScreen), findsOneWidget);
      expect(_fieldValue(tester, recordCategory), 'Lương');
      expect(find.text('Ghi chú giữ'), findsOneWidget);
    });

    testWidgets('exactly one new category is chosen, and stays when the '
        'picker is closed', (tester) async {
      await pumpRecord(tester, server, location: '/transaction/new/expense');
      await openEdit(tester);
      seedCategory(server, category('cat-new', name: 'Cà phê sáng'));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.byType(CategoryPickerSheet), findsOneWidget);
      expect(
        tester.getSemantics(
          find.byKey(const ValueKey('category-picker-cat-new')),
        ),
        isSemantics(isSelected: true, isButton: true),
      );
      await tester.tap(find.text(vi.commonClose));
      await tester.pumpAndSettle();
      expect(_fieldValue(tester, recordCategory), 'Cà phê sáng');
    });

    testWidgets('two new categories: none is chosen, the old one stays', (
      tester,
    ) async {
      await pumpRecord(tester, server, location: '/transaction/new/expense');
      await chooseCategory(tester, travelId);
      await openEdit(tester);
      seedCategory(server, category('cat-a', name: 'A mới'));
      seedCategory(server, category('cat-b', name: 'B mới'));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.byType(CategoryPickerSheet), findsOneWidget);
      await tester.tap(find.text(vi.commonClose));
      await tester.pumpAndSettle();
      expect(_fieldValue(tester, recordCategory), 'Đi lại');
    });

    testWidgets('the location of S30 carries the kind', (tester) async {
      // The picker's kind decides: income here would be Thu, the fee is Chi.
      expect(
        AppRoutes.categoriesOf(CategoryKind.expense),
        '${AppRoutes.categories}?kind=expense',
      );
    });

    testWidgets('on an expanded window the form panel keeps its state', (
      tester,
    ) async {
      await pumpRecord(
        tester,
        server,
        location: '/transaction/new/expense',
        size: expandedSize,
      );
      await tester.enterText(find.byKey(recordNote), 'Giữ');
      await openEdit(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.text(vi.commonClose));
      await tester.pumpAndSettle();
      expect(find.byType(RecordFormScreen), findsOneWidget);
      expect(find.text('Giữ'), findsOneWidget);
    });

    testWidgets('S31 has the same behavior', (tester) async {
      await pumpRecord(tester, server, location: '/template/new');
      await tapShown(
        tester,
        find.byKey(const ValueKey('template-form-category')),
      );
      expect(find.byKey(_edit), findsOneWidget);
      await tester.tap(find.byKey(_edit));
      await tester.pumpAndSettle();
      expect(find.byType(CategoriesBody), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(CategoryPickerSheet), findsOneWidget);
    });
  });

  group('the route', () {
    for (final (query, expected) in [
      ('', CategoryKind.expense),
      ('?kind=bogus', CategoryKind.expense),
      ('?kind=expense', CategoryKind.expense),
      ('?kind=income', CategoryKind.income),
    ]) {
      testWidgets('/household/categories$query opens on ${expected.name}', (
        tester,
      ) async {
        await pumpRecord(
          tester,
          server,
          location: '/household/categories$query',
        );
        expect(_segment(tester), expected);
      });
    }
  });
}
