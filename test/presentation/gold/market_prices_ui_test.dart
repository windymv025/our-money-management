import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/firestore/firestore_currency_rates_repository.dart'
    show currenciesCollection;
import 'package:our_money/data/firestore/ledger_writer/gold_type_dto.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart'
    show ledgerZonePath;
import 'package:our_money/data/memory/memory_gold_type_repository.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/data/memory/memory_market_prices_repository.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/money/currency_code.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/money/market_rates.dart';
import 'package:our_money/domain/money/market_snapshot.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/price_strip.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/gold/price_freshness.dart';
import 'package:our_money/presentation/household/price_update_sheet.dart';
import 'package:our_money/presentation/record/record_market_price_chip.dart';
import 'package:our_money/presentation/settings/settings_row.dart';

import '../../support/fake_auth_service.dart';
import '../../support/fake_currency_rates_repository.dart';
import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/shell_harness.dart';
import '../../support/theme_harness.dart';

const Set<String> _goldenPlatforms = {'windows'};

const String _code = 'XAU-CHI-0190a7b2-3c4d-7e5f-8a6b-7c8d9e0f1a2b';
const String _goldId = 'acc-gold';

const GoldType _sjc = GoldType(
  code: _code,
  label: 'SJC miếng',
  unit: GoldUnit.chi,
  fxToMain: '8520000',
  visibility: GoldTypeVisibility.shared(),
  priceKey: 'sjc',
);

DateTime _ago(int hours) => testNow.subtract(Duration(hours: hours));

MarketSnapshot _snapshot({int hours = 1, String buy = '8600000'}) =>
    MarketSnapshot(
      gold: {
        'sjc': MarketGoldPrice(
          priceKey: 'sjc',
          labelVi: 'SJC',
          labelEn: 'SJC',
          buy: buy,
          sell: '8700000',
          source: 'sjc',
          fetchedAt: _ago(hours),
        ),
      },
      fx: {
        'USD': MarketFxRate(
          code: 'USD',
          vndPerUnit: '25400',
          source: 'vcb',
          fetchedAt: _ago(hours),
        ),
      },
      updatedAt: _ago(hours),
    );

class _Env {
  new({
    required this.server,
    required this.rates,
    required this.market,
    required this.overrides,
  });

  final MemoryLedgerServer server;
  final FakeCurrencyRatesRepository rates;
  final MemoryMarketPricesRepository market;
  final List<Override> overrides;
}

Future<_Env> _env({
  MarketSnapshot? snapshot,
  bool autoApply = false,
  bool manualRates = true,
  GoldType gold = _sjc,
}) async {
  final server = MemoryLedgerServer();
  seedAccount(
    server,
    account(
      _goldId,
      name: 'Vàng nhà',
      type: AccountType.gold,
      initialBalance: const Money(1250, _code),
      initialFxToMain: '8520000',
    ),
  );
  await MemoryGoldTypeRepository(server)
      .createHouseholdType(testHouseholdId, gold);
  final rates = FakeCurrencyRatesRepository(
    manualRates ? {'USD': '24000'} : const {},
    _ago(200),
    autoApply,
  )..now = () => testNow;
  final market = MemoryMarketPricesRepository(snapshot ?? _snapshot());
  return _Env(
    server: server,
    rates: rates,
    market: market,
    overrides: <Override>[
      goldTypeRepositoryProvider.overrideWithValue(
        MemoryGoldTypeRepository(server),
      ),
      currencyRatesRepositoryProvider.overrideWithValue(rates),
      marketPricesRepositoryProvider.overrideWithValue(market),
    ],
  );
}

Future<void> _pump(
  WidgetTester tester,
  _Env env, {
  String location = '/accounts',
  HouseholdRole role = HouseholdRole.owner,
  Size size = compactSize,
  double textScale = 1,
}) => pumpShell(
  tester,
  location: location,
  size: size,
  textScale: textScale,
  households: FakeHouseholdRepository.owner(testHousehold(role: role)),
  ledger: MemoryLedgerBackend(env.server),
  overrides: env.overrides,
);

