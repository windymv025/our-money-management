// S11 and the event link (Story 15.3): the "Đám tiệc" chip on the Chi and Thu
// tabs, its picker, saving the link, keeping it on edit and copy, dropping it
// for a transfer, restoring it from a draft and opening S11 from S49.

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/router.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/data/memory/memory_record_draft_repository.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/record_draft.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';

import '../../support/fake_auth_service.dart';
import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/record_harness.dart';

const ValueKey<String> _eventChip = ValueKey('record-form-event');
const ValueKey<String> _eventSearch = ValueKey('record-event-search');
const ValueKey<String> _eventNone = ValueKey('record-event-none');

final AppLocalizations vi = lookupAppLocalizations(fallbackLocale);

/// "Cưới Hà" on 20/12/2026 (upcoming), "Tân gia" on 05/11/2026 (past),
/// "Đã xoá" deleted.
MemoryLedgerServer _seeded({bool lastUsed = true}) {
  final server = MemoryLedgerServer();
  seedRecordLedger(server);
  if (lastUsed) seedLastUsed(server, walletId);
  seedEvent(server, event('ev-wedding', name: 'Cưới Hà'));
  seedEvent(
    server,
    event(
      'ev-house',
      name: 'Tân gia',
      eventType: EventType.housewarming,
      startsOn: CalendarDay(2026, 11, 5),
    ),
  );
  seedEvent(
    server,
    event('ev-dead', name: 'Đã xoá', deletedAt: DateTime.utc(2026, 11, 20)),
  );
  return server;
}

String _chipText(WidgetTester tester) => tester
    .widget<Text>(
      find.descendant(of: find.byKey(_eventChip), matching: find.byType(Text)),
    )
    .data!;

Future<void> _pickEvent(WidgetTester tester, String id) async {
  await tapShown(tester, find.byKey(_eventChip));
  await tapShown(tester, find.byKey(ValueKey('record-event-$id')));
}

Future<void> _tapKind(WidgetTester tester, String label) async {
  final tab = find.descendant(
    of: find.byKey(recordKind),
    matching: find.text(label),
  );
  await tester.ensureVisible(tab);
  await tester.pumpAndSettle();
  await tester.tap(tab);
  await tester.pumpAndSettle();
}

Map<String, Object?> _created(MemoryLedgerServer server) =>
    storedTransactions(server).where((doc) => doc['id'] != 'tx-before').single;

