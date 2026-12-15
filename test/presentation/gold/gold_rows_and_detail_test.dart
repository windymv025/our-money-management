import 'dart:io';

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
import '../../support/fake_members_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/shell_harness.dart';

const Set<String> _goldenPlatforms = {'linux', 'windows'};

const String _code = 'XAU-CHI-0190a7b2-3c4d-7e5f-8a6b-7c8d9e0f1a2b';
const String _privateCode = 'XAU-GRAM-0190a7b2-3c4d-7e5f-8a6b-7c8d9e0f1a2c';

const GoldType _sjc = GoldType(
  code: _code,
  label: 'SJC miếng',
  unit: GoldUnit.chi,
  fxToMain: '8520000',
  visibility: GoldTypeVisibility.shared(),
);

const String _goldId = 'acc-gold';

MemoryLedgerServer _server({int quantity = 1250}) {
  final server = MemoryLedgerServer();
  seedAccount(
    server,
    account(
      _goldId,
      name: 'Vàng nhà',
      type: AccountType.gold,
      initialBalance: Money(quantity, _code),
      initialFxToMain: '8520000',
    ),
  );
  return server;
}

Future<void> _seedType(MemoryLedgerServer server) async {
  await MemoryGoldTypeRepository(server)
      .createHouseholdType(testHouseholdId, _sjc);
}

