import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/data/memory/memory_sync_issues_repository.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/sync/sync_issues.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/edit_history.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/edit_history_section.dart';

import '../../support/book_harness.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/sync_issues_fixtures.dart';

const Set<String> _goldenPlatforms = {'linux', 'windows'};

String _money(int minor) => formatMoney(Money(minor, 'VND'), AppLanguage.vi);

/// The expense of the matrix edited by Lan (392.000 ₫ "Chợ" → 400.000 ₫
/// "Chợ sáng") at 20:10, deleted by Minh at 20:20, restored at 20:30.
final Transaction _edited = (bookExpense as Expense).copyWith(
  amount: vnd(400000),
  note: 'Chợ sáng',
  updatedBy: 'test-uid',
  editedAt: localAt(bookToday, 20, 30),
);

final List<HistoryEntry> _matrixHistory = [
  historyEntry(
    'h-edit',
    before: bookExpense,
    after: _edited,
    by: 'uid-lan',
    at: localAt(bookToday, 20, 10),
  ),
  historyEntry(
    'h-delete',
    op: WriteOp.delete,
    before: _edited,
    after: _edited.copyWith(deletedAt: localAt(bookToday, 20, 20)),
    by: 'test-uid',
    at: localAt(bookToday, 20, 20),
  ),
  historyEntry(
    'h-restore',
    op: WriteOp.restore,
    before: _edited.copyWith(deletedAt: localAt(bookToday, 20, 20)),
    after: _edited,
    by: 'test-uid',
    at: localAt(bookToday, 20, 30),
  ),
];

