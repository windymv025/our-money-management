import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/data/memory/memory_sync_issues_repository.dart';
import 'package:our_money/domain/import_export/xlsx_encoder.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/sync/sync_issues.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/transaction_row.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/sync/sync_review_screen.dart';

import '../../support/book_harness.dart';
import '../../support/fake_file_sharer.dart';
import '../../support/fake_household_repository.dart';
import '../../support/shell_harness.dart';
import '../../support/sync_issues_fixtures.dart';

const Set<String> _goldenPlatforms = {'linux', 'windows'};

final DateTime _mineAt = localAt(bookToday, 20, 40);

/// The expense of the matrix, overwritten by Lan at 20:41 while the user's
/// edit of 20:40 reached the server at 20:45.
final Transaction _overwritten = (bookExpense as Expense).copyWith(
  updatedBy: 'uid-lan',
  editedAt: localAt(bookToday, 20, 41),
);

/// The user's income, refused as an older edit, with an account change in
/// the same batch.
final RejectedChange _olderEdit = refusedChange(
  'w-older',
  reason: RejectReason.olderEdit,
  transactions: [bookIncome.copyWith(note: 'Thưởng')],
  documentIds: const ['tx-thu', 'acc-bank'],
  changeCount: 2,
  editedAt: localAt(bookToday, 20, 50),
  announced: true,
);

