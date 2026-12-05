import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/categories/category_use_cases.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/categories/categories_screen.dart';
import 'package:our_money/presentation/categories/category_form_screen.dart';
import 'package:our_money/presentation/categories/category_icon_picker.dart';
import 'package:our_money/presentation/common/category_icon.dart';

import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/shell_harness.dart';

final Finder _name = find.byKey(const ValueKey('category-form-name'));
final Finder _parent = find.byKey(const ValueKey('category-form-parent'));
final Finder _hidden = find.byKey(const ValueKey('category-form-hidden'));
final Finder _save = find.byKey(const ValueKey('category-form-save'));

/// Expense "Ăn uống" (F) with "Đi chợ" (M), "Nhà cửa" (H) with "Điện" (E),
/// the hidden "Cũ" (O), and income "Lương" (S).
MemoryLedgerServer _seeded() {
  final server = MemoryLedgerServer();
  for (final cat in [
    category('F', name: 'Ăn uống'),
    category('M', name: 'Đi chợ', parentId: 'F'),
    category('H', name: 'Nhà cửa', sortOrder: 1),
    category('E', name: 'Điện', parentId: 'H'),
    category('O', name: 'Cũ', sortOrder: 2, hidden: true),
    category('S', name: 'Lương', kind: CategoryKind.income),
  ]) {
    seedCategory(server, cat);
  }
  return server;
}

Future<GoRouter> _pump(
  WidgetTester tester,
  MemoryLedgerServer server,
  String location, {
  HouseholdRole role = HouseholdRole.owner,
  Locale locale = fallbackLocale,
  double textScale = 1,
}) => pumpShell(
  tester,
  location: location,
  locale: locale,
  textScale: textScale,
  households: FakeHouseholdRepository.owner(testHousehold(role: role)),
  ledger: MemoryLedgerBackend(server),
);

Map<String, Object?>? _doc(MemoryLedgerServer server, String id) =>
    server.document('households/$testHouseholdId/categories/$id');

List<Map<String, Object?>> _created(MemoryLedgerServer server) => [
  for (final path in server.paths)
    if (path.startsWith('households/$testHouseholdId/categories/') &&
        !['F', 'M', 'H', 'E', 'O', 'S'].contains(path.split('/').last))
      server.document(path)!,
];

/// The labels of the parent choices, as the open menu lists them.
Future<List<String>> _parentChoices(WidgetTester tester) async {
  await tester.tap(_parent);
  await tester.pumpAndSettle();
  // The button and the open menu both build the items: keep each once.
  final labels = <String>[];
  for (final item in tester.widgetList<DropdownMenuItem<String>>(
    find.byType(DropdownMenuItem<String>),
  )) {
    final label = (item.child as Text).data!;
    if (!labels.contains(label)) labels.add(label);
  }
  await tester.tapAt(Offset.zero);
  await tester.pumpAndSettle();
  return labels;
}

