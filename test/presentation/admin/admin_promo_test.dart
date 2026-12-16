import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/flavor.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/admin/admin_failure.dart';
import 'package:our_money/domain/admin/admin_promo.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/import_export/csv_encoder.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/admin/admin_promo_page.dart';
import 'package:our_money/presentation/admin/admin_reason_dialog.dart';
import 'package:our_money/presentation/common/tonal_button.dart';

import '../../support/fake_admin_api.dart';
import '../../support/fake_file_sharer.dart';
import '../../support/shell_harness.dart';

const List<String> _codes = ['TET-AAAA-BBBB-CCCC', 'TET-DDDD-EEEE-FFFF'];

AdminPromoList _list() => AdminPromoList(
  batches: [
    AdminPromoBatch(
      id: 'batch-1',
      prefix: 'TET',
      codeCount: 2,
      months: 3,
      redeemBy: '2027-01-31',
      maxUses: 1,
      redeemed: 1,
      createdAt: DateTime.utc(2026, 12, 16),
    ),
    AdminPromoBatch(
      id: 'batch-2',
      prefix: 'XMAS',
      codeCount: 5,
      months: 1,
      redeemBy: '2026-12-31',
      maxUses: 2,
      redeemed: 0,
      createdAt: DateTime.utc(2026, 12),
      disabledAt: DateTime.utc(2026, 12, 5),
    ),
  ],
  redemptions: [
    AdminPromoRedemption(
      email: 'lan@example.com',
      redeemedAt: DateTime.utc(2026, 12, 17),
    ),
  ],
);

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
  });

  Future<(FakeAdminApi, FakeFileSharer)> pump(
    WidgetTester tester, {
    FakeAdminApi? api,
    Size size = compactSize,
    double textScale = 1,
    Brightness brightness = Brightness.light,
  }) async {
    final fake =
        api ??
        FakeAdminApi(
          promoList: Ok(_list()),
          createBatchResult: const Ok(
            AdminCreatedBatch(batchId: 'new-batch-id', codes: _codes),
          ),
        );
    final sharer = FakeFileSharer();
    await pumpShell(
      tester,
      location: '/admin/promo',
      size: size,
      textScale: textScale,
      brightness: brightness,
      fileSharer: sharer,
      overrides: [
        adminApiProvider.overrideWithValue(fake),
        adminEnabledProvider.overrideWithValue(true),
        flavorProvider.overrideWithValue(Flavor.dev),
      ],
    );
    return (fake, sharer);
  }

  Future<void> fillForm(
    WidgetTester tester, {
    String prefix = 'tet',
    String count = '2',
    String maxUses = '1',
  }) async {
    await tester.enterText(find.byKey(adminPromoPrefixKey), prefix);
    await tester.enterText(find.byKey(adminPromoCountKey), count);
    await tester.enterText(find.byKey(adminPromoMaxUsesKey), maxUses);
    await tester.enterText(find.byKey(adminPromoRedeemByKey), '2027-01-31');
    await tester.pump();
  }

  Future<void> tapKey(WidgetTester tester, Key key) async {
    await tester.ensureVisible(find.byKey(key));
    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
  }

  Future<void> confirmReason(WidgetTester tester, String reason) async {
    await tester.enterText(find.byKey(adminReasonFieldKey), reason);
    await tester.pump();
    await tester.tap(find.byKey(adminReasonConfirmKey));
    await tester.pumpAndSettle();
  }

  testWidgets('lists the batches with their redemption counts', (tester) async {
    final (api, _) = await pump(tester);

    expect(find.byKey(adminPromoPageKey), findsOneWidget);
    expect(api.promoListCalls, [null]);
    await tester.ensureVisible(find.byKey(adminPromoBatchRowKey('batch-1')));
    expect(find.byKey(adminPromoBatchRowKey('batch-1')), findsOneWidget);
    expect(find.byKey(adminPromoBatchRowKey('batch-2')), findsOneWidget);
    expect(find.textContaining('Đã đổi 1/2'), findsOneWidget);
    expect(find.textContaining(vi.adminPromoBatchDisabled), findsOneWidget);
  });

  testWidgets('shows the empty state without batches', (tester) async {
    await pump(tester, api: FakeAdminApi());

    expect(find.byKey(adminPromoEmptyKey), findsOneWidget);
  });

  testWidgets('shows a failure with a retry', (tester) async {
    await pump(
      tester,
      api: FakeAdminApi(promoList: const Err(AdminFailure.unknown)),
    );

    expect(find.byKey(adminPromoFailedKey), findsOneWidget);
  });

  testWidgets('an invalid form calls nothing', (tester) async {
    final (api, _) = await pump(tester);

    await fillForm(tester, prefix: 'T');
    await tapKey(tester, adminPromoCreateKey);

    expect(find.byKey(adminPromoFormInvalidKey), findsOneWidget);
    expect(find.byKey(adminReasonFieldKey), findsNothing);
    expect(api.createdBatches, isEmpty);
  });

  testWidgets('creates a batch with a reason and shows the codes once', (
    tester,
  ) async {
    final (api, sharer) = await pump(tester);

    await fillForm(tester);
    await tapKey(tester, adminPromoCreateKey);
    expect(find.byKey(adminReasonFieldKey), findsOneWidget);
    // Confirming stays off until there is a reason.
    expect(
      tester.widget<FilledButton>(find.byKey(adminReasonConfirmKey)).onPressed,
      isNull,
    );
    await confirmReason(tester, 'Tet campaign');

    final input = api.createdBatches.single;
    expect(input.prefix, 'TET');
    expect(input.count, 2);
    expect(input.duration, AdminPromoMonths.month3);
    expect(input.redeemBy, '2027-01-31');
    expect(input.maxUses, 1);
    expect(api.actionCalls.single.args['reason'], 'Tet campaign');

    await tester.ensureVisible(find.byKey(adminPromoCodesPanelKey));
    expect(find.byKey(adminPromoShownOnceKey), findsOneWidget);
    expect(find.text(vi.adminPromoShownOnce), findsOneWidget);
    expect(find.text(_codes.first), findsOneWidget);
    // The list is read again for the new batch.
    expect(api.promoListCalls.length, 2);

    await tapKey(tester, adminPromoCsvKey);
    final file = sharer.lastFiles.single;
    expect(file.mimeType, csvMimeType);
    expect(file.name, 'ourmoney-promo-TET-new-batc.csv');
    final text = utf8.decode(file.bytes.sublist(utf8Bom.length));
    expect(text, 'code\r\n${_codes.join('\r\n')}\r\n');
  });

  testWidgets('the codes are gone after leaving the page', (tester) async {
    final (api, _) = await pump(tester);
    await fillForm(tester);
    await tapKey(tester, adminPromoCreateKey);
    await confirmReason(tester, 'r');
    expect(find.byKey(adminPromoCodesPanelKey), findsOneWidget);

    // Open the page again: a new state has no codes.
    await pumpShell(
      tester,
      location: '/admin/users',
      overrides: [
        adminApiProvider.overrideWithValue(api),
        adminEnabledProvider.overrideWithValue(true),
        flavorProvider.overrideWithValue(Flavor.dev),
      ],
    );
    expect(find.byKey(adminPromoCodesPanelKey), findsNothing);
    expect(find.text(_codes.first), findsNothing);
  });

  testWidgets('a failed create shows the failure and no codes', (tester) async {
    final (api, _) = await pump(
      tester,
      api: FakeAdminApi(
        promoList: Ok(_list()),
        actionAnswers: const [Err(AdminFailure.invalid)],
      ),
    );

    await fillForm(tester);
    await tapKey(tester, adminPromoCreateKey);
    await confirmReason(tester, 'r');

    expect(find.text(vi.adminFailInvalid), findsOneWidget);
    expect(find.byKey(adminPromoCodesPanelKey), findsNothing);
    expect(api.createdBatches, hasLength(1));
  });

  testWidgets('a reauth failure opens the sign-in dialog', (tester) async {
    final (api, _) = await pump(
      tester,
      api: FakeAdminApi(
        promoList: Ok(_list()),
        actionAnswers: const [Err(AdminFailure.reauth)],
      ),
    );

    await fillForm(tester);
    await tapKey(tester, adminPromoCreateKey);
    await confirmReason(tester, 'r');

    expect(find.byKey(const ValueKey('admin-reauth-confirm')), findsWidgets);
    expect(api.createdBatches, hasLength(1));
  });

  testWidgets('opens a batch to see its redemptions', (tester) async {
    final (api, _) = await pump(tester);

    await tapKey(tester, adminPromoBatchRowKey('batch-1'));

    expect(api.promoListCalls, contains('batch-1'));
    await tester.ensureVisible(find.byKey(adminPromoRedemptionsKey));
    expect(find.textContaining('lan@example.com'), findsOneWidget);
    expect(find.byKey(adminPromoDisableBatchKey), findsOneWidget);
  });

  testWidgets('disables a batch with a reason', (tester) async {
    final (api, _) = await pump(tester);

    await tapKey(tester, adminPromoBatchRowKey('batch-1'));
    await tapKey(tester, adminPromoDisableBatchKey);
    await confirmReason(tester, 'leaked');

    final call = api.actionCalls.single;
    expect(call.name, 'setPromoDisabled');
    expect(call.args['batchId'], 'batch-1');
    expect(call.args['code'], isNull);
    expect(call.args['reason'], 'leaked');
    expect(find.text(vi.adminActionDone), findsOneWidget);
  });

  testWidgets('a disabled batch has no "Tắt lô" button', (tester) async {
    await pump(tester);

    await tapKey(tester, adminPromoBatchRowKey('batch-2'));

    expect(find.byKey(adminPromoDisableBatchKey), findsNothing);
  });

  testWidgets('disables one code with a reason', (tester) async {
    final (api, _) = await pump(tester);

    expect(
      tester
          .widget<TonalButton>(find.byKey(adminPromoDisableCodeKey))
          .onPressed,
      isNull,
    );
    await tester.ensureVisible(find.byKey(adminPromoCodeFieldKey));
    await tester.enterText(
      find.byKey(adminPromoCodeFieldKey),
      'tet-aaaa-bbbb-cccc',
    );
    await tester.pump();
    await tapKey(tester, adminPromoDisableCodeKey);
    await confirmReason(tester, 'shared in public');

    final call = api.actionCalls.single;
    expect(call.name, 'setPromoDisabled');
    expect(call.args['batchId'], isNull);
    expect(call.args['code'], 'tet-aaaa-bbbb-cccc');
    expect(call.args['reason'], 'shared in public');
  });

  testWidgets('works at 200% text', (tester) async {
    await pump(tester, textScale: 2);

    expect(tester.takeException(), isNull);
  });

  for (final (name, brightness) in [
    ('', Brightness.light),
    ('_dark', Brightness.dark),
  ]) {
    testWidgets('S59 expanded golden$name', (tester) async {
      await pump(tester, size: expandedSize, brightness: brightness);
      await tester.enterText(find.byKey(adminPromoPrefixKey), 'TET');
      await tester.enterText(find.byKey(adminPromoCountKey), '2');
      await tester.pump();
      await tapKey(tester, adminPromoCreateKey);
      await confirmReason(tester, 'Tet campaign');
      await tapKey(tester, adminPromoBatchRowKey('batch-1'));

      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile(
          'goldens/${Platform.operatingSystem}/admin_promo_expanded$name.png',
        ),
      );
    });
  }
}
