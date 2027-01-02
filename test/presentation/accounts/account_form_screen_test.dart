import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/data/memory/memory_pending_changes_repository.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_privatizer.dart';
import 'package:our_money/domain/accounts/account_use_cases.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/account_form_screen.dart';
import 'package:our_money/presentation/accounts/funds_screen.dart';
import 'package:our_money/presentation/accounts/money_accounts_screen.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/common/write_access_gate.dart';
import 'package:our_money/presentation/shell/app_bottom_nav.dart';

import '../../support/fake_currency_rates_repository.dart';
import '../../support/fake_household_repository.dart';
import '../../support/fake_private_receiving_publisher.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/shell_harness.dart';

/// The platforms whose golden files are kept: Windows (local) and Linux
/// (CI).
const Set<String> goldenPlatforms = {'linux', 'windows'};

const ValueKey<String> _type = ValueKey('account-form-type');
const ValueKey<String> _name = ValueKey('account-form-name');
const ValueKey<String> _currency = ValueKey('account-form-currency');
const ValueKey<String> _balance = ValueKey('account-form-balance');
const ValueKey<String> _linked = ValueKey('account-form-linked');
const ValueKey<String> _include = ValueKey('account-form-include-in-total');
const ValueKey<String> _hidden = ValueKey('account-form-hidden');
const ValueKey<String> _save = ValueKey('account-form-save');
const ValueKey<String> _scope = ValueKey('account-form-scope');

Finder _group(AccountType type) =>
    find.byKey(ValueKey('account-form-group-$type'));

Map<String, Object?>? _doc(MemoryLedgerServer server, String path) =>
    server.document('households/$testHouseholdId/$path');

/// The stored documents of [collection].
List<Map<String, Object?>> _docs(
  MemoryLedgerServer server,
  String collection,
) => [
  for (final path in server.paths)
    if (path.startsWith('households/$testHouseholdId/$collection/'))
      server.document(path)!,
];

/// S24, with the ledger on [server], for the owner unless [role] says.
Future<GoRouter> _pumpAccounts(
  WidgetTester tester,
  MemoryLedgerServer server, {
  HouseholdRole role = HouseholdRole.owner,
  String location = '/accounts',
  Size size = compactSize,
  double textScale = 1,
  Locale locale = fallbackLocale,
  String mainCurrency = 'VND',
  FakePrivateReceivingPublisher? receiving,
  FakeCurrencyRatesRepository? rates,
  AccountPrivatizer? privatizer,
  MemoryPendingChangesRepository? pending,
}) => pumpShell(
  tester,
  location: location,
  size: size,
  textScale: textScale,
  locale: locale,
  households: FakeHouseholdRepository.owner(
    testHousehold(role: role, mainCurrency: mainCurrency),
  ),
  ledger: MemoryLedgerBackend(server),
  pendingChanges: pending,
  overrides: [
    if (privatizer != null)
      accountPrivatizerProvider.overrideWithValue(privatizer),
    if (rates != null) currencyRatesRepositoryProvider.overrideWithValue(rates),
    if (receiving != null)
      privateReceivingPublisherProvider.overrideWithValue(receiving),
  ],
);

/// Records the accounts it is asked to move, and answers [result].
final class _FakePrivatizer implements AccountPrivatizer {
  new([this.result = const Ok(null)]);

  final Result<void, Failure> result;
  final List<String> moved = [];

  @override
  Future<Result<void, Failure>> moveToPrivate(Account account) async {
    moved.add(account.id);
    return result;
  }
}

