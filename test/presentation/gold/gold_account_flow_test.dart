import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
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
import 'package:our_money/l10n/gen/app_localizations.dart';

import '../../support/fake_household_repository.dart';
import '../../support/shell_harness.dart';

const String _sjcCode = 'XAU-CHI-0190a7b2-3c4d-7e5f-8a6b-7c8d9e0f1a2b';

const GoldType _sjc = GoldType(
  code: _sjcCode,
  label: 'SJC miếng',
  unit: GoldUnit.chi,
  fxToMain: '8520000',
  visibility: GoldTypeVisibility.shared(),
);

Map<String, Object?>? _doc(MemoryLedgerServer server, String path) =>
    server.document('households/$testHouseholdId/$path');

List<Map<String, Object?>> _docs(MemoryLedgerServer server, String name) => [
  for (final path in server.paths)
    if (path.startsWith('households/$testHouseholdId/$name/'))
      server.document(path)!,
];

Future<GoRouter> _pump(
  WidgetTester tester,
  MemoryLedgerServer server, {
  HouseholdRole role = HouseholdRole.owner,
  String location = '/accounts',
  Size size = compactSize,
  double textScale = 1,
  Locale locale = fallbackLocale,
}) => pumpShell(
  tester,
  location: location,
  size: size,
  textScale: textScale,
  locale: locale,
  households: FakeHouseholdRepository.owner(testHousehold(role: role)),
  ledger: MemoryLedgerBackend(server),
  overrides: [
    goldTypeRepositoryProvider.overrideWithValue(
      MemoryGoldTypeRepository(server, isOwner: role == HouseholdRole.owner),
    ),
  ],
);

Future<void> _seedSjc(MemoryLedgerServer server) async {
  final result = await MemoryGoldTypeRepository(server)
      .createHouseholdType(testHouseholdId, _sjc);
  expect(result, isA<Object>());
}

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
  });

  testWidgets('the owner creates a gold account: type Vàng, a gold type, '
      '10 chỉ; S24 shows the quantity and the value', (tester) async {
    final server = MemoryLedgerServer();
    await _seedSjc(server);
    await _pump(tester, server);
    await tester.tap(find.byKey(const ValueKey('money-accounts-create')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('account-form-type')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(vi.accountTypeGold).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(vi.accountTypeGold).last);
    await tester.pumpAndSettle();

    // No currency field and no "Chuyển khoản tính như Chi".
    expect(find.text(vi.accountFormCurrencyLabel), findsNothing);
    expect(
      find.byKey(const ValueKey('account-form-transfer-as-expense')),
      findsNothing,
    );

    await tester.enterText(
      find.byKey(const ValueKey('account-form-name')),
      'Vàng nhà',
    );
    await tester.tap(find.byKey(const ValueKey('account-form-gold-type')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('SJC miếng').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('account-form-balance')),
      '10',
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('85.200.000'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('account-form-save')));
    await tester.pumpAndSettle();

    final account = _docs(server, 'accounts').single;
    expect(account['type'], 'gold');
    expect(account['currency'], _sjcCode);
    expect(account['initial_balance'], 1000);

    expect(find.text('10,00 chỉ'), findsOneWidget);
    expect(find.text('≈ 85.200.000 ₫'), findsOneWidget);
    expect(find.text('SJC miếng'), findsOneWidget);
  });

  testWidgets('a gold account with no gold type yet offers only "Thêm Loại '
      'vàng…" to the owner and cannot be saved', (tester) async {
    final server = MemoryLedgerServer();
    await _pump(tester, server);
    await tester.tap(find.byKey(const ValueKey('money-accounts-create')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('account-form-type')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(vi.accountTypeGold).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(vi.accountTypeGold).last);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('account-form-gold-type')));
    await tester.pumpAndSettle();
    expect(find.text(vi.goldPickerAdd), findsOneWidget);
    expect(find.text(vi.goldPickerAddPrivate), findsNothing);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('account-form-name')),
      'Vàng',
    );
    await tester.tap(find.byKey(const ValueKey('account-form-save')));
    await tester.pumpAndSettle();
    expect(find.text(vi.goldPickerRequired), findsOneWidget);
    expect(_docs(server, 'accounts'), isEmpty);
  });

  testWidgets('a Writer creates a private gold fund in a Household gold '
      'type: the private zone only; no default receiving fund', (tester) async {
    final server = MemoryLedgerServer();
    await _seedSjc(server);
    await _pump(
      tester,
      server,
      role: HouseholdRole.editor,
      location: '/accounts/funds',
    );
    await tester.tap(find.byKey(const ValueKey('funds-create')));
    await tester.pumpAndSettle();

    // Private gold is a private account of the type "Quỹ".
    await tester.tap(find.byKey(const ValueKey('account-form-type')));
    await tester.pumpAndSettle();
    expect(find.text(vi.accountTypeGold), findsNothing);
    await tester.tap(find.text(vi.accountTypeChoiceFund).last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('account-form-currency')));
    await tester.pumpAndSettle();
    expect(find.text(vi.goldPickerAddPrivate), findsOneWidget);
    await tester.tap(find.text('SJC miếng').last);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('account-form-gold-no-receiving')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('account-form-receiving-default')),
      findsNothing,
    );

    await tester.enterText(
      find.byKey(const ValueKey('account-form-name')),
      'Vàng của Lan',
    );
    await tester.enterText(
      find.byKey(const ValueKey('account-form-balance')),
      '3',
    );
    await tester.tap(find.byKey(const ValueKey('account-form-save')));
    await tester.pumpAndSettle();

    expect(_docs(server, 'accounts'), isEmpty);
    final fund = server.paths
        .where(
          (path) => path.contains('/private/') && path.contains('/accounts/'),
        )
        .map((path) => server.document(path)!)
        .single;
    expect(fund['type'], AccountType.fund.wireName);
    expect(fund['currency'], _sjcCode);
    expect(fund['initial_balance'], 300);
    expect(_doc(server, 'private/m-$testHouseholdId'), isNull);
  });

  testWidgets('200% text at 360 px: the gold account form does not overflow', (
    tester,
  ) async {
    final server = MemoryLedgerServer();
    await _seedSjc(server);
    await _pump(tester, server, textScale: 2);
    await tester.tap(find.byKey(const ValueKey('money-accounts-create')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('account-form-type')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(vi.accountTypeGold).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(vi.accountTypeGold).last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
