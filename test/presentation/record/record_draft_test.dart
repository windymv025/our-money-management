import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/data/memory/memory_record_draft_repository.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/record_draft.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/segmented_control.dart';
import 'package:our_money/presentation/record/record_fields.dart';
import 'package:our_money/presentation/record/record_form_screen.dart';

import '../../support/fake_auth_service.dart';
import '../../support/fake_household_repository.dart';
import '../../support/record_harness.dart';
import '../../support/shell_harness.dart';

String _vnd(int minor) => formatMoney(Money(minor, 'VND'), AppLanguage.vi);

/// The draft of [testUser] in the test household.
RecordDraft? _draftOf(MemoryRecordDraftRepository drafts) =>
    drafts.stored['${testUser.uid}/$testHouseholdId'];

String _fieldValue(WidgetTester tester, Key key) {
  final field = tester.widget<RecordPickerField>(find.byKey(key));
  return field.value ?? field.placeholder;
}

/// Lets the queued draft writes run.
Future<void> _settleDrafts(WidgetTester tester) async {
  await tester.pumpAndSettle();
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pumpAndSettle();
}

/// Stops the app: its whole tree, providers included, goes away. The next
/// run starts in the foreground (frames are drawn only then).
Future<void> _stopApp(WidgetTester tester) async {
  final state = tester.binding.lifecycleState;
  if (state == AppLifecycleState.paused) {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
  }
  if (state != AppLifecycleState.resumed) {
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  }
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpAndSettle();
}

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
  });

  late MemoryLedgerServer server;
  late MemoryRecordDraftRepository drafts;

  setUp(() {
    server = MemoryLedgerServer();
    seedRecordLedger(server);
    seedLastUsed(server, walletId);
    drafts = MemoryRecordDraftRepository();
  });

  testWidgets('each change keeps a draft; back to the values it opened '
      'with, the draft goes', (tester) async {
    await pumpRecord(tester, server, drafts: drafts);
    await openWithFab(tester);
    expect(_draftOf(drafts), isNull);

    await typeOnKeypad(tester, '5');
    await _settleDrafts(tester);
    expect(_draftOf(drafts)?.expression, '5');
    expect(_draftOf(drafts)?.kind, TransactionKind.expense);
    expect(_draftOf(drafts)?.accountId, walletId);
    expect(_draftOf(drafts)?.occurredOn, CalendarDay(2026, 11, 24));
    expect(_draftOf(drafts)?.minuteOfDay, 10 * 60 + 16);

    await tester.tap(find.byKey(const ValueKey('keypad-key-backspace')));
    await _settleDrafts(tester);
    expect(_draftOf(drafts), isNull);
  });

  testWidgets('the app stopped with the form open: S11 opens by itself '
      'once, with the values and "Đã khôi phục bản nháp chưa lưu"; saving '
      'drops the draft', (tester) async {
    await pumpRecord(tester, server, drafts: drafts);
    await openWithFab(tester);
    await tester.tap(find.text(vi.categoryKindIncome));
    await tester.pumpAndSettle();
    await typeOnKeypad(tester, '350k+42k');
    await chooseCategory(tester, salaryId);
    await chooseAccount(tester, bankId);
    await tester.tap(find.byKey(recordDatePrev));
    await tester.enterText(find.byKey(recordNote), 'Thưởng');
    // The app goes to the background, and is stopped there.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await _settleDrafts(tester);
    final kept = _draftOf(drafts)!;
    expect(kept.note, 'Thưởng');
    expect(kept.kind, TransactionKind.income);

    // A new run of the app.
    await _stopApp(tester);
    final router = await pumpRecord(tester, server, drafts: drafts);
    expect(currentPath(router), '/transaction/new/income');
    expect(find.byType(RecordFormScreen), findsOneWidget);
    expect(find.byKey(recordRestored), findsOneWidget);
    expect(find.text(vi.recordDraftRestored), findsOneWidget);
    final kind = tester.widget<SegmentedControl<TransactionKind>>(
      find.byKey(recordKind),
    );
    expect(kind.selected, TransactionKind.income);
    expect(saveLabel(tester), vi.recordSaveAmount(_vnd(392000)));
    expect(_fieldValue(tester, recordCategory), 'Lương');
    expect(_fieldValue(tester, recordAccount), 'Techcombank');
    expect(find.text(vi.recordDateYesterday('10:16')), findsOneWidget);
    expect(find.text('Thưởng'), findsOneWidget);

    await tester.tap(find.byKey(recordSave));
    await _settleDrafts(tester);
    expect(currentPath(router), '/home');
    expect(_draftOf(drafts), isNull);
    final created = storedTransactions(server)
        .singleWhere((doc) => doc['kind'] == 'income');
    expect(created['amount'], 392000);
    expect(created['note'], 'Thưởng');
    expect(created['occurred_on'], '2026-11-23');
  });

  testWidgets('a restored form asks before closing; "Bỏ" drops the draft, '
      'so the next run opens Home', (tester) async {
    await drafts.save(
      testUser.uid,
      testHouseholdId,
      RecordDraft(
        kind: TransactionKind.expense,
        expression: '5000',
        occurredOn: CalendarDay(2026, 11, 24),
        minuteOfDay: 600,
      ),
    );
    final router = await pumpRecord(tester, server, drafts: drafts);
    expect(currentPath(router), '/transaction/new/expense');
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(find.text(vi.recordDiscardTitle), findsOneWidget);
    await tester.tap(find.text(vi.discardChangesDiscard));
    await _settleDrafts(tester);
    expect(currentPath(router), '/home');
    expect(_draftOf(drafts), isNull);

    await _stopApp(tester);
    final again = await pumpRecord(tester, server, drafts: drafts);
    expect(currentPath(again), '/home');
  });

  testWidgets('opened once per run: back on Home with the draft kept, it '
      'does not open again', (tester) async {
    await drafts.save(
      testUser.uid,
      testHouseholdId,
      RecordDraft(
        kind: TransactionKind.expense,
        expression: '5000',
        occurredOn: CalendarDay(2026, 11, 24),
        minuteOfDay: 600,
      ),
    );
    final households = FakeHouseholdRepository.owner();
    final router = await pumpRecord(
      tester,
      server,
      drafts: drafts,
      households: households,
    );
    expect(currentPath(router), '/transaction/new/expense');
    // Leaving the form without closing it keeps the draft.
    router.go('/home');
    await tester.pumpAndSettle();
    expect(currentPath(router), '/home');
    expect(_draftOf(drafts), isNotNull);

    // The household changes: the resumer looks again, and opens nothing.
    households.emit([testHousehold(name: 'Nhà Minh và Lan')]);
    await tester.pumpAndSettle();
    expect(find.text('Nhà Minh và Lan'), findsWidgets);
    expect(currentPath(router), '/home');
    expect(find.byType(RecordFormScreen), findsNothing);
  });

  testWidgets('a form opened by its link counts as the check of the run: '
      'on Home with the draft kept, it does not open again', (tester) async {
    await drafts.save(
      testUser.uid,
      testHouseholdId,
      RecordDraft(
        kind: TransactionKind.expense,
        expression: '5000',
        occurredOn: CalendarDay(2026, 11, 24),
        minuteOfDay: 600,
      ),
    );
    final router = await pumpRecord(
      tester,
      server,
      drafts: drafts,
      location: '/transaction/new/expense',
    );
    expect(find.byType(RecordFormScreen), findsOneWidget);

    router.go('/home');
    await tester.pumpAndSettle();
    expect(_draftOf(drafts), isNotNull);
    expect(currentPath(router), '/home');
    expect(find.byType(RecordFormScreen), findsNothing);
  });

  testWidgets('a draft wins over the kind of the link, and drops a '
      'category or account that can no longer be chosen', (tester) async {
    await drafts.save(
      testUser.uid,
      testHouseholdId,
      RecordDraft(
        kind: TransactionKind.expense,
        expression: '7000',
        categoryId: giftId,
        accountId: 'acc-gone',
        occurredOn: CalendarDay(2026, 11, 20),
        minuteOfDay: 8 * 60 + 5,
        tags: const ['Tết'],
      ),
    );
    await pumpRecord(
      tester,
      server,
      drafts: drafts,
      location: '/transaction/new/income',
    );
    final kind = tester.widget<SegmentedControl<TransactionKind>>(
      find.byKey(recordKind),
    );
    expect(kind.selected, TransactionKind.expense);
    expect(find.byKey(recordRestored), findsOneWidget);
    expect(_fieldValue(tester, recordCategory), vi.recordPickCategory);
    expect(_fieldValue(tester, recordAccount), vi.recordPickAccount);
    expect(
      find.text(vi.recordDateOther('20/11/2026', '08:05')),
      findsOneWidget,
    );
    expect(find.text(vi.recordTagsCount(1)), findsOneWidget);
  });

  testWidgets('a viewer with a draft left: nothing opens', (tester) async {
    await drafts.save(
      testUser.uid,
      testHouseholdId,
      RecordDraft(
        kind: TransactionKind.expense,
        expression: '5000',
        occurredOn: CalendarDay(2026, 11, 24),
        minuteOfDay: 600,
      ),
    );
    final router = await pumpRecord(
      tester,
      server,
      drafts: drafts,
      role: HouseholdRole.viewer,
    );
    expect(currentPath(router), '/home');
    expect(find.byType(RecordFormScreen), findsNothing);
  });
}
