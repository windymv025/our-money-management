import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/balance_adjustment.dart';
import 'package:our_money/domain/transactions/transaction_use_cases.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/account_detail_screen.dart';
import 'package:our_money/presentation/accounts/balance_adjustment_screen.dart';
import 'package:our_money/presentation/common/write_access_gate.dart';
import 'package:our_money/presentation/theme/app_colors.dart';

import '../../support/book_harness.dart';
import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/record_harness.dart';
import '../../support/shell_harness.dart';

/// The platforms whose golden files are kept: Windows (local) and Linux
/// (CI).
const Set<String> _goldenPlatforms = {'linux', 'windows'};

const String _detailPath = '/household/accounts/$bookWalletId';

const String _adjustPath = '/money-account/adjust/$bookWalletId';

/// "Ví" with 1.051.700 ₫, and the debit card "Thẻ".
MemoryLedgerServer _server() {
  final server = MemoryLedgerServer();
  seedAccount(
    server,
    account(
      bookWalletId,
      name: 'Ví',
      type: AccountType.cash,
      initialBalance: vnd(1051700),
    ),
  );
  seedAccount(server, account(bookBankId, name: 'Techcombank'));
  seedAccount(
    server,
    account(
      'card',
      name: 'Thẻ',
      type: AccountType.debitCard,
      linkedAccountId: bookBankId,
    ),
  );
  for (final item in bookCategories) {
    seedCategory(server, item);
  }
  return server;
}

/// Refuses every write with [NetworkRequiredFailure].
final class _FailingWriter implements LedgerWriter {
  @override
  Future<Result<List<LedgerBatch>, Failure>> write(
    List<LedgerOperation> operations,
  ) async => const Err(NetworkRequiredFailure());
}

Future<GoRouter> _pump(
  WidgetTester tester,
  MemoryLedgerServer server, {
  String location = _detailPath,
  HouseholdRole role = HouseholdRole.owner,
  Locale locale = fallbackLocale,
  bool failing = false,
}) => pumpShell(
  tester,
  location: location,
  locale: locale,
  households: FakeHouseholdRepository.owner(testHousehold(role: role)),
  ledger: MemoryLedgerBackend(server),
  overrides: [
    if (failing)
      transactionUseCasesProvider.overrideWithValue(
        TransactionUseCases(_FailingWriter()),
      ),
  ],
);

String _money(int minor) => formatMoney(Money(minor, 'VND'), AppLanguage.vi);

Finder _key(String key) => find.byKey(ValueKey(key));

