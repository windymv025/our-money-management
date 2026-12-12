import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/providers.dart';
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
import 'package:our_money/presentation/accounts/deleted_accounts_screen.dart';
import 'package:our_money/presentation/accounts/funds_screen.dart';
import 'package:our_money/presentation/accounts/private_fund_badge.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/write_access_gate.dart';

import '../../support/fake_household_repository.dart';
import '../../support/fake_private_receiving_publisher.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/shell_harness.dart';

const String _path = '/accounts/funds';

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
  bool writeLocked = false,
  FakePrivateReceivingPublisher? receiving,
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
  collapsedGroups: collapsed,
  overrides: [
    if (useCases != null) accountUseCasesProvider.overrideWithValue(useCases),
    if (receiving != null)
      privateReceivingPublisherProvider.overrideWithValue(receiving),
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
    expect(find.byKey(const ValueKey('funds-create')), findsOneWidget);
    // In the top bar only: the content has no big button.
    expect(find.text(vi.fundCreate), findsNothing);
    expect(find.byType(FilledButton), findsNothing);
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

  testWidgets("the owner's own private fund is on S29 with its badge, in "
      'the total; screen readers hear its name, "Quỹ riêng, chỉ bạn thấy" '
      '(Story 6.1)', (tester) async {
    final handle = tester.ensureSemantics();
    final server = _seeded();
    seedPrivateAccount(
      server,
      account(
        'FP',
        name: 'Tiết kiệm',
        type: AccountType.fund,
        groupId: 'funds',
        sortOrder: 9,
        initialBalance: vnd(300000),
        visibility: const AccountVisibility.private(testMembershipId),
      ),
    );
    final router = await _pump(tester, server);
    expect(_card('FP'), findsOneWidget);
    expect(
      find.descendant(of: _card('FP'), matching: find.byType(PrivateFundBadge)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _card('FP'), matching: find.text(vi.accountTypeFund)),
      findsNothing,
    );
    // 1.800.000 of the shared funds + 300.000.
    expect(find.text(_money(2100000)), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp(vi.privateFundOwnerLabel('Tiết kiệm'))),
      findsOneWidget,
    );
    // The same card, with its badge, on S24.
    router.go('/accounts');
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: _card('FP'), matching: find.byType(PrivateFundBadge)),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('the private fund of another member never shows: no card, the '
      'total unchanged (Story 6.1)', (tester) async {
    final server = _seeded();
    seedPrivateAccount(
      server,
      account(
        'FX',
        name: 'Quỹ của Lan',
        type: AccountType.fund,
        groupId: 'funds',
        initialBalance: vnd(900000),
        visibility: const AccountVisibility.private('m-lan'),
      ),
      membershipId: 'm-lan',
    );
    seedPrivateZone(server, 'FX', membershipId: 'm-lan');
    final router = await _pump(tester, server);
    expect(_card('FX'), findsNothing);
    expect(find.text('Quỹ của Lan'), findsNothing);
    expect(find.text(_money(1800000)), findsOneWidget);
    expect(find.byType(PrivateFundBadge), findsNothing);
    router.go('/accounts');
    await tester.pumpAndSettle();
    expect(_card('FX'), findsNothing);
    expect(find.text('Quỹ của Lan'), findsNothing);
  });

  testWidgets('the owner creates a private fund: Riêng, name, balance; it is '
      'the default receiving fund and shows with its badge (Story 6.1)', (
    tester,
  ) async {
    final server = _seeded();
    final receiving = FakePrivateReceivingPublisher();
    await _pump(tester, server, receiving: receiving);
    await tester.tap(find.byKey(const ValueKey('funds-create')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('account-form-scope')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(vi.fundFormScopePrivate).last);
    await tester.pumpAndSettle();
    expect(find.text(vi.fundFormScopePrivateHelper), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('account-form-name')),
      'Tiết kiệm',
    );
    await tester.enterText(
      find.byKey(const ValueKey('account-form-balance')),
      '500.000',
    );
    await tester.tap(find.byKey(const ValueKey('account-form-save')));
    await tester.pumpAndSettle();
    expect(find.byType(FundsBody), findsOneWidget);
    const zone =
        '$householdsPath/$testHouseholdId/$privateCollection/'
        '$testMembershipId';
    final fundPath = server.paths.singleWhere(
      (path) => path.startsWith('$zone/$accountsCollection/'),
    );
    final fundId = fundPath.split('/').last;
    expect(server.document(fundPath)!['name'], 'Tiết kiệm');
    expect(server.document(zone)!['default_receiving_fund_id'], fundId);
    expect(receiving.calls, [(accepts: true, currency: 'VND')]);
    expect(
      find.descendant(
        of: _card(fundId),
        matching: find.byType(PrivateFundBadge),
      ),
      findsOneWidget,
    );
    // 1.800.000 + 500.000.
    expect(find.text(_money(2300000)), findsOneWidget);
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

    await tester.tap(find.byKey(const ValueKey('funds-create')));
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

  for (final (role, writeLocked) in [
    (HouseholdRole.editor, false),
    (HouseholdRole.editor, true),
    (HouseholdRole.viewer, false),
  ]) {
    final name = writeLocked ? 'locked editor' : role.name;
    // An editor creates private funds (Story 6.1); a locked editor and a
    // viewer only read.
    final creates = role == HouseholdRole.editor && !writeLocked;
    testWidgets('$name: sees the funds and balances; '
        '${creates ? '"Tạo Quỹ"' : 'no button'}, a shared card does nothing, '
        'no "Bỏ lưu trữ" on a shared fund', (tester) async {
      await _pump(tester, _seeded(), role: role, writeLocked: writeLocked);
      expect(_card('F1'), findsOneWidget);
      expect(find.text(_money(500000)), findsOneWidget);
      expect(
        find.byKey(const ValueKey('funds-create')),
        creates ? findsOneWidget : findsNothing,
      );
      await tester.tap(_card('F1'));
      await tester.pumpAndSettle();
      expect(find.byType(AccountFormScreen), findsNothing);
      await _openArchived(tester);
      expect(_card('FA'), findsOneWidget);
      expect(find.text(vi.fundUnarchive), findsNothing);
    });

    testWidgets('$name: the empty state '
        '${creates ? 'offers a private fund' : 'says the owner has not made '
                  'one, with no button'}', (tester) async {
      await _pump(
        tester,
        MemoryLedgerServer(),
        role: role,
        writeLocked: writeLocked,
      );
      expect(find.text(vi.emptyFundsTitle), findsOneWidget);
      expect(
        find.text(creates ? vi.emptyFundsEditorBody : vi.emptyFundsOthersBody),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('funds-create')),
        creates ? findsOneWidget : findsNothing,
      );
    });

    testWidgets('$name: their own private fund shows; '
        '${creates ? 'it opens S25' : 'read only'}', (tester) async {
      final server = MemoryLedgerServer();
      seedPrivateAccount(
        server,
        account(
          'FP',
          name: 'Tiết kiệm',
          type: AccountType.fund,
          hidden: true,
          initialBalance: vnd(1000),
          visibility: const AccountVisibility.private(testMembershipId),
        ),
      );
      seedPrivateAccount(
        server,
        account(
          'FQ',
          name: 'Du lịch',
          type: AccountType.fund,
          visibility: const AccountVisibility.private(testMembershipId),
        ),
      );
      seedPrivateZone(server, 'FQ');
      await _pump(tester, server, role: role, writeLocked: writeLocked);
      expect(_card('FQ'), findsOneWidget);
      await _openArchived(tester);
      expect(
        find.byKey(const ValueKey('fund-unarchive-FP')),
        creates ? findsOneWidget : findsNothing,
      );
      await tester.tap(_card('FQ'));
      await tester.pumpAndSettle();
      expect(
        find.byType(AccountFormScreen),
        creates ? findsOneWidget : findsNothing,
      );
    });
  }

  testWidgets('an editor creates a private fund: no scope choice, "Chưa xếp '
      'nhóm" without a "Quỹ" group, the default receiving switch on and '
      'locked (Story 6.1)', (tester) async {
    final server = MemoryLedgerServer();
    final receiving = FakePrivateReceivingPublisher();
    await _pump(
      tester,
      server,
      role: HouseholdRole.editor,
      receiving: receiving,
    );
    await tester.tap(find.byKey(const ValueKey('funds-create')));
    await tester.pumpAndSettle();
    expect(find.byType(WriteAccessLostBand), findsNothing);
    final scope = find.byKey(const ValueKey('account-form-scope'));
    expect(
      find.descendant(of: scope, matching: find.text(vi.fundFormScopePrivate)),
      findsOneWidget,
    );
    expect(find.byType(DropdownButtonFormField<bool>), findsNothing);
    expect(find.text(vi.accountSectionUngrouped), findsOneWidget);
    final toggle = tester.widget<SwitchListTile>(
      find.byKey(const ValueKey('account-form-receiving-default')),
    );
    expect(toggle.value, isTrue);
    expect(toggle.onChanged, isNull);
    expect(find.text(vi.fundFormReceivingDefaultFirstHelper), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('account-form-name')),
      'Tiết kiệm',
    );
    await tester.tap(find.byKey(const ValueKey('account-form-save')));
    await tester.pumpAndSettle();
    expect(find.byType(FundsBody), findsOneWidget);
    expect(find.text('Tiết kiệm'), findsOneWidget);
    expect(find.byType(PrivateFundBadge), findsOneWidget);
    // In the user's zone, without a group; nothing in the shared book.
    const zone =
        '$householdsPath/$testHouseholdId/$privateCollection/'
        '$testMembershipId';
    final fund = server.paths.singleWhere(
      (path) => path.startsWith('$zone/$accountsCollection/'),
    );
    expect(server.document(fund)!['group_id'], isNull);
    expect(
      server.paths.where(
        (path) => path.startsWith(
          '$householdsPath/$testHouseholdId/$accountGroupsCollection/',
        ),
      ),
      isEmpty,
    );
    expect(receiving.calls, [(accepts: true, currency: 'VND')]);
  });

  testWidgets('deleted private funds: "Tài khoản tiền đã xoá (N)" at the end '
      'opens S28 (Story 6.1)', (tester) async {
    final server = _seeded();
    seedPrivateAccount(
      server,
      account(
        'FPD',
        name: 'Quỹ riêng cũ',
        type: AccountType.fund,
        deletedAt: DateTime.utc(2026, 11, 3),
        visibility: const AccountVisibility.private(testMembershipId),
      ),
    );
    await _pump(tester, server);
    final entry = find.byKey(const ValueKey('deleted-accounts-entry'));
    await tester.scrollUntilVisible(
      entry,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    // The count is what S28 lists: the deleted shared fund and this one.
    expect(find.text(vi.deletedAccountsEntry(2)), findsOneWidget);
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(find.byType(DeletedAccountsScreen), findsOneWidget);
  });

  testWidgets('no live fund, a deleted private fund: the empty state and '
      '"Tài khoản tiền đã xoá (N)" under it, which opens S28 (Story 6.1)', (
    tester,
  ) async {
    final server = MemoryLedgerServer();
    seedPrivateAccount(
      server,
      account(
        'FPD',
        name: 'Quỹ riêng cũ',
        type: AccountType.fund,
        deletedAt: DateTime.utc(2026, 11, 3),
        visibility: const AccountVisibility.private(testMembershipId),
      ),
    );
    await _pump(tester, server, role: HouseholdRole.editor);
    expect(find.byType(EmptyState), findsOneWidget);
    expect(find.text(vi.emptyFundsEditorBody), findsOneWidget);
    final entry = find.byKey(const ValueKey('deleted-accounts-entry'));
    expect(entry, findsOneWidget);
    expect(find.text(vi.deletedAccountsEntry(1)), findsOneWidget);
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(find.byType(DeletedAccountsScreen), findsOneWidget);
  });

  testWidgets('a private fund out of the total: its card reads "Không tính '
      'vào tổng" with the badge label (Story 6.1)', (tester) async {
    final handle = tester.ensureSemantics();
    final server = MemoryLedgerServer();
    seedPrivateAccount(
      server,
      account(
        'FP',
        name: 'Tiết kiệm',
        type: AccountType.fund,
        includeInTotal: false,
        initialBalance: vnd(300000),
        visibility: const AccountVisibility.private(testMembershipId),
      ),
    );
    await _pump(tester, server);
    expect(
      find.bySemanticsLabel(
        RegExp(
          '${RegExp.escape(vi.privateFundOwnerLabel('Tiết kiệm'))}, '
          '${RegExp.escape(vi.accountTagNotInTotal)}',
        ),
      ),
      findsOneWidget,
    );
    handle.dispose();
  });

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

  group('one grouped list column on every window class', () {
    for (final size in [
      compactSize,
      const Size(700, 900),
      const Size(1280, 900),
    ]) {
      testWidgets('${size.width}: one fund per row, in a 680 column', (
        tester,
      ) async {
        final server = MemoryLedgerServer();
        for (final (i, id) in ['a', 'b', 'c', 'd'].indexed) {
          seedAccount(
            server,
            account(id, name: id, type: AccountType.fund, sortOrder: i),
          );
        }
        await _pump(tester, server, size: size);
        final lefts = {
          for (final id in ['a', 'b', 'c', 'd'])
            tester.getTopLeft(_card(id)).dx,
        };
        expect(lefts, hasLength(1));
        for (final id in ['a', 'b', 'c', 'd']) {
          expect(tester.getSize(_card(id)).width, lessThanOrEqualTo(680));
        }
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
    final server = _seeded();
    // The owner's own private fund, with its badge (Story 6.1).
    seedPrivateAccount(
      server,
      account(
        'FP',
        name: 'Tiết kiệm',
        type: AccountType.fund,
        groupId: 'funds',
        sortOrder: 9,
        initialBalance: vnd(300000),
        visibility: const AccountVisibility.private(testMembershipId),
      ),
    );
    await _pump(tester, server);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/funds_compact.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
}
