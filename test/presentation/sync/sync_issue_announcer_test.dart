import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/data/memory/memory_sync_issues_repository.dart';
import 'package:our_money/domain/sync/sync_issues.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';

import '../../support/book_harness.dart';
import '../../support/fake_household_repository.dart';
import '../../support/sync_issues_fixtures.dart';

const ValueKey<String> _snackbar = ValueKey('sync-issue-snackbar');

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
  });

  Future<MemorySyncIssuesRepository> pumpWith(
    WidgetTester tester,
    List<RejectedChange> rejected,
  ) async {
    final repository = MemorySyncIssuesRepository(
      issues: SyncIssues(rejected: rejected),
    );
    await pumpBook(
      tester,
      location: '/home',
      overrides: [syncIssuesOverride(repository)],
    );
    return repository;
  }

  testWidgets('one change refused: "1 thay đổi bị từ chối: <reason>", '
      'once, then marked told', (tester) async {
    final repository = await pumpWith(tester, [
      refusedChange(
        'w1',
        reason: RejectReason.clockSkew,
        transactions: [bookExpense],
      ),
    ]);

    expect(find.byKey(_snackbar), findsOneWidget);
    expect(
      find.text(vi.syncIssueRefusedOne(vi.syncReasonClockSkewTitle)),
      findsOneWidget,
    );
    expect(find.byType(SnackBarAction), findsNothing);
    expect(repository.announced.single.$1, testHouseholdId);
    expect(repository.announced.single.$2, {'w1'});

    // Told: no second snackbar when the issues change again.
    ScaffoldMessenger.of(tester.element(find.byKey(_snackbar)))
        .removeCurrentSnackBar();
    await tester.pumpAndSettle();
    final same = repository.issues;
    repository.issues = SyncIssues(
      rejected: same.rejected,
      receipts: same.receipts,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(_snackbar), findsNothing);
    expect(repository.announced, hasLength(1));
  });

  testWidgets('an older edit: "Bản sửa của bạn không được giữ — xem Lịch '
      'sử sửa"', (tester) async {
    await pumpWith(tester, [
      refusedChange(
        'w1',
        reason: RejectReason.olderEdit,
        transactions: [bookExpense],
      ),
    ]);
    expect(
      find.descendant(
        of: find.byKey(_snackbar),
        matching: find.text(vi.syncLostEdit),
      ),
      findsOneWidget,
    );
  });

  testWidgets('several new at once: one snackbar "N thay đổi cần xem lại"', (
    tester,
  ) async {
    final repository = await pumpWith(tester, [
      refusedChange(
        'w1',
        reason: RejectReason.olderEdit,
        transactions: [bookExpense],
      ),
      refusedChange(
        'w2',
        reason: RejectReason.unknown,
        transactions: [bookIncome],
      ),
    ]);
    expect(find.byKey(_snackbar), findsOneWidget);
    expect(find.text(vi.syncReviewCount(2)), findsWidgets);
    expect(repository.announced.single.$2, {'w1', 'w2'});
  });

  testWidgets('a refused change whose reason is not known yet is not told; '
      'nor one told already', (tester) async {
    final repository = await pumpWith(tester, [
      refusedChange('w1', transactions: [bookExpense]),
      refusedChange(
        'w2',
        reason: RejectReason.unknown,
        transactions: [bookIncome],
        announced: true,
      ),
    ]);
    expect(find.byKey(_snackbar), findsNothing);
    expect(repository.announced, isEmpty);
  });
}