/// The transactions of the shared book on [server].
List<Map<String, Object?>> _transactions(MemoryLedgerServer server) => [
  for (final path in server.paths)
    if (path.startsWith('households/$testHouseholdId/transactions/'))
      server.document(path)!,
];

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
  });

  testWidgets('up: the difference, then Lưu records an adjustment income '
      'and goes back to S26', (tester) async {
    final server = _server();
    final router = await _pump(tester, server);

    await tapShown(tester, _key('account-detail-adjust'));
    expect(currentPath(router), _adjustPath);
    expect(find.byType(BalanceAdjustmentScreen), findsOneWidget);
    expect(find.text(vi.balanceAdjustmentTitle), findsOneWidget);
    expect(
      find.text(vi.balanceAdjustmentCurrent(_money(1051700))),
      findsOneWidget,
    );
    expect(find.text(vi.balanceAdjustmentActualLabel), findsOneWidget);
    final save = _key('balance-adjustment-save');
    expect(tester.widget<FilledButton>(save).onPressed, isNull);

    await typeOnKeypad(tester, '1100k');
    await tester.pumpAndSettle();
    final difference = tester.widget<Text>(
      _key('balance-adjustment-difference'),
    );
    expect(
      difference.data,
      vi.balanceAdjustmentDifference('+${_money(48300)}'),
    );
    expect(difference.style!.color, AppColors.light.incomeText);

    await tapShown(tester, save);
    expect(currentPath(router), _detailPath);
    final stored = _transactions(server).single;
    expect(stored['kind'], 'income');
    expect(stored['origin'], 'adjustment');
    expect(stored['amount'], 48300);
    final categoryId = adjustmentCategoryId(
      testHouseholdId,
      CategoryKind.income,
    );
    expect(stored['category_id'], categoryId);
    final category = server.document(
      'households/$testHouseholdId/categories/$categoryId',
    )!;
    expect(category['hidden'], isTrue);
    expect(category['name'], vi.balanceAdjustmentCategoryName);

    // S26 shows the row with its tag, and the new balance.
    expect(find.byType(AccountDetailScreen), findsOneWidget);
    expect(find.text(vi.bookAdjustmentTag), findsOneWidget);
    expect(
      find.descendant(
        of: _key('account-detail-balance'),
        matching: find.text(_money(1100000)),
      ),
      findsOneWidget,
    );
  });

  testWidgets('down below zero: an expense, the balance negative', (
    tester,
  ) async {
    final server = _server();
    await _pump(tester, server);
    await tapShown(tester, _key('account-detail-adjust'));

    await typeOnKeypad(tester, '−20k');
    await tester.pumpAndSettle();
    final difference = tester.widget<Text>(
      _key('balance-adjustment-difference'),
    );
    expect(
      difference.data,
      vi.balanceAdjustmentDifference('$minusSign${_money(1071700)}'),
    );
    expect(difference.style!.color, AppColors.light.expenseText);

    await tapShown(tester, _key('balance-adjustment-save'));
    final stored = _transactions(server).single;
    expect(stored['kind'], 'expense');
    expect(stored['origin'], 'adjustment');
    expect(stored['amount'], 1071700);
    expect(
      find.descendant(
        of: _key('account-detail-balance'),
        matching: find.text('$minusSign${_money(20000)}'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('offline: saved on the device, S26 shows the row and the new '
      'balance at once; it reaches the server once online', (tester) async {
    final server = _server();
    final router = await _pump(tester, server);
    server.reachable = false;
    await tapShown(tester, _key('account-detail-adjust'));

    await typeOnKeypad(tester, '1100k');
    await tester.pumpAndSettle();
    await tapShown(tester, _key('balance-adjustment-save'));

    expect(currentPath(router), _detailPath);
    expect(_transactions(server), isEmpty);
    expect(find.text(vi.bookAdjustmentTag), findsOneWidget);
    expect(
      find.descendant(
        of: _key('account-detail-balance'),
        matching: find.text(_money(1100000)),
      ),
      findsOneWidget,
    );

    server.reachable = true;
    await tester.pumpAndSettle();
    final stored = _transactions(server).single;
    expect(stored['origin'], 'adjustment');
    expect(stored['amount'], 48300);
  });

  testWidgets('opened by its own link, Lưu goes to S26', (tester) async {
    final server = _server();
    final router = await _pump(tester, server, location: _adjustPath);

    await typeOnKeypad(tester, '1100k');
    await tapShown(tester, _key('balance-adjustment-save'));
    expect(currentPath(router), _detailPath);
    expect(find.byType(AccountDetailScreen), findsOneWidget);
    expect(_transactions(server).single['origin'], 'adjustment');
  });

  testWidgets('the same balance: "Số dư đã khớp…" and Lưu off', (tester) async {
    await _pump(tester, _server(), location: _adjustPath);

    await typeOnKeypad(tester, '1051700');
    await tester.pumpAndSettle();
    expect(find.text(vi.balanceAdjustmentMatches), findsOneWidget);
    expect(_key('balance-adjustment-difference'), findsNothing);
    expect(
      tester.widget<FilledButton>(_key('balance-adjustment-save')).onPressed,
      isNull,
    );
  });

  testWidgets('0 is a valid actual balance', (tester) async {
    await _pump(tester, _server(), location: _adjustPath);

    await typeOnKeypad(tester, '0');
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(_key('balance-adjustment-difference')).data,
      vi.balanceAdjustmentDifference('$minusSign${_money(1051700)}'),
    );
  });

  testWidgets('✕ after typing asks "Bỏ thay đổi?"; Bỏ goes back', (
    tester,
  ) async {
    final router = await _pump(tester, _server());
    await tapShown(tester, _key('account-detail-adjust'));
    await typeOnKeypad(tester, '5');

    await tester.tap(find.byIcon(Symbols.close_rounded));
    await tester.pumpAndSettle();
    expect(find.text(vi.discardChangesTitle), findsOneWidget);
    await tester.tap(find.text(vi.discardChangesKeepEditing));
    await tester.pumpAndSettle();
    expect(currentPath(router), _adjustPath);

    await tester.tap(find.byIcon(Symbols.close_rounded));
    await tester.pumpAndSettle();
    await tester.tap(_key('balance-adjustment-discard'));
    await tester.pumpAndSettle();
    expect(currentPath(router), _detailPath);
  });

  testWidgets('✕ before typing closes at once', (tester) async {
    final router = await _pump(tester, _server());
    await tapShown(tester, _key('account-detail-adjust'));

    await tester.tap(find.byIcon(Symbols.close_rounded));
    await tester.pumpAndSettle();
    expect(find.text(vi.discardChangesTitle), findsNothing);
    expect(currentPath(router), _detailPath);
  });

  testWidgets('a failure shows in a snackbar and the screen stays', (
    tester,
  ) async {
    final server = _server();
    final router = await _pump(
      tester,
      server,
      location: _adjustPath,
      failing: true,
    );

    await typeOnKeypad(tester, '1100k');
    await tapShown(tester, _key('balance-adjustment-save'));
    expect(_key('balance-adjustment-failure'), findsOneWidget);
    expect(currentPath(router), _adjustPath);
    expect(_transactions(server), isEmpty);
  });

  testWidgets('an editor opening the route: the write access band, Lưu off', (
    tester,
  ) async {
    await _pump(
      tester,
      _server(),
      location: _adjustPath,
      role: HouseholdRole.editor,
    );

    expect(find.byType(WriteAccessLostBand), findsOneWidget);
    await typeOnKeypad(tester, '1100k');
    await tester.pumpAndSettle();
    expect(
      tester.widget<FilledButton>(_key('balance-adjustment-save')).onPressed,
      isNull,
    );
  });

  testWidgets('an editor on their own private fund (Story 6.2): no band, '
      'Lưu records the adjustment in their private zone without the '
      'category, and the row reads "Điều chỉnh số dư"', (tester) async {
    final server = _server();
    seedPrivateAccount(
      server,
      account(
        'P',
        name: 'Tiết kiệm',
        type: AccountType.fund,
        initialBalance: vnd(80000),
        visibility: const AccountVisibility.private(testMembershipId),
      ),
    );
    final router = await _pump(
      tester,
      server,
      location: '/household/accounts/P',
      role: HouseholdRole.editor,
    );

    await tapShown(tester, _key('account-detail-adjust'));
    expect(currentPath(router), '/money-account/adjust/P');
    expect(find.byType(WriteAccessLostBand), findsNothing);
    await typeOnKeypad(tester, '600k');
    await tester.pumpAndSettle();
    await tapShown(tester, _key('balance-adjustment-save'));

    expect(currentPath(router), '/household/accounts/P');
    expect(_transactions(server), isEmpty);
    const privatePrefix =
        'households/$testHouseholdId/private/$testMembershipId/transactions/';
    final stored = [
      for (final path in server.paths)
        if (path.startsWith(privatePrefix)) server.document(path)!,
    ].single;
    expect(stored['kind'], 'income');
    expect(stored['origin'], 'adjustment');
    expect(stored['amount'], 520000);
    expect(stored['account_id'], 'P');
    final categoryId = adjustmentCategoryId(
      testHouseholdId,
      CategoryKind.income,
    );
    expect(stored['category_id'], categoryId);
    expect(
      server.document('households/$testHouseholdId/categories/$categoryId'),
      isNull,
    );
    // The row (not the button of the same words) names the category.
    final row = _key('account-detail-tx-${stored['id']}');
    expect(
      find.descendant(
        of: row,
        matching: find.text(vi.balanceAdjustmentCategoryName),
      ),
      findsOneWidget,
    );
    expect(find.text(vi.bookMissingCategory), findsNothing);
    expect(
      find.descendant(
        of: _key('account-detail-balance'),
        matching: find.text(_money(600000)),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Enter in the amount field saves like Lưu', (tester) async {
    final server = _server();
    final router = await _pump(tester, server, location: _adjustPath);

    await typeOnKeypad(tester, '1100k');
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(_transactions(server).single['origin'], 'adjustment');
    expect(currentPath(router), _detailPath);
  });

  testWidgets('an editor pressing Enter records nothing', (tester) async {
    final server = _server();
    final router = await _pump(
      tester,
      server,
      location: _adjustPath,
      role: HouseholdRole.editor,
    );

    await typeOnKeypad(tester, '1100k');
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(_transactions(server), isEmpty);
    expect(currentPath(router), _adjustPath);
  });

  testWidgets('a negative current balance is in expense-text, with `−`', (
    tester,
  ) async {
    final server = MemoryLedgerServer();
    seedAccount(
      server,
      account(
        bookWalletId,
        name: 'Ví',
        type: AccountType.cash,
        initialBalance: vnd(-20000),
      ),
    );
    await _pump(tester, server, location: _adjustPath);

    final current = tester.widget<Text>(_key('balance-adjustment-current'));
    expect(
      current.data,
      vi.balanceAdjustmentCurrent('$minusSign${_money(20000)}'),
    );
    expect(current.style!.color, AppColors.light.expenseText);
  });

  testWidgets('a debit card cannot be adjusted', (tester) async {
    await _pump(tester, _server(), location: '/money-account/adjust/card');

    expect(_key('balance-adjustment-not-found'), findsOneWidget);
    expect(_key('balance-adjustment-save'), findsNothing);
  });

  for (final locale in const [Locale('vi'), Locale('en')]) {
    testWidgets('200% text at 360 in ${locale.languageCode}: no overflow', (
      tester,
    ) async {
      await pumpShell(
        tester,
        location: _adjustPath,
        locale: locale,
        textScale: 2,
        households: FakeHouseholdRepository.owner(),
        ledger: MemoryLedgerBackend(_server()),
      );
      await typeOnKeypad(tester, '1100k');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('golden: the balance adjustment compact, light', (tester) async {
    await _pump(tester, _server(), location: _adjustPath);
    await typeOnKeypad(tester, '1100k');
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/balance_adjustment_compact.png',
      ),
    );
  }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));
}
