import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/templates/template.dart'
    show templateNameMaxLength;
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/amount/amount_keypad.dart';
import 'package:our_money/presentation/common/segmented_control.dart';
import 'package:our_money/presentation/common/write_access_gate.dart';
import 'package:our_money/presentation/templates/template_form_screen.dart';

import '../../support/fake_auth_service.dart';
import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/record_harness.dart';
import '../../support/shell_harness.dart';

/// The platforms whose golden files are kept: Windows (local) and Linux
/// (CI).
const Set<String> goldenPlatforms = {'linux', 'windows'};

final AppLocalizations _vi = lookupAppLocalizations(fallbackLocale);

const ValueKey<String> _name = ValueKey('template-form-name');
const ValueKey<String> _kind = ValueKey('template-form-kind');
const ValueKey<String> _amount = ValueKey('template-form-amount');
const ValueKey<String> _category = ValueKey('template-form-category');
const ValueKey<String> _account = ValueKey('template-form-account');
const ValueKey<String> _from = ValueKey('template-form-from');
const ValueKey<String> _to = ValueKey('template-form-to');
const ValueKey<String> _save = ValueKey('template-form-save');
const ValueKey<String> _reason = ValueKey('template-form-save-reason');
const ValueKey<String> _delete = ValueKey('template-form-delete');

/// "USD" in another currency, for the transfer currency check.
const String _usdId = 'acc-usd';

MemoryLedgerServer _seeded() {
  final server = MemoryLedgerServer();
  seedRecordLedger(server);
  seedAccount(
    server,
    account(_usdId, name: 'USD', initialBalance: usd(0), sortOrder: 2),
  );
  return server;
}

Map<String, Object?>? _doc(MemoryLedgerServer server, String id) =>
    server.document('households/$testHouseholdId/templates/$id');

/// The templates in the private zone of the test user (Story 6.2).
List<Map<String, Object?>> _privateTemplates(MemoryLedgerServer server) => [
  for (final path in server.paths)
    if (path.startsWith(
      'households/$testHouseholdId/private/$testMembershipId/templates/',
    ))
      server.document(path)!,
];

/// "Tài khoản riêng", a private fund of the test user.
const String _fundId = 'acc-mine';

void _seedFund(MemoryLedgerServer server) => seedPrivateAccount(
  server,
  account(
    _fundId,
    name: 'Tài khoản riêng',
    type: AccountType.fund,
    sortOrder: 3,
    visibility: const AccountVisibility.private(testMembershipId),
  ),
);

List<Map<String, Object?>> _templates(MemoryLedgerServer server) => [
  for (final path in server.paths)
    if (path.startsWith('households/$testHouseholdId/templates/'))
      server.document(path)!,
];

String? _reasonText(WidgetTester tester) {
  final finder = find.byKey(_reason);
  return finder.evaluate().isEmpty ? null : tester.widget<Text>(finder).data;
}

bool _saveOn(WidgetTester tester) =>
    tester.widget<FilledButton>(find.byKey(_save)).onPressed != null;

Future<void> _pick(WidgetTester tester, Key field, String id) async {
  await tapShown(tester, find.byKey(field));
  await tapShown(tester, find.byKey(ValueKey('account-picker-$id')));
}

Future<void> _pickCategory(
  WidgetTester tester,
  String id, {
  String? parentId,
}) async {
  await tapShown(tester, find.byKey(_category));
  if (parentId != null) {
    await tester.tap(find.byKey(ValueKey('category-picker-$parentId')));
    await tester.pumpAndSettle();
  }
  await tapShown(tester, find.byKey(ValueKey('category-picker-$id')));
}

Future<void> _setKind(
  WidgetTester tester,
  TransactionKind kind, {
  AppLocalizations? l10n,
}) async {
  final strings = l10n ?? _vi;
  await tester.tap(
    find.descendant(
      of: find.byKey(_kind),
      matching: find.text(switch (kind) {
        TransactionKind.expense => strings.categoryKindExpense,
        TransactionKind.income => strings.categoryKindIncome,
        TransactionKind.transfer => strings.recordKindTransfer,
      }),
    ),
  );
  await tester.pumpAndSettle();
}