/// A change refused for a fast clock.
final RejectedChange _skew = refusedChange(
  'w-skew',
  reason: RejectReason.clockSkew,
  transactions: [bookTransfer],
  editedAt: localAt(bookToday, 20, 55),
  announced: true,
);

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
  });

  MemorySyncIssuesRepository issues({
    List<RejectedChange> rejected = const [],
    List<EditReceipt> receipts = const [],
  }) => MemorySyncIssuesRepository(
    issues: SyncIssues(rejected: rejected, receipts: receipts),
  );

  Future<GoRouter> pumpReview(
    WidgetTester tester,
    MemorySyncIssuesRepository repository, {
    Size size = compactSize,
    FakeFileSharer? fileSharer,
  }) => pumpBook(
    tester,
    location: '/sync-review',
    size: size,
    fileSharer: fileSharer,
    ledger: TestLedger(
      LedgerSnapshot(
        accounts: bookAccounts,
        categories: bookCategories,
        transactions: [_overwritten, bookIncome, bookTransfer, bookFee],
      ),
    ),
    overrides: [syncIssuesOverride(repository)],
  );

  EditReceipt overwrittenReceipt() => editReceipt(
    'tx-chi',
    editedAt: _mineAt,
    serverUpdatedAt: localAt(bookToday, 20, 45),
    announced: true,
  );

  testWidgets('nothing to review: "Không có gì cần xem lại"', (tester) async {
    await pumpReview(tester, issues());
    expect(find.text(vi.syncReviewTitle), findsOneWidget);
    expect(find.byType(EmptyState), findsOneWidget);
    expect(find.text(vi.syncReviewEmptyTitle), findsOneWidget);
    expect(find.text(vi.syncReviewEmptyBody), findsOneWidget);
  });

  testWidgets('"Bản sửa không được giữ" lists the overwritten rows; '
      '"Không đồng bộ được" one card per refused change, latest first', (
    tester,
  ) async {
    await pumpReview(
      tester,
      issues(rejected: [_olderEdit, _skew], receipts: [overwrittenReceipt()]),
    );

    expect(find.text(vi.syncReviewOverwrittenHeading), findsOneWidget);
    expect(find.byType(TransactionRow), findsOneWidget);
    expect(
      find.byKey(const ValueKey('sync-review-overwritten-tx-chi')),
      findsOneWidget,
    );
    expect(find.text(vi.syncReviewRejectedHeading), findsOneWidget);
    final skewCard = find.byKey(const ValueKey('sync-review-rejected-w-skew'));
    final olderCard = find.byKey(
      const ValueKey('sync-review-rejected-w-older'),
    );
    expect(
      tester.getTopLeft(skewCard).dy,
      lessThan(tester.getTopLeft(olderCard).dy),
    );
    expect(
      find.descendant(
        of: skewCard,
        matching: find.text(vi.syncReasonClockSkewTitle),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: skewCard,
        matching: find.text(vi.syncReasonClockSkewHint),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: skewCard,
        matching: find.text(vi.syncReviewEditedAt('24/11/2026, 20:55')),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: skewCard,
        matching: find.text(
          vi.syncReviewTransaction(
            vi.bookTransferTag,
            formatMoney(const Money(2000000, 'VND'), AppLanguage.vi),
            vi.bookTransferSides('Techcombank', 'MoMo'),
            '24/11/2026',
          ),
        ),
      ),
      findsOneWidget,
    );
    await tester.ensureVisible(olderCard);
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: olderCard,
        matching: find.text(vi.syncReviewOthers(1)),
      ),
      findsOneWidget,
    );
    // "Xem Lịch sử sửa" only for an older edit.
    expect(
      find.byKey(const ValueKey('sync-review-history-w-older')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('sync-review-history-w-skew')),
      findsNothing,
    );
  });

  testWidgets('"Sao chép" copies the card as plain text and says "Đã sao '
      'chép"', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await pumpReview(tester, issues(rejected: [_skew]));
    await tester.tap(find.byKey(const ValueKey('sync-review-copy-w-skew')));
    await tester.pumpAndSettle();

    expect(copied, isNotNull);
    expect(copied, contains(vi.syncReasonClockSkewTitle));
    expect(copied, contains(vi.syncReviewEditedAt('24/11/2026, 20:55')));
    expect(copied, contains('Techcombank → MoMo'));
    expect(
      find.byKey(const ValueKey('sync-review-copied-snackbar')),
      findsOneWidget,
    );
    expect(find.text(vi.syncReviewCopied), findsOneWidget);
  });

  testWidgets('"Bỏ" asks first ("Huỷ" focused first, keeps it); "Bỏ" '
      'drops it', (tester) async {
    final repository = issues(rejected: [_skew]);
    await pumpReview(tester, repository);
    await tester.tap(find.byKey(const ValueKey('sync-review-drop-w-skew')));
    await tester.pumpAndSettle();
    expect(find.text(vi.syncReviewDropTitle), findsOneWidget);
    expect(find.text(vi.syncReviewDropBody), findsOneWidget);
    final cancel = find.byKey(const ValueKey('sync-review-drop-cancel'));
    expect(hasFocusIn(cancel), isTrue);
    await tester.tap(cancel);
    await tester.pumpAndSettle();
    expect(repository.dropped, isEmpty);
    expect(
      find.byKey(const ValueKey('sync-review-rejected-w-skew')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('sync-review-drop-w-skew')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sync-review-drop-confirm')));
    await tester.pumpAndSettle();
    expect(repository.dropped, [(testHouseholdId, 'w-skew')]);
    expect(find.text(vi.syncReviewEmptyTitle), findsOneWidget);
  });

  testWidgets('"Xuất ra file" shares an .xlsx of the transactions of the card, '
      'names from the ledger, and drops nothing (Story 5.1)', (tester) async {
    final repository = issues(rejected: [_olderEdit, _skew]);
    final sharer = FakeFileSharer();
    await pumpReview(tester, repository, fileSharer: sharer);

    final export = find.byKey(const ValueKey('sync-review-export-w-skew'));
    expect(
      find.descendant(of: export, matching: find.text(vi.exportToFile)),
      findsOneWidget,
    );
    await tester.ensureVisible(export);
    await tester.pumpAndSettle();
    await tester.tap(export);
    await tester.pumpAndSettle();

    final file = sharer.shares.single.single;
    expect(file.name, 'ourmoney-unsynced-2026-11-24.xlsx');
    expect(file.mimeType, xlsxMimeType);
    final archive = ZipDecoder().decodeBytes(file.bytes);
    expect(archive.findFile('xl/worksheets/sheet2.xml'), isNull);
    final sheet = utf8.decode(
      archive.findFile('xl/worksheets/sheet1.xml')!.content,
    );
    expect(sheet, contains('>tx-ck<'));
    expect(sheet, isNot(contains('>tx-thu<')));
    expect(sheet, contains('>Techcombank<'));
    expect(sheet, contains('>${vi.exportColumnDeleted}<'));
    expect(repository.issues.rejected, hasLength(2));
  });

  testWidgets('"Xuất ra file" that fails says "Không tạo được file"', (
    tester,
  ) async {
    await pumpReview(
      tester,
      issues(rejected: [_skew]),
      fileSharer: FakeFileSharer()..succeeds = false,
    );

    final export = find.byKey(const ValueKey('sync-review-export-w-skew'));
    await tester.ensureVisible(export);
    await tester.pumpAndSettle();
    await tester.tap(export);
    await tester.pumpAndSettle();

    expect(find.text(vi.exportFailed), findsOneWidget);
  });

  testWidgets('"Xem Lịch sử sửa" opens S12 of its transaction in the book', (
    tester,
  ) async {
    final router = await pumpReview(tester, issues(rejected: [_olderEdit]));
    await tester.tap(find.byKey(const ValueKey('sync-review-history-w-older')));
    await tester.pumpAndSettle();
    expect(currentPath(router), '/book/transaction/tx-thu');
  });

  testWidgets('"Xem Lịch sử sửa" of a refused fee edit opens S12 of its '
      'transfer', (tester) async {
    final router = await pumpReview(
      tester,
      issues(
        rejected: [
          refusedChange(
            'w-fee',
            reason: RejectReason.olderEdit,
            transactions: [bookFee],
            announced: true,
          ),
        ],
      ),
    );
    await tester.tap(find.byKey(const ValueKey('sync-review-history-w-fee')));
    await tester.pumpAndSettle();
    expect(currentPath(router), '/book/transaction/${bookTransfer.id}');
  });

  testWidgets('back returns to where it was opened from', (tester) async {
    final router = await pumpBook(
      tester,
      location: '/home',
      overrides: [
        syncIssuesOverride(issues(rejected: [_skew])),
      ],
    );
    await tester.tap(find.byKey(const ValueKey('home-sync-review')));
    await tester.pumpAndSettle();
    expect(find.byType(SyncReviewBody), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(currentPath(router), '/home');
  });

  testWidgets('the review, compact light golden', (tester) async {
    await pumpReview(
      tester,
      issues(rejected: [_olderEdit, _skew], receipts: [overwrittenReceipt()]),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/sync_review_compact.png',
      ),
    );
  }, skip: !_goldenPlatforms.contains(Platform.operatingSystem));
}
