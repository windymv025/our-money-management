import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/data/memory/memory_plan_entitlements_repository.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/plan/promo_redeem.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/plan/plan_screen.dart';
import 'package:our_money/presentation/plan/redeem_code_sheet.dart';

import '../../support/fake_connectivity_service.dart';
import '../../support/fake_household_repository.dart';
import '../../support/shell_harness.dart';

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
  });

  Future<MemoryPlanEntitlementsRepository> pump(
    WidgetTester tester, {
    bool offline = false,
    double textScale = 1,
    Brightness brightness = Brightness.light,
  }) async {
    final fake = MemoryPlanEntitlementsRepository();
    await pumpShell(
      tester,
      location: AppRoutes.plan,
      textScale: textScale,
      brightness: brightness,
      households: FakeHouseholdRepository.owner(testHousehold()),
      connectivity: offline ? FakeConnectivityService.offline() : null,
      overrides: [
        planSourceEnabledProvider.overrideWithValue(true),
        planEntitlementsRepositoryProvider.overrideWithValue(fake),
      ],
    );
    return fake;
  }

  Future<void> openSheet(WidgetTester tester) async {
    await tester.ensureVisible(find.byKey(planRedeemRowKey));
    await tester.tap(find.byKey(planRedeemRowKey));
    await tester.pumpAndSettle();
  }

  Future<void> redeem(WidgetTester tester, String text) async {
    await tester.enterText(find.byKey(redeemCodeFieldKey), text);
    await tester.pump();
    await tester.tap(find.byKey(redeemCodeButtonKey));
    await tester.pumpAndSettle();
  }

  testWidgets('S55 has the "Nhập mã ưu đãi" row that opens the sheet', (
    tester,
  ) async {
    await pump(tester);

    expect(find.text(vi.planRedeemRow), findsOneWidget);
    await openSheet(tester);

    expect(find.byKey(redeemCodeFieldKey), findsOneWidget);
    expect(find.text(vi.planRedeemSheetTitle), findsNWidgets(2));
  });

  testWidgets('the button is off until there is a code', (tester) async {
    await pump(tester);
    await openSheet(tester);

    expect(
      tester.widget<FilledButton>(find.byKey(redeemCodeButtonKey)).onPressed,
      isNull,
    );
    await tester.enterText(find.byKey(redeemCodeFieldKey), ' - ');
    await tester.pump();
    expect(
      tester.widget<FilledButton>(find.byKey(redeemCodeButtonKey)).onPressed,
      isNull,
    );
  });

  testWidgets('sends the normalized code with this device ID', (tester) async {
    final repository = await pump(tester);
    repository.redeemResult = const Err(RedeemFailure.invalid);
    await openSheet(tester);

    await redeem(tester, 'tet-ab12 cd34-ef56');

    expect(repository.redeemed, hasLength(1));
    expect(repository.redeemed.single.$1, 'TETAB12CD34EF56');
    expect(repository.redeemed.single.$2, isNotEmpty);
    expect(repository.redeemed.single.$3, isNull);
  });

  for (final (failure, text) in [
    (RedeemFailure.invalid, (AppLocalizations l) => l.planRedeemInvalid),
    (RedeemFailure.expired, (AppLocalizations l) => l.planRedeemExpired),
    (RedeemFailure.usedUp, (AppLocalizations l) => l.planRedeemUsedUp),
    (
      RedeemFailure.alreadyRedeemed,
      (AppLocalizations l) => l.planRedeemAlreadyRedeemed,
    ),
    (RedeemFailure.blocked, (AppLocalizations l) => l.planRedeemBlocked),
    (
      RedeemFailure.rateLimited,
      (AppLocalizations l) => l.planRedeemRateLimited,
    ),
    (RedeemFailure.unknown, (AppLocalizations l) => l.planRedeemUnknown),
    (RedeemFailure.networkRequired, (AppLocalizations l) => l.planApplyOffline),
  ]) {
    testWidgets('shows the fixed sentence of $failure', (tester) async {
      final repository = await pump(tester);
      repository.redeemResult = Err(failure);
      await openSheet(tester);

      await redeem(tester, 'TET-0000-0000-0000');

      expect(find.byKey(redeemCodeErrorKey), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(redeemCodeErrorKey)).data,
        text(vi),
      );
      // The sheet stays open for another try.
      expect(find.byKey(redeemCodeFieldKey), findsOneWidget);
    });
  }

  testWidgets('a success names the household that got the Premium', (
    tester,
  ) async {
    final repository = await pump(tester);
    repository.redeemResult = const Ok(
      RedeemOutcome(appliedHouseholdId: testHouseholdId, months: 3),
    );
    await openSheet(tester);

    await redeem(tester, 'TET-0000-0000-0000');

    expect(
      tester.widget<Text>(find.byKey(redeemCodeSuccessKey)).data,
      vi.planRedeemSuccess(3, testHouseholdName),
    );
    await tester.tap(find.byKey(redeemCodeDoneKey));
    await tester.pumpAndSettle();
    expect(find.byKey(redeemCodeFieldKey), findsNothing);
  });

  testWidgets('a success without a household asks to choose one', (
    tester,
  ) async {
    final repository = await pump(tester);
    repository.redeemResult = const Ok(
      RedeemOutcome(appliedHouseholdId: null, months: 12),
    );
    await openSheet(tester);

    await redeem(tester, 'TET-0000-0000-0000');

    expect(
      tester.widget<Text>(find.byKey(redeemCodeSuccessKey)).data,
      vi.planRedeemSuccessChoose(12),
    );
  });

  testWidgets('offline the button says "Cần mạng" and is off', (tester) async {
    final repository = await pump(tester, offline: true);
    await openSheet(tester);
    await tester.enterText(find.byKey(redeemCodeFieldKey), 'TET-0000');
    await tester.pump();

    final button = tester.widget<FilledButton>(find.byKey(redeemCodeButtonKey));
    expect(button.onPressed, isNull);
    expect(
      find.descendant(
        of: find.byKey(redeemCodeButtonKey),
        matching: find.text(vi.planApplyOffline),
      ),
      findsOneWidget,
    );
    expect(repository.redeemed, isEmpty);
  });

  testWidgets('iOS has no "Nhập mã ưu đãi" row', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await pump(tester);

    expect(find.byKey(planRedeemRowKey), findsNothing);
    expect(find.text(vi.planRedeemRow), findsNothing);
  });

  testWidgets('Android has the row', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await pump(tester);

    expect(find.byKey(planRedeemRowKey), findsOneWidget);
  });

  testWidgets('the sheet works at 200% text', (tester) async {
    await pump(tester, textScale: 2);
    await openSheet(tester);

    expect(tester.takeException(), isNull);
    expect(find.byKey(redeemCodeFieldKey), findsOneWidget);
  });

  for (final (name, brightness) in [
    ('', Brightness.light),
    ('_dark', Brightness.dark),
  ]) {
    testWidgets('redeem sheet compact golden$name', (tester) async {
      final repository = await pump(tester, brightness: brightness);
      repository.redeemResult = const Err(RedeemFailure.usedUp);
      await openSheet(tester);
      await redeem(tester, 'TET-AB12-CD34-EF56');

      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile(
          'goldens/${Platform.operatingSystem}/'
          'redeem_code_sheet_compact$name.png',
        ),
      );
    });
  }
}