void main() {
  testWidgets('the chip is on the Chi and Thu tabs and not on Chuyển khoản', (
    tester,
  ) async {
    await pumpRecord(tester, _seeded(), location: '/transaction/new/expense');

    expect(find.byKey(_eventChip), findsOneWidget);
    expect(_chipText(tester), vi.recordEvent);

    await _tapKind(tester, 'Thu');
    expect(find.byKey(_eventChip), findsOneWidget);

    await _tapKind(tester, vi.recordKindTransfer);
    expect(find.byKey(_eventChip), findsNothing);
  });

  testWidgets('the picker lists the upcoming events first, then the recent '
      'ones, never a deleted event', (tester) async {
    await pumpRecord(tester, _seeded(), location: '/transaction/new/expense');
    await tapShown(tester, find.byKey(_eventChip));

    expect(find.text(vi.recordEventUpcomingHeading), findsOneWidget);
    expect(find.text(vi.recordEventRecentHeading), findsOneWidget);
    expect(find.text('Cưới Hà'), findsOneWidget);
    expect(find.text('Tân gia'), findsOneWidget);
    expect(find.text('Đã xoá'), findsNothing);
    expect(
      tester.getTopLeft(find.text('Cưới Hà')).dy,
      lessThan(tester.getTopLeft(find.text('Tân gia')).dy),
    );
    // Nothing chosen yet: no row that clears.
    expect(find.byKey(_eventNone), findsNothing);
  });

  testWidgets('the search narrows the list, without case or diacritics', (
    tester,
  ) async {
    await pumpRecord(tester, _seeded(), location: '/transaction/new/expense');
    await tapShown(tester, find.byKey(_eventChip));

    await tester.enterText(find.byKey(_eventSearch), 'TAN GIA');
    await tester.pumpAndSettle();
    expect(find.text('Tân gia'), findsOneWidget);
    expect(find.text('Cưới Hà'), findsNothing);

    await tester.enterText(find.byKey(_eventSearch), 'zzz');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('record-event-no-match')), findsOneWidget);
  });

  testWidgets('a household without events says so and has no search', (
    tester,
  ) async {
    final server = MemoryLedgerServer();
    seedRecordLedger(server);
    seedLastUsed(server, walletId);
    await pumpRecord(tester, server, location: '/transaction/new/expense');
    await tapShown(tester, find.byKey(_eventChip));

    expect(find.byKey(const ValueKey('record-event-empty')), findsOneWidget);
    expect(find.byKey(_eventSearch), findsNothing);
  });

  testWidgets('choosing an event and saving writes event_id', (tester) async {
    final server = _seeded();
    await pumpRecord(tester, server, location: '/transaction/new/expense');
    await typeOnKeypad(tester, '500k');
    await chooseCategory(tester, travelId);
    await _pickEvent(tester, 'ev-wedding');

    expect(_chipText(tester), vi.recordEventNamed('Cưới Hà'));

    await tester.tap(find.byKey(recordSave));
    await tester.pumpAndSettle();

    final created = _created(server);
    expect(created['event_id'], 'ev-wedding');
    expect(created['kind'], 'expense');
    expect(created['amount'], 500000);
  });

  testWidgets('an income is linked too, and the choice can be cleared', (
    tester,
  ) async {
    final server = _seeded();
    await pumpRecord(tester, server, location: '/transaction/new/income');
    await typeOnKeypad(tester, '1000k');
    await chooseCategory(tester, salaryId);
    await _pickEvent(tester, 'ev-house');
    expect(_chipText(tester), vi.recordEventNamed('Tân gia'));

    await tapShown(tester, find.byKey(_eventChip));
    await tapShown(tester, find.byKey(_eventNone));
    expect(_chipText(tester), vi.recordEvent);

    await _pickEvent(tester, 'ev-wedding');
    await tester.tap(find.byKey(recordSave));
    await tester.pumpAndSettle();

    expect(_created(server)['event_id'], 'ev-wedding');
    expect(_created(server)['kind'], 'income');
  });

  testWidgets('a transaction saved without an event has none', (tester) async {
    final server = _seeded();
    await pumpRecord(tester, server, location: '/transaction/new/expense');
    await typeOnKeypad(tester, '500k');
    await chooseCategory(tester, travelId);
    await tester.tap(find.byKey(recordSave));
    await tester.pumpAndSettle();

    expect(_created(server)['event_id'], isNull);
  });

  testWidgets('changing to Chuyển khoản drops the event and says so', (
    tester,
  ) async {
    await pumpRecord(tester, _seeded(), location: '/transaction/new/expense');
    await _pickEvent(tester, 'ev-wedding');

    final transfer = find.descendant(
      of: find.byKey(recordKind),
      matching: find.text(vi.recordKindTransfer),
    );
    await tester.ensureVisible(transfer);
    await tester.pumpAndSettle();
    await tester.tap(transfer);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(vi.recordEventDropped), findsOneWidget);
    await tester.pumpAndSettle();

    await _tapKind(tester, 'Chi');
    expect(_chipText(tester), vi.recordEvent);
  });

  testWidgets('the form with an event is dirty: closing asks to discard', (
    tester,
  ) async {
    await pumpRecord(tester, _seeded(), location: '/transaction/new/expense');
    await _pickEvent(tester, 'ev-wedding');

    await tester.tap(find.byTooltip(vi.commonClose));
    await tester.pumpAndSettle();

    expect(find.text(vi.recordDiscardTitle), findsOneWidget);
  });

  group('edit and copy', () {
    MemoryLedgerServer linked({String eventId = 'ev-wedding'}) {
      final server = _seeded();
      seedTransaction(
        server,
        expense(
          'tx-linked',
          amount: vnd(120000),
          createdBy: testUser.uid,
          categoryId: travelId,
          account: owned(walletId),
          eventId: eventId,
        ),
      );
      return server;
    }

    testWidgets('an edit shows the event, keeps it on save and can clear it', (
      tester,
    ) async {
      final server = linked();
      await pumpRecord(tester, server, location: '/transaction/edit/tx-linked');

      expect(_chipText(tester), vi.recordEventNamed('Cưới Hà'));

      await tester.ensureVisible(find.byKey(recordNote));
      await tester.enterText(find.byKey(recordNote), 'đổi');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(recordSave));
      await tester.pumpAndSettle();
      expect(
        server.document(
          'households/$testHouseholdId/transactions/tx-linked',
        )!['event_id'],
        'ev-wedding',
      );
    });

    testWidgets('an edit can take the event off', (tester) async {
      final server = linked();
      await pumpRecord(tester, server, location: '/transaction/edit/tx-linked');
      await tapShown(tester, find.byKey(_eventChip));
      await tapShown(tester, find.byKey(_eventNone));
      await tester.tap(find.byKey(recordSave));
      await tester.pumpAndSettle();

      expect(
        server.document(
          'households/$testHouseholdId/transactions/tx-linked',
        )!['event_id'],
        isNull,
      );
    });

    testWidgets('an edit of a transaction of a deleted event reads "(đã xoá)" '
        'and keeps it', (tester) async {
      final server = linked(eventId: 'ev-dead');
      await pumpRecord(tester, server, location: '/transaction/edit/tx-linked');

      expect(
        _chipText(tester),
        vi.recordEventNamed(vi.recordEventDeletedName('Đã xoá')),
      );

      await tester.ensureVisible(find.byKey(recordNote));
      await tester.enterText(find.byKey(recordNote), 'ghi chú');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(recordSave));
      await tester.pumpAndSettle();
      expect(
        server.document(
          'households/$testHouseholdId/transactions/tx-linked',
        )!['event_id'],
        'ev-dead',
      );
    });

    testWidgets('a copy keeps the event while it is not deleted', (
      tester,
    ) async {
      final server = linked();
      await pumpRecord(
        tester,
        server,
        location: AppRoutes.newTransaction(
          TransactionKind.expense,
          copyOfId: 'tx-linked',
        ),
      );

      expect(_chipText(tester), vi.recordEventNamed('Cưới Hà'));
      await tester.tap(find.byKey(recordSave));
      await tester.pumpAndSettle();

      final copies = storedTransactions(server)
          .where((doc) => doc['origin'] == 'copy');
      expect(copies.single['event_id'], 'ev-wedding');
    });

    testWidgets('a copy of a transaction of a deleted event has none', (
      tester,
    ) async {
      final server = linked(eventId: 'ev-dead');
      await pumpRecord(
        tester,
        server,
        location: AppRoutes.newTransaction(
          TransactionKind.expense,
          copyOfId: 'tx-linked',
        ),
      );

      expect(_chipText(tester), vi.recordEvent);
    });
  });

  group('the draft', () {
    testWidgets('keeps the event and restores it', (tester) async {
      final drafts = MemoryRecordDraftRepository();
      await drafts.save(
        testUser.uid,
        testHouseholdId,
        RecordDraft(
          kind: TransactionKind.expense,
          expression: '250000',
          occurredOn: CalendarDay(2026, 11, 24),
          minuteOfDay: 600,
          categoryId: travelId,
          accountId: walletId,
          eventId: 'ev-wedding',
        ),
      );
      await pumpRecord(
        tester,
        _seeded(),
        drafts: drafts,
        location: '/transaction/new/expense',
      );

      expect(find.byKey(recordRestored), findsOneWidget);
      expect(_chipText(tester), vi.recordEventNamed('Cưới Hà'));
    });

    testWidgets('an event deleted since is not restored', (tester) async {
      final drafts = MemoryRecordDraftRepository();
      await drafts.save(
        testUser.uid,
        testHouseholdId,
        RecordDraft(
          kind: TransactionKind.expense,
          expression: '250000',
          occurredOn: CalendarDay(2026, 11, 24),
          minuteOfDay: 600,
          eventId: 'ev-dead',
        ),
      );
      await pumpRecord(
        tester,
        _seeded(),
        drafts: drafts,
        location: '/transaction/new/expense',
      );

      expect(_chipText(tester), vi.recordEvent);
    });

    testWidgets('picking an event keeps a draft with it', (tester) async {
      final drafts = MemoryRecordDraftRepository();
      await pumpRecord(
        tester,
        _seeded(),
        drafts: drafts,
        location: '/transaction/new/expense',
      );
      await typeOnKeypad(tester, '5');
      await _pickEvent(tester, 'ev-wedding');

      final draft = await drafts.read(testUser.uid, testHouseholdId);
      expect(draft?.eventId, 'ev-wedding');
    });
  });

  group('opened from S49', () {
    test('the route carries the event and what a planned cost fills in', () {
      final uri = Uri.parse(
        AppRoutes.newTransaction(
          TransactionKind.expense,
          eventId: 'ev-1',
          eventCategoryId: 'cat-1',
          eventNote: 'Tiệc',
          eventAmountMinor: 30000000,
        ),
      );

      expect(uri.path, '/transaction/new/expense');
      expect(uri.queryParameters, {
        'event': 'ev-1',
        'eventCategory': 'cat-1',
        'eventNote': 'Tiệc',
        'eventAmount': '30000000',
      });
      expect(
        Uri.parse(
          AppRoutes.newTransaction(
            TransactionKind.expense,
            eventCategoryId: 'ignored',
          ),
        ).queryParameters,
        isEmpty,
      );
    });

    testWidgets('only the event: the expense tab with the event chosen', (
      tester,
    ) async {
      await pumpRecord(
        tester,
        _seeded(),
        location: AppRoutes.newTransaction(
          TransactionKind.expense,
          eventId: 'ev-wedding',
        ),
      );

      expect(_chipText(tester), vi.recordEventNamed('Cưới Hà'));
      // Not changed yet, so closing needs no question.
      await tester.tap(find.byTooltip(vi.commonClose));
      await tester.pumpAndSettle();
      expect(find.text(vi.recordDiscardTitle), findsNothing);
    });

    testWidgets('a planned cost: the note, the category and the amount are '
        'filled in, the event chosen', (tester) async {
      final server = _seeded();
      await pumpRecord(
        tester,
        server,
        location: AppRoutes.newTransaction(
          TransactionKind.expense,
          eventId: 'ev-wedding',
          eventCategoryId: travelId,
          eventNote: 'Tiệc cưới',
          eventAmountMinor: 3000000,
        ),
      );

      expect(_chipText(tester), vi.recordEventNamed('Cưới Hà'));
      expect(
        tester.widget<TextField>(find.byKey(recordNote)).controller!.text,
        'Tiệc cưới',
      );
      expect(find.text('Đi lại'), findsOneWidget);
      expect(saveLabel(tester), contains('3.000.000'));

      await tester.tap(find.byKey(recordSave));
      await tester.pumpAndSettle();
      final created = _created(server);
      expect(created['event_id'], 'ev-wedding');
      expect(created['category_id'], travelId);
      expect(created['amount'], 3000000);
      expect(created['note'], 'Tiệc cưới');
    });

    testWidgets('a category of the other kind is left out, a deleted event '
        'opens the usual form', (tester) async {
      await pumpRecord(
        tester,
        _seeded(),
        location: AppRoutes.newTransaction(
          TransactionKind.expense,
          eventId: 'ev-dead',
          eventCategoryId: salaryId,
        ),
      );
      expect(_chipText(tester), vi.recordEvent);
    });

    testWidgets('the income tab', (tester) async {
      await pumpRecord(
        tester,
        _seeded(),
        location: AppRoutes.newTransaction(
          TransactionKind.income,
          eventId: 'ev-wedding',
        ),
      );

      expect(_chipText(tester), vi.recordEventNamed('Cưới Hà'));
      final router = GoRouter.of(tester.element(find.byKey(recordKind)));
      expect(router.state.uri.path, '/transaction/new/income');
    });
  });
}
