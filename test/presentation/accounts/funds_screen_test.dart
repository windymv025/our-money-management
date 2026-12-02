import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/firestore/ledger_writer/account_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/data/memory/memory_collapsed_groups_repository.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_layout.dart';
import 'package:our_money/domain/accounts/account_use_cases.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/account_form_screen.dart';
import 'package:our_money/presentation/accounts/funds_screen.dart';
import 'package:our_money/presentation/common/empty_state.dart';

import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/shell_harness.dart';

const String _path = '/household/funds';

/// The platforms whose golden files are kept: Windows (local) and Linux
/// (CI).
const Set<String> goldenPlatforms = {'linux', 'windows'};

String _money(int minor, [String currency = 'VND']) =>
    formatMoney(Money(minor, currency), AppLanguage.vi);

Finder _card(String id) => find.byKey(ValueKey('account-card-$id'));

Finder _archivedHeader() =>
    find.byKey(const ValueKey('account-group-header-$archivedFundsSectionKey'));

/// A writer whose every write fails with [failure].
final class _FailingWriter implements LedgerWriter {
  const new(this.failure);

  final Failure failure;

  @override
  Future<Result<List<LedgerBatch>, Failure>> write(
    List<LedgerOperation> operations,
  ) async => Err(failure);
}

/// Seeds the household of most tests: a cash account "Ví" (not a fund),
/// the "Quỹ" group with "Quỹ chi tiêu nhà" (500.000), "Quỹ du lịch"
/// (1.200.000) and the archived "Quỹ cũ" (100.000), a USD fund "Quỹ USD"
/// (out of the total), a deleted fund and a private fund.
MemoryLedgerServer _seeded() {
  final server = MemoryLedgerServer();
  seedGroup(
    server,
    accountGroup('cash', name: 'Tiền mặt', defaultForType: AccountType.cash),
  );
  seedGroup(
    server,
    accountGroup(
      'funds',
      name: 'Quỹ',
      sortOrder: 1,
      defaultForType: AccountType.fund,
    ),
  );
  seedAccount(
    server,
    account(
      'W',
      name: 'Ví',
      type: AccountType.cash,
      groupId: 'cash',
      initialBalance: vnd(200000),
    ),
  );
  seedAccount(
    server,
    account(
      'F1',
      name: 'Quỹ chi tiêu nhà',
      type: AccountType.fund,
      groupId: 'funds',
      initialBalance: vnd(500000),
    ),
  );
  seedAccount(
    server,
    account(
      'F2',
      name: 'Quỹ du lịch',
      type: AccountType.fund,
      groupId: 'funds',
      sortOrder: 1,
      initialBalance: vnd(1200000),
    ),
  );
  seedAccount(
    server,
    account(
      'FA',
      name: 'Quỹ cũ',
      type: AccountType.fund,
      groupId: 'funds',
      sortOrder: 2,
      hidden: true,
      initialBalance: vnd(100000),
    ),
  );
  seedAccount(
    server,
    account(
      'FU',
      name: 'Quỹ USD',
      type: AccountType.fund,
      groupId: 'funds',
      sortOrder: 3,
      initialBalance: usd(5000),
    ),
  );
  seedAccount(
    server,
    account(
      'FD',
      name: 'Quỹ đã xoá',
      type: AccountType.fund,
      groupId: 'funds',
      deletedAt: DateTime.utc(2026, 11, 2),
    ),
  );
  return server;
}

Future<GoRouter> _pump(
  WidgetTester tester,
  MemoryLedgerServer server, {
  HouseholdRole role = HouseholdRole.owner,
  Size size = compactSize,
  double textScale = 1,
  Locale locale = fallbackLocale,
  MemoryCollapsedGroupsRepository? collapsed,
  AccountUseCases? useCases,
}) => pumpShell(
  tester,
  location: _path,
  size: size,
  textScale: textScale,
  locale: locale,
  households: FakeHouseholdRepository.owner(testHousehold(role: role)),
  ledger: MemoryLedgerBackend(server),
  collapsedGroups: collapsed,
  overrides: [
    if (useCases != null) accountUseCasesProvider.overrideWithValue(useCases),
  ],
);

