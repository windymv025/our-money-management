import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/amount/amount_keypad.dart';
import 'package:our_money/presentation/common/segmented_control.dart';
import 'package:our_money/presentation/common/write_access_gate.dart';
import 'package:our_money/presentation/recurring/recurring_form_screen.dart';

import '../../support/fake_auth_service.dart';
import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/record_harness.dart';
import '../../support/shell_harness.dart';

final AppLocalizations _vi = lookupAppLocalizations(fallbackLocale);

const ValueKey<String> _kind = ValueKey('recurring-form-kind');
const ValueKey<String> _amount = ValueKey('recurring-form-amount');
const ValueKey<String> _category = ValueKey('recurring-form-category');
const ValueKey<String> _account = ValueKey('recurring-form-account');
const ValueKey<String> _from = ValueKey('recurring-form-from');
const ValueKey<String> _to = ValueKey('recurring-form-to');
const ValueKey<String> _interval = ValueKey('recurring-form-interval');
const ValueKey<String> _start = ValueKey('recurring-form-start');
const ValueKey<String> _save = ValueKey('recurring-form-save');
const ValueKey<String> _reason = ValueKey('recurring-form-save-reason');
const ValueKey<String> _delete = ValueKey('recurring-form-delete');

/// "USD" in another currency, for the transfer currency check.
const String _usdId = 'acc-usd';

/// "Tài khoản riêng", a private fund of the test user.
const String _fundId = 'acc-mine';

MemoryLedgerServer _seeded() {
  final server = MemoryLedgerServer();
  seedRecordLedger(server);
  seedAccount(
    server,
    account(_usdId, name: 'USD', initialBalance: usd(0), sortOrder: 2),
  );
  return server;
}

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

Map<String, Object?>? _doc(MemoryLedgerServer server, String id) =>
    server.document('households/$testHouseholdId/recurring_rules/$id');

List<Map<String, Object?>> _rules(MemoryLedgerServer server) => [
  for (final path in server.paths)
    if (path.startsWith('households/$testHouseholdId/recurring_rules/'))
      server.document(path)!,
];

List<Map<String, Object?>> _privateRules(MemoryLedgerServer server) => [
  for (final path in server.paths)
    if (path.startsWith(
      'households/$testHouseholdId/private/$testMembershipId/recurring_rules/',
    ))
      server.document(path)!,
];

String? _reasonText(WidgetTester tester) {
  final finder = find.byKey(_reason);
  return finder.evaluate().isEmpty ? null : tester.widget<Text>(finder).data;
}

bool _saveOn(WidgetTester tester) =>
    tester.widget<FilledButton>(find.byKey(_save)).onPressed != null;

Future<void> _pump(
  WidgetTester tester,
  MemoryLedgerServer server,
  String location, {
  HouseholdRole role = HouseholdRole.owner,
  bool writeLocked = false,
  double textScale = 1,
  Locale locale = fallbackLocale,
}) async {
  await pumpRecord(
    tester,
    server,
    location: location,
    textScale: textScale,
    locale: locale,
    households: FakeHouseholdRepository.owner(
      testHousehold(role: role, writeLocked: writeLocked),
    ),
  );
}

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
  await tester.ensureVisible(find.byKey(_kind));
  await tester.pumpAndSettle();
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

Future<void> _setInterval(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.byKey(_interval));
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(_interval), text);
  await tester.pump();
}

