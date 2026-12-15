// The gold line of the reconcile strip of S49 (Story 16.5): the guest list
// against the gold income in a gold account, per gold type, and
// "Ghi phần vàng chênh vào sổ".

import 'dart:io';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_gold_type_repository.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/money/currency_code.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/gold/gold_labels.dart';

import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/shell_harness.dart';

const String _path = '/household/events/wedding';
const String _sjcCode = 'XAU-CHI-018f1b6e-7c3a-7d2b-9a4e-0123456789ab';

final AppLocalizations _vi = lookupAppLocalizations(fallbackLocale);

const GoldType _sjc = GoldType(
  code: _sjcCode,
  label: 'SJC miếng',
  unit: GoldUnit.chi,
  fxToMain: '7000000',
  visibility: GoldTypeVisibility.shared(),
);

String _vnd(int minor) => formatMoney(Money(minor, 'VND'), AppLanguage.vi);

String _gold(int minor) =>
    goldQuantityLine(Money(minor, _sjcCode), AppLanguage.vi);

/// A wedding whose guests give [listed] minor units of SJC (in two guests)
/// and [cashGift] in cash; [recorded] of SJC is recorded as income in a gold
/// account; [goldAccounts] gold accounts of the type exist.
MemoryLedgerServer _seeded({
  int listed = 500,
  int recorded = 300,
  int cashGift = 0,
  int goldAccounts = 1,
  bool privateFund = false,
}) {
  final server = MemoryLedgerServer();
  seedAccount(server, account('A', name: 'Ví', type: AccountType.cash));
  seedCategory(
    server,
    category('gift', name: 'Mừng cưới', kind: CategoryKind.income),
  );
  seedEvent(server, event('wedding', name: 'Cưới Hà'));
  for (var i = 0; i < goldAccounts; i++) {
    seedAccount(
      server,
      account(
        'GA$i',
        name: 'Vàng nhà $i',
        type: AccountType.gold,
        initialBalance: const Money(0, _sjcCode),
      ),
    );
  }
  if (privateFund) {
    seedPrivateAccount(
      server,
      account(
        'PF',
        name: 'Quỹ vàng riêng',
        type: AccountType.fund,
        initialBalance: const Money(0, _sjcCode),
        visibility: const AccountVisibility.private(testMembershipId),
      ),
    );
  }
  if (recorded > 0) {
    seedTransaction(
      server,
      income(
        'gold-in',
        amount: Money(recorded, _sjcCode),
        account: owned('GA0'),
        categoryId: 'gift',
        eventId: 'wedding',
        fxToMain: '7000000',
      ),
    );
  }
  seedEventGuest(
    server,
    eventGuest(
      'g1',
      eventId: 'wedding',
      name: 'Khách 1',
      gift: vnd(cashGift),
      giftGold: Money(listed - listed ~/ 2, _sjcCode),
    ),
  );
  seedEventGuest(
    server,
    eventGuest(
      'g2',
      eventId: 'wedding',
      name: 'Khách 2',
      giftGold: Money(listed ~/ 2, _sjcCode),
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
}) async {
  final repository = MemoryGoldTypeRepository(server);
  await repository.createHouseholdType(testHouseholdId, _sjc);
  final router = await pumpShell(
    tester,
    location: _path,
    size: size,
    textScale: textScale,
    households: FakeHouseholdRepository.owner(testHousehold(role: role)),
    ledger: MemoryLedgerBackend(server),
    overrides: <Override>[
      goldTypeRepositoryProvider.overrideWithValue(repository),
    ],
  );
  return router;
}

Finder _key(String key) => find.byKey(ValueKey(key));

Future<void> _show(WidgetTester tester, String key) async {
  await tester.scrollUntilVisible(
    _key(key),
    200,
    scrollable: find.byType(Scrollable).first,
  );
  Scrollable.ensureVisible(tester.element(_key(key)), alignment: 0.5);
  await tester.pumpAndSettle();
}

const String _id = _sjcCode;

void main() {
  testWidgets('shows the gold of the list, what the gold account holds and '
      'the difference, and Thu counts the gold at its stored price', (
    tester,
  ) async {
    await _pump(tester, _seeded());
    await _show(tester, 'event-reconcile-gold-$_id');

    expect(
      find.text(_vi.eventsReconcileGoldHeading('SJC miếng')),
      findsOneWidget,
    );
    expect(
      find.text(_vi.eventsReconcileGoldLine(_gold(500), _gold(300))),
      findsOneWidget,
    );
    expect(
      find.text(_vi.eventsReconcileGoldDifference(_gold(200))),
      findsOneWidget,
    );
    // No cash gift and no cash income: no cash line.
    expect(_key('event-reconcile-line'), findsNothing);
    // 3 chi at 7.000.000 is in Thu.
    expect(find.text('+${_vnd(21000000)}', skipOffstage: false), findsWidgets);
  });

  testWidgets('the gold income never shrinks the cash difference', (
    tester,
  ) async {
    await _pump(tester, _seeded(cashGift: 1000000));
    await _show(tester, 'event-reconcile-line');
    expect(
      find.text(_vi.eventsReconcileLine(_vnd(1000000), _vnd(0))),
      findsOneWidget,
    );
    expect(
      find.text(_vi.eventsReconcileDifference(_vnd(1000000))),
      findsOneWidget,
    );
  });

  testWidgets('"Ghi phần vàng chênh vào sổ" opens S11 income on the gold '
      'account with the quantity, the event and the last category, and '
      'writes nothing', (tester) async {
    final server = _seeded();
    final router = await _pump(tester, server);
    final before = server.paths.length;
    await _show(tester, 'event-reconcile-gold-record-$_id');
    await tester.tap(_key('event-reconcile-gold-record-$_id'));
    await tester.pumpAndSettle();

    final uri = router.state.uri;
    expect(uri.path, '/transaction/new/income');
    expect(uri.queryParameters, {
      'event': 'wedding',
      'eventCategory': 'gift',
      'eventNote': '',
      'eventAmount': '200',
      'eventAccount': 'GA0',
    });
    expect(server.paths.length, before);
  });

  testWidgets('with several accounts of the type, including the own private '
      'gold fund, a sheet asks which', (tester) async {
    final router = await _pump(
      tester,
      _seeded(goldAccounts: 2, privateFund: true),
    );
    await _show(tester, 'event-reconcile-gold-record-$_id');
    await tester.tap(_key('event-reconcile-gold-record-$_id'));
    await tester.pumpAndSettle();

    expect(_key('event-reconcile-gold-sheet'), findsOneWidget);
    expect(find.text('Vàng nhà 0'), findsOneWidget);
    expect(find.text('Vàng nhà 1'), findsOneWidget);
    expect(find.text('Quỹ vàng riêng'), findsOneWidget);
    await tester.tap(_key('event-reconcile-gold-account-PF'));
    await tester.pumpAndSettle();
    expect(router.state.uri.queryParameters['eventAccount'], 'PF');
    expect(router.state.uri.queryParameters['eventAmount'], '200');
  });

  testWidgets('no gold account of the type: the owner may create one, a '
      'recorder is told to ask the owner, a viewer sees neither', (
    tester,
  ) async {
    await _pump(tester, _seeded(goldAccounts: 0, recorded: 0));
    await _show(tester, 'event-reconcile-gold-create-$_id');
    expect(find.text(_vi.eventsReconcileGoldCreate), findsOneWidget);
    expect(_key('event-reconcile-gold-record-$_id'), findsNothing);

    await _pump(
      tester,
      _seeded(goldAccounts: 0, recorded: 0),
      role: HouseholdRole.editor,
    );
    await _show(tester, 'event-reconcile-gold-ask-$_id');
    expect(find.text(_vi.eventsReconcileGoldAsk), findsOneWidget);
    expect(_key('event-reconcile-gold-create-$_id'), findsNothing);

    await _pump(
      tester,
      _seeded(goldAccounts: 0, recorded: 0),
      role: HouseholdRole.viewer,
    );
    await _show(tester, 'event-reconcile-gold-difference-$_id');
    expect(_key('event-reconcile-gold-create-$_id'), findsNothing);
    expect(_key('event-reconcile-gold-ask-$_id'), findsNothing);
    expect(_key('event-reconcile-gold-record-$_id'), findsNothing);
  });

  testWidgets('a book with more gold than the list only says so, and a match '
      'says so', (tester) async {
    await _pump(tester, _seeded(listed: 200));
    await _show(tester, 'event-reconcile-gold-difference-$_id');
    expect(
      find.text(_vi.eventsReconcileGoldBookedMore(_gold(100))),
      findsOneWidget,
    );
    expect(_key('event-reconcile-gold-record-$_id'), findsNothing);

    await _pump(tester, _seeded(listed: 300));
    await _show(tester, 'event-reconcile-gold-difference-$_id');
    expect(find.text(_vi.eventsReconcileGoldMatch), findsOneWidget);
  });

  testWidgets('fits at 200% text and on an expanded window', (tester) async {
    await _pump(tester, _seeded(), textScale: 2);
    await _show(tester, 'event-reconcile-gold-record-$_id');
    expect(tester.takeException(), isNull);
    await _pump(tester, _seeded(), size: expandedSize);
    await _show(tester, 'event-reconcile-gold-record-$_id');
    expect(tester.takeException(), isNull);
  });

  testWidgets('S49 gold reconcile compact light golden', (tester) async {
    await _pump(tester, _seeded());
    await _show(tester, 'event-reconcile-gold-record-$_id');
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/event_gold_reconcile_compact.png',
      ),
    );
  }, skip: !{'linux', 'windows'}.contains(Platform.operatingSystem));
}