LedgerSnapshot _ledger({
  List<Transaction>? transactions,
  List<HistoryEntry> history = const [],
}) => LedgerSnapshot(
  accounts: bookAccounts,
  categories: bookCategories,
  transactions: transactions ?? [_edited, bookIncome, bookTransfer, bookFee],
  history: history,
);

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
  });

  Future<void> pumpHistory(
    WidgetTester tester, {
    String id = 'tx-chi',
    LedgerSnapshot? ledger,
    MemorySyncIssuesRepository? issues,
  }) async {
    await pumpBook(
      tester,
      location: '/book/transaction/$id',
      ledger: TestLedger(ledger ?? _ledger(history: _matrixHistory)),
      overrides: [syncIssuesOverride(issues ?? MemorySyncIssuesRepository())],
    );
    await tester.ensureVisible(find.byKey(const ValueKey('edit-history')));
    await tester.pumpAndSettle();
  }

  testWidgets('"Lịch sử sửa": restore, delete, the edit with amount and note '
      'before → after, then "Tạo", latest first', (tester) async {
    await pumpHistory(tester);

    expect(find.text(vi.editHistoryTitle), findsOneWidget);
    final headings = [
      'Khôi phục · Minh · 24/11/2026, 20:30',
      'Xoá · Minh · 24/11/2026, 20:20',
      'Sửa · Lan · 24/11/2026, 20:10',
      'Tạo · Lan · 24/11/2026, 20:06',
    ];
    final tops = [
      for (final heading in headings) tester.getTopLeft(find.text(heading)).dy,
    ];
    expect(tops, orderedEquals([...tops]..sort()));
    expect(
      find.text('Số tiền: ${_money(392000)} → ${_money(400000)}'),
      findsOneWidget,
    );
    expect(find.text('Ghi chú: Chợ → Chợ sáng'), findsOneWidget);
    // Delete and restore change no field line.
    expect(find.textContaining('→'), findsNWidgets(2));
    expect(find.text(vi.editHistoryNotKept), findsNothing);
  });

  testWidgets('a change confirmed from an AI proposal reads "(qua AI)"; the '
      'creation of an AI transaction too (Story 14.4)', (tester) async {
    final byAi = (bookExpense as Expense).copyWith(
      origin: TransactionOrigin.ai,
      proposalId: 'p1',
    );
    final edited = byAi.copyWith(
      note: 'Qua AI',
      updatedBy: 'test-uid',
      editedAt: localAt(bookToday, 20, 10),
    );
    await pumpHistory(
      tester,
      ledger: _ledger(
        transactions: [edited],
        history: [
          historyEntry(
            'h-ai',
            before: byAi,
            after: edited,
            by: 'test-uid',
            at: localAt(bookToday, 20, 10),
            via: 'ai',
          ),
        ],
      ),
    );
    expect(
      find.text(
        '${vi.editHistoryViaAi(vi.editHistoryUpdate)} · Minh · 24/11/2026, 20:10',
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        '${vi.editHistoryViaAi(vi.editHistoryCreate)} · Lan · 24/11/2026, 20:06',
      ),
      findsOneWidget,
    );
  });

  testWidgets('a move into a private fund (Story 6.5): "Đổi nơi ghi" with '
      'the account before → after; a move into the shared book reads as '
      '"Tạo" with what it holds', (tester) async {
    final moved = (bookExpense as Expense).copyWith(
      account: owned(bookMomoId),
      updatedBy: 'uid-lan',
      editedAt: localAt(bookToday, 20, 10),
    );
    await pumpHistory(
      tester,
      ledger: _ledger(
        transactions: [moved],
        history: [
          historyEntry(
            'h-move',
            op: WriteOp.create,
            before: bookExpense,
            after: moved,
            by: 'uid-lan',
            at: localAt(bookToday, 20, 10),
          ),
          historyEntry(
            'h-back',
            op: WriteOp.moveIn,
            after: moved,
            by: 'uid-lan',
            at: localAt(bookToday, 20, 20),
          ),
        ],
      ),
    );

    expect(
      find.text('${vi.editHistoryMove} · Lan · 24/11/2026, 20:10'),
      findsOneWidget,
    );
    expect(find.text('${vi.recordAccountLabel}: Ví → MoMo'), findsOneWidget);
    expect(find.text('Tạo · Lan · 24/11/2026, 20:20'), findsOneWidget);
    expect(
      find.text('${vi.editHistoryAmount}: ${_money(392000)}'),
      findsOneWidget,
    );
    // Only the move with `before` has a field line.
    expect(find.textContaining('→'), findsOneWidget);
  });

  testWidgets('each entry is one node for screen readers', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpHistory(tester);
    expect(
      find.bySemanticsLabel(
        [
          'Sửa · Lan · 24/11/2026, 20:10',
          'Số tiền: ${_money(392000)} → ${_money(400000)}',
          'Ghi chú: Chợ → Chợ sáng',
        ].join(', '),
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Tạo · Lan · 24/11/2026, 20:06'),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('a new transaction: only "Tạo"', (tester) async {
    await pumpHistory(tester, ledger: _ledger());
    final section = find.byType(EditHistorySection);
    expect(
      find.descendant(of: section, matching: find.textContaining(' · ')),
      findsOneWidget,
    );
    expect(find.text('Tạo · Lan · 24/11/2026, 20:06'), findsOneWidget);
  });

  testWidgets('a transfer: its own entries and those of its fee, '
      '"Phí: …"', (tester) async {
    final feeAfter = bookFee.copyWith(amount: vnd(5000));
    await pumpHistory(
      tester,
      id: 'tx-ck',
      ledger: _ledger(
        transactions: [bookExpense, bookIncome, bookTransfer, feeAfter],
        history: [
          historyEntry(
            'h-ck',
            before: bookTransfer,
            after: bookTransfer,
            by: 'test-uid',
            at: localAt(bookToday, 19),
          ),
          historyEntry(
            'h-fee',
            before: bookFee,
            after: feeAfter,
            by: 'test-uid',
            at: localAt(bookToday, 19),
          ),
        ],
      ),
    );

    expect(find.text('Phí: Sửa · Minh · 24/11/2026, 19:00'), findsOneWidget);
    expect(find.text('Sửa · Minh · 24/11/2026, 19:00'), findsOneWidget);
    expect(
      find.text('Số tiền: ${_money(3300)} → ${_money(5000)}'),
      findsOneWidget,
    );
  });

  testWidgets('a fee added by an edit of its transfer: "Phí: Tạo …" with '
      'its amount and category (epic 3 retro, B6)', (tester) async {
    await pumpHistory(
      tester,
      id: 'tx-ck',
      ledger: _ledger(
        transactions: [bookExpense, bookIncome, bookTransfer, bookFee],
        history: [
          historyEntry(
            'h-fee-added',
            op: WriteOp.create,
            after: bookFee,
            by: 'test-uid',
            at: localAt(bookToday, 19),
          ),
        ],
      ),
    );

    expect(find.text('Phí: Tạo · Minh · 24/11/2026, 19:00'), findsOneWidget);
    expect(find.text('Số tiền: ${_money(3300)}'), findsOneWidget);
    expect(find.text('Danh mục: Phí'), findsOneWidget);
  });

  testWidgets("another member's private fund side reads \"Tài khoản riêng của "
      'Lan" in every version (Story 6.3)', (tester) async {
    final before = (bookTransfer as Transfer).copyWith(
      id: 'tx-lan',
      to: owned(bookWalletId),
    );
    final after = before.copyWith(
      to: const AccountRef.privateFundOf('m-lan'),
      amount: vnd(5000),
    );
    await pumpHistory(
      tester,
      id: 'tx-lan',
      ledger: _ledger(
        transactions: [after],
        history: [
          historyEntry(
            'h-lan',
            before: before,
            after: after,
            by: 'test-uid',
            at: localAt(bookToday, 19),
          ),
        ],
      ),
    );

    expect(
      find.text('${vi.recordToLabel}: Ví → ${vi.bookPrivateFundOf('Lan')}'),
      findsOneWidget,
    );
    expect(find.textContaining(vi.bookOthersPrivateFund), findsNothing);
  });

  testWidgets('a balance adjustment whose category is missing: "Danh mục: '
      '… Điều chỉnh số dư" (Story 6.2)', (tester) async {
    final before = income(
      'tx-adjust',
      amount: vnd(50000),
      categoryId: bookSalaryId,
      account: owned(bookWalletId),
      occurredOn: bookToday,
      occurredAt: localAt(bookToday, 10),
      createdBy: 'test-uid',
      origin: TransactionOrigin.adjustment,
    );
    final after = (before as Income).copyWith(categoryId: 'gone-adjustment');
    await pumpHistory(
      tester,
      id: 'tx-adjust',
      ledger: _ledger(
        transactions: [after],
        history: [
          historyEntry(
            'h-adjust',
            before: before,
            after: after,
            by: 'test-uid',
            at: localAt(bookToday, 19),
          ),
        ],
      ),
    );

    expect(
      find.text('Danh mục: Lương → ${vi.balanceAdjustmentCategoryName}'),
      findsOneWidget,
    );
    expect(find.textContaining(vi.bookMissingCategory), findsNothing);
  });

  testWidgets('a version whose category was deleted reads "Tên (đã xoá)", '
      'a live one has no suffix (Story 3.18)', (tester) async {
    final before = (bookExpense as Expense).copyWith(categoryId: 'gone-cat');
    final after = before.copyWith(categoryId: bookFoodId);
    await pumpHistory(
      tester,
      ledger: LedgerSnapshot(
        accounts: bookAccounts,
        categories: [
          ...bookCategories,
          category(
            'gone-cat',
            name: 'Cũ',
            deletedAt: DateTime.utc(2026, 11),
            replacedBy: bookFoodId,
          ),
        ],
        transactions: [after],
        history: [
          historyEntry(
            'h-cat',
            before: before,
            after: after,
            by: 'test-uid',
            at: localAt(bookToday, 19),
          ),
        ],
      ),
    );
    expect(
      find.text('Danh mục: Cũ${vi.categoryDeletedSuffix} → Ăn uống'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Ăn uống${vi.categoryDeletedSuffix}'),
      findsNothing,
    );
  });

  testWidgets('a version not kept: "Bản sửa không được giữ" with "Không '
      'được giữ"; the user\'s own overwritten edit gets the tag too', (
    tester,
  ) async {
    final mine = _edited.copyWith(note: 'Của Minh');
    final mineAt = localAt(bookToday, 20, 40);
    final lanAt = localAt(bookToday, 20, 41);
    final current = _edited.copyWith(
      note: 'Của Lan',
      updatedBy: 'uid-lan',
      editedAt: lanAt,
    );
    await pumpHistory(
      tester,
      ledger: _ledger(
        transactions: [current, bookIncome, bookTransfer, bookFee],
        history: [
          historyEntry(
            'h-mine',
            before: _edited,
            after: mine,
            by: 'test-uid',
            at: mineAt,
          ),
          historyEntry(
            'h-lan',
            before: _edited,
            after: current,
            by: 'uid-lan',
            at: lanAt,
          ),
          historyEntry(
            'h-lost',
            before: _edited,
            after: _edited.copyWith(note: 'Cũ hơn'),
            by: 'test-uid',
            at: localAt(bookToday, 20, 35),
            rejectedVersion: true,
          ),
        ],
      ),
      issues: MemorySyncIssuesRepository(
        issues: SyncIssues(
          receipts: [
            editReceipt(
              'tx-chi',
              editedAt: mineAt,
              serverUpdatedAt: localAt(bookToday, 20, 45),
              seen: true,
            ),
          ],
        ),
      ),
    );

    expect(
      find.text('Bản sửa không được giữ · Minh · 24/11/2026, 20:35'),
      findsOneWidget,
    );
    expect(find.text(vi.editHistoryNotKept), findsNWidgets(2));
    final mineBlock = find.byKey(const ValueKey('edit-history-h-mine'));
    expect(
      find.descendant(
        of: mineBlock,
        matching: find.text(vi.editHistoryNotKept),
      ),
      findsOneWidget,
    );
    final lanBlock = find.byKey(const ValueKey('edit-history-h-lan'));
    expect(
      find.descendant(of: lanBlock, matching: find.text(vi.editHistoryNotKept)),
      findsNothing,
    );
  });

  testWidgets('empty values read "Trống"', (tester) async {
    final noNote = _edited.copyWith(note: '');
    await pumpHistory(
      tester,
      ledger: _ledger(
        transactions: [noNote, bookIncome, bookTransfer, bookFee],
        history: [
          historyEntry(
            'h1',
            before: _edited,
            after: noNote,
            by: 'test-uid',
            at: localAt(bookToday, 21),
          ),
        ],
      ),
    );
    expect(
      find.text('Ghi chú: Chợ sáng → ${vi.editHistoryEmptyValue}'),
      findsOneWidget,
    );
  });

  testWidgets('S12 with its history, compact light golden', (tester) async {
    await pumpHistory(tester);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/'
        'transaction_detail_history_compact.png',
      ),
    );
  }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));
}
