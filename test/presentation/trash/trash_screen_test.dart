import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transaction_use_cases.dart';
import 'package:our_money/domain/transactions/transfer_use_cases.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_skeleton.dart';
import 'package:our_money/presentation/common/money_speech.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/trash/trash_screen.dart';

import '../../support/book_harness.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_household_repository.dart';
import '../../support/record_harness.dart';

const Set<String> _goldenPlatforms = {'linux', 'windows'};

const String _trash = '/household/trash';

Finder _row(String id) => find.byKey(ValueKey('trash-row-$id'));

Finder _restore(String id) => find.byKey(ValueKey('trash-restore-$id'));

/// [transaction] deleted [ago] before [testNow].
Transaction _deleted(Transaction transaction, Duration ago) =>
    switch (transaction) {
      final Income tx => tx.copyWith(deletedAt: testNow.toUtc().subtract(ago)),
      final Expense tx => tx.copyWith(deletedAt: testNow.toUtc().subtract(ago)),
      final Transfer tx => tx.copyWith(
        deletedAt: testNow.toUtc().subtract(ago),
      ),
    };

/// The matrix of the trash: B deleted an hour ago, D 29 days and 1 hour
/// ago, E 31 days ago, and the live A.
List<Transaction> _matrix() => [
  bookExpenseAt('a', bookToday, 9),
  _deleted(bookExpenseAt('b', bookToday, 8), const Duration(hours: 1)),
  _deleted(
    bookExpenseAt('d', bookYesterday, 7),
    const Duration(days: 29, hours: 1),
  ),
  _deleted(bookExpenseAt('e', bookYesterday, 6), const Duration(days: 31)),
];