Future<void> _openArchived(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    _archivedHeader(),
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.tap(_archivedHeader());
  await tester.pumpAndSettle();
}

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
  });

  testWidgets('the owner sees "Tạo Quỹ", the total and the shared funds in '
      'order; archived funds collapsed at the end', (tester) async {
    await _pump(tester, _seeded());
    expect(find.byType(FundsBody), findsOneWidget);
    expect(find.text(vi.fundCreate), findsOneWidget);
    expect(find.text(vi.moneyAccountsTotal), findsOneWidget);
    // 500.000 + 1.200.000 + 100.000 (archived); the USD fund is out.
    expect(find.text(_money(1800000)), findsOneWidget);
    expect(_card('F1'), findsOneWidget);
    expect(_card('F2'), findsOneWidget);
    expect(_card('FU'), findsOneWidget);
    expect(find.text(_money(5000, 'USD')), findsOneWidget);
    expect(
      tester.getTopLeft(_card('F2')).dy,
      greaterThan(tester.getTopLeft(_card('F1')).dy),
    );
    // Not funds, deleted funds: not here.
    expect(_card('W'), findsNothing);
    expect(_card('FD'), findsNothing);
    // The archived fund is collapsed under "Đã lưu trữ (1)".
    expect(find.text(vi.fundsArchivedSection(1)), findsOneWidget);
    expect(_card('FA'), findsNothing);
    expect(find.text(vi.fundsAllArchived), findsNothing);
  });

  testWidgets("a private fund, even the user's own, is not on S29 (Epic 6)", (
    tester,
  ) async {
    final server = MemoryLedgerServer();
    const membershipId = 'm-$testHouseholdId';
    server.serverWrite(
      '$householdsPath/$testHouseholdId/$privateCollection/$membershipId/'
      '$accountsCollection/FP',
      AccountDto.fromAccount(
        account(
          'FP',
          name: 'Quỹ riêng',
          type: AccountType.fund,
          visibility: const AccountVisibility.private(membershipId),
        ),
        stamp: WriteStamp(
          writeOp: WriteOp.create,
          writeId: 'seed-FP',
          editedAt: seededAt,
          updatedBy: 'test-uid',
        ),
        createdBy: 'test-uid',
        createdAt: seededAt,
      ).toMap()..remove(LedgerFields.serverUpdatedAt),
    );
    final router = await _pump(tester, server);
    expect(find.byType(EmptyState), findsOneWidget);
    expect(_card('FP'), findsNothing);
    // The ledger has it: S24 shows the user's own private fund.
    router.go('/household/accounts');
    await tester.pumpAndSettle();
    expect(_card('FP'), findsOneWidget);
  });

  testWidgets('"Đã lưu trữ" opens, keeps its state on this device, and '
      '"Bỏ lưu trữ" brings the fund back', (tester) async {
    final server = _seeded();
    final collapsed = MemoryCollapsedGroupsRepository();
    await _pump(tester, server, collapsed: collapsed);
    await _openArchived(tester);
    expect(_card('FA'), findsOneWidget);
    expect(collapsed.stored['test-uid/$testHouseholdId'], {
      archivedFundsSectionKey,
    });

    final unarchive = find.byKey(const ValueKey('fund-unarchive-FA'));
    await tester.scrollUntilVisible(
      unarchive,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.bySemanticsLabel(vi.fundUnarchiveLabel('Quỹ cũ')),
      findsOneWidget,
    );
    await tester.tap(unarchive);
    await tester.pumpAndSettle();
    expect(
      server.document('households/$testHouseholdId/accounts/FA')!['hidden'],
      isFalse,
    );
    expect(find.text(vi.fundsArchivedSection(1)), findsNothing);
    expect(_card('FA'), findsOneWidget);
  });

  testWidgets('"Bỏ lưu trữ" that fails shows the failure in a snackbar', (
    tester,
  ) async {
    await _pump(
      tester,
      _seeded(),
      useCases: AccountUseCases(
        const _FailingWriter(PermissionDeniedFailure()),
      ),
    );
    await _openArchived(tester);
    final unarchive = find.byKey(const ValueKey('fund-unarchive-FA'));
    await tester.scrollUntilVisible(
      unarchive,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(unarchive);
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.text(vi.failurePermissionDenied), findsOneWidget);
  });

  testWidgets('every fund archived: the total, "Mọi Quỹ đều đã lưu trữ." and '
      '"Đã lưu trữ (N)", not the empty state', (tester) async {
    final server = MemoryLedgerServer();
    for (final (i, id) in ['A', 'B'].indexed) {
      seedAccount(
        server,
        account(
          id,
          name: 'Quỹ $id',
          type: AccountType.fund,
          sortOrder: i,
          hidden: true,
          initialBalance: vnd(1000),
        ),
      );
    }
    await _pump(tester, server);
    expect(find.byType(EmptyState), findsNothing);
    expect(find.text(vi.moneyAccountsTotal), findsOneWidget);
    expect(find.text(vi.fundsAllArchived), findsOneWidget);
    expect(find.text(vi.fundsArchivedSection(2)), findsOneWidget);
  });

  testWidgets('a card opens S25 to edit the fund; "Tạo Quỹ" opens S25 with '
      'the fund type', (tester) async {
    await _pump(tester, _seeded());
    await tester.tap(_card('F1'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<AccountFormScreen>(find.byType(AccountFormScreen))
          .accountId,
      'F1',
    );
    expect(find.text(vi.fundFormEditTitle), findsOneWidget);
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(find.byType(FundsBody), findsOneWidget);

    await tester.tap(find.text(vi.fundCreate));
    await tester.pumpAndSettle();
    final form = tester.widget<AccountFormScreen>(
      find.byType(AccountFormScreen),
    );
    expect(form.accountId, isNull);
    expect(form.initialType, AccountType.fund);
  });

  testWidgets('creating the first fund from the empty state shows it on S29 '
      'with the total', (tester) async {
    final server = MemoryLedgerServer();
    final router = await _pump(tester, server);
    expect(find.text(vi.emptyFundsTitle), findsOneWidget);
    expect(find.text(vi.emptyFundsOwnerBody), findsOneWidget);
    await tester.tap(find.text(vi.fundCreate));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('account-form-name')),
      'Quỹ chi tiêu nhà',
    );
    await tester.enterText(
      find.byKey(const ValueKey('account-form-balance')),
      '500.000',
    );
    await tester.tap(find.byKey(const ValueKey('account-form-save')));
    await tester.pumpAndSettle();
    expect(router.routerDelegate.currentConfiguration.uri.path, _path);
    expect(find.text('Quỹ chi tiêu nhà'), findsOneWidget);
    expect(find.text(_money(500000)), findsNWidgets(2));
  });

  testWidgets('a fund created offline shows at once', (tester) async {
    final server = MemoryLedgerServer();
    await _pump(tester, server);
    server.reachable = false;
    await tester.tap(find.text(vi.fundCreate));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('account-form-name')),
      'Quỹ chi tiêu nhà',
    );
    await tester.tap(find.byKey(const ValueKey('account-form-save')));
    await tester.pumpAndSettle();
    expect(find.byType(FundsBody), findsOneWidget);
    expect(find.text('Quỹ chi tiêu nhà'), findsOneWidget);
    List<Map<String, Object?>> accounts() => [
      for (final path in server.paths)
        if (path.startsWith('households/$testHouseholdId/accounts/'))
          server.document(path)!,
    ];
    expect(accounts(), isEmpty);
    server.reachable = true;
    await tester.pumpAndSettle();
    final stored = accounts().single;
    expect(stored['type'], 'fund');
    expect(stored['name'], 'Quỹ chi tiêu nhà');
  });

  for (final role in [HouseholdRole.editor, HouseholdRole.viewer]) {
    testWidgets('${role.name}: sees the funds and balances; no button, a '
        'card does nothing, no "Bỏ lưu trữ"', (tester) async {
      await _pump(tester, _seeded(), role: role);
      expect(_card('F1'), findsOneWidget);
      expect(find.text(_money(500000)), findsOneWidget);
      expect(find.text(vi.fundCreate), findsNothing);
      await tester.tap(_card('F1'));
      await tester.pumpAndSettle();
      expect(find.byType(AccountFormScreen), findsNothing);
      await _openArchived(tester);
      expect(_card('FA'), findsOneWidget);
      expect(find.text(vi.fundUnarchive), findsNothing);
    });

    testWidgets('${role.name}: the empty state says the owner has not made '
        'one, with no button', (tester) async {
      await _pump(tester, MemoryLedgerServer(), role: role);
      expect(find.text(vi.emptyFundsTitle), findsOneWidget);
      expect(find.text(vi.emptyFundsOthersBody), findsOneWidget);
      expect(find.text(vi.fundCreate), findsNothing);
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
    expect(_card('F1'), findsOneWidget);
  });

  group('columns by window class', () {
    for (final (size, columns) in [
      (compactSize, 1),
      (const Size(700, 900), 2),
      (const Size(1280, 900), 3),
    ]) {
      testWidgets('${size.width}: $columns per row', (tester) async {
        final server = MemoryLedgerServer();
        for (final (i, id) in ['a', 'b', 'c', 'd'].indexed) {
          seedAccount(
            server,
            account(id, name: id, type: AccountType.fund, sortOrder: i),
          );
        }
        await _pump(tester, server, size: size);
        final top = tester.getTopLeft(_card('a')).dy;
        final sameRow = [
          for (final id in ['a', 'b', 'c', 'd'])
            if (tester.getTopLeft(_card(id)).dy == top) id,
        ];
        expect(sameRow, hasLength(columns));
      });
    }
  });

  testWidgets('200% text at 360, in both languages: no overflow', (
    tester,
  ) async {
    for (final locale in AppLocalizations.supportedLocales) {
      await _pump(tester, _seeded(), textScale: 2, locale: locale);
      expect(tester.takeException(), isNull);
      await _openArchived(tester);
      expect(tester.takeException(), isNull);
      await _pump(tester, MemoryLedgerServer(), textScale: 2, locale: locale);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('S29 compact light golden', (tester) async {
    await _pump(tester, _seeded());
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/funds_compact.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
}
