// S11 opened with a day and an account (Story 4.12): from a day heading, from
// money account details and from [+] there, the route query and the form it
// fills.

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/router.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/data/memory/memory_record_draft_repository.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/record_draft.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/segmented_control.dart';
import 'package:our_money/presentation/record/record_fields.dart';

import '../../support/fake_auth_service.dart';
import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/record_harness.dart';
import '../../support/shell_harness.dart';

final AppLocalizations vi = lookupAppLocalizations(fallbackLocale);

const String _hiddenId = 'acc-hidden';

MemoryLedgerServer _seeded() {
  final server = MemoryLedgerServer();
  seedRecordLedger(server);
  seedAccount(
    server,
    account(_hiddenId, name: 'Cũ', type: AccountType.cash, hidden: true),
  );
  // The account used last, which a form without a usable account starts on.
  seedLastUsed(server, walletId);
  return server;
}

String _fieldValue(WidgetTester tester, Key key) {
  final field = tester.widget<RecordPickerField>(find.byKey(key));
  return field.value ?? field.placeholder;
}

Future<GoRouter> _open(
  WidgetTester tester, {
  CalendarDay? date,
  String? account,
  MemoryLedgerServer? server,
  MemoryRecordDraftRepository? drafts,
  TransactionKind kind = TransactionKind.expense,
}) => pumpRecord(
  tester,
  server ?? _seeded(),
  drafts: drafts,
  location: AppRoutes.newTransaction(kind, date: date, accountId: account),
);

