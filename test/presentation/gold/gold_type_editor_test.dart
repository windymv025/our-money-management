import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/data/memory/memory_gold_type_repository.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/data/memory/memory_market_prices_repository.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/money/currency_code.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/money/market_snapshot.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/write_access_gate.dart';

import '../../support/fake_household_repository.dart';
import '../../support/shell_harness.dart';

const String _code = 'XAU-CHI-0190a7b2-3c4d-7e5f-8a6b-7c8d9e0f1a2b';

const GoldType _sjc = GoldType(
  code: _code,
  label: 'SJC miếng',
  unit: GoldUnit.chi,
  fxToMain: '8520000',
  visibility: GoldTypeVisibility.shared(),
);

List<Map<String, Object?>> _currencyDocs(
  MemoryLedgerServer server,
  String prefix,
) => [
  for (final path in server.paths)
    if (path.startsWith(prefix) && path.contains('/currencies/XAU-'))
      server.document(path)!,
];

Future<void> _pump(
  WidgetTester tester,
  MemoryLedgerServer server, {
  required String location,
  HouseholdRole role = HouseholdRole.owner,
  Size size = compactSize,
  double textScale = 1,
  Locale locale = fallbackLocale,
  MarketSnapshot market = const MarketSnapshot(),
}) => pumpShell(
  tester,
  location: location,
  size: size,
  textScale: textScale,
  locale: locale,
  households: FakeHouseholdRepository.owner(testHousehold(role: role)),
  ledger: MemoryLedgerBackend(server),
  overrides: <Override>[
    goldTypeRepositoryProvider.overrideWithValue(
      MemoryGoldTypeRepository(server, isOwner: role == HouseholdRole.owner),
    ),
    marketPricesRepositoryProvider.overrideWithValue(
      MemoryMarketPricesRepository(market),
    ),
  ],
);

