import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/app_sidebar_nav.dart';
import 'package:our_money/presentation/templates/template_form_screen.dart';
import 'package:our_money/presentation/templates/templates_screen.dart';

import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/shell_harness.dart';

const String _path = '/household/templates';

/// The platforms whose golden files are kept: Windows (local) and Linux
/// (CI).
const Set<String> goldenPlatforms = {'linux', 'windows'};

final AppLocalizations _vi = lookupAppLocalizations(fallbackLocale);

Finder _row(String id) => find.byKey(ValueKey('template-row-$id'));
Finder get _create => find.byKey(const ValueKey('templates-create'));

/// Accounts "Ví" and "Bank", a deleted "Cũ", the category "Chợ", and three
/// templates: "Cà phê" 45.000 ₫ on Ví, "Đi chợ" with no amount, and the
/// transfer "Rút tiền" Bank → Ví; a deleted template too.
MemoryLedgerServer _seeded() {
  final server = MemoryLedgerServer();
  seedAccount(server, account('wallet', name: 'Ví', type: AccountType.cash));
  seedAccount(server, account('bank', name: 'Bank'));
  seedAccount(server, account('old', name: 'Cũ', deletedAt: seededAt));
  seedCategory(server, category('food', name: 'Chợ'));
  for (final t in [
    template('coffee', name: 'Cà phê', amount: vnd(45000), sortOrder: 1),
    template('market', name: 'Đi chợ'),
    template(
      'withdraw',
      name: 'Rút tiền',
      kind: TransactionKind.transfer,
      accountId: 'bank',
      toAccountId: 'wallet',
      amount: vnd(2000000),
      sortOrder: 2,
    ),
    template('gone', name: 'Đã xoá', deletedAt: seededAt),
    template('broken', name: 'Hỏng', accountId: 'old', sortOrder: 3),
  ]) {
    seedTemplate(server, t);
  }
  return server;
}

Future<GoRouter> _pump(
  WidgetTester tester,
  MemoryLedgerServer server, {
  HouseholdRole role = HouseholdRole.owner,
  bool writeLocked = false,
  Size size = compactSize,
  double textScale = 1,
  Locale locale = fallbackLocale,
}) => pumpShell(
  tester,
  location: _path,
  size: size,
  textScale: textScale,
  locale: locale,
  households: FakeHouseholdRepository.owner(
    testHousehold(role: role, writeLocked: writeLocked),
  ),
  ledger: MemoryLedgerBackend(server),
);

void main() {
  testWidgets('lists the live templates in order, each with its detail line '
      'read as one sentence', (tester) async {
    await _pump(tester, _seeded());

    expect(find.byType(TemplatesBody), findsOneWidget);
    final tops = [
      for (final id in ['market', 'coffee', 'withdraw', 'broken'])
        tester.getTopLeft(_row(id)).dy,
    ];
    for (var i = 1; i < tops.length; i++) {
      expect(tops[i - 1], lessThan(tops[i]));
    }
    expect(_row('gone'), findsNothing);
    expect(find.text('45.000\u00A0₫ · Ví'), findsOneWidget);
    expect(find.text('Ví'), findsOneWidget);
    expect(find.text('2.000.000\u00A0₫ · Bank → Ví'), findsOneWidget);
    // The deleted account is left out of the detail line.
    expect(
      find.descendant(of: _row('broken'), matching: find.text('Hỏng')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _row('broken'), matching: find.textContaining('Cũ')),
      findsNothing,
    );
    expect(
      tester.getSemantics(_row('coffee')),
      matchesSemantics(
        label: 'Cà phê, 45.000 đồng · Ví',
        isButton: true,
        hasTapAction: true,
      ),
    );
  });

  testWidgets('the owner creates and opens a template', (tester) async {
    final router = await _pump(tester, _seeded());

    await tester.tap(find.byKey(const ValueKey('templates-create')));
    await tester.pumpAndSettle();
    expect(currentPath(router), '/template/new');
    expect(find.byType(TemplateFormScreen), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();

    await tester.tap(_row('coffee'));
    await tester.pumpAndSettle();
    expect(currentPath(router), '/template/edit/coffee');
  });

  testWidgets('an editor manages templates too', (tester) async {
    await _pump(tester, _seeded(), role: HouseholdRole.editor);
    expect(find.byKey(const ValueKey('templates-create')), findsOneWidget);
  });

  for (final (name, role, locked) in [
    ('a viewer', HouseholdRole.viewer, false),
    ('a locked editor', HouseholdRole.editor, true),
  ]) {
    testWidgets('$name only reads: no button, rows do nothing', (tester) async {
      final router = await _pump(
        tester,
        _seeded(),
        role: role,
        writeLocked: locked,
      );
      expect(_create, findsNothing);
      expect(_row('coffee'), findsOneWidget);
      await tester.tap(_row('coffee'));
      await tester.pumpAndSettle();
      expect(currentPath(router), _path);
      expect(
        tester.getSemantics(_row('coffee')),
        isNot(matchesSemantics(isButton: true)),
      );
    });
  }

  testWidgets('no template: one sentence and "Tạo Mẫu" for the owner, the '
      'sentence alone for a viewer', (tester) async {
    await _pump(tester, MemoryLedgerServer());
    expect(find.byType(EmptyState), findsOneWidget);
    expect(find.text(_vi.templatesEmptyBody), findsOneWidget);
    expect(_create, findsOneWidget);

    await _pump(tester, MemoryLedgerServer(), role: HouseholdRole.viewer);
    expect(find.text(_vi.templatesEmptyBody), findsOneWidget);
    expect(_create, findsNothing);
  });

  testWidgets('expanded: the sidebar shows Settings selected, and Settings '
      'links to the templates', (tester) async {
    final router = await _pump(tester, _seeded(), size: expandedSize);
    expect(find.byType(TemplatesBody), findsOneWidget);
    final sidebar = tester.widget<AppSidebarNav>(find.byType(AppSidebarNav));
    expect(sidebar.selected, AppDestination.settings);

    router.go(AppDestination.settings.path);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(_vi.navTemplates));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_vi.navTemplates));
    await tester.pumpAndSettle();
    expect(currentPath(router), _path);
  });

  testWidgets('200% text at 360 px does not overflow, vi and en', (
    tester,
  ) async {
    for (final locale in const [Locale('vi'), Locale('en')]) {
      await _pump(tester, _seeded(), textScale: 2, locale: locale);
      expect(tester.takeException(), isNull);
      await _pump(tester, MemoryLedgerServer(), textScale: 2, locale: locale);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('S31 compact light golden', (tester) async {
    await _pump(tester, _seeded());
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/templates_compact.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
}