String _value(WidgetTester tester) =>
    tester.widget<DropdownButtonFormField<String>>(_parent).initialValue ?? '';

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
  });

  testWidgets('a new category: the fields in order, the kind read only', (
    tester,
  ) async {
    await _pump(tester, _seeded(), '/category/new/expense');
    expect(find.text(vi.categoryCreate), findsOneWidget);
    final kind = find.byKey(const ValueKey('category-form-kind'));
    expect(
      find.descendant(of: kind, matching: find.text(vi.categoryKindExpense)),
      findsOneWidget,
    );
    final tops = [
      for (final finder in [kind, _name, _parent, _hidden])
        tester.getTopLeft(finder).dy,
    ];
    for (var i = 1; i < tops.length; i++) {
      expect(tops[i - 1], lessThan(tops[i]));
    }
    expect(_value(tester), noParentValue);
    expect(find.text(vi.categoryFormNoParent), findsOneWidget);
    expect(find.text(vi.categoryFormHiddenHelper), findsOneWidget);
    // The shown parents of the kind; not hidden, children or income.
    expect(await _parentChoices(tester), [
      vi.categoryFormNoParent,
      'Ăn uống',
      'Nhà cửa',
    ]);
  });

  testWidgets('creates a parent last among the parents and goes back to '
      'S30', (tester) async {
    final server = _seeded();
    final router = await _pump(tester, server, '/category/new/expense');
    await tester.enterText(_name, '  Xăng xe ');
    await tester.tap(_save);
    await tester.pumpAndSettle();
    final doc = _created(server).single;
    expect(doc['name'], 'Xăng xe');
    expect(doc['kind'], 'expense');
    expect(doc['parent_id'], isNull);
    expect(doc['sort_order'], 3);
    expect(doc['hidden'], false);
    expect(
      router.routerDelegate.currentConfiguration.uri.path,
      '/household/categories',
    );
    expect(find.byType(CategoriesBody), findsOneWidget);
  });

  testWidgets('opened for a child, the parent is chosen; it saves last '
      'among the children', (tester) async {
    final server = _seeded();
    await _pump(tester, server, '/category/new/expense?parent=F');
    expect(_value(tester), 'F');
    await tester.enterText(_name, 'Cà phê');
    await tester.tap(_save);
    await tester.pumpAndSettle();
    final doc = _created(server).single;
    expect(doc['parent_id'], 'F');
    expect(doc['sort_order'], 1);
  });

  testWidgets('an income category', (tester) async {
    final server = _seeded();
    await _pump(tester, server, '/category/new/income');
    expect(find.text(vi.categoryKindIncome), findsOneWidget);
    expect(await _parentChoices(tester), [vi.categoryFormNoParent, 'Lương']);
    await tester.enterText(_name, 'Thưởng');
    await tester.tap(_save);
    await tester.pumpAndSettle();
    expect(_created(server).single['kind'], 'income');
  });

  testWidgets('the parent hidden elsewhere while the form is open: no '
      'error, no parent, and closing does not ask', (tester) async {
    final server = _seeded();
    await _pump(tester, server, '/category/new/expense?parent=F');
    expect(_value(tester), 'F');
    seedCategory(server, category('F', name: 'Ăn uống', hidden: true));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(_value(tester), noParentValue);
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(find.text(vi.discardChangesTitle), findsNothing);
    expect(find.byType(CategoryFormScreen), findsNothing);
  });

  testWidgets('a parent the form cannot offer is not chosen', (tester) async {
    await _pump(tester, _seeded(), '/category/new/expense?parent=O');
    expect(_value(tester), noParentValue);
  });

  testWidgets('moves a child to another parent, last there; then to the top '
      'level', (tester) async {
    final server = _seeded();
    await _pump(tester, server, '/category/edit/M');
    expect(find.text(vi.categoryFormEditTitle), findsOneWidget);
    expect(_value(tester), 'F');
    await tester.tap(_parent);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nhà cửa').last);
    await tester.pumpAndSettle();
    await tester.tap(_save);
    await tester.pumpAndSettle();
    expect(_doc(server, 'M')!['parent_id'], 'H');
    expect(_doc(server, 'M')!['sort_order'], 1);

    await _pump(tester, server, '/category/edit/M');
    await tester.tap(_parent);
    await tester.pumpAndSettle();
    await tester.tap(find.text(vi.categoryFormNoParent).last);
    await tester.pumpAndSettle();
    await tester.tap(_save);
    await tester.pumpAndSettle();
    expect(_doc(server, 'M')!['parent_id'], isNull);
    expect(_doc(server, 'M')!['sort_order'], 3);
  });

  testWidgets('a category with children: the parent field is off, with its '
      'sentence; other edits save', (tester) async {
    final server = _seeded();
    await _pump(tester, server, '/category/edit/F');
    final field = tester.widget<DropdownButtonFormField<String>>(_parent);
    expect(field.onChanged, isNull);
    expect(find.text(vi.categoryFormHasChildren), findsOneWidget);
    await tester.enterText(_name, 'Ăn ngoài');
    await tester.tap(_save);
    await tester.pumpAndSettle();
    expect(_doc(server, 'F')!['name'], 'Ăn ngoài');
    expect(_doc(server, 'F')!['parent_id'], isNull);
  });

  testWidgets('an empty or too long name shows its error and writes '
      'nothing', (tester) async {
    final server = _seeded();
    await _pump(tester, server, '/category/new/expense');
    await tester.tap(_save);
    await tester.pumpAndSettle();
    expect(find.text(vi.categoryFormNameEmpty), findsOneWidget);
    await tester.enterText(_name, 'a' * (categoryNameMaxLength + 1));
    await tester.tap(_save);
    await tester.pumpAndSettle();
    expect(
      find.text(vi.accountFormNameTooLong(categoryNameMaxLength)),
      findsOneWidget,
    );
    expect(_created(server), isEmpty);
  });

  testWidgets('closing with changes asks "Bỏ thay đổi?"; "Tiếp tục sửa" '
      'stays', (tester) async {
    await _pump(tester, _seeded(), '/category/edit/H');
    await tester.enterText(_name, 'Nhà');
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(find.text(vi.discardChangesTitle), findsOneWidget);
    await tester.tap(find.text(vi.discardChangesKeepEditing));
    await tester.pumpAndSettle();
    expect(find.byType(CategoryFormScreen), findsOneWidget);
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text(vi.discardChangesDiscard));
    await tester.pumpAndSettle();
    expect(find.byType(CategoryFormScreen), findsNothing);
    expect(find.byType(CategoriesBody), findsOneWidget);
  });

  testWidgets('saved offline: back to S30 with the category at once', (
    tester,
  ) async {
    final server = _seeded();
    await _pump(tester, server, '/category/new/expense');
    server.reachable = false;
    await tester.enterText(_name, 'Xăng xe');
    await tester.tap(_save);
    await tester.pumpAndSettle();
    expect(find.byType(CategoriesBody), findsOneWidget);
    expect(find.text('Xăng xe'), findsOneWidget);
    expect(_created(server), isEmpty);
    server.reachable = true;
    await tester.pumpAndSettle();
    expect(_created(server).single['name'], 'Xăng xe');
  });

  for (final role in [HouseholdRole.editor, HouseholdRole.viewer]) {
    testWidgets('${role.name}: cannot save', (tester) async {
      await _pump(tester, _seeded(), '/category/edit/H', role: role);
      final save = tester.widget<FilledButton>(_save);
      expect(save.onPressed, isNull);
    });
  }

  testWidgets('an unknown category says so', (tester) async {
    await _pump(tester, _seeded(), '/category/edit/nope');
    expect(find.text(vi.failureNotFound), findsOneWidget);
  });

  testWidgets('200% text at 360, in both languages: no overflow', (
    tester,
  ) async {
    for (final locale in AppLocalizations.supportedLocales) {
      await _pump(
        tester,
        _seeded(),
        '/category/edit/F',
        locale: locale,
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('the icon row opens the picker; the chosen icon shows and '
      'saves', (tester) async {
    final server = _seeded();
    await _pump(tester, server, '/category/new/expense');
    final row = find.byKey(const ValueKey('category-form-icon'));
    expect(
      find.descendant(of: row, matching: find.text(vi.categoryIconNone)),
      findsOneWidget,
    );
    await tester.tap(row);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(categoryIconTileKey('bus')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: row, matching: find.text('Xe buýt')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: row, matching: find.byType(DuotoneIcon)),
      findsOneWidget,
    );
    await tester.enterText(_name, 'Xăng xe');
    await tester.tap(_save);
    await tester.pumpAndSettle();
    expect(_created(server).single['icon'], 'bus');
  });

  testWidgets('editing keeps the icon, even a key this app does not know, '
      'and "Không icon" clears it', (tester) async {
    final server = MemoryLedgerServer();
    seedCategory(server, category('F', name: 'Ăn uống', icon: 'future-key'));
    await _pump(tester, server, '/category/edit/F');
    await tester.enterText(_name, 'Ăn ngoài');
    await tester.tap(_save);
    await tester.pumpAndSettle();
    expect(_doc(server, 'F')!['icon'], 'future-key');

    await _pump(tester, server, '/category/edit/F');
    await tester.tap(find.byKey(const ValueKey('category-form-icon')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(categoryIconNoneKey));
    await tester.pumpAndSettle();
    await tester.tap(_save);
    await tester.pumpAndSettle();
    expect(_doc(server, 'F')!['icon'], isNull);
  });
}