void main() {
  late AppLocalizations vi;
  late AppLocalizations en;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });

  late MemoryLedgerServer server;
  const householdPrefix = 'households/$testHouseholdId/currencies/';

  setUp(() => server = MemoryLedgerServer());

  testWidgets('the owner creates a gold type: name, unit Lượng, price', (
    tester,
  ) async {
    await _pump(tester, server, location: AppRoutes.newGoldType);
    expect(find.text(vi.goldTypeCreateTitle), findsOneWidget);
    expect(find.byKey(const ValueKey('gold-type-unit-locked')), findsNothing);
    expect(find.byKey(const ValueKey('gold-type-private-note')), findsNothing);

    await tester.enterText(
      find.byKey(const ValueKey('gold-type-name')),
      'SJC miếng',
    );
    await tester.tap(find.byKey(const ValueKey('gold-type-unit-luong')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('gold-type-price')),
      '85200000',
    );
    await tester.tap(find.byKey(const ValueKey('gold-type-save')));
    await tester.pumpAndSettle();

    final doc = _currencyDocs(server, householdPrefix).single;
    expect(doc['kind'], 'gold');
    expect(doc['label'], 'SJC miếng');
    expect(doc['unit'], 'luong');
    expect(doc['fx_to_main'], '85200000');
    expect(doc['rate_source'], 'manual');
  });

  testWidgets('a name and a price are needed; nothing is written', (
    tester,
  ) async {
    await _pump(tester, server, location: AppRoutes.newGoldType);
    await tester.enterText(find.byKey(const ValueKey('gold-type-price')), '0');
    await tester.tap(find.byKey(const ValueKey('gold-type-save')));
    await tester.pumpAndSettle();
    expect(find.text(vi.goldTypeNameEmpty), findsOneWidget);
    expect(find.text(vi.goldTypePriceInvalid), findsOneWidget);
    expect(_currencyDocs(server, householdPrefix), isEmpty);
  });

  testWidgets('editing: the unit is locked with its note; the label and '
      'price change, the unit stays', (tester) async {
    await MemoryGoldTypeRepository(server)
        .createHouseholdType(testHouseholdId, _sjc);
    await _pump(tester, server, location: AppRoutes.editGoldType(_code));
    expect(find.text(vi.goldTypeEditTitle), findsOneWidget);
    expect(find.text(vi.goldTypeUnitLocked), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('gold-type-unit-gram')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('gold-type-name')),
      'SJC 9999',
    );
    await tester.enterText(
      find.byKey(const ValueKey('gold-type-price')),
      '8,6',
    );
    await tester.tap(find.byKey(const ValueKey('gold-type-save')));
    await tester.pumpAndSettle();

    final doc = _currencyDocs(server, householdPrefix).single;
    expect(doc['label'], 'SJC 9999');
    expect(doc['unit'], 'chi');
    expect(doc['fx_to_main'], '8.6');
    expect(doc['rate_source'], 'manual');
  });

  testWidgets('a Writer cannot save a Household gold type: the band shows '
      'and "Lưu" is off', (tester) async {
    await _pump(
      tester,
      server,
      location: AppRoutes.newGoldType,
      role: HouseholdRole.editor,
    );
    expect(find.byType(WriteAccessLostBand), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('gold-type-save')))
          .onPressed,
      isNull,
    );
  });

  testWidgets('a Writer creates a private gold type in their own zone, with '
      'the note that only they see it', (tester) async {
    await _pump(
      tester,
      server,
      location: AppRoutes.newGoldTypeLocation(private: true),
      role: HouseholdRole.editor,
    );
    expect(find.text(vi.goldTypePrivateCreateTitle), findsOneWidget);
    expect(find.text(vi.goldTypePrivateNote), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('gold-type-name')),
      'Nhẫn cưới',
    );
    await tester.tap(find.byKey(const ValueKey('gold-type-unit-gram')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('gold-type-price')),
      '2000000',
    );
    await tester.tap(find.byKey(const ValueKey('gold-type-save')));
    await tester.pumpAndSettle();

    expect(_currencyDocs(server, householdPrefix), isEmpty);
    final privateDocs = _currencyDocs(
      server,
      'households/$testHouseholdId/private/',
    );
    expect(privateDocs.single['label'], 'Nhẫn cưới');
    expect(privateDocs.single['unit'], 'gram');
  });

  testWidgets('English text and 200% at 360 px do not overflow', (
    tester,
  ) async {
    await _pump(
      tester,
      server,
      location: AppRoutes.newGoldTypeLocation(private: true),
      role: HouseholdRole.editor,
      textScale: 2,
      locale: const Locale('en'),
    );
    expect(find.text(en.goldTypePrivateCreateTitle), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('S23 "Tiền tệ và vàng"', () {
    const settings = '/household/household-settings';

    testWidgets('lists the Household gold types with their price; the owner '
        'has the add button and a tap opens S54', (tester) async {
      await MemoryGoldTypeRepository(server)
          .createHouseholdType(testHouseholdId, _sjc);
      await _pump(tester, server, location: settings);
      final row = find.byKey(
        const ValueKey('household-settings-gold-row-$_code'),
      );
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      expect(find.text('SJC miếng'), findsOneWidget);
      expect(
        find.text(vi.householdSettingsGoldTypeValue('8.520.000 ₫', 'chỉ')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('household-settings-gold-add')),
        findsOneWidget,
      );
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(find.text(vi.goldTypeEditTitle), findsOneWidget);
    });

    testWidgets('a Writer sees the gold types but no add button', (
      tester,
    ) async {
      await MemoryGoldTypeRepository(server)
          .createHouseholdType(testHouseholdId, _sjc);
      await _pump(
        tester,
        server,
        location: settings,
        role: HouseholdRole.editor,
      );
      expect(find.text('SJC miếng'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('household-settings-gold-add')),
        findsNothing,
      );
    });
  });

  group('the price source', () {
    MarketSnapshot market({int hours = 1}) => MarketSnapshot(
      gold: {
        'pnj_ring_9999': MarketGoldPrice(
          priceKey: 'pnj_ring_9999',
          labelVi: 'Nhẫn trơn PNJ 999,9',
          labelEn: 'PNJ plain ring 999.9',
          buy: '12500000',
          sell: '12950000',
          source: 'pnj',
          fetchedAt: testNow.subtract(Duration(hours: hours)),
        ),
      },
      updatedAt: testNow.subtract(Duration(hours: hours)),
    );
    const source = ValueKey('gold-type-source');
    const price = ValueKey('gold-type-price');

    Future<void> pick(WidgetTester tester, String name) async {
      await tester.ensureVisible(find.byKey(source));
      await tester.tap(find.byKey(source));
      await tester.pumpAndSettle();
      await tester.tap(find.text(name).last);
      await tester.pumpAndSettle();
    }

    String priceText(WidgetTester tester) =>
        tester.widget<TextFormField>(find.byKey(price)).controller!.text;

    Future<void> save(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey('gold-type-save')));
      await tester.pumpAndSettle();
    }

    testWidgets('a product fills in the name and its price in the unit, and '
        'is saved as a market price', (tester) async {
      await _pump(
        tester,
        server,
        location: AppRoutes.newGoldType,
        market: market(),
      );
      await pick(tester, 'Nhẫn trơn PNJ 999,9');
      expect(priceText(tester), '12500000');
      expect(
        find.byKey(const ValueKey('gold-type-price-freshness')),
        findsOneWidget,
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('gold-type-unit-luong')),
      );
      await tester.tap(find.byKey(const ValueKey('gold-type-unit-luong')));
      await tester.pumpAndSettle();
      expect(priceText(tester), '125000000');
      await save(tester);

      final doc = _currencyDocs(server, householdPrefix).single;
      expect(doc['label'], 'Nhẫn trơn PNJ 999,9');
      expect(doc['price_key'], 'pnj_ring_9999');
      expect(doc['fx_to_main'], '125000000');
      expect(doc['rate_source'], 'market');
      expect(doc['rate_source_at'], isNotNull);
    });

    testWidgets('a typed price is manual, stays when the unit changes, and '
        'the type still follows the product', (tester) async {
      await _pump(
        tester,
        server,
        location: AppRoutes.newGoldType,
        market: market(),
      );
      await pick(tester, 'Nhẫn trơn PNJ 999,9');
      await tester.enterText(find.byKey(price), '12000000');
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('gold-type-unit-gram')),
      );
      await tester.tap(find.byKey(const ValueKey('gold-type-unit-gram')));
      await tester.pumpAndSettle();
      expect(priceText(tester), '12000000');
      await save(tester);
      final doc = _currencyDocs(server, householdPrefix).single;
      expect(doc['price_key'], 'pnj_ring_9999');
      expect(doc['rate_source'], 'manual');
      expect(doc['rate_source_at'], isNull);
    });

    testWidgets('a filled price does not stay for another unit once the type '
        'follows nothing', (tester) async {
      await _pump(
        tester,
        server,
        location: AppRoutes.newGoldType,
        market: market(),
      );
      await pick(tester, 'Nhẫn trơn PNJ 999,9');
      await pick(tester, vi.goldTypePriceSourceManual);
      expect(priceText(tester), '12500000');
      await tester.ensureVisible(
        find.byKey(const ValueKey('gold-type-unit-luong')),
      );
      await tester.tap(find.byKey(const ValueKey('gold-type-unit-luong')));
      await tester.pumpAndSettle();
      expect(priceText(tester), isEmpty);
    });

    testWidgets('a product with an old price clears the price of the one '
        'before', (tester) async {
      final fresh = market();
      await _pump(
        tester,
        server,
        location: AppRoutes.newGoldType,
        market: MarketSnapshot(
          gold: {
            ...fresh.gold,
            'old': MarketGoldPrice(
              priceKey: 'old',
              labelVi: 'Vàng giá cũ',
              labelEn: 'Old price gold',
              buy: '8600000',
              sell: '8700000',
              source: 'pnj',
              fetchedAt: testNow.subtract(const Duration(hours: 73)),
            ),
          },
          updatedAt: fresh.updatedAt,
        ),
      );
      await pick(tester, 'Nhẫn trơn PNJ 999,9');
      await pick(tester, 'Vàng giá cũ');
      expect(priceText(tester), isEmpty);
    });

    testWidgets('a stored type gets a source, then goes back to manual', (
      tester,
    ) async {
      await MemoryGoldTypeRepository(server)
          .createHouseholdType(testHouseholdId, _sjc);
      await _pump(
        tester,
        server,
        location: AppRoutes.editGoldType(_code),
        market: market(),
      );
      await pick(tester, 'Nhẫn trơn PNJ 999,9');
      await save(tester);
      var doc = _currencyDocs(server, householdPrefix).single;
      expect(doc['label'], 'SJC miếng');
      expect(doc['price_key'], 'pnj_ring_9999');
      expect(doc['fx_to_main'], '12500000');

      await _pump(
        tester,
        server,
        location: AppRoutes.editGoldType(_code),
        market: market(),
      );
      await pick(tester, vi.goldTypePriceSourceManual);
      await save(tester);
      doc = _currencyDocs(server, householdPrefix).single;
      expect(doc['price_key'], isNull);
      expect(doc['fx_to_main'], '12500000');
    });

    testWidgets('a private type is saved with its source in the own zone', (
      tester,
    ) async {
      await _pump(
        tester,
        server,
        location: AppRoutes.newGoldTypeLocation(private: true),
        market: market(),
      );
      await pick(tester, 'Nhẫn trơn PNJ 999,9');
      await save(tester);
      expect(_currencyDocs(server, householdPrefix), isEmpty);
      final doc = _currencyDocs(
        server,
        'households/$testHouseholdId/private/',
      ).single;
      expect(doc['price_key'], 'pnj_ring_9999');
      expect(doc['rate_source'], 'market');
    });

    testWidgets('a price older than 72 hours fills nothing in', (tester) async {
      await _pump(
        tester,
        server,
        location: AppRoutes.newGoldType,
        market: market(hours: 73),
      );
      await pick(tester, 'Nhẫn trơn PNJ 999,9');
      expect(priceText(tester), isEmpty);
    });
  });
}