const String _settings = '/household/household-settings';

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
  });

  group('S24 strip', () {
    testWidgets('the owner sees "Có giá mới cho 2 mục" as a live region', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, await _env());
      expect(find.byKey(priceStripKey), findsOneWidget);
      expect(
        find.textContaining(vi.priceStripText(2, '').split('·').first.trim()),
        findsOneWidget,
      );
      expect(find.byKey(priceStripViewKey), findsOneWidget);
      expect(
        tester.getSemantics(find.byKey(priceStripKey)),
        isSemantics(isLiveRegion: true),
      );
      handle.dispose();
    });

    testWidgets('"Để sau" hides it until a newer snapshot', (tester) async {
      final env = await _env();
      await _pump(tester, env);
      await tester.tap(find.byKey(priceStripLaterKey));
      await tester.pumpAndSettle();
      expect(find.byKey(priceStripKey), findsNothing);
      env.market.publish(_snapshot(hours: 0, buy: '8650000'));
      await tester.pumpAndSettle();
      expect(find.byKey(priceStripKey), findsOneWidget);
    });

    for (final role in [HouseholdRole.editor, HouseholdRole.viewer]) {
      testWidgets('${role.name}: no strip', (tester) async {
        await _pump(tester, await _env(), role: role);
        expect(find.byKey(priceStripKey), findsNothing);
      });
    }

    testWidgets('auto-apply on: no strip', (tester) async {
      await _pump(tester, await _env(autoApply: true));
      expect(find.byKey(priceStripKey), findsNothing);
    });

    testWidgets('never fetched: no strip', (tester) async {
      await _pump(tester, await _env(snapshot: const MarketSnapshot()));
      expect(find.byKey(priceStripKey), findsNothing);
    });

    testWidgets('a snapshot over 72 h old: no strip', (tester) async {
      await _pump(tester, await _env(snapshot: _snapshot(hours: 80)));
      expect(find.byKey(priceStripKey), findsNothing);
    });
  });

  group('S53', () {
    Future<_Env> open(WidgetTester tester, {MarketSnapshot? snapshot}) async {
      final env = await _env(snapshot: snapshot);
      await _pump(tester, env);
      await tester.tap(find.byKey(priceStripViewKey));
      await tester.pumpAndSettle();
      return env;
    }

    testWidgets('lists both rows selected; "Áp dụng 2 giá" applies them', (
      tester,
    ) async {
      final env = await open(tester);
      expect(find.byKey(priceUpdateSheetKey), findsOneWidget);
      expect(find.byKey(priceUpdateRowKey('USD')), findsOneWidget);
      expect(find.byKey(priceUpdateRowKey(_code)), findsOneWidget);
      expect(find.text(vi.priceSheetApply(2)), findsOneWidget);

      await tester.tap(find.byKey(priceUpdateApplyKey));
      await tester.pumpAndSettle();

      expect(find.text(vi.priceApplied(2)), findsOneWidget);
      expect(env.rates.applies, hasLength(1));
      expect(env.rates.applies.single['USD']?.rate, '25400');
      expect(env.rates.docs['USD']?.fromMarket, isTrue);
      final type = (await MemoryGoldTypeRepository(
        env.server,
      ).watchHouseholdTypes(testHouseholdId).first).single;
      expect(type.fxToMain, '8600000');
      expect(type.rateSource, RateSource.market);
      // The sheet is gone, the strip too, and the gold value follows:
      // 12,5 chi at 8.600.000.
      expect(find.byKey(priceUpdateSheetKey), findsNothing);
      expect(find.byKey(priceStripKey), findsNothing);
      expect(find.text('≈ 107.500.000 ₫'), findsOneWidget);
    });

    testWidgets('a row taken out is not applied', (tester) async {
      final env = await open(tester);
      await tester.tap(find.byKey(priceUpdateRowKey('USD')));
      await tester.pumpAndSettle();
      expect(find.text(vi.priceSheetApply(1)), findsOneWidget);
      await tester.tap(find.byKey(priceUpdateApplyKey));
      await tester.pumpAndSettle();
      expect(env.rates.applies, isEmpty);
      expect(env.rates.rates['USD'], '24000');
    });

    testWidgets('the owner switches auto-apply on', (tester) async {
      final env = await open(tester);
      await tester.tap(find.byKey(priceUpdateAutoApplyKey));
      await tester.pumpAndSettle();
      expect(env.rates.autoApply, isTrue);
      // Nothing was written to the currencies.
      expect(env.rates.applies, isEmpty);
      expect(env.rates.saves, isEmpty);
    });

    testWidgets('golden: S53, light', (tester) async {
      await open(tester);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile(
          'goldens/${Platform.operatingSystem}/price_update_sheet.png',
        ),
      );
    }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));
  });

  group('S23', () {
    testWidgets('price lines, the update button and the expired sheet', (
      tester,
    ) async {
      final env = await _env(snapshot: _snapshot(hours: 80));
      await pumpShell(
        tester,
        location: _settings,
        households: FakeHouseholdRepository.owner(testHousehold()),
        overrides: env.overrides,
      );
      expect(find.byKey(const ValueKey('price-freshness-USD')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('price-freshness-$_code')),
        findsOneWidget,
      );
      final button = find.byKey(
        const ValueKey('household-settings-prices-update'),
      );
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.textContaining(vi.priceSheetReasonExpired), findsNWidgets(2));
      final apply = tester.widget<TonalButton>(find.byKey(priceUpdateApplyKey));
      expect(apply.onPressed, isNull);
      expect(find.text(vi.priceSheetAutoApplyExpired), findsOneWidget);
    });

    testWidgets('auto-apply on: "Tự áp dụng · giá …" and the market price', (
      tester,
    ) async {
      final env = await _env(autoApply: true);
      await pumpShell(
        tester,
        location: _settings,
        households: FakeHouseholdRepository.owner(testHousehold()),
        overrides: env.overrides,
      );
      final line = tester
          .widget<Wrap>(find.byKey(const ValueKey('price-freshness')).first)
          .children
          .whereType<Text>()
          .first
          .data!;
      expect(line, startsWith('Tự áp dụng · giá '));
      expect(line, contains(priceTimeText(_ago(1))));
      // The value shown is the market price, the stored one is untouched.
      expect(find.textContaining('25400'), findsWidgets);
      expect(env.rates.rates['USD'], '24000');
      expect(env.rates.saves, isEmpty);
      expect(env.rates.applies, isEmpty);
    });

    testWidgets('an editor sees the lines but no update button', (
      tester,
    ) async {
      final env = await _env();
      await pumpShell(
        tester,
        location: _settings,
        households: FakeHouseholdRepository.owner(
          testHousehold(role: HouseholdRole.editor),
        ),
        overrides: env.overrides,
      );
      expect(find.byKey(const ValueKey('price-freshness-USD')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('household-settings-prices-update')),
        findsNothing,
      );
    });
  });

  group('S52 banner', () {
    const location = '/accounts/$_goldId';

    testWidgets('the owner applies the market price from the banner', (
      tester,
    ) async {
      final env = await _env();
      await _pump(tester, env, location: location);
      expect(find.byKey(const ValueKey('price-update-banner')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('price-update-banner-apply')));
      await tester.pumpAndSettle();
      expect(find.text(vi.priceBannerApplied), findsOneWidget);
      expect(find.byKey(const ValueKey('price-update-banner')), findsNothing);
      expect(find.text('≈ 107.500.000 ₫'), findsOneWidget);
    });

    testWidgets('a viewer sees the banner without "Áp dụng"', (tester) async {
      await _pump(
        tester,
        await _env(),
        location: location,
        role: HouseholdRole.viewer,
      );
      expect(find.byKey(const ValueKey('price-update-banner')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('price-update-banner-apply')),
        findsNothing,
      );
    });

    testWidgets('over 72 h old: no banner', (tester) async {
      await _pump(
        tester,
        await _env(snapshot: _snapshot(hours: 80)),
        location: location,
      );
      expect(find.byKey(const ValueKey('price-update-banner')), findsNothing);
    });

    testWidgets('never fetched: no banner and no tag', (tester) async {
      await _pump(
        tester,
        await _env(snapshot: const MarketSnapshot()),
        location: location,
      );
      expect(find.byKey(const ValueKey('price-update-banner')), findsNothing);
      expect(find.byKey(const ValueKey('price-freshness-stale')), findsNothing);
    });

    testWidgets('golden: banner, light', (tester) async {
      await _pump(tester, await _env(), location: location);
      await expectLater(
        find.byKey(const ValueKey('price-update-banner')),
        matchesGoldenFile(
          'goldens/${Platform.operatingSystem}/price_update_banner.png',
        ),
      );
    }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));
  });

  group('PriceFreshnessLine', () {
    Future<void> pumpLine(
      WidgetTester tester,
      PriceFreshness? freshness, {
      double textScale = 1,
      Size size = compactSize,
    }) async {
      setUpTestView(tester, size: size, textScale: textScale);
      await tester.pumpWidget(
        themedApp(
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: PriceFreshnessLine(
                priceText: 'Giá quy đổi: 8.600.000 ₫ / chỉ',
                source: RateSource.market,
                at: _ago(1),
                freshness: freshness,
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('fresh: no tag; stale and expired: the tag', (tester) async {
      await pumpLine(tester, PriceFreshness.fresh);
      expect(find.byKey(const ValueKey('price-freshness-stale')), findsNothing);
      await pumpLine(tester, PriceFreshness.stale);
      expect(find.text(vi.priceStaleTag), findsOneWidget);
      await pumpLine(tester, PriceFreshness.expired);
      expect(find.text(vi.priceStaleTag), findsOneWidget);
      await pumpLine(tester, null);
      expect(find.text(vi.priceStaleTag), findsNothing);
    });

    testWidgets('a screen reader hears the price, the source, the time and '
        'the tag as one sentence', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpLine(tester, PriceFreshness.stale);
      expect(
        find.bySemanticsLabel(
          'Giá quy đổi: 8.600.000 ₫ / chỉ · '
          '${vi.priceLineMarketAt(priceTimeText(_ago(1)))}, '
          '${vi.priceStaleTag}',
        ),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('360 px at 200% text does not overflow', (tester) async {
      await pumpLine(
        tester,
        PriceFreshness.stale,
        textScale: 2,
        size: const Size(360, 640),
      );
      expect(tester.takeException(), isNull);
    });

    for (final freshness in [PriceFreshness.fresh, PriceFreshness.stale]) {
      testWidgets('golden: price-freshness ${freshness.name}', (tester) async {
        await pumpLine(tester, freshness);
        await expectLater(
          find.byKey(const ValueKey('price-freshness')),
          matchesGoldenFile(
            'goldens/${Platform.operatingSystem}/price_freshness_${freshness.name}.png',
          ),
        );
      }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));
    }
  });

  group('RecordMarketPriceChip', () {
    Future<List<String>> pumpChip(
      WidgetTester tester, {
      String? currentRate,
      String currency = 'USD',
      MarketSnapshot? snapshot,
      Size size = compactSize,
      double textScale = 1,
    }) async {
      final env = await _env(snapshot: snapshot);
      final used = <String>[];
      setUpTestView(tester, size: size, textScale: textScale);
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            ...env.overrides,
            authStateProvider.overrideWith((ref) => Stream.value(testUser)),
            currentHouseholdProvider.overrideWith(
              (ref) => Stream.value(testHousehold(role: HouseholdRole.editor)),
            ),
            appClockProvider.overrideWithValue(testClock),
          ],
          child: themedApp(
            home: Scaffold(
              body: RecordMarketPriceChip(
                currency: currency,
                currentRate: currentRate,
                onUse: used.add,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return used;
    }

    testWidgets('shows the market price and sets it for this transaction', (
      tester,
    ) async {
      final used = await pumpChip(tester, currentRate: '24000');
      expect(find.byKey(recordMarketPriceChipKey), findsOneWidget);
      expect(find.text(vi.recordUseMarketPrice('25.400 ₫')), findsOneWidget);
      await tester.tap(find.byKey(recordMarketPriceChipKey));
      expect(used, ['25400']);
    });

    testWidgets('a gold code shows the price per unit', (tester) async {
      await pumpChip(tester, currency: _code, currentRate: '8520000');
      expect(find.text(vi.recordUseMarketPrice('8.600.000 ₫')), findsOneWidget);
    });

    testWidgets('no chip when the rate is the market rate, the snapshot is '
        'over 72 h old or it was never fetched', (tester) async {
      await pumpChip(tester, currentRate: '25400');
      expect(find.byKey(recordMarketPriceChipKey), findsNothing);
      await pumpChip(
        tester,
        currentRate: '24000',
        snapshot: _snapshot(hours: 80),
      );
      expect(find.byKey(recordMarketPriceChipKey), findsNothing);
      await pumpChip(
        tester,
        currentRate: '24000',
        snapshot: const MarketSnapshot(),
      );
      expect(find.byKey(recordMarketPriceChipKey), findsNothing);
    });

    testWidgets('360 px at 200% text does not overflow', (tester) async {
      await pumpChip(
        tester,
        currentRate: '24000',
        size: const Size(360, 640),
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('S53 auto-apply switch', () {
    Future<_Env> openFromS23(
      WidgetTester tester, {
      required MarketSnapshot snapshot,
      required bool autoApply,
    }) async {
      final env = await _env(snapshot: snapshot, autoApply: autoApply);
      await pumpShell(
        tester,
        location: _settings,
        households: FakeHouseholdRepository.owner(testHousehold()),
        overrides: env.overrides,
      );
      final button = find.byKey(
        const ValueKey('household-settings-prices-update'),
      );
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
      return env;
    }

    SettingsRow row(WidgetTester tester) =>
        tester.widget<SettingsRow>(find.byKey(priceUpdateAutoApplyKey));

    testWidgets('stored on and the snapshot expired: it shows on and can '
        'be turned off', (tester) async {
      final env = await openFromS23(
        tester,
        snapshot: _snapshot(hours: 80),
        autoApply: true,
      );
      expect(row(tester).switchValue, isTrue);
      expect(row(tester).onSwitchChanged, isNotNull);
      await tester.tap(find.byKey(priceUpdateAutoApplyKey));
      await tester.pumpAndSettle();
      expect(env.rates.autoApply, isFalse);
    });

    testWidgets('never fetched: it cannot be turned on', (tester) async {
      final env = await openFromS23(
        tester,
        snapshot: const MarketSnapshot(),
        autoApply: false,
      );
      expect(row(tester).switchValue, isFalse);
      expect(row(tester).onSwitchChanged, isNull);
      await tester.tap(find.byKey(priceUpdateAutoApplyKey));
      await tester.pumpAndSettle();
      expect(env.rates.autoApply, isFalse);
    });

    testWidgets('expired and off: it cannot be turned on', (tester) async {
      final env = await openFromS23(
        tester,
        snapshot: _snapshot(hours: 80),
        autoApply: false,
      );
      expect(row(tester).onSwitchChanged, isNull);
      expect(env.rates.autoApply, isFalse);
    });
  });

  group('S52 stale tag', () {
    final marketGold = _sjc.copyWith(
      rateSource: RateSource.market,
      rateSourceAt: _ago(30),
    );
    const location = '/accounts/$_goldId';

    testWidgets('a market-sourced price with a 25 h old snapshot shows the '
        'tag', (tester) async {
      final env = await _env(snapshot: _snapshot(hours: 25), gold: marketGold);
      await _pump(tester, env, location: location);
      expect(find.byKey(const ValueKey('price-freshness-stale')), findsOne);
      expect(find.text(vi.priceStaleTag), findsOneWidget);
    });

    testWidgets('at 23 h there is no tag', (tester) async {
      final env = await _env(snapshot: _snapshot(hours: 23), gold: marketGold);
      await _pump(tester, env, location: location);
      expect(find.byKey(const ValueKey('price-freshness-stale')), findsNothing);
    });

    testWidgets('S23: an auto-applied price at 25 h shows the tag', (
      tester,
    ) async {
      final env = await _env(snapshot: _snapshot(hours: 25), autoApply: true);
      await pumpShell(
        tester,
        location: _settings,
        households: FakeHouseholdRepository.owner(testHousehold()),
        overrides: env.overrides,
      );
      expect(find.text(vi.priceStaleTag), findsWidgets);
    });
  });

  group('S52 private gold fund', () {
    const privateCode = 'XAU-GRAM-0190a7b2-3c4d-7e5f-8a6b-7c8d9e0f1a2c';
    const privateType = GoldType(
      code: privateCode,
      label: 'Riêng',
      unit: GoldUnit.gram,
      fxToMain: '2000000',
      visibility: GoldTypeVisibility.private(testMembershipId),
      priceKey: 'sjc',
    );
    final typePath =
        '${ledgerZonePath(testHouseholdId, testMembershipId)}/'
        '$currenciesCollection/$privateCode';

    testWidgets('its owner applies a newer price through the writer, never '
        'through the household', (tester) async {
      final env = await _env();
      env.server.serverWrite(
        typePath,
        goldTypeCreateMap(privateType, serverUpdatedAt: DateTime.now()),
      );
      seedPrivateAccount(
        env.server,
        account(
          'fund-mine',
          name: 'Vàng riêng',
          type: AccountType.fund,
          initialBalance: const Money(300, privateCode),
          visibility: const AccountVisibility.private(testMembershipId),
        ),
      );
      await _pump(tester, env, location: '/accounts/fund-mine');
      expect(find.byKey(const ValueKey('price-update-banner')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('price-update-banner-apply')));
      await tester.pumpAndSettle();

      expect(find.text(vi.priceBannerApplied), findsOneWidget);
      final stored = env.server.document(typePath)!;
      expect(stored['fx_to_main'], '2293333.3333333333');
      expect(stored['rate_source'], 'market');
      // Nothing went through the household.
      expect(env.rates.applies, isEmpty);
      expect(env.rates.saves, isEmpty);
      final household = await MemoryGoldTypeRepository(env.server)
          .watchHouseholdTypes(testHouseholdId)
          .first;
      expect(household.single.fxToMain, '8520000');
      expect(household.single.rateSource, RateSource.manual);
    });
  });
}