/// A writer the server always refuses.
final class _RefusingWriter implements LedgerWriter {
  @override
  Future<Result<List<LedgerBatch>, Failure>> write(
    List<LedgerOperation> operations,
  ) async => const Err(PermissionDeniedFailure());
}

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
  });

  testWidgets('the restorable deleted transactions, latest delete first, '
      'each with "Còn N ngày để khôi phục"; one past 30 days is not there', (
    tester,
  ) async {
    await pumpBook(
      tester,
      location: _trash,
      ledger: TestLedger(bookLedger(_matrix())),
    );
    expect(find.text(vi.navTrash), findsWidgets);
    expect(find.text(vi.trashIntro), findsOneWidget);
    expect(_row('b'), findsOneWidget);
    expect(_row('d'), findsOneWidget);
    expect(_row('e'), findsNothing);
    expect(_row('a'), findsNothing);
    expect(
      tester.getTopLeft(_row('b')).dy,
      lessThan(tester.getTopLeft(_row('d')).dy),
    );
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('trash-days-b'))).data,
      vi.trashDaysLeft(30),
    );
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('trash-days-d'))).data,
      vi.trashDaysLeft(1),
    );
    // The row as the book shows it: the category, the note, the day.
    expect(
      find.descendant(of: _row('b'), matching: find.text('Ăn uống')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _row('b'), matching: find.text('Ghi chú b')),
      findsOneWidget,
    );
  });

  testWidgets('the owner and an editor have "Khôi phục"; a viewer sees the '
      'list without it; a private fund side of another member has none', (
    tester,
  ) async {
    final ledger = bookLedger([
      ..._matrix(),
      _deleted(
        (bookTransfer as Transfer).copyWith(
          id: 'pf',
          to: const AccountRef.privateFundOf('m-lan'),
          createdBy: 'uid-lan',
        ),
        const Duration(hours: 2),
      ),
    ]);
    for (final role in [HouseholdRole.owner, HouseholdRole.editor]) {
      await pumpBook(
        tester,
        location: _trash,
        role: role,
        ledger: TestLedger(ledger),
      );
      expect(_restore('b'), findsOneWidget, reason: '$role');
      expect(_restore('d'), findsOneWidget, reason: '$role');
      expect(_row('pf'), findsOneWidget);
      expect(_restore('pf'), findsNothing);
    }
    await pumpBook(
      tester,
      location: _trash,
      role: HouseholdRole.viewer,
      ledger: TestLedger(ledger),
    );
    expect(_row('b'), findsOneWidget);
    expect(find.text(vi.trashRestore), findsNothing);
  });

  testWidgets('screen readers: the row is one node, the book sentence then '
      'the days left; "Khôi phục" says what it restores', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpBook(
      tester,
      location: _trash,
      ledger: TestLedger(bookLedger(_matrix())),
    );
    expect(
      find.bySemanticsLabel(
        RegExp(
          r'^Chi 10\.000 đồng, Ăn uống, Ví, .*, còn 30 ngày để khôi phục$',
        ),
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        vi.trashRestoreSpoken(
          amountSpokenLabel(
            vi,
            AppLanguage.vi,
            const Money(10000, 'VND'),
            AmountTone.expense,
          ),
        ),
      ),
      findsNWidgets(2),
    );
    semantics.dispose();
  });

  testWidgets('"Khôi phục" writes restore, says "Đã khôi phục Giao dịch.", '
      'the row leaves and the focus goes to the next "Khôi phục", the one '
      'before for the last, then the empty state; it is back in the book', (
    tester,
  ) async {
    final server = bookServer([
      _deleted(bookExpenseAt('b', bookToday, 8), const Duration(hours: 1)),
      _deleted(bookExpenseAt('c', bookToday, 7), const Duration(hours: 2)),
      _deleted(bookExpenseAt('d', bookToday, 6), const Duration(hours: 3)),
    ]);
    final router = await pumpRecord(tester, server, location: _trash);
    expect(_row('b'), findsOneWidget);

    Future<void> restore(String id) async {
      await tapShown(tester, _restore(id));
      expect(_row(id), findsNothing);
      expect(
        find.byKey(const ValueKey('trash-restored-snackbar')),
        findsOneWidget,
      );
      expect(find.text(vi.trashRestored), findsOneWidget);
      final doc = storedTransaction(server, id)!;
      expect(doc['write_op'], 'restore');
      expect(doc['deleted_at'], isNull);
    }

    await restore('c');
    expect(hasFocusIn(_restore('d')), isTrue);
    await restore('d');
    expect(hasFocusIn(_restore('b')), isTrue);
    await restore('b');
    expect(find.text(vi.trashEmptyTitle), findsOneWidget);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'RowFocus empty');

    router.go('/book');
    await tester.pumpAndSettle();
    expect(bookRow('b'), findsOneWidget);
  });

  testWidgets('a transfer comes back with the fee deleted together with it', (
    tester,
  ) async {
    final feeId = transferFeeId('tx-ck');
    final server = bookServer([
      _deleted(bookTransfer, const Duration(hours: 1)),
      _deleted(
        (bookFee as Expense).copyWith(id: feeId),
        const Duration(hours: 1),
      ),
    ]);
    await pumpRecord(tester, server, location: _trash);
    expect(_row(feeId), findsNothing);
    expect(
      find.descendant(
        of: _row('tx-ck'),
        matching: find.textContaining('3.300'),
      ),
      findsOneWidget,
    );
    await tapShown(tester, _restore('tx-ck'));
    expect(storedTransaction(server, 'tx-ck')!['deleted_at'], isNull);
    expect(storedTransaction(server, feeId)!['deleted_at'], isNull);
    expect(
      storedTransaction(server, feeId)!['write_id'],
      storedTransaction(server, 'tx-ck')!['write_id'],
    );
  });

  testWidgets('a failure shows in a snackbar; the row stays', (tester) async {
    final server = bookServer([
      _deleted(bookExpenseAt('b', bookToday, 8), const Duration(hours: 1)),
    ]);
    await pumpRecord(
      tester,
      server,
      location: _trash,
      overrides: [
        transactionUseCasesProvider.overrideWithValue(
          TransactionUseCases(_RefusingWriter()),
        ),
      ],
    );
    await tapShown(tester, _restore('b'));
    expect(find.text(vi.failurePermissionDenied), findsOneWidget);
    expect(_row('b'), findsOneWidget);
  });

  testWidgets('empty: "Thùng rác trống" and what the list is for, no '
      'button', (tester) async {
    await pumpBook(
      tester,
      location: _trash,
      ledger: TestLedger(bookLedger([bookExpenseAt('a', bookToday, 9)])),
    );
    expect(find.text(vi.trashEmptyTitle), findsOneWidget);
    expect(find.text(vi.trashEmptyBody), findsOneWidget);
    expect(find.text(vi.trashIntro), findsNothing);
    expect(
      find.descendant(
        of: find.byType(TrashBody),
        matching: find.byWidgetPredicate(
          (widget) => widget is ButtonStyleButton,
        ),
      ),
      findsNothing,
    );
  });

  testWidgets('while the ledger loads: skeleton rows, no progress ring', (
    tester,
  ) async {
    await pumpBook(
      tester,
      location: _trash,
      ledger: TestLedger(bookLedger(_matrix()), loaded: false),
      settle: false,
    );
    expect(
      find.descendant(
        of: find.byType(TrashBody),
        matching: find.byType(BookSkeleton),
      ),
      findsOneWidget,
    );
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('the restore of a transaction of the user on a private fund '
      'side is offered', (tester) async {
    await pumpBook(
      tester,
      location: _trash,
      ledger: TestLedger(
        bookLedger([
          _deleted(
            (bookTransfer as Transfer).copyWith(
              id: 'pf',
              to: const AccountRef.privateFundOf('m-lan'),
              createdBy: testUser.uid,
            ),
            const Duration(hours: 2),
          ),
        ]),
      ),
    );
    expect(_restore('pf'), findsOneWidget);
  });

  testWidgets('S33 compact light golden', (tester) async {
    await pumpBook(
      tester,
      location: _trash,
      ledger: TestLedger(
        bookLedger([
          ..._matrix(),
          _deleted(bookTransfer, const Duration(days: 3)),
          _deleted(
            (bookFee as Expense).copyWith(id: transferFeeId('tx-ck')),
            const Duration(days: 3),
          ),
        ]),
      ),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/trash_compact.png',
      ),
    );
  }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));
}
