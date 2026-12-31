import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_gold_type_repository.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/money/currency_code.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';

import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/record_harness.dart';
import '../../support/shell_harness.dart';

// The "Mua vàng" and "Bán vàng" items of the menu of S52 (Story 16.2).

const String _code = 'XAU-CHI-0190a7b2-3c4d-7e5f-8a6b-7c8d9e0f1a2b';
const String _goldId = 'acc-gold';

const GoldType _sjc = GoldType(
  code: _code,
  label: 'SJC miếng',
  unit: GoldUnit.chi,
  fxToMain: '8520000',
  visibility: GoldTypeVisibility.shared(),
);

Future<void> _pump(
  WidgetTester tester, {
  HouseholdRole role = HouseholdRole.owner,
  bool privateFund = false,
  Size size = compactSize,
}) async {
  final server = MemoryLedgerServer();
  seedTransferLedger(server);
  final gold = account(
    _goldId,
    name: 'Vàng nhà',
    type: privateFund ? AccountType.fund : AccountType.gold,
    initialBalance: const Money(1000, _code),
    visibility: privateFund
        ? const AccountVisibility.private(testMembershipId)
        : const AccountVisibility.shared(),
  );
  if (privateFund) {
    seedPrivateAccount(server, gold);
  } else {
    seedAccount(server, gold);
  }
  await MemoryGoldTypeRepository(server)
      .createHouseholdType(testHouseholdId, _sjc);
  await pumpShell(
    tester,
    size: size,
    location: '/accounts/$_goldId',
    households: FakeHouseholdRepository.owner(testHousehold(role: role)),
    ledger: MemoryLedgerBackend(server),
    overrides: <Override>[
      goldTypeRepositoryProvider.overrideWithValue(
        MemoryGoldTypeRepository(server),
      ),
    ],
  );
}

Future<void> _openMenu(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('account-detail-menu')));
  await tester.pumpAndSettle();
}

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
  });

  testWidgets('Mua vàng opens the transfer form with the gold account as '
      'the destination', (tester) async {
    await _pump(tester);
    await _openMenu(tester);
    await tester.tap(find.byKey(const ValueKey('account-detail-buy-gold')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(recordTo),
        matching: find.text('Vàng nhà'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Bán vàng opens the transfer form with the gold account as '
      'the source', (tester) async {
    await _pump(tester);
    await _openMenu(tester);
    await tester.tap(find.byKey(const ValueKey('account-detail-sell-gold')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(recordFrom),
        matching: find.text('Vàng nhà'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('a Writer on a shared gold account has Mua and Bán vàng but '
      'no edit and no adjustment', (tester) async {
    await _pump(tester, role: HouseholdRole.editor);
    expect(find.byKey(const ValueKey('account-detail-edit')), findsNothing);
    await _openMenu(tester);
    expect(find.text(vi.goldDetailBuy), findsOneWidget);
    expect(find.text(vi.goldDetailSell), findsOneWidget);
    expect(find.byKey(const ValueKey('account-detail-adjust')), findsNothing);
  });

  testWidgets('a private gold fund offers Mua vàng but no Bán vàng', (
    tester,
  ) async {
    await _pump(tester, role: HouseholdRole.editor, privateFund: true);
    await _openMenu(tester);
    expect(find.text(vi.goldDetailBuy), findsOneWidget);
    expect(find.text(vi.goldDetailSell), findsNothing);
  });

  testWidgets('only a private gold fund has no "Chuyển khoản" on a wide '
      'window', (tester) async {
    const transfer = ValueKey('book-transfer');
    await _pump(tester, size: expandedSize);
    expect(find.byKey(transfer), findsOneWidget);
    await _pump(tester, privateFund: true, size: expandedSize);
    expect(find.byKey(transfer), findsNothing);
    expect(find.byKey(const ValueKey('book-new-transaction')), findsOneWidget);
  });
}