void main() {
  testWidgets('a new monthly expense: Save says what is missing, then writes '
      'version 1 and effective_from = the start day', (tester) async {
    final server = _seeded();
    final router = await pumpRecord(
      tester,
      server,
      location: '/household/recurring',
    );
    await tester.tap(find.byKey(const ValueKey('recurring-create')));
    await tester.pumpAndSettle();
    expect(find.text(_vi.recurringFormNewTitle), findsOneWidget);
    expect(find.byType(AmountKeypad), findsNothing);
    // Every month, shown on the day, from today.
    expect(
      tester
          .widget<ChoiceChip>(
            find.byKey(const ValueKey('recurring-form-unit-month')),
          )
          .selected,
      isTrue,
    );
    expect(
      tester
          .widget<ChoiceChip>(
            find.byKey(const ValueKey('recurring-form-show-on_day')),
          )
          .selected,
      isTrue,
    );
    expect(find.text('24/11/2026'), findsOneWidget);

    expect(_saveOn(tester), isFalse);
    expect(_reasonText(tester), _vi.amountErrorEmpty);
    await _typeAmount(tester, '2kk');
    expect(_reasonText(tester), _vi.recordPickCategory);
    await _pickCategory(tester, marketId, parentId: foodId);
    expect(_reasonText(tester), _vi.recordPickAccount);
    await _pick(tester, _account, walletId);
    expect(_reasonText(tester), isNull);
    expect(_saveOn(tester), isTrue);

    await tapShown(tester, find.byKey(_save));
    expect(currentPath(router), '/household/recurring');
    final stored = _rules(server).single;
    expect(stored['kind'], 'expense');
    expect(stored['amount'], 2000000);
    expect(stored['currency'], 'VND');
    expect(stored['category_id'], marketId);
    expect(stored['account_id'], walletId);
    expect(stored['interval'], 1);
    expect(stored['unit'], 'month');
    expect(stored['start_on'], '2026-11-24');
    expect(stored['effective_from'], '2026-11-24');
    expect(stored['show_mode'], 'on_day');
    expect(stored['version'], 1);
    expect(stored['created_by'], testUser.uid);
    expect(
      find.byKey(ValueKey('recurring-row-${stored['id']}')),
      findsOneWidget,
    );
  });

  testWidgets('the amount is required and not 0; the repeat count is 1 to '
      '999', (tester) async {
    await _pump(tester, _seeded(), '/recurring/new');
    await _pickCategory(tester, travelId);
    await _pick(tester, _account, walletId);
    expect(_reasonText(tester), _vi.amountErrorEmpty);
    await _typeAmount(tester, '0');
    expect(_reasonText(tester), _vi.amountErrorZero);
    await typeOnKeypad(tester, '5k');
    expect(_reasonText(tester), isNull);

    await _setInterval(tester, '0');
    expect(_reasonText(tester), _vi.recurringIntervalInvalid);
    await _setInterval(tester, '');
    expect(_reasonText(tester), _vi.recurringIntervalInvalid);
    expect(_saveOn(tester), isFalse);
    await _setInterval(tester, '999');
    expect(_reasonText(tester), isNull);
    expect(_saveOn(tester), isTrue);
  });

  testWidgets('the unit, the show mode and the start day are saved', (
    tester,
  ) async {
    final server = _seeded();
    await _pump(tester, server, '/recurring/new');
    await _typeAmount(tester, '300k');
    await _pickCategory(tester, travelId);
    await _pick(tester, _account, walletId);
    await _setInterval(tester, '2');
    await tapShown(
      tester,
      find.byKey(const ValueKey('recurring-form-unit-week')),
    );
    await tapShown(
      tester,
      find.byKey(const ValueKey('recurring-form-show-from_period_start')),
    );
    await tapShown(tester, find.byKey(_start));
    await tester.tap(find.text('15'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('15/11/2026'), findsOneWidget);

    await tapShown(tester, find.byKey(_save));
    final stored = _rules(server).single;
    expect(stored['interval'], 2);
    expect(stored['unit'], 'week');
    expect(stored['show_mode'], 'from_period_start');
    expect(stored['start_on'], '2026-11-15');
    expect(stored['effective_from'], '2026-11-15');
    expect(stored['amount'], 300000);
  });

  testWidgets('a transfer: source, destination, same currency, an amount '
      'above 0; no category', (tester) async {
    final server = _seeded();
    await _pump(tester, server, '/recurring/new');
    await _setKind(tester, TransactionKind.transfer);
    expect(find.byKey(_category), findsNothing);
    await _typeAmount(tester, '−5');
    expect(_reasonText(tester), _vi.recordTransferAmountPositive);
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byKey(const ValueKey('keypad-key-backspace')));
      await tester.pump();
    }
    await typeOnKeypad(tester, '2kk');
    expect(_reasonText(tester), _vi.recordPickFrom);
    await _pick(tester, _from, bankId);
    expect(_reasonText(tester), _vi.recordPickTo);
    await _pick(tester, _to, _usdId);
    expect(_reasonText(tester), _vi.recordTransferSameCurrency);
    await _pick(tester, _to, walletId);
    expect(_reasonText(tester), isNull);

    await tapShown(tester, find.byKey(_save));
    final stored = _rules(server).single;
    expect(stored['kind'], 'transfer');
    expect(stored['account_id'], bankId);
    expect(stored['to_account_id'], walletId);
    expect(stored['category_id'], isNull);
    expect(stored['amount'], 2000000);
  });

  testWidgets('changing the kind drops a category of the other kind', (
    tester,
  ) async {
    await _pump(tester, _seeded(), '/recurring/new');
    await _pickCategory(tester, travelId);
    expect(find.text('Đi lại'), findsOneWidget);
    await _setKind(tester, TransactionKind.income);
    expect(find.text('Đi lại'), findsNothing);
  });

  testWidgets('a rule on an own private fund saves into the private zone; '
      "another member's fund is not offered", (tester) async {
    final server = _seeded();
    _seedFund(server);
    seedPrivateAccount(
      server,
      account(
        'acc-theirs',
        name: 'Quỹ của Lan',
        type: AccountType.fund,
        visibility: const AccountVisibility.private('someone-else'),
      ),
      membershipId: 'someone-else',
    );
    await _pump(tester, server, '/recurring/new');
    await _typeAmount(tester, '50k');
    await _pickCategory(tester, travelId);
    await tapShown(tester, find.byKey(_account));
    expect(
      find.byKey(const ValueKey('account-picker-acc-theirs')),
      findsNothing,
    );
    await tapShown(
      tester,
      find.byKey(const ValueKey('account-picker-$_fundId')),
    );
    expect(_reasonText(tester), isNull);
    await tapShown(tester, find.byKey(_save));

    expect(_rules(server), isEmpty);
    final stored = _privateRules(server).single;
    expect(stored['account_id'], _fundId);
    expect(stored['write_op'], 'create');
    expect(find.byKey(const ValueKey('recurring-form-failure')), findsNothing);
  });

  testWidgets('editing keeps the kind locked; a content edit keeps the '
      'version and effective_from', (tester) async {
    final server = _seeded();
    seedRecurringRule(
      server,
      recurringRule(
        'R',
        accountId: walletId,
        categoryId: travelId,
        version: 2,
        effectiveFrom: CalendarDay(2026, 6, 1),
        createdBy: testUser.uid,
      ),
    );
    await _pump(tester, server, '/recurring/edit/R');
    expect(find.text(_vi.recurringFormEditTitle), findsOneWidget);
    expect(find.text(_vi.recordEditKindLocked), findsOneWidget);
    expect(
      tester
          .widget<SegmentedControl<TransactionKind>>(find.byKey(_kind))
          .onSelected,
      isNull,
    );
    expect(find.text('Đi lại'), findsOneWidget);
    expect(find.text('Ví'), findsOneWidget);
    expect(find.text('05/01/2026'), findsOneWidget);

    await tester.ensureVisible(
      find.byKey(const ValueKey('recurring-form-note')),
    );
    await tester.enterText(
      find.byKey(const ValueKey('recurring-form-note')),
      'Học phí kỳ 2',
    );
    await tapShown(tester, find.byKey(_save));
    final doc = _doc(server, 'R')!;
    expect(doc['write_op'], 'update');
    expect(doc['note'], 'Học phí kỳ 2');
    expect(doc['version'], 2);
    expect(doc['effective_from'], '2026-06-01');
    expect(doc['kind'], 'expense');
  });

  testWidgets('a schedule edit adds 1 to the version and sets '
      'effective_from to today', (tester) async {
    final server = _seeded();
    seedRecurringRule(
      server,
      recurringRule(
        'R',
        accountId: walletId,
        categoryId: travelId,
        createdBy: testUser.uid,
      ),
    );
    await _pump(tester, server, '/recurring/edit/R');
    await tapShown(
      tester,
      find.byKey(const ValueKey('recurring-form-unit-week')),
    );
    await tapShown(tester, find.byKey(_save));
    final doc = _doc(server, 'R')!;
    expect(doc['unit'], 'week');
    expect(doc['version'], 2);
    expect(doc['effective_from'], '2026-11-24');
    expect(doc['start_on'], '2026-01-05');
  });

  testWidgets('editing a shared rule onto an own private fund moves it: the '
      'old one deleted, a new one in the private zone', (tester) async {
    final server = _seeded();
    _seedFund(server);
    seedRecurringRule(
      server,
      recurringRule(
        'R',
        accountId: walletId,
        categoryId: travelId,
        createdBy: testUser.uid,
      ),
    );
    await _pump(tester, server, '/recurring/edit/R');
    await _pick(tester, _account, _fundId);
    await tapShown(tester, find.byKey(_save));

    final old = _doc(server, 'R')!;
    expect(old['write_op'], 'delete');
    expect(old['deleted_at'], isNotNull);
    final moved = _privateRules(server).single;
    expect(moved['id'], isNot('R'));
    expect(moved['account_id'], _fundId);
    expect(moved['version'], 1);
    expect(moved['write_id'], old['write_id']);
  });

  testWidgets('editing a rule whose account was deleted leaves it empty, '
      'Save off with "Chọn Tài khoản tiền"', (tester) async {
    final server = _seeded();
    seedAccount(server, account('acc-old', name: 'Cũ', deletedAt: seededAt));
    seedRecurringRule(
      server,
      recurringRule('R', accountId: 'acc-old', categoryId: travelId),
    );
    await _pump(tester, server, '/recurring/edit/R');
    expect(find.text('Cũ'), findsNothing);
    expect(_saveOn(tester), isFalse);
    expect(_reasonText(tester), _vi.recordPickAccount);
  });

  testWidgets('"Xoá" asks first, then deletes and leaves', (tester) async {
    final server = _seeded();
    seedRecurringRule(
      server,
      recurringRule('R', accountId: walletId, categoryId: travelId),
    );
    final router = await pumpRecord(
      tester,
      server,
      location: '/household/recurring',
    );
    await tester.tap(find.byKey(const ValueKey('recurring-row-R')));
    await tester.pumpAndSettle();

    await tapShown(tester, find.byKey(_delete));
    expect(find.text(_vi.recurringDeleteTitle), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('recurring-delete-cancel')));
    await tester.pumpAndSettle();
    expect(_doc(server, 'R')!['deleted_at'], isNull);

    await tapShown(tester, find.byKey(_delete));
    await tester.tap(find.byKey(const ValueKey('recurring-delete-confirm')));
    await tester.pumpAndSettle();
    expect(_doc(server, 'R')!['deleted_at'], isA<DateTime>());
    expect(_doc(server, 'R')!['write_op'], 'delete');
    expect(currentPath(router), '/household/recurring');
    expect(find.byKey(const ValueKey('recurring-row-R')), findsNothing);
  });

  testWidgets('a new form has no delete; leaving with nothing typed does not '
      'ask, with a change asks "Bỏ thay đổi?"', (tester) async {
    final router = await pumpRecord(
      tester,
      _seeded(),
      location: '/household/recurring',
    );
    await tester.tap(find.byKey(const ValueKey('recurring-create')));
    await tester.pumpAndSettle();
    expect(find.byKey(_delete), findsNothing);
    await tester.tap(find.byIcon(Symbols.close_rounded));
    await tester.pumpAndSettle();
    expect(currentPath(router), '/household/recurring');

    await tester.tap(find.byKey(const ValueKey('recurring-create')));
    await tester.pumpAndSettle();
    await _setInterval(tester, '3');
    await tester.tap(find.byIcon(Symbols.close_rounded));
    await tester.pumpAndSettle();
    expect(find.text(_vi.discardChangesTitle), findsOneWidget);
    await tester.tap(find.text(_vi.discardChangesKeepEditing));
    await tester.pumpAndSettle();
    expect(currentPath(router), '/recurring/new');
    await tester.tap(find.byIcon(Symbols.close_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_vi.discardChangesDiscard));
    await tester.pumpAndSettle();
    expect(currentPath(router), '/household/recurring');
  });

  testWidgets('a rule that is gone says so', (tester) async {
    final server = _seeded();
    seedRecurringRule(server, recurringRule('D', deletedAt: seededAt));
    await _pump(tester, server, '/recurring/edit/D');
    expect(find.byKey(const ValueKey('recurring-form-gone')), findsOneWidget);
    expect(find.text(_vi.recurringNotFoundTitle), findsOneWidget);
    await _pump(tester, server, '/recurring/edit/nope');
    expect(find.text(_vi.recurringNotFoundTitle), findsOneWidget);
  });

  testWidgets('without a page to pop, leaving goes to S32', (tester) async {
    final router = await pumpRecord(
      tester,
      _seeded(),
      location: '/recurring/new',
    );
    expect(find.byType(RecurringFormScreen), findsOneWidget);
    await tester.tap(find.byIcon(Symbols.close_rounded));
    await tester.pumpAndSettle();
    expect(currentPath(router), '/household/recurring');
  });

  for (final (name, role, locked) in [
    ('a viewer', HouseholdRole.viewer, false),
    ('a locked editor', HouseholdRole.editor, true),
  ]) {
    testWidgets('$name opening the form by its link cannot save', (
      tester,
    ) async {
      final server = _seeded();
      await _pump(
        tester,
        server,
        '/recurring/new',
        role: role,
        writeLocked: locked,
      );
      expect(find.byType(WriteAccessLostBand), findsOneWidget);
      await _typeAmount(tester, '5k');
      await _pickCategory(tester, travelId);
      await _pick(tester, _account, walletId);
      expect(_saveOn(tester), isFalse);
      expect(_rules(server), isEmpty);
    });
  }

  testWidgets('an editor creates a rule', (tester) async {
    final server = _seeded();
    await _pump(tester, server, '/recurring/new', role: HouseholdRole.editor);
    await _typeAmount(tester, '5k');
    await _pickCategory(tester, travelId);
    await _pick(tester, _account, walletId);
    await tapShown(tester, find.byKey(_save));
    expect(_rules(server), hasLength(1));
  });

  testWidgets('200% text at 360 px does not overflow, vi and en', (
    tester,
  ) async {
    final server = _seeded();
    seedRecurringRule(
      server,
      recurringRule('R', accountId: walletId, categoryId: travelId),
    );
    for (final locale in const [Locale('vi'), Locale('en')]) {
      await _pump(
        tester,
        server,
        '/recurring/new',
        textScale: 2,
        locale: locale,
      );
      await _setKind(
        tester,
        TransactionKind.transfer,
        l10n: lookupAppLocalizations(locale),
      );
      expect(tester.takeException(), isNull);
      await _pump(
        tester,
        server,
        '/recurring/edit/R',
        textScale: 2,
        locale: locale,
      );
      await tapShown(tester, find.byKey(_amount));
      expect(tester.takeException(), isNull);
    }
  });
}