void main() {
  group('the route', () {
    test('carries the day and the account as query parameters', () {
      final uri = Uri.parse(
        AppRoutes.newTransaction(
          TransactionKind.expense,
          date: CalendarDay(2026, 11, 20),
          accountId: 'a b',
        ),
      );
      expect(uri.path, '/transaction/new/expense');
      expect(uri.queryParameters, {'date': '2026-11-20', 'account': 'a b'});
      expect(
        AppRoutes.newTransaction(TransactionKind.expense),
        '/transaction/new/expense',
      );
    });

    test('reads a day only when it is a real YYYY-MM-DD', () {
      expect(calendarDayOfQuery('2026-11-20'), CalendarDay(2026, 11, 20));
      for (final bad in [null, '', '20/11/2026', '2026-13-01', '2026-02-30']) {
        expect(calendarDayOfQuery(bad), isNull, reason: '$bad');
      }
    });
  });

  testWidgets('a day: the form opens on the expense tab on that day, with '
      'the time of now, every field editable', (tester) async {
    await _open(tester, date: CalendarDay(2026, 11, 23));

    expect(
      tester
          .widget<SegmentedControl<TransactionKind>>(find.byKey(recordKind))
          .selected,
      TransactionKind.expense,
    );
    expect(find.text(vi.recordDateYesterday('10:16')), findsOneWidget);
    expect(_fieldValue(tester, recordAccount), 'Ví');
  });

  testWidgets('a day far back shows that date', (tester) async {
    await _open(tester, date: CalendarDay(2026, 10, 5));

    expect(find.textContaining('05/10/2026'), findsOneWidget);
    expect(find.textContaining('10:16'), findsOneWidget);
  });

  testWidgets('an account: it is the account, and Thu keeps it; a transfer '
      'has it as the source and no destination', (tester) async {
    await _open(tester, account: bankId);
    expect(_fieldValue(tester, recordAccount), 'Techcombank');

    await tester.tap(
      find.descendant(of: find.byKey(recordKind), matching: find.text('Thu')),
    );
    await tester.pumpAndSettle();
    expect(_fieldValue(tester, recordAccount), 'Techcombank');

    await tester.tap(
      find.descendant(
        of: find.byKey(recordKind),
        matching: find.text(vi.recordKindTransfer),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(recordFrom),
        matching: find.text('Techcombank'),
      ),
      findsOneWidget,
    );
    expect(_fieldValue(tester, recordTo), isNot('Techcombank'));
  });

  testWidgets('a day and an account together', (tester) async {
    await _open(tester, date: CalendarDay(2026, 11, 23), account: bankId);

    expect(find.text(vi.recordDateYesterday('10:16')), findsOneWidget);
    expect(_fieldValue(tester, recordAccount), 'Techcombank');
  });

  testWidgets('a hidden or unknown account is not filled and nothing is '
      'said; the day still is', (tester) async {
    for (final account in [_hiddenId, 'no-such-account']) {
      await _open(tester, date: CalendarDay(2026, 11, 23), account: account);

      expect(_fieldValue(tester, recordAccount), 'Ví', reason: account);
      expect(find.text(vi.recordDateYesterday('10:16')), findsOneWidget);
    }
  });

  testWidgets('an account that cannot be used leaves the form as usual, a '
      'draft included', (tester) async {
    final drafts = MemoryRecordDraftRepository();
    await drafts.save(
      testUser.uid,
      testHouseholdId,
      RecordDraft(
        kind: TransactionKind.expense,
        expression: '5000',
        occurredOn: CalendarDay(2026, 11, 20),
        minuteOfDay: 600,
      ),
    );
    await _open(tester, account: _hiddenId, drafts: drafts);

    expect(find.byKey(recordRestored), findsOneWidget);
  });

  testWidgets('a draft on the device is not opened; the form saves its own '
      'draft', (tester) async {
    final drafts = MemoryRecordDraftRepository();
    await drafts.save(
      testUser.uid,
      testHouseholdId,
      RecordDraft(
        kind: TransactionKind.income,
        expression: '777',
        occurredOn: CalendarDay(2026, 11, 20),
        minuteOfDay: 600,
        note: 'nháp cũ',
      ),
    );
    await _open(
      tester,
      date: CalendarDay(2026, 11, 23),
      account: bankId,
      drafts: drafts,
    );

    expect(find.byKey(recordRestored), findsNothing);
    expect(find.text('nháp cũ'), findsNothing);
  });

  testWidgets('nothing changed: ✕ closes at once, with no question', (
    tester,
  ) async {
    final router = await _open(
      tester,
      date: CalendarDay(2026, 11, 23),
      account: bankId,
    );
    expect(currentPath(router), startsWith('/transaction/new/expense'));

    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();

    expect(find.text(vi.recordDiscardTitle), findsNothing);
    expect(find.byKey(recordAmount), findsNothing);
  });

  testWidgets('saving records the day of the heading', (tester) async {
    final server = _seeded();
    await _open(
      tester,
      date: CalendarDay(2026, 11, 20),
      account: bankId,
      server: server,
    );

    await typeOnKeypad(tester, '5k');
    await chooseCategory(tester, travelId);
    await tapShown(tester, find.byKey(recordSave));
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();

    final saved = storedTransactions(server)
        .singleWhere((doc) => doc['amount'] == 5000);
    expect(saved['occurred_on'], '2026-11-20');
    expect(saved['account_id'], bankId);
    expect(saved['kind'], 'expense');
  });

  testWidgets('expanded: the panel opens with the day and the account', (
    tester,
  ) async {
    await pumpRecord(
      tester,
      _seeded(),
      size: expandedSize,
      location: '/accounts/$bankId',
    );

    await tester.tap(find.byKey(const ValueKey('sidebar-record')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('record-form-panel')), findsOneWidget);
    expect(_fieldValue(tester, recordAccount), 'Techcombank');
  });

  testWidgets('[+] on money account details fills the account; elsewhere it '
      'does not', (tester) async {
    final server = _seeded();
    final router = await pumpRecord(
      tester,
      server,
      location: '/accounts/$bankId',
    );

    await tester.tap(find.byKey(fabRecordKey));
    await tester.pumpAndSettle();
    expect(_fieldValue(tester, recordAccount), 'Techcombank');

    router.pop();
    await tester.pumpAndSettle();
    router.go('/home');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(fabRecordKey));
    await tester.pumpAndSettle();
    expect(_fieldValue(tester, recordAccount), 'Ví');
  });
}