/// Opens the amount field and types [text] on the keypad.
Future<void> _typeAmount(WidgetTester tester, String text) async {
  await tapShown(tester, find.byKey(_amount));
  await typeOnKeypad(tester, text);
}

void main() {
  testWidgets('a new expense template: Save says what is missing, then '
      'writes it without an amount and goes back', (tester) async {
    final server = _seeded();
    final router = await pumpRecord(
      tester,
      server,
      location: '/household/templates',
    );
    await tester.tap(find.byKey(const ValueKey('templates-create')));
    await tester.pumpAndSettle();
    expect(find.text(_vi.templateFormNewTitle), findsOneWidget);
    expect(find.text(_vi.templateFormAmountLabel), findsOneWidget);
    // The keypad opens with the amount field only.
    expect(find.byType(AmountKeypad), findsNothing);

    expect(_saveOn(tester), isFalse);
    expect(_reasonText(tester), _vi.templateFormNameEmpty);
    await tester.enterText(find.byKey(_name), 'Đi chợ');
    await tester.pump();
    expect(_reasonText(tester), _vi.recordPickCategory);
    await _pickCategory(tester, marketId, parentId: foodId);
    expect(_reasonText(tester), _vi.recordPickAccount);
    await _pick(tester, _account, walletId);
    expect(_reasonText(tester), isNull);
    expect(_saveOn(tester), isTrue);

    await tapShown(tester, find.byKey(_save));
    expect(currentPath(router), '/household/templates');
    final stored = _templates(server).single;
    expect(stored['name'], 'Đi chợ');
    expect(stored['kind'], 'expense');
    expect(stored['amount'], isNull);
    expect(stored['currency'], isNull);
    expect(stored['category_id'], marketId);
    expect(stored['account_id'], walletId);
    expect(stored['sort_order'], 0);
    expect(stored['created_by'], testUser.uid);
    expect(
      find.byKey(ValueKey('template-row-${stored['id']}')),
      findsOneWidget,
    );
  });

  testWidgets('the amount is optional, never 0; typing it saves it', (
    tester,
  ) async {
    final server = _seeded();
    await pumpRecord(tester, server, location: '/template/new');
    await tester.enterText(find.byKey(_name), 'Cà phê');
    await _pickCategory(tester, travelId);
    await _pick(tester, _account, walletId);
    expect(_saveOn(tester), isTrue);

    await _typeAmount(tester, '0');
    expect(_reasonText(tester), _vi.amountErrorZero);
    await tester.tap(find.byKey(const ValueKey('keypad-key-backspace')));
    await tester.pump();
    await typeOnKeypad(tester, '45k');
    expect(_reasonText(tester), isNull);
    // A text field closes the keypad, as on S11.
    await tapShown(tester, find.byKey(_name));
    expect(find.byType(AmountKeypad), findsNothing);

    await tapShown(tester, find.byKey(_save));
    final stored = _templates(server).single;
    expect(stored['amount'], 45000);
    expect(stored['currency'], 'VND');
  });

  testWidgets('a transfer template: source, destination, same currency, an '
      'amount above 0; no category', (tester) async {
    final server = _seeded();
    await pumpRecord(tester, server, location: '/template/new');
    await tester.enterText(find.byKey(_name), 'Rút tiền');
    await _pickCategory(tester, travelId);
    await _setKind(tester, TransactionKind.transfer);
    expect(find.byKey(_category), findsNothing);
    expect(_reasonText(tester), _vi.recordPickFrom);
    await _pick(tester, _from, bankId);
    expect(_reasonText(tester), _vi.recordPickTo);
    await _pick(tester, _to, _usdId);
    expect(_reasonText(tester), _vi.recordTransferSameCurrency);
    await _pick(tester, _to, walletId);
    await _typeAmount(tester, '−5');
    expect(_reasonText(tester), _vi.recordTransferAmountPositive);
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byKey(const ValueKey('keypad-key-backspace')));
      await tester.pump();
    }
    await typeOnKeypad(tester, '2kk');
    expect(_reasonText(tester), isNull);

    await tapShown(tester, find.byKey(_save));
    final stored = _templates(server).single;
    expect(stored['kind'], 'transfer');
    expect(stored['account_id'], bankId);
    expect(stored['to_account_id'], walletId);
    expect(stored['category_id'], isNull);
    expect(stored['amount'], 2000000);
  });

  testWidgets('the destination stays when the kind changes and comes back, '
      'as in S11', (tester) async {
    await pumpRecord(tester, _seeded(), location: '/template/new');
    await tester.enterText(find.byKey(_name), 'Rút tiền');
    await _setKind(tester, TransactionKind.transfer);
    await _pick(tester, _from, bankId);
    await _pick(tester, _to, walletId);
    expect(_reasonText(tester), isNull);

    await _setKind(tester, TransactionKind.expense);
    await _setKind(tester, TransactionKind.transfer);
    expect(_reasonText(tester), isNull);
  });

  testWidgets('changing the kind drops a category of the other kind', (
    tester,
  ) async {
    await pumpRecord(tester, _seeded(), location: '/template/new');
    await tester.enterText(find.byKey(_name), 'x');
    await _pickCategory(tester, travelId);
    expect(find.text('Đi lại'), findsOneWidget);
    await _setKind(tester, TransactionKind.income);
    expect(find.text('Đi lại'), findsNothing);
    expect(_reasonText(tester), _vi.recordPickCategory);
  });

  testWidgets('editing keeps the kind locked and the place; saving writes an '
      'update', (tester) async {
    final server = _seeded();
    seedTemplate(
      server,
      template(
        'T',
        name: 'Cà phê',
        amount: vnd(45000),
        accountId: walletId,
        categoryId: travelId,
        sortOrder: 3,
      ),
    );
    await pumpRecord(tester, server, location: '/template/edit/T');
    expect(find.text(_vi.templateFormEditTitle), findsOneWidget);
    expect(find.text(_vi.recordEditKindLocked), findsOneWidget);
    expect(
      tester
          .widget<SegmentedControl<TransactionKind>>(find.byKey(_kind))
          .onSelected,
      isNull,
    );
    expect(find.text('Đi lại'), findsOneWidget);
    expect(find.text('Ví'), findsOneWidget);

    await tester.enterText(find.byKey(_name), 'Cà phê sáng');
    await tapShown(tester, find.byKey(_save));
    final doc = _doc(server, 'T')!;
    expect(doc['write_op'], 'update');
    expect(doc['name'], 'Cà phê sáng');
    expect(doc['amount'], 45000);
    expect(doc['sort_order'], 3);
    expect(doc['kind'], 'expense');
  });

  testWidgets('a template on an own private fund saves into the private '
      'zone (Story 6.2)', (tester) async {
    final server = _seeded();
    _seedFund(server);
    await pumpRecord(tester, server, location: '/template/new');
    await tester.enterText(find.byKey(_name), 'Để dành');
    await tester.pump();
    await _pickCategory(tester, marketId, parentId: foodId);
    await _pick(tester, _account, _fundId);
    expect(_reasonText(tester), isNull);
    await tapShown(tester, find.byKey(_save));

    expect(_templates(server), isEmpty);
    final stored = _privateTemplates(server).single;
    expect(stored['name'], 'Để dành');
    expect(stored['account_id'], _fundId);
    expect(stored['write_op'], 'create');
    expect(find.byKey(const ValueKey('template-form-failure')), findsNothing);
  });

  testWidgets('editing a shared template onto an own private fund moves it: '
      'the old one deleted, a new one in the private zone', (tester) async {
    final server = _seeded();
    _seedFund(server);
    seedTemplate(
      server,
      template(
        'T',
        name: 'Cà phê',
        accountId: walletId,
        categoryId: travelId,
        sortOrder: 3,
      ),
    );
    await pumpRecord(tester, server, location: '/template/edit/T');
    await _pick(tester, _account, _fundId);
    await tapShown(tester, find.byKey(_save));

    final old = _doc(server, 'T')!;
    expect(old['write_op'], 'delete');
    expect(old['deleted_at'], isNotNull);
    final moved = _privateTemplates(server).single;
    expect(moved['id'], isNot('T'));
    expect(moved['name'], 'Cà phê');
    expect(moved['account_id'], _fundId);
    expect(moved['sort_order'], 3);
    expect(moved['write_id'], old['write_id']);
  });

  testWidgets('a name above the limit turns Save off with its reason', (
    tester,
  ) async {
    await pumpRecord(tester, _seeded(), location: '/template/new');
    await tester.enterText(
      find.byKey(_name),
      'x' * (templateNameMaxLength + 1),
    );
    await tester.pump();
    expect(_saveOn(tester), isFalse);
    expect(
      _reasonText(tester),
      _vi.accountFormNameTooLong(templateNameMaxLength),
    );
  });

  testWidgets('editing a template whose account was deleted leaves it '
      'empty, Save off with "Chọn Tài khoản tiền"', (tester) async {
    final server = _seeded();
    seedAccount(server, account('acc-old', name: 'Cũ', deletedAt: seededAt));
    seedTemplate(
      server,
      template('T', name: 'Cà phê', accountId: 'acc-old', categoryId: travelId),
    );
    await pumpRecord(tester, server, location: '/template/edit/T');
    expect(find.text('Cũ'), findsNothing);
    expect(find.text('Đi lại'), findsOneWidget);
    expect(_saveOn(tester), isFalse);
    expect(_reasonText(tester), _vi.recordPickAccount);
  });

  testWidgets('editing a template whose category was deleted leaves it '
      'empty, Save off with "Chọn Danh mục"', (tester) async {
    final server = _seeded();
    seedCategory(
      server,
      category('cat-old', name: 'Cũ', sortOrder: 5, deletedAt: seededAt),
    );
    seedTemplate(
      server,
      template('T', name: 'Cà phê', accountId: walletId, categoryId: 'cat-old'),
    );
    await pumpRecord(tester, server, location: '/template/edit/T');
    expect(find.text('Cũ'), findsNothing);
    expect(find.text('Ví'), findsOneWidget);
    expect(_saveOn(tester), isFalse);
    expect(_reasonText(tester), _vi.recordPickCategory);
  });

  testWidgets('editing a transfer swaps a source hidden since into the '
      'destination and saves', (tester) async {
    final server = _seeded();
    seedAccount(
      server,
      account('acc-hidden', name: 'Két cũ', hidden: true, sortOrder: 3),
    );
    seedTemplate(
      server,
      template(
        'T',
        name: 'Rút tiền',
        kind: TransactionKind.transfer,
        accountId: 'acc-hidden',
        toAccountId: walletId,
      ),
    );
    await pumpRecord(tester, server, location: '/template/edit/T');
    await tapShown(tester, find.byKey(const ValueKey('template-form-swap')));
    expect(_reasonText(tester), isNull);
    await tapShown(tester, find.byKey(_save));
    expect(find.byKey(const ValueKey('template-form-failure')), findsNothing);
    final doc = _doc(server, 'T')!;
    expect(doc['write_op'], 'update');
    expect(doc['account_id'], walletId);
    expect(doc['to_account_id'], 'acc-hidden');
  });

  testWidgets('"Xoá Mẫu" asks first, then deletes and leaves', (tester) async {
    final server = _seeded();
    seedTemplate(
      server,
      template('T', name: 'Cà phê', accountId: walletId, categoryId: travelId),
    );
    final router = await pumpRecord(
      tester,
      server,
      location: '/household/templates',
    );
    await tester.tap(find.byKey(const ValueKey('template-row-T')));
    await tester.pumpAndSettle();

    await tapShown(tester, find.byKey(_delete));
    expect(find.text(_vi.templateDeleteTitle), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('template-delete-cancel')));
    await tester.pumpAndSettle();
    expect(_doc(server, 'T')!['deleted_at'], isNull);

    await tapShown(tester, find.byKey(_delete));
    await tester.tap(find.byKey(const ValueKey('template-delete-confirm')));
    await tester.pumpAndSettle();
    expect(_doc(server, 'T')!['deleted_at'], isA<DateTime>());
    expect(_doc(server, 'T')!['write_op'], 'delete');
    expect(currentPath(router), '/household/templates');
    expect(find.byKey(const ValueKey('template-row-T')), findsNothing);
  });

  testWidgets('a new form has no "Xoá Mẫu"; leaving with nothing typed does '
      'not ask, with a change asks "Bỏ thay đổi?"', (tester) async {
    final router = await pumpRecord(
      tester,
      _seeded(),
      location: '/household/templates',
    );
    await tester.tap(find.byKey(const ValueKey('templates-create')));
    await tester.pumpAndSettle();
    expect(find.byKey(_delete), findsNothing);
    await tester.tap(find.byIcon(Symbols.close_rounded));
    await tester.pumpAndSettle();
    expect(currentPath(router), '/household/templates');

    await tester.tap(find.byKey(const ValueKey('templates-create')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(_name), 'x');
    await tester.tap(find.byIcon(Symbols.close_rounded));
    await tester.pumpAndSettle();
    expect(find.text(_vi.discardChangesTitle), findsOneWidget);
    await tester.tap(find.text(_vi.discardChangesKeepEditing));
    await tester.pumpAndSettle();
    expect(currentPath(router), '/template/new');
    await tester.tap(find.byIcon(Symbols.close_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_vi.discardChangesDiscard));
    await tester.pumpAndSettle();
    expect(currentPath(router), '/household/templates');
  });

  testWidgets('a template that is gone says so', (tester) async {
    final server = _seeded();
    seedTemplate(server, template('D', deletedAt: seededAt));
    await pumpRecord(tester, server, location: '/template/edit/D');
    expect(find.byKey(const ValueKey('template-form-gone')), findsOneWidget);
    expect(find.text(_vi.templateNotFoundTitle), findsOneWidget);
    await pumpRecord(tester, server, location: '/template/edit/nope');
    expect(find.text(_vi.templateNotFoundTitle), findsOneWidget);
  });

  testWidgets('without a page to pop, leaving goes to S31', (tester) async {
    final router = await pumpRecord(
      tester,
      _seeded(),
      location: '/template/new',
    );
    expect(find.byType(TemplateFormScreen), findsOneWidget);
    await tester.tap(find.byIcon(Symbols.close_rounded));
    await tester.pumpAndSettle();
    expect(currentPath(router), '/household/templates');
  });

  for (final (name, role, locked) in [
    ('a viewer', HouseholdRole.viewer, false),
    ('a locked editor', HouseholdRole.editor, true),
  ]) {
    testWidgets('$name opening the form by its link cannot save', (
      tester,
    ) async {
      await pumpRecord(
        tester,
        _seeded(),
        location: '/template/new',
        households: FakeHouseholdRepository.owner(
          testHousehold(role: role, writeLocked: locked),
        ),
      );
      expect(find.byType(WriteAccessLostBand), findsOneWidget);
      await tester.enterText(find.byKey(_name), 'x');
      await _pickCategory(tester, travelId);
      await _pick(tester, _account, walletId);
      expect(_saveOn(tester), isFalse);
    });
  }

  testWidgets('200% text at 360 px does not overflow, vi and en', (
    tester,
  ) async {
    final server = _seeded();
    seedTemplate(
      server,
      template('T', name: 'Cà phê', accountId: walletId, categoryId: travelId),
    );
    for (final locale in const [Locale('vi'), Locale('en')]) {
      await pumpRecord(
        tester,
        server,
        location: '/template/new',
        textScale: 2,
        locale: locale,
      );
      await _setKind(
        tester,
        TransactionKind.transfer,
        l10n: lookupAppLocalizations(locale),
      );
      expect(tester.takeException(), isNull);
      await pumpRecord(
        tester,
        server,
        location: '/template/edit/T',
        textScale: 2,
        locale: locale,
      );
      await tapShown(tester, find.byKey(_amount));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('template form compact light golden', (tester) async {
    final server = _seeded();
    seedTemplate(
      server,
      template(
        'T',
        name: 'Đi chợ',
        accountId: walletId,
        categoryId: marketId,
        note: 'Chợ sáng',
        tags: ['chợ'],
      ),
    );
    await pumpRecord(tester, server, location: '/template/edit/T');
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/template_form_compact.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
}