Future<void> _pump(
  WidgetTester tester,
  MemoryLedgerServer server, {
  String location = '/accounts',
  HouseholdRole role = HouseholdRole.owner,
  Size size = compactSize,
  double textScale = 1,
  Brightness brightness = Brightness.light,
  Locale locale = fallbackLocale,
}) => pumpShell(
  tester,
  location: location,
  size: size,
  textScale: textScale,
  brightness: brightness,
  locale: locale,
  households: FakeHouseholdRepository.owner(testHousehold(role: role)),
  ledger: MemoryLedgerBackend(server),
  overrides: <Override>[
    goldTypeRepositoryProvider.overrideWithValue(
      MemoryGoldTypeRepository(server),
    ),
  ],
);

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
  });

  group('gold-account-row on S24', () {
    testWidgets('shows the name, the gold type, the quantity with its unit '
        'and the value; screen readers hear all of it', (tester) async {
      final server = _server();
      await _seedType(server);
      final handle = tester.ensureSemantics();
      await _pump(tester, server);

      expect(find.text('Vàng nhà'), findsOneWidget);
      expect(find.text('SJC miếng'), findsOneWidget);
      expect(find.text('12,50 chỉ'), findsOneWidget);
      // 12,5 chi at 8.520.000 per chi.
      expect(find.text('≈ 106.500.000 ₫'), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          RegExp('Vàng nhà, SJC miếng, 12,50 chỉ, khoảng 106.500.000 đồng'),
        ),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('the group total adds the value of the gold', (tester) async {
      final server = _server();
      await _seedType(server);
      await _pump(tester, server);
      expect(find.text('106.500.000 ₫'), findsWidgets);
    });

    testWidgets('a gold type without a price: the quantity shows alone', (
      tester,
    ) async {
      final server = _server();
      await _pump(tester, server);
      expect(find.text('12,50 chỉ'), findsOneWidget);
      expect(find.textContaining('≈'), findsNothing);
    });

    testWidgets('golden: S24 with a gold row, light', (tester) async {
      final server = _server();
      await _seedType(server);
      await _pump(tester, server);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile(
          'goldens/${Platform.operatingSystem}/gold_account_row_light.png',
        ),
      );
    }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));

    testWidgets('golden: S24 with a gold row, dark', (tester) async {
      final server = _server();
      await _seedType(server);
      await _pump(tester, server, brightness: Brightness.dark);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile(
          'goldens/${Platform.operatingSystem}/gold_account_row_dark.png',
        ),
      );
    }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));

    testWidgets('golden: S24 with a gold row, 200% text at 360 px, no '
        'overflow', (tester) async {
      final server = _server();
      await _seedType(server);
      await _pump(tester, server, textScale: 2);
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile(
          'goldens/${Platform.operatingSystem}/gold_account_row_200.png',
        ),
      );
    }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));
  });

  group('S52 head', () {
    const location = '/accounts/$_goldId';

    testWidgets('quantity, value, the other units, the price and the menu '
        '(Sửa, Điều chỉnh số dư, Mua vàng, Bán vàng)', (tester) async {
      final server = _server();
      await _seedType(server);
      await _pump(tester, server, location: location);

      expect(
        find.descendant(
          of: find.byKey(const ValueKey('gold-detail-quantity')),
          matching: find.text('12,50 chỉ'),
        ),
        findsOneWidget,
      );
      expect(find.text('≈ 106.500.000 ₫'), findsOneWidget);
      // 12,5 chi = 1,25 luong = 46,88 g.
      expect(
        find.text(vi.goldDetailUnits('1,25 lượng', '46,88 g')),
        findsOneWidget,
      );
      final price = tester
          .widget<Text>(find.byKey(const ValueKey('gold-price-freshness')))
          .data!;
      expect(price, contains('8.520.000'));
      expect(price, contains(vi.goldDetailPriceManual));
      expect(find.byKey(const ValueKey('account-detail-edit')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('account-detail-menu')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('account-detail-adjust')),
        findsOneWidget,
      );
      expect(find.text(vi.goldDetailBuy), findsOneWidget);
      expect(find.text(vi.goldDetailSell), findsOneWidget);
    });

    testWidgets('a viewer has no menu and no edit', (tester) async {
      final server = _server();
      await _seedType(server);
      await _pump(
        tester,
        server,
        location: location,
        role: HouseholdRole.viewer,
      );
      expect(find.byKey(const ValueKey('account-detail-menu')), findsNothing);
      expect(find.byKey(const ValueKey('account-detail-edit')), findsNothing);
    });

    testWidgets('no price: the quantity shows with a note', (tester) async {
      final server = _server();
      await _pump(tester, server, location: location);
      expect(find.text(vi.goldDetailUnpriced), findsOneWidget);
      expect(find.byKey(const ValueKey('gold-price-freshness')), findsNothing);
    });

    testWidgets('golden: the head, light', (tester) async {
      final server = _server();
      await _seedType(server);
      await _pump(tester, server, location: location);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile(
          'goldens/${Platform.operatingSystem}/gold_detail_head_light.png',
        ),
      );
    }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));

    testWidgets('golden: the head, dark', (tester) async {
      final server = _server();
      await _seedType(server);
      await _pump(
        tester,
        server,
        location: location,
        brightness: Brightness.dark,
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile(
          'goldens/${Platform.operatingSystem}/gold_detail_head_dark.png',
        ),
      );
    }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));

    testWidgets('golden: the head, 200% text at 360 px', (tester) async {
      final server = _server();
      await _seedType(server);
      await _pump(tester, server, location: location, textScale: 2);
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile(
          'goldens/${Platform.operatingSystem}/gold_detail_head_200.png',
        ),
      );
    }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));
  });

  group('private gold fund (Story 16.2)', () {
    Account fundOf(String id, String name, String code, int quantity) =>
        account(
          id,
          name: name,
          type: AccountType.fund,
          initialBalance: Money(quantity, code),
          visibility: AccountVisibility.private(
            id == 'fund-lan' ? lanMembershipId : testMembershipId,
          ),
        );

    testWidgets('the holder sees the row with the badge and the value; the '
        'owner sees nothing of the fund of Lan', (tester) async {
      final server = MemoryLedgerServer();
      await _seedType(server);
      // The owner's own fund in the Household type, and Lan's in a private
      // type the owner cannot read.
      seedPrivateAccount(
        server,
        fundOf('fund-mine', 'Vàng của Minh', _code, 300),
      );
      seedPrivateAccount(
        server,
        fundOf('fund-lan', 'Vàng của Lan', _privateCode, 500),
        membershipId: lanMembershipId,
      );
      await _pump(tester, server, location: '/accounts/funds');

      expect(find.text('Vàng của Minh'), findsOneWidget);
      expect(find.text('3,00 chỉ'), findsOneWidget);
      expect(find.text('≈ 25.560.000 ₫'), findsOneWidget);
      expect(find.text(vi.privateFundBadge), findsWidgets);
      expect(find.text('Vàng của Lan'), findsNothing);
      expect(find.textContaining('5,00'), findsNothing);
    });
  });
}