Future<void> _chooseType(
  WidgetTester tester,
  AppLocalizations l10n,
  String label,
) async {
  await tester.tap(find.byKey(_type));
  await tester.pumpAndSettle();
  // The list of types has the gold type too: the last ones may be below.
  await tester.ensureVisible(find.text(label).last);
  await tester.pumpAndSettle();
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
  });

  testWidgets('a root screen: ✕, no bottom bar; the fields in order', (
    tester,
  ) async {
    await _pumpAccounts(tester, MemoryLedgerServer());
    await tester.tap(find.byKey(const ValueKey('money-accounts-create')));
    await tester.pumpAndSettle();

    expect(find.byType(AccountFormScreen), findsOneWidget);
    expect(find.byType(CloseButton), findsOneWidget);
    expect(find.byType(AppBottomNav), findsNothing);
    expect(find.byType(WriteAccessGate), findsOneWidget);
    double top(Finder finder) => tester.getTopLeft(finder).dy;
    final order = [
      find.byKey(_type),
      find.byKey(_name),
      find.byKey(_currency),
      find.byKey(_balance),
      _group(AccountType.cash),
      find.byKey(_include),
      find.byKey(_hidden),
    ];
    for (var i = 1; i < order.length; i++) {
      expect(top(order[i]), greaterThan(top(order[i - 1])));
    }
    // Defaults: cash, the main currency read only, a new default group,
    // counted in the total, not hidden.
    expect(find.text(vi.accountTypeCash), findsOneWidget);
    expect(find.text(vi.currencyNameVnd), findsOneWidget);
    expect(find.text(vi.accountFormCurrencyMain), findsOneWidget);
    expect(
      find.text(vi.accountFormNewGroup(vi.accountGroupDefaultCash)),
      findsOneWidget,
    );
    expect(tester.widget<SwitchListTile>(find.byKey(_include)).value, isTrue);
    expect(tester.widget<SwitchListTile>(find.byKey(_hidden)).value, isFalse);
    // The save bar sits at the bottom.
    expect(top(find.byKey(_save)), greaterThan(top(find.byKey(_hidden))));
  });

  testWidgets('the first bank account: its group "Ngân hàng" first, then the '
      'account; back to S24, which shows both', (tester) async {
    final server = MemoryLedgerServer();
    final router = await _pumpAccounts(tester, server);
    await tester.tap(find.byKey(const ValueKey('money-accounts-create')));
    await tester.pumpAndSettle();
    await _chooseType(tester, vi, vi.accountTypeBank);
    expect(
      find.text(vi.accountFormNewGroup(vi.accountGroupDefaultBank)),
      findsOneWidget,
    );
    await tester.enterText(find.byKey(_name), ' Techcombank ');
    await tester.enterText(find.byKey(_balance), '1.000.000');
    await tester.tap(find.byKey(_save));
    await tester.pumpAndSettle();

    expect(currentPath(router), '/accounts');
    expect(find.byType(MoneyAccountsBody), findsOneWidget);
    final groups = _docs(server, 'account_groups');
    expect(groups.single['name'], 'Ngân hàng');
    expect(groups.single['default_for_type'], 'bank');
    expect(groups.single['sort_order'], 0);
    final account = _docs(server, 'accounts').single;
    expect(account['name'], 'Techcombank');
    expect(account['type'], 'bank');
    expect(account['initial_balance'], 1000000);
    expect(account['currency'], 'VND');
    expect(account['group_id'], groups.single['id']);
    expect(account['sort_order'], 0);
    expect(find.text('Ngân hàng'), findsOneWidget);
    expect(find.text('Techcombank'), findsOneWidget);
  });

  testWidgets('with a secondary currency, a new account can use it: the '
      'balance converts at the current rate (Story 7.8)', (tester) async {
    final server = MemoryLedgerServer();
    await _pumpAccounts(
      tester,
      server,
      rates: FakeCurrencyRatesRepository({'USD': '25000'}),
    );
    await tester.tap(find.byKey(const ValueKey('money-accounts-create')));
    await tester.pumpAndSettle();
    expect(find.byType(DropdownButtonFormField<String>), findsWidgets);
    await tester.tap(find.byKey(_currency));
    await tester.pumpAndSettle();
    await tester.tap(find.text(vi.currencyNameUsd).last);
    await tester.pumpAndSettle();
    expect(
      find.text(vi.accountFormCurrencyRate('USD', '25000', '₫')),
      findsOneWidget,
    );

    await tester.enterText(find.byKey(_name), 'Ví đô');
    await tester.enterText(find.byKey(_balance), '10,50');
    await tester.pumpAndSettle();
    expect(find.textContaining('262.500'), findsOneWidget);
    expect(find.textContaining('≈'), findsOneWidget);
    await tester.tap(find.byKey(_save));
    await tester.pumpAndSettle();

    final account = _docs(server, 'accounts').single;
    expect(account['currency'], 'USD');
    expect(account['initial_balance'], 1050);
    expect(account['initial_fx_to_main'], '25000');
  });

  testWidgets('without a secondary currency the currency stays read only', (
    tester,
  ) async {
    await _pumpAccounts(tester, MemoryLedgerServer());
    await tester.tap(find.byKey(const ValueKey('money-accounts-create')));
    await tester.pumpAndSettle();
    expect(find.byType(InputDecorator), findsWidgets);
    expect(
      tester.widget<InputDecorator>(find.byKey(_currency)).decoration.enabled,
      isFalse,
    );
  });

  testWidgets('a second bank account goes to the existing group, last', (
    tester,
  ) async {
    final server = MemoryLedgerServer();
    seedGroup(
      server,
      accountGroup('G', name: 'Ngân hàng', defaultForType: AccountType.bank),
    );
    seedAccount(server, account('T', name: 'Techcombank', groupId: 'G'));
    await _pumpAccounts(tester, server);
    await tester.tap(find.byKey(const ValueKey('money-accounts-create')));
    await tester.pumpAndSettle();
    await _chooseType(tester, vi, vi.accountTypeBank);
    expect(
      find.descendant(
        of: _group(AccountType.bank),
        matching: find.text('Ngân hàng'),
      ),
      findsOneWidget,
    );
    await tester.enterText(find.byKey(_name), 'Vietcombank');
    await tester.tap(find.byKey(_save));
    await tester.pumpAndSettle();
    expect(_docs(server, 'account_groups'), hasLength(1));
    final created = _docs(
      server,
      'accounts',
    ).singleWhere((doc) => doc['name'] == 'Vietcombank');
    expect(created['group_id'], 'G');
    expect(created['sort_order'], 1);
  });

  testWidgets('a debit card: no bank yet explains why "Lưu" is off', (
    tester,
  ) async {
    await _pumpAccounts(tester, MemoryLedgerServer());
    await tester.tap(find.byKey(const ValueKey('money-accounts-create')));
    await tester.pumpAndSettle();
    await _chooseType(tester, vi, vi.accountTypeDebitCard);
    expect(find.text(vi.accountFormNoBankAccount), findsOneWidget);
    expect(find.byKey(_linked), findsNothing);
    expect(find.byKey(_balance), findsNothing);
    expect(find.byKey(_include), findsNothing);
    expect(tester.widget<FilledButton>(find.byKey(_save)).onPressed, isNull);
  });

  testWidgets('a debit card linked to Techcombank: no balance, no "Tính vào '
      'tổng", in its own group; spending lowers the bank', (tester) async {
    final server = MemoryLedgerServer();
    seedGroup(
      server,
      accountGroup('G', name: 'Ngân hàng', defaultForType: AccountType.bank),
    );
    seedAccount(
      server,
      account(
        'T',
        name: 'Techcombank',
        groupId: 'G',
        initialBalance: vnd(1000000),
      ),
    );
    seedAccount(
      server,
      account('H', name: 'Sacombank cũ', groupId: 'G', hidden: true),
    );
    await _pumpAccounts(tester, server);
    await tester.tap(find.byKey(const ValueKey('money-accounts-create')));
    await tester.pumpAndSettle();
    await _chooseType(tester, vi, vi.accountTypeDebitCard);
    expect(find.byKey(_balance), findsNothing);
    expect(find.byKey(_include), findsNothing);
    expect(find.text(vi.accountFormCurrencyLinked), findsOneWidget);
    await tester.enterText(find.byKey(_name), 'Thẻ TCB');
    await tester.tap(find.byKey(_save));
    await tester.pumpAndSettle();
    expect(find.text(vi.accountFormLinkedEmpty), findsOneWidget);

    await tester.tap(find.byKey(_linked));
    await tester.pumpAndSettle();
    // A hidden bank account is not offered.
    expect(find.text('Sacombank cũ'), findsNothing);
    await tester.tap(find.text('Techcombank').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(_save));
    await tester.pumpAndSettle();

    final card = _docs(
      server,
      'accounts',
    ).singleWhere((doc) => doc['type'] == 'debit_card');
    expect(card['linked_account_id'], 'T');
    expect(card['initial_balance'], 0);
    expect(card['include_in_total'], isTrue);
    final group = _doc(server, 'account_groups/${card['group_id']}')!;
    expect(group['name'], vi.accountGroupDefaultDebitCard);
    expect(group['default_for_type'], 'debit_card');
    expect(find.text(vi.accountDebitCardLine('Techcombank')), findsOneWidget);

    // An expense of 200.000 with the card lowers Techcombank.
    seedTransaction(
      server,
      expense('x1', amount: vnd(200000), account: owned('${card['id']}')),
    );
    await tester.pumpAndSettle();
    expect(find.text(formatMoney(vnd(800000), AppLanguage.vi)), findsWidgets);
  });

  group('a credit card (Story 7.1)', () {
    const paying = ValueKey<String>('account-form-paying');
    const statementDay = ValueKey<String>('account-form-statement-day');
    const dueDay = ValueKey<String>('account-form-due-day');

    Future<void> pick(WidgetTester tester, Key key, String text) async {
      await tester.ensureVisible(find.byKey(key));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(key));
      await tester.pumpAndSettle();
      await tester.tap(find.text(text).last);
      await tester.pumpAndSettle();
    }

    testWidgets('with no paying account yet, the form explains why "Lưu" is '
        'off', (tester) async {
      await _pumpAccounts(tester, MemoryLedgerServer());
      await tester.tap(find.byKey(const ValueKey('money-accounts-create')));
      await tester.pumpAndSettle();
      await _chooseType(tester, vi, vi.accountTypeCreditCard);
      expect(find.text(vi.accountFormNoPayingAccount), findsOneWidget);
      expect(find.byKey(paying), findsNothing);
      expect(find.byKey(statementDay), findsOneWidget);
      expect(find.byKey(dueDay), findsOneWidget);
      expect(tester.widget<FilledButton>(find.byKey(_save)).onPressed, isNull);
    });

    testWidgets('picking it shows the three fields; saving stores them on a '
        'shared card in its own group', (tester) async {
      final server = MemoryLedgerServer();
      seedGroup(
        server,
        accountGroup('G', name: 'Ngân hàng', defaultForType: AccountType.bank),
      );
      seedAccount(server, account('T', name: 'Techcombank', groupId: 'G'));
      seedAccount(
        server,
        account('H', name: 'Ngân hàng ẩn', groupId: 'G', hidden: true),
      );
      await _pumpAccounts(tester, server);
      await tester.tap(find.byKey(const ValueKey('money-accounts-create')));
      await tester.pumpAndSettle();
      await _chooseType(tester, vi, vi.accountTypeCreditCard);
      expect(find.byKey(paying), findsOneWidget);
      expect(find.byKey(_include), findsOneWidget);
      await tester.enterText(find.byKey(_name), 'Visa');
      await tester.ensureVisible(find.byKey(_save));
      await tester.tap(find.byKey(_save));
      await tester.pumpAndSettle();
      expect(find.text(vi.accountFormPayingEmpty), findsOneWidget);
      expect(find.text(vi.accountFormDayEmpty), findsNWidgets(2));

      await tester.ensureVisible(find.byKey(paying));
      await tester.tap(find.byKey(paying));
      await tester.pumpAndSettle();
      // A hidden account is not offered.
      expect(find.text('Ngân hàng ẩn'), findsNothing);
      await tester.tap(find.text('Techcombank').last);
      await tester.pumpAndSettle();
      await pick(tester, statementDay, '2');
      await pick(tester, dueDay, '5');
      await tester.ensureVisible(find.byKey(_save));
      await tester.tap(find.byKey(_save));
      await tester.pumpAndSettle();

      final card = _docs(
        server,
        'accounts',
      ).singleWhere((doc) => doc['type'] == 'credit_card');
      expect(card['paying_account_id'], 'T');
      expect(card['statement_day'], 2);
      expect(card['due_day'], 5);
      expect(card['currency'], 'VND');
      expect(card['include_in_total'], isTrue);
      final group = _doc(server, 'account_groups/${card['group_id']}')!;
      expect(group['name'], vi.accountGroupDefaultCreditCard);
      expect(group['default_for_type'], 'credit_card');
    });

    testWidgets('an edit is filled from the card and keeps the type fixed', (
      tester,
    ) async {
      final server = MemoryLedgerServer();
      seedGroup(server, accountGroup('G', name: 'Ngân hàng'));
      seedAccount(server, account('T', name: 'Techcombank', groupId: 'G'));
      seedAccount(
        server,
        account(
          'V',
          name: 'Visa',
          type: AccountType.creditCard,
          groupId: 'G',
          payingAccountId: 'T',
          statementDay: 20,
          dueDay: 5,
        ),
      );
      await _pumpAccounts(tester, server, location: '/money-account/edit/V');
      expect(
        tester
            .widget<DropdownButtonFormField<String>>(find.byKey(paying))
            .initialValue,
        'T',
      );
      expect(
        tester
            .widget<DropdownButtonFormField<int>>(find.byKey(statementDay))
            .initialValue,
        20,
      );
      expect(
        tester
            .widget<DropdownButtonFormField<int>>(find.byKey(dueDay))
            .initialValue,
        5,
      );
      expect(
        tester
            .widget<DropdownButtonFormField<AccountType>>(find.byKey(_type))
            .onChanged,
        isNull,
      );
      await pick(tester, dueDay, '9');
      await tester.ensureVisible(find.byKey(_save));
      await tester.tap(find.byKey(_save));
      await tester.pumpAndSettle();
      final stored = _doc(server, 'accounts/V')!;
      expect(stored['due_day'], 9);
      expect(stored['statement_day'], 20);
      expect(stored['paying_account_id'], 'T');
      expect(stored['type'], 'credit_card');
    });
  });

  testWidgets('checks the name and the amount; a negative opening balance '
      'is fine', (tester) async {
    final server = MemoryLedgerServer();
    await _pumpAccounts(tester, server);
    await tester.tap(find.byKey(const ValueKey('money-accounts-create')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(_save));
    await tester.pumpAndSettle();
    expect(find.text(vi.accountFormNameEmpty), findsOneWidget);
    await tester.enterText(find.byKey(_name), 'x' * (accountNameMaxLength + 1));
    await tester.enterText(find.byKey(_balance), '12abc');
    await tester.tap(find.byKey(_save));
    await tester.pumpAndSettle();
    expect(
      find.text(vi.accountFormNameTooLong(accountNameMaxLength)),
      findsOneWidget,
    );
    expect(find.text(vi.accountFormAmountInvalid), findsOneWidget);
    expect(_docs(server, 'accounts'), isEmpty);

    await tester.enterText(find.byKey(_name), 'Ví');
    await tester.enterText(find.byKey(_balance), '-50.000');
    await tester.tap(find.byKey(_include));
    await tester.tap(find.byKey(_hidden));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(_save));
    await tester.pumpAndSettle();
    final created = _docs(server, 'accounts').single;
    expect(created['initial_balance'], -50000);
    expect(created['include_in_total'], isFalse);
    expect(created['hidden'], isTrue);
  });

  testWidgets('an empty opening balance is 0', (tester) async {
    final server = MemoryLedgerServer();
    await _pumpAccounts(tester, server);
    await tester.tap(find.byKey(const ValueKey('money-accounts-create')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(_name), 'Ví');
    await tester.tap(find.byKey(_save));
    await tester.pumpAndSettle();
    expect(_docs(server, 'accounts').single['initial_balance'], 0);
  });

  group('closing', () {
    testWidgets('with no change, ✕ goes back at once', (tester) async {
      final router = await _pumpAccounts(tester, MemoryLedgerServer());
      await tester.tap(find.byKey(const ValueKey('money-accounts-create')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      expect(find.text(vi.discardChangesTitle), findsNothing);
      expect(currentPath(router), '/accounts');
    });

    testWidgets('with a change, ✕ asks "Bỏ thay đổi?"', (tester) async {
      final server = MemoryLedgerServer();
      final router = await _pumpAccounts(tester, server);
      await tester.tap(find.byKey(const ValueKey('money-accounts-create')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(_name), 'Ví');
      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      expect(find.text(vi.discardChangesTitle), findsOneWidget);

      await tester.tap(find.text(vi.discardChangesKeepEditing));
      await tester.pumpAndSettle();
      expect(find.byType(AccountFormScreen), findsOneWidget);
      expect(find.text('Ví'), findsOneWidget);

      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text(vi.discardChangesDiscard));
      await tester.pumpAndSettle();
      expect(currentPath(router), '/accounts');
      expect(_docs(server, 'accounts'), isEmpty);
    });

    testWidgets('the system back asks too', (tester) async {
      await _pumpAccounts(tester, MemoryLedgerServer());
      await tester.tap(find.byKey(const ValueKey('money-accounts-create')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(_name), 'Ví');
      await tester.pumpAndSettle();
      final navigator = tester.state<NavigatorState>(
        find.byType(Navigator).last,
      );
      await navigator.maybePop();
      await tester.pumpAndSettle();
      expect(find.text(vi.discardChangesTitle), findsOneWidget);
    });

    testWidgets('opened by its link, ✕ goes to S24', (tester) async {
      final router = await _pumpAccounts(
        tester,
        MemoryLedgerServer(),
        location: '/money-account/new',
      );
      expect(find.byType(AccountFormScreen), findsOneWidget);
      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      expect(currentPath(router), '/accounts');
    });
  });

  testWidgets('an edit: filled from the account, the type and currency '
      'fixed; saving writes the change', (tester) async {
    final server = MemoryLedgerServer();
    seedGroup(server, accountGroup('G', name: 'Ngân hàng'));
    seedGroup(server, accountGroup('C', name: 'Tiền mặt', sortOrder: 1));
    seedAccount(
      server,
      account(
        'T',
        name: 'Techcombank',
        groupId: 'G',
        initialBalance: vnd(1000000),
      ),
    );
    await _pumpAccounts(tester, server);
    // A card opens S26 (Story 3.13), which opens S25 with "Sửa".
    await tester.tap(find.text('Techcombank'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('account-detail-edit')));
    await tester.pumpAndSettle();

    expect(find.text(vi.accountFormEditTitle), findsOneWidget);
    expect(find.text(vi.accountFormTypeFixed), findsNothing);
    expect(find.text(vi.accountFormCurrencyFixed), findsOneWidget);
    expect(
      tester.widget<TextFormField>(find.byKey(_name)).controller!.text,
      'Techcombank',
    );
    expect(
      tester.widget<TextFormField>(find.byKey(_balance)).controller!.text,
      '1000000',
    );
    await tester.enterText(find.byKey(_name), 'TCB');
    await tester.tap(_group(AccountType.bank));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tiền mặt').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(_save));
    await tester.pumpAndSettle();
    final stored = _doc(server, 'accounts/T')!;
    expect(stored['name'], 'TCB');
    expect(stored['group_id'], 'C');
    expect(stored['type'], 'bank');
    expect(stored['initial_balance'], 1000000);
    expect(stored['write_op'], 'update');
  });

  testWidgets('changing the type and back is no change: closing asks '
      'nothing', (tester) async {
    final server = MemoryLedgerServer();
    seedGroup(
      server,
      accountGroup('G', name: 'Ngân hàng', defaultForType: AccountType.bank),
    );
    seedAccount(server, account('A', name: 'Techcombank', groupId: 'G'));
    await _pumpAccounts(tester, server, location: '/money-account/edit/A');
    for (final label in [vi.accountTypeChoiceFund, vi.accountTypeBank]) {
      await tester.tap(find.byKey(_type));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
    }
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(vi.discardChangesTitle), findsNothing);
  });

  testWidgets('an imported account becomes a shared fund: choose "Quỹ", '
      'save, and it is in the funds', (tester) async {
    final server = MemoryLedgerServer();
    seedAccount(
      server,
      account('A', name: 'Quỹ du lịch', initialBalance: vnd(500000)),
    );
    await _pumpAccounts(tester, server, location: '/money-account/edit/A');
    await tester.tap(find.byKey(_type));
    await tester.pumpAndSettle();
    expect(find.text(vi.accountTypeCreditCard), findsNothing);
    await tester.tap(find.text(vi.accountTypeChoiceFund).last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(_save));
    await tester.tap(find.byKey(_save));
    await tester.pumpAndSettle();

    final stored = _doc(server, 'accounts/A')!;
    expect(stored['type'], 'fund');
    expect(stored['initial_balance'], 500000);
    final group = _doc(server, 'account_groups/${stored['group_id']}')!;
    expect(group['default_for_type'], 'fund');
    expect(find.text('Quỹ du lịch'), findsOneWidget);
  });

  group('"Chuyển thành Tài khoản riêng"', () {
    const button = ValueKey('account-form-to-private');
    const confirm = ValueKey('account-to-private-confirm');

    Future<void> tapButton(WidgetTester tester) async {
      await tester.ensureVisible(find.byKey(button));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(button));
      await tester.pumpAndSettle();
    }

    MemoryLedgerServer serverWith(List<Account> accounts) {
      final server = MemoryLedgerServer();
      for (final item in accounts) {
        seedAccount(server, item);
      }
      return server;
    }

    testWidgets('says what the others lose, then moves it and goes to the '
        'funds', (tester) async {
      final privatizer = _FakePrivatizer();
      await _pumpAccounts(
        tester,
        serverWith([account('A', name: 'Lương')]),
        location: '/money-account/edit/A',
        privatizer: privatizer,
      );
      await tapButton(tester);
      expect(find.text(vi.accountToPrivateBody), findsOneWidget);
      expect(privatizer.moved, isEmpty);

      await tester.tap(find.byKey(confirm));
      await tester.pumpAndSettle();
      expect(privatizer.moved, ['A']);
      expect(find.byType(FundsBody), findsOneWidget);
      expect(find.text(vi.accountToPrivateDone('Lương')), findsOneWidget);
    });

    testWidgets('a move cut short stays on the form and says it goes on', (
      tester,
    ) async {
      await _pumpAccounts(
        tester,
        serverWith([account('A')]),
        location: '/money-account/edit/A',
        privatizer: _FakePrivatizer(const Err(SyncRejectedFailure())),
      );
      await tapButton(tester);
      await tester.tap(find.byKey(confirm));
      await tester.pumpAndSettle();
      expect(find.text(vi.accountToPrivateInterrupted), findsOneWidget);
      expect(find.byType(AccountFormScreen), findsOneWidget);
    });

    testWidgets('changes still on this device come first', (tester) async {
      final privatizer = _FakePrivatizer();
      await _pumpAccounts(
        tester,
        serverWith([account('A')]),
        location: '/money-account/edit/A',
        privatizer: privatizer,
        pending: MemoryPendingChangesRepository(count: 1),
      );
      await tapButton(tester);
      expect(find.byKey(confirm), findsNothing);
      expect(find.text(vi.accountToPrivatePending), findsOneWidget);
      expect(privatizer.moved, isEmpty);
    });

    testWidgets('off for a bank with a debit card, and for unsaved changes', (
      tester,
    ) async {
      final server = serverWith([
        account('N'),
        account('D', type: AccountType.debitCard, linkedAccountId: 'N'),
        account('A'),
      ]);
      final router = await _pumpAccounts(
        tester,
        server,
        location: '/money-account/edit/N',
      );
      TonalButton shown() => tester.widget(find.byKey(button));
      expect(shown().onPressed, isNull);
      expect(find.text(vi.accountToPrivateBlocked), findsOneWidget);

      router.go('/accounts');
      await tester.pumpAndSettle();
      router.go('/money-account/edit/A');
      await tester.pumpAndSettle();
      expect(shown().onPressed, isNotNull);
      await tester.enterText(find.byKey(_name), 'Tên khác');
      await tester.pumpAndSettle();
      expect(shown().onPressed, isNull);
      expect(find.text(vi.accountToPrivateDirty), findsOneWidget);
    });

    testWidgets('a private fund has no such button', (tester) async {
      final server = MemoryLedgerServer();
      seedPrivateAccount(server, account('P', type: AccountType.fund));
      await _pumpAccounts(tester, server, location: '/money-account/edit/P');
      expect(find.byType(AccountFormScreen), findsOneWidget);
      expect(find.byKey(button), findsNothing);
    });
  });

  testWidgets('an insurance account: "Chuyển khoản tính như Chi" asks first, '
      '"Huỷ" keeps it off, "Áp dụng" turns it on and saving stores it; a '
      'bank account has no such switch', (tester) async {
    final server = MemoryLedgerServer();
    seedGroup(server, accountGroup('G', name: 'Bảo hiểm'));
    seedAccount(
      server,
      account(
        'I',
        name: 'Bảo hiểm nhân thọ',
        type: AccountType.insurance,
        groupId: 'G',
      ),
    );
    seedAccount(server, account('T', name: 'Techcombank', groupId: 'G'));
    const toggle = ValueKey('account-form-transfer-as-expense');
    await _pumpAccounts(tester, server, location: '/money-account/edit/T');
    expect(find.byKey(toggle), findsNothing);

    await _pumpAccounts(tester, server, location: '/money-account/edit/I');
    expect(tester.widget<SwitchListTile>(find.byKey(toggle)).value, isFalse);

    await tester.tap(find.byKey(toggle));
    await tester.pumpAndSettle();
    expect(find.text(vi.accountTransferAsExpenseConfirmBody), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey('account-form-transfer-as-expense-cancel')),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(find.byKey(toggle)).value, isFalse);

    await tester.tap(find.byKey(toggle));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('account-form-transfer-as-expense-apply')),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(find.byKey(toggle)).value, isTrue);
    await tester.tap(find.byKey(_save));
    await tester.pumpAndSettle();
    expect(_doc(server, 'accounts/I')!['transfer_as_expense'], isTrue);
  });

  testWidgets('an edit of a debit card whose bank is hidden keeps that bank '
      'and saves', (tester) async {
    final server = MemoryLedgerServer();
    seedGroup(server, accountGroup('G', name: 'Ngân hàng'));
    seedGroup(server, accountGroup('D', name: 'Thẻ ghi nợ', sortOrder: 1));
    seedAccount(
      server,
      account('T', name: 'Techcombank', groupId: 'G', hidden: true),
    );
    seedAccount(
      server,
      account(
        'C',
        name: 'Thẻ TCB',
        type: AccountType.debitCard,
        linkedAccountId: 'T',
        groupId: 'D',
      ),
    );
    await _pumpAccounts(tester, server);
    // A card opens S26 (Story 3.13), which opens S25 with "Sửa".
    await tester.ensureVisible(find.text('Thẻ TCB'));
    await tester.tap(find.text('Thẻ TCB'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('account-detail-edit')));
    await tester.pumpAndSettle();

    expect(find.text(vi.accountFormEditTitle), findsOneWidget);
    expect(
      tester
          .widget<DropdownButtonFormField<String>>(find.byKey(_linked))
          .initialValue,
      'T',
    );
    await tester.enterText(find.byKey(_name), 'Thẻ Techcombank');
    await tester.tap(find.byKey(_save));
    await tester.pumpAndSettle();
    expect(find.text(vi.accountFormLinkedEmpty), findsNothing);
    final stored = _doc(server, 'accounts/C')!;
    expect(stored['name'], 'Thẻ Techcombank');
    expect(stored['linked_account_id'], 'T');
    expect(stored['write_op'], 'update');
  });

  group('an edit in a USD household keeps the opening balance', () {
    for (final (locale, positive, negative) in [
      (const Locale('vi'), '1500,50', '-25,00'),
      (const Locale('en'), '1500.50', '-25.00'),
    ]) {
      for (final (balance, text) in [
        (usd(150050), positive),
        (usd(-2500), negative),
      ]) {
        testWidgets('${locale.languageCode}: ${balance.minor} shows as '
            '"$text" and saves back unchanged', (tester) async {
          final server = MemoryLedgerServer();
          seedAccount(
            server,
            account('U', name: 'Chase', initialBalance: balance),
          );
          await _pumpAccounts(
            tester,
            server,
            location: '/money-account/edit/U',
            locale: locale,
            mainCurrency: 'USD',
          );
          expect(
            tester.widget<TextFormField>(find.byKey(_balance)).controller!.text,
            text,
          );
          final router = GoRouter.of(tester.element(find.byKey(_name)));
          await tester.enterText(find.byKey(_name), 'Chase Bank');
          await tester.tap(find.byKey(_save));
          await tester.pumpAndSettle();
          // Opened by its link, nothing to pop: back to S24.
          expect(currentPath(router), '/accounts');
          final stored = _doc(server, 'accounts/U')!;
          expect(stored['name'], 'Chase Bank');
          expect(stored['initial_balance'], balance.minor);
          expect(stored['currency'], 'USD');
          expect(stored['write_op'], 'update');
        });
      }
    }
  });

  testWidgets('saves offline: back to S24 with the account shown', (
    tester,
  ) async {
    final server = MemoryLedgerServer();
    await _pumpAccounts(tester, server);
    server.reachable = false;
    await tester.tap(find.byKey(const ValueKey('money-accounts-create')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(_name), 'Ví');
    await tester.tap(find.byKey(_save));
    await tester.pumpAndSettle();
    expect(find.byType(MoneyAccountsBody), findsOneWidget);
    expect(find.text('Ví'), findsOneWidget);
    expect(_docs(server, 'accounts'), isEmpty);
    server.reachable = true;
    await tester.pumpAndSettle();
    expect(_docs(server, 'accounts'), hasLength(1));
  });

  testWidgets('a viewer who opens it by link cannot save', (tester) async {
    await _pumpAccounts(
      tester,
      MemoryLedgerServer(),
      role: HouseholdRole.viewer,
      location: '/money-account/new',
    );
    expect(find.byType(WriteAccessLostBand), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byKey(_save)).onPressed, isNull);
  });

  testWidgets('an account that does not exist says so', (tester) async {
    await _pumpAccounts(
      tester,
      MemoryLedgerServer(),
      location: '/money-account/edit/missing',
    );
    expect(find.text(vi.failureNotFound), findsOneWidget);
  });

  testWidgets('200% text at 360, in both languages: no overflow', (
    tester,
  ) async {
    for (final locale in AppLocalizations.supportedLocales) {
      await _pumpAccounts(
        tester,
        MemoryLedgerServer(),
        location: '/money-account/new',
        textScale: 2,
        locale: locale,
      );
      expect(tester.takeException(), isNull);
    }
  });

  group('a shared fund', () {
    testWidgets('chosen on S24\'s form: "Ai xem được" first, "Nhóm mới: '
        'Quỹ" and the "Lưu trữ" switch', (tester) async {
      await _pumpAccounts(
        tester,
        MemoryLedgerServer(),
        location: '/money-account/new',
      );
      expect(find.text(vi.homeCreateMoneyAccount), findsOneWidget);
      expect(find.text(vi.accountFormHidden), findsOneWidget);
      await _chooseType(tester, vi, vi.accountTypeChoiceFund);
      double top(Finder finder) => tester.getTopLeft(finder).dy;
      final order = [
        find.byKey(_scope),
        find.byKey(_type),
        find.byKey(_name),
        find.byKey(_currency),
        find.byKey(_balance),
        _group(AccountType.fund),
        find.byKey(_include),
        find.byKey(_hidden),
      ];
      for (var i = 1; i < order.length; i++) {
        expect(top(order[i]), greaterThan(top(order[i - 1])));
      }
      expect(
        find.descendant(
          of: find.byKey(_scope),
          matching: find.text(vi.fundFormScopeShared),
        ),
        findsOneWidget,
      );
      expect(find.text(vi.fundFormScopeHelper), findsOneWidget);
      expect(
        find.text(vi.accountFormNewGroup(vi.accountGroupDefaultFund)),
        findsOneWidget,
      );
      expect(tester.widget<SwitchListTile>(find.byKey(_include)).value, isTrue);
      expect(find.text(vi.fundFormArchive), findsOneWidget);
      expect(find.text(vi.fundFormArchiveHelper), findsOneWidget);
      expect(find.text(vi.accountFormHidden), findsNothing);
    });

    testWidgets('saving the first fund writes the "Quỹ" group, then the '
        'fund, and goes to S24', (tester) async {
      final server = MemoryLedgerServer();
      final router = await _pumpAccounts(
        tester,
        server,
        location: '/money-account/new',
      );
      await _chooseType(tester, vi, vi.accountTypeChoiceFund);
      await tester.enterText(find.byKey(_name), 'Quỹ chi tiêu nhà');
      await tester.enterText(find.byKey(_balance), '500.000');
      await tester.tap(find.byKey(_save));
      await tester.pumpAndSettle();

      expect(currentPath(router), '/accounts');
      final group = _docs(server, 'account_groups').single;
      expect(group['name'], vi.accountGroupDefaultFund);
      expect(group['default_for_type'], 'fund');
      final fund = _docs(server, 'accounts').single;
      expect(fund['type'], 'fund');
      expect(fund['name'], 'Quỹ chi tiêu nhà');
      expect(fund['initial_balance'], 500000);
      expect(fund['group_id'], group['id']);
      expect(fund['hidden'], isFalse);
      expect(find.text('Quỹ chi tiêu nhà'), findsOneWidget);
    });

    testWidgets('a new private account opened by its link: ✕ goes to S29', (
      tester,
    ) async {
      final router = await _pumpAccounts(
        tester,
        MemoryLedgerServer(),
        location: '/fund/new',
      );
      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      expect(currentPath(router), '/accounts/funds');
    });

    testWidgets('an edit of a fund: turning "Lưu trữ" on hides '
        'it', (tester) async {
      final server = MemoryLedgerServer();
      seedGroup(
        server,
        accountGroup('Q', name: 'Quỹ', defaultForType: AccountType.fund),
      );
      seedAccount(
        server,
        account(
          'F',
          name: 'Quỹ du lịch',
          type: AccountType.fund,
          groupId: 'Q',
          initialBalance: vnd(200000),
        ),
      );
      final router = await _pumpAccounts(
        tester,
        server,
        location: '/money-account/edit/F',
      );
      expect(find.text(vi.accountFormEditTitle), findsOneWidget);
      expect(find.byKey(_scope), findsOneWidget);
      await tester.tap(find.byKey(_hidden));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(_save));
      await tester.pumpAndSettle();
      expect(currentPath(router), '/accounts');
      final stored = _doc(server, 'accounts/F')!;
      expect(stored['hidden'], isTrue);
      expect(stored['initial_balance'], 200000);
      expect(stored['write_op'], 'update');
    });

    testWidgets('200% text at 360, in both languages: no overflow', (
      tester,
    ) async {
      for (final locale in AppLocalizations.supportedLocales) {
        await _pumpAccounts(
          tester,
          MemoryLedgerServer(),
          location: '/fund/new',
          textScale: 2,
          locale: locale,
        );
        expect(tester.takeException(), isNull);
      }
    });
  });

  group('delete (Story 3.16)', () {
    const delete = ValueKey<String>('account-form-delete');
    const cancel = ValueKey<String>('account-delete-cancel');
    const confirm = ValueKey<String>('account-delete-confirm');
    const impact = ValueKey<String>('account-delete-impact');

    /// Ví (cash: 3 expenses, 1 income, a transfer to Techcombank with a
    /// fee), Techcombank with the debit card Thẻ TCB (one expense), and
    /// the shared fund Quỹ nhà.
    MemoryLedgerServer seeded() {
      final server = MemoryLedgerServer();
      seedGroup(server, accountGroup('G', name: 'Ngân hàng'));
      seedGroup(server, accountGroup('W', name: 'Tiền mặt', sortOrder: 1));
      seedAccount(
        server,
        account(
          'C',
          name: 'Ví',
          type: AccountType.cash,
          groupId: 'W',
          initialBalance: vnd(1000000),
        ),
      );
      seedAccount(
        server,
        account(
          'B',
          name: 'Techcombank',
          groupId: 'G',
          initialBalance: vnd(500000),
        ),
      );
      seedAccount(
        server,
        account(
          'D',
          name: 'Thẻ TCB',
          type: AccountType.debitCard,
          groupId: 'G',
          sortOrder: 1,
          linkedAccountId: 'B',
        ),
      );
      seedAccount(
        server,
        account('F', name: 'Quỹ nhà', type: AccountType.fund, groupId: 'W'),
      );
      for (final transaction in [
        for (var i = 0; i < 3; i++)
          expense('e$i', amount: vnd(10000), account: owned('C')),
        income('i1', amount: vnd(50000), account: owned('C')),
        transfer('t1', amount: vnd(1000000), from: owned('C'), to: owned('B')),
        fee('t1-fee', transferId: 't1', amount: vnd(3300), account: owned('C')),
        expense('d1', amount: vnd(200000), account: owned('D')),
      ]) {
        seedTransaction(server, transaction);
      }
      return server;
    }

    Future<void> openDialog(WidgetTester tester) async {
      await tester.ensureVisible(find.byKey(delete));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(delete));
      await tester.pumpAndSettle();
    }

    String impactText(WidgetTester tester) => [
      for (final text in tester.widgetList<Text>(
        find.descendant(of: find.byKey(impact), matching: find.byType(Text)),
      ))
        text.data,
    ].join('\n');

    testWidgets('only an edit has "Xoá Tài khoản tiền", at the end of the '
        'fields', (tester) async {
      final server = seeded();
      await _pumpAccounts(tester, server, location: '/money-account/new');
      expect(find.byKey(delete), findsNothing);
      await _pumpAccounts(tester, server, location: '/money-account/edit/C');
      expect(find.text(vi.accountDelete), findsOneWidget);
      expect(
        tester.getTopLeft(find.byKey(delete)).dy,
        greaterThan(tester.getTopLeft(find.byKey(_hidden)).dy),
      );
    });

    testWidgets('the dialog says how many transactions and which accounts '
        'keep their transfers; "Huỷ" has the focus and writes nothing', (
      tester,
    ) async {
      final server = seeded();
      await _pumpAccounts(tester, server, location: '/money-account/edit/C');
      await openDialog(tester);

      expect(find.text(vi.accountDeleteTitle('Ví')), findsOneWidget);
      expect(find.text(vi.accountDeleteBody(6)), findsOneWidget);
      expect(
        impactText(tester),
        '${vi.accountDeleteTransfersIntro}\nTechcombank',
      );
      expect(
        FocusManager.instance.primaryFocus?.context
            ?.findAncestorWidgetOfExactType<TextButton>(),
        same(tester.widget<TextButton>(find.byKey(cancel))),
      );
      expect(
        tester.getTopLeft(find.byKey(cancel)).dx,
        lessThan(tester.getTopLeft(find.byKey(confirm)).dx),
      );

      await tester.tap(find.byKey(cancel));
      await tester.pumpAndSettle();
      expect(find.byKey(impact), findsNothing);
      expect(find.byType(AccountFormScreen), findsOneWidget);
      expect(_doc(server, 'accounts/C')!['deleted_at'], isNull);
      expect(_doc(server, 'accounts/C')!['write_op'], 'create');
    });

    testWidgets('a bank names its debit card; a debit card says its '
        'expenses stop drawing on its bank', (tester) async {
      final server = seeded();
      await _pumpAccounts(tester, server, location: '/money-account/edit/B');
      await openDialog(tester);
      // The transfer and the card's expense.
      expect(find.text(vi.accountDeleteBody(2)), findsOneWidget);
      expect(
        impactText(tester),
        '${vi.accountDeleteTransfersIntro}\nVí\n'
        '${vi.accountDeleteLinkedCards('Thẻ TCB')}',
      );
      await tester.tap(find.byKey(cancel));
      await tester.pumpAndSettle();

      await _pumpAccounts(tester, server, location: '/money-account/edit/D');
      await openDialog(tester);
      expect(find.text(vi.accountDeleteBody(1)), findsOneWidget);
      expect(impactText(tester), vi.accountDeleteDebitCardNote('Techcombank'));
    });

    testWidgets('a transfer with the private fund of another member names '
        'it as such', (tester) async {
      final server = seeded();
      seedTransaction(
        server,
        transfer(
          't2',
          amount: vnd(1000),
          from: owned('C'),
          to: const AccountRef.privateFundOf('m-other'),
        ),
      );
      await _pumpAccounts(tester, server, location: '/money-account/edit/C');
      await openDialog(tester);
      expect(find.text(vi.accountDeleteBody(7)), findsOneWidget);
      expect(
        impactText(tester),
        '${vi.accountDeleteTransfersIntro}\nTechcombank\n'
        '${vi.bookOthersPrivateFund}',
      );
    });

    testWidgets('offline: S24 drops the account at once, the server gets '
        'the delete later', (tester) async {
      final server = seeded();
      await _pumpAccounts(tester, server, location: '/money-account/edit/C');
      server.reachable = false;
      await openDialog(tester);
      await tester.tap(find.byKey(confirm));
      await tester.pumpAndSettle();
      expect(find.byType(MoneyAccountsBody), findsOneWidget);
      expect(find.byKey(const ValueKey('account-card-C')), findsNothing);
      expect(_doc(server, 'accounts/C')!['deleted_at'], isNull);
      server.reachable = true;
      await tester.pumpAndSettle();
      expect(_doc(server, 'accounts/C')!['deleted_at'], isA<DateTime>());
    });

    testWidgets('transfers to the private funds of two other members name '
        'that label once', (tester) async {
      final server = seeded();
      for (final (id, membershipId) in [
        ('t-pf1', 'm-other'),
        ('t-pf2', 'm-third'),
      ]) {
        seedTransaction(
          server,
          transfer(
            id,
            amount: vnd(5000),
            from: owned('C'),
            to: AccountRef.privateFundOf(membershipId),
          ),
        );
      }
      await _pumpAccounts(tester, server, location: '/money-account/edit/C');
      await openDialog(tester);
      expect(find.text(vi.accountDeleteBody(8)), findsOneWidget);
      expect(
        impactText(tester),
        '${vi.accountDeleteTransfersIntro}\nTechcombank\n'
        '${vi.bookOthersPrivateFund}',
      );
    });

    testWidgets('an account with no transaction: no impact lines', (
      tester,
    ) async {
      await _pumpAccounts(tester, seeded(), location: '/money-account/edit/F');
      await openDialog(tester);
      expect(find.text(vi.accountDeleteBody(0)), findsOneWidget);
      expect(find.byKey(impact), findsNothing);
    });

    testWidgets('"Xoá" from S26: back to S24 (not S26), the account gone, '
        '"Đã xoá Ví.", deleted on the server with its transactions '
        'untouched', (tester) async {
      final server = seeded();
      final transactions = _docs(server, 'transactions');
      final router = await _pumpAccounts(tester, server);
      await tester.ensureVisible(find.byKey(const ValueKey('account-card-C')));
      await tester.tap(find.byKey(const ValueKey('account-card-C')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('account-detail-edit')));
      await tester.pumpAndSettle();
      await openDialog(tester);
      await tester.tap(find.byKey(confirm));
      await tester.pumpAndSettle();

      expect(currentPath(router), '/accounts');
      expect(find.byType(MoneyAccountsBody), findsOneWidget);
      expect(find.byKey(const ValueKey('account-card-C')), findsNothing);
      expect(
        find.byKey(const ValueKey('account-deleted-snackbar')),
        findsOneWidget,
      );
      expect(find.text(vi.accountDeleted('Ví')), findsOneWidget);
      final stored = _doc(server, 'accounts/C')!;
      expect(stored['deleted_at'], isA<DateTime>());
      expect(stored['write_op'], 'delete');
      expect(_docs(server, 'transactions'), transactions);
    });

    testWidgets('deleting a shared fund goes to S24', (tester) async {
      final router = await _pumpAccounts(
        tester,
        seeded(),
        location: '/money-account/edit/F',
      );
      await openDialog(tester);
      await tester.tap(find.byKey(confirm));
      await tester.pumpAndSettle();
      expect(currentPath(router), '/accounts');
      expect(find.text(vi.accountDeleted('Quỹ nhà')), findsOneWidget);
    });

    testWidgets('deleted meanwhile on another device: the failure shows in '
        'a snackbar', (tester) async {
      final server = seeded();
      await _pumpAccounts(tester, server, location: '/money-account/edit/C');
      await openDialog(tester);
      seedAccount(
        server,
        account(
          'C',
          name: 'Ví',
          type: AccountType.cash,
          groupId: 'W',
          initialBalance: vnd(1000000),
          deletedAt: DateTime.utc(2026, 11),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(confirm));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('account-delete-failed-snackbar')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('account-deleted-snackbar')),
        findsNothing,
      );
    });

    testWidgets('a viewer who opens the edit by link cannot delete', (
      tester,
    ) async {
      await _pumpAccounts(
        tester,
        seeded(),
        role: HouseholdRole.viewer,
        location: '/money-account/edit/C',
      );
      expect(find.byType(WriteAccessLostBand), findsOneWidget);
      expect(find.byKey(delete), findsNothing);
    });

    testWidgets('200% text at 360, in both languages: the dialog does not '
        'overflow', (tester) async {
      for (final locale in AppLocalizations.supportedLocales) {
        await _pumpAccounts(
          tester,
          seeded(),
          location: '/money-account/edit/B',
          textScale: 2,
          locale: locale,
        );
        await openDialog(tester);
        expect(tester.takeException(), isNull);
        await tester.tap(find.byKey(cancel));
        await tester.pumpAndSettle();
      }
    });

    testWidgets('the delete dialog, compact light golden', (tester) async {
      await _pumpAccounts(tester, seeded(), location: '/money-account/edit/B');
      await openDialog(tester);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile(
          'goldens/${Platform.operatingSystem}/'
          'account_delete_dialog_compact.png',
        ),
      );
    }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
  });

  group('a private fund (Story 6.1)', () {
    const receivingKey = ValueKey('account-form-receiving-default');
    const newReceivingKey = ValueKey('account-form-new-receiving');
    const zonePath = 'private/$testMembershipId';

    SwitchListTile receivingSwitch(WidgetTester tester) =>
        tester.widget<SwitchListTile>(find.byKey(receivingKey));

    Future<void> choosePrivate(WidgetTester tester) async {
      await tester.tap(find.byKey(_scope));
      await tester.pumpAndSettle();
      await tester.tap(find.text(vi.fundFormScopePrivate).last);
      await tester.pumpAndSettle();
    }

    Future<void> tapSave(WidgetTester tester) async {
      await tester.tap(find.byKey(_save));
      await tester.pumpAndSettle();
    }

    /// Private funds A (the default) and B of the user, and a shared fund
    /// group "Quỹ".
    MemoryLedgerServer twoFunds({bool withB = true}) {
      final server = MemoryLedgerServer();
      seedPrivateGroup(
        server,
        accountGroup(
          'Q',
          name: 'Quỹ',
          defaultForType: AccountType.fund,
          visibility: const AccountVisibility.private(testMembershipId),
        ),
      );
      for (final id in ['A', if (withB) 'B']) {
        seedPrivateAccount(
          server,
          account(
            id,
            name: 'Quỹ $id',
            type: AccountType.fund,
            groupId: 'Q',
            visibility: const AccountVisibility.private(testMembershipId),
          ),
        );
      }
      seedPrivateZone(server, 'A');
      return server;
    }

    testWidgets('"Tạo Tài khoản riêng": private from the start, the ordinary '
        'types only, and the default receiving switch on and locked for the '
        'first one', (tester) async {
      await _pumpAccounts(tester, MemoryLedgerServer(), location: '/fund/new');
      expect(find.text(vi.fundCreate), findsOneWidget);
      expect(find.text(vi.fundFormScopePrivateHelper), findsOneWidget);
      expect(find.text(vi.fundFormScopeHelper), findsNothing);
      expect(
        find.text(vi.accountFormNewGroup(vi.accountGroupDefaultCash)),
        findsOneWidget,
      );
      expect(receivingSwitch(tester).value, isTrue);
      expect(receivingSwitch(tester).onChanged, isNull);
      expect(find.text(vi.fundFormReceivingDefaultFirstHelper), findsOneWidget);
      expect(
        tester.getTopLeft(find.byKey(receivingKey)).dy,
        greaterThan(tester.getTopLeft(find.byKey(_hidden)).dy),
      );
      await tester.tap(find.byKey(_type));
      await tester.pumpAndSettle();
      expect(find.text(vi.accountTypeBank), findsWidgets);
      expect(find.text(vi.accountTypeSavings), findsWidgets);
      expect(find.text(vi.accountTypeCreditCard), findsNothing);
      expect(find.text(vi.accountTypeDebitCard), findsNothing);
    });

    testWidgets('a private bank account is saved in the private zone with '
        'its type, in a private group of its own', (tester) async {
      final server = MemoryLedgerServer();
      final router = await _pumpAccounts(
        tester,
        server,
        location: '/money-account/new',
      );
      await _chooseType(tester, vi, vi.accountTypeBank);
      expect(
        find.text(vi.accountFormNewGroup(vi.accountGroupDefaultBank)),
        findsOneWidget,
      );
      await choosePrivate(tester);
      expect(
        find.text(vi.accountFormNewGroup(vi.accountGroupDefaultBank)),
        findsOneWidget,
      );
      await tester.enterText(find.byKey(_name), 'Lương');
      await tapSave(tester);
      expect(currentPath(router), '/accounts/funds');
      expect(_docs(server, 'accounts'), isEmpty);
      final stored = _docs(server, '$zonePath/accounts').single;
      expect(stored['type'], 'bank');
      final group = _docs(server, '$zonePath/account_groups').single;
      expect(group['default_for_type'], 'bank');
      expect(stored['group_id'], group['id']);
      // The other members read the shared groups: one would name the type.
      expect(_docs(server, 'account_groups'), isEmpty);
    });

    testWidgets('choosing "Chỉ mình tôi" for a card turns it into a cash '
        'account: a card is shared only', (tester) async {
      await _pumpAccounts(
        tester,
        MemoryLedgerServer(),
        location: '/money-account/new',
      );
      await _chooseType(tester, vi, vi.accountTypeCreditCard);
      await choosePrivate(tester);
      expect(
        find.descendant(
          of: find.byKey(_type),
          matching: find.text(vi.accountTypeCash),
        ),
        findsOneWidget,
      );
      expect(find.byKey(receivingKey), findsOneWidget);
    });

    testWidgets('a second private fund: the switch is free and off; on, it '
        'becomes the default with the fund, in one batch', (tester) async {
      final server = twoFunds(withB: false);
      final receiving = FakePrivateReceivingPublisher();
      await _pumpAccounts(
        tester,
        server,
        location: '/fund/new',
        receiving: receiving,
      );
      await _chooseType(tester, vi, vi.accountTypeChoiceFund);
      // The "Quỹ" group exists: it is the default group.
      expect(find.text('Quỹ'), findsWidgets);
      expect(receivingSwitch(tester).value, isFalse);
      expect(receivingSwitch(tester).onChanged, isNotNull);
      expect(find.text(vi.fundFormReceivingDefaultHelper), findsOneWidget);
      await tester.ensureVisible(find.byKey(receivingKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(receivingKey));
      await tester.pumpAndSettle();
      expect(receivingSwitch(tester).value, isTrue);
      await tester.enterText(find.byKey(_name), 'Quỹ C');
      await tapSave(tester);
      final zone = _doc(server, zonePath)!;
      final fundId = zone['default_receiving_fund_id']! as String;
      expect(fundId, isNot('A'));
      final fund = _doc(server, '$zonePath/accounts/$fundId')!;
      expect(fund['name'], 'Quỹ C');
      expect(fund['group_id'], 'Q');
      expect(zone['write_id'], fund['write_id']);
      // Same currency: nothing to publish.
      expect(receiving.calls, isEmpty);
    });

    testWidgets('the default fund: the switch on and locked; archiving it '
        'needs a new default, chosen before saving', (tester) async {
      final server = twoFunds();
      await _pumpAccounts(tester, server, location: '/money-account/edit/A');
      expect(
        find.descendant(
          of: find.byKey(_scope),
          matching: find.text(vi.fundFormScopePrivate),
        ),
        findsOneWidget,
      );
      expect(receivingSwitch(tester).value, isTrue);
      expect(receivingSwitch(tester).onChanged, isNull);
      expect(
        find.text(vi.fundFormReceivingDefaultCurrentHelper),
        findsOneWidget,
      );
      expect(find.byKey(newReceivingKey), findsNothing);
      await tester.tap(find.byKey(_hidden));
      await tester.pumpAndSettle();
      expect(receivingSwitch(tester).value, isFalse);
      expect(receivingSwitch(tester).onChanged, isNull);
      await tester.ensureVisible(find.byKey(newReceivingKey));
      await tester.pumpAndSettle();
      expect(find.byKey(newReceivingKey), findsOneWidget);
      await tapSave(tester);
      expect(find.text(vi.fundFormNewReceivingEmpty), findsOneWidget);
      expect(_doc(server, '$zonePath/accounts/A')!['hidden'], isFalse);
      await tester.tap(find.byKey(newReceivingKey));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Quỹ B').last);
      await tester.pumpAndSettle();
      await tapSave(tester);
      expect(find.byType(AccountFormScreen), findsNothing);
      expect(_doc(server, '$zonePath/accounts/A')!['hidden'], isTrue);
      expect(_doc(server, zonePath)!['default_receiving_fund_id'], 'B');
    });

    testWidgets('archiving the only private fund warns that nobody can '
        'transfer to the user, and empties the default', (tester) async {
      final server = twoFunds(withB: false);
      final receiving = FakePrivateReceivingPublisher();
      await _pumpAccounts(
        tester,
        server,
        location: '/money-account/edit/A',
        receiving: receiving,
      );
      await tester.tap(find.byKey(_hidden));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('account-form-no-receiving')),
        findsOneWidget,
      );
      expect(find.byKey(newReceivingKey), findsNothing);
      await tapSave(tester);
      expect(_doc(server, zonePath)!['default_receiving_fund_id'], isNull);
      expect(receiving.calls, [(accepts: false, currency: null)]);
    });

    testWidgets('deleting the default fund: "Xoá" is off until a new default '
        'is chosen', (tester) async {
      final server = twoFunds();
      await _pumpAccounts(tester, server, location: '/money-account/edit/A');
      final delete = find.byKey(const ValueKey('account-form-delete'));
      await tester.ensureVisible(delete);
      await tester.pumpAndSettle();
      await tester.tap(delete);
      await tester.pumpAndSettle();
      final confirm = find.byKey(const ValueKey('account-delete-confirm'));
      expect(tester.widget<TextButton>(confirm).onPressed, isNull);
      await tester.tap(
        find.byKey(const ValueKey('account-delete-new-receiving')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Quỹ B').last);
      await tester.pumpAndSettle();
      expect(tester.widget<TextButton>(confirm).onPressed, isNotNull);
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(_doc(server, '$zonePath/accounts/A')!['deleted_at'], isNotNull);
      expect(_doc(server, zonePath)!['default_receiving_fund_id'], 'B');
    });

    testWidgets('deleting the only private fund warns in the dialog', (
      tester,
    ) async {
      final server = twoFunds(withB: false);
      await _pumpAccounts(tester, server, location: '/money-account/edit/A');
      final delete = find.byKey(const ValueKey('account-form-delete'));
      await tester.ensureVisible(delete);
      await tester.pumpAndSettle();
      await tester.tap(delete);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('account-delete-no-receiving')),
        findsOneWidget,
      );
      final confirm = find.byKey(const ValueKey('account-delete-confirm'));
      expect(tester.widget<TextButton>(confirm).onPressed, isNotNull);
    });

    testWidgets('an editor edits and deletes their own private fund: no '
        'band, the scope read only; a shared fund is behind the band', (
      tester,
    ) async {
      final server = twoFunds();
      seedAccount(
        server,
        account('S', name: 'Quỹ chung', type: AccountType.fund, groupId: 'Q'),
      );
      await _pumpAccounts(
        tester,
        server,
        role: HouseholdRole.editor,
        location: '/money-account/edit/B',
      );
      expect(find.byType(WriteAccessLostBand), findsNothing);
      expect(find.byType(DropdownButtonFormField<bool>), findsNothing);
      expect(find.byKey(const ValueKey('account-form-delete')), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byKey(_save)).onPressed,
        isNotNull,
      );
      await _pumpAccounts(
        tester,
        server,
        role: HouseholdRole.editor,
        location: '/money-account/edit/S',
      );
      expect(find.byType(WriteAccessLostBand), findsOneWidget);
      expect(find.byKey(const ValueKey('account-form-delete')), findsNothing);
    });

    testWidgets('S25 private fund, compact light golden', (tester) async {
      await _pumpAccounts(tester, MemoryLedgerServer(), location: '/fund/new');
      await choosePrivate(tester);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile(
          'goldens/${Platform.operatingSystem}/'
          'account_form_private_compact.png',
        ),
      );
    }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
  });

  testWidgets('S25 compact light golden', (tester) async {
    await _pumpAccounts(
      tester,
      MemoryLedgerServer(),
      location: '/money-account/new',
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/account_form_compact.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
}
