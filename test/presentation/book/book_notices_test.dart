import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_pending_changes_repository.dart';
import 'package:our_money/data/memory/memory_sync_issues_repository.dart';
import 'package:our_money/domain/sync/sync_issues.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_screen.dart';
import 'package:our_money/presentation/book/book_view_switcher.dart';
import 'package:our_money/presentation/shell/app_sidebar_nav.dart';
import 'package:our_money/presentation/sync/pending_sync_pill.dart';

import '../../support/book_harness.dart';
import '../../support/fake_home_screen_hint_service.dart';
import '../../support/fake_household_repository.dart';
import '../../support/shell_harness.dart';
import '../../support/sync_issues_fixtures.dart';

final Finder _sidebar = find.byType(AppSidebarNav);

void main() {
  late AppLocalizations vi;
  late AppLocalizations en;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });
  group('the sync status at the top of the book (UX-DR384)', () {
    testWidgets('0 changes waiting: no line, and never "all up to date"', (
      tester,
    ) async {
      await pumpShell(tester, pendingChanges: MemoryPendingChangesRepository());

      expect(find.byType(PendingSyncPill), findsNothing);
      expect(find.byIcon(Symbols.sync_rounded), findsNothing);
      expect(find.textContaining('đồng bộ'), findsNothing);
    });

    testWidgets('2 changes waiting: "2 Giao dịch chờ đồng bộ" first, as one '
        'labelled node; gone again at 0', (tester) async {
      final semantics = tester.ensureSemantics();
      final pending = MemoryPendingChangesRepository(
        count: 2,
        householdId: testHouseholdId,
      );
      await pumpShell(tester, pendingChanges: pending);

      final line = find.text(vi.homePendingSyncCount(2));
      expect(line, findsOneWidget);
      expect(vi.homePendingSyncCount(2), '2 Giao dịch chờ đồng bộ');
      expect(
        find.ancestor(of: line, matching: find.byType(PendingSyncPill)),
        findsOneWidget,
      );
      // Above the first section.
      expect(
        tester.getBottomLeft(find.byType(PendingSyncPill)).dy,
        lessThan(tester.getTopLeft(find.byType(BookViewSwitcher)).dy),
      );
      expect(find.bySemanticsLabel(vi.homePendingSyncCount(2)), findsOneWidget);

      pending.count = 0;
      await tester.pumpAndSettle();
      expect(find.byType(PendingSyncPill), findsNothing);
      semantics.dispose();
    });

    testWidgets('expanded: the book and the sidebar each have their line', (
      tester,
    ) async {
      await pumpShell(
        tester,
        size: expandedSize,
        pendingChanges: MemoryPendingChangesRepository(
          count: 2,
          householdId: testHouseholdId,
        ),
      );

      expect(find.text(vi.homePendingSyncCount(2)), findsOneWidget);
      expect(
        find.descendant(
          of: _sidebar,
          matching: find.text(vi.pendingSyncCount(2)),
        ),
        findsOneWidget,
      );
      expect(vi.pendingSyncCount(2), '2 thay đổi chờ đồng bộ');
    });

    testWidgets('in English, with 200% text at 360: nothing overflows', (
      tester,
    ) async {
      await pumpShell(
        tester,
        locale: const Locale('en'),
        textScale: 2,
        pendingChanges: MemoryPendingChangesRepository(
          count: 2,
          householdId: testHouseholdId,
        ),
      );

      expect(find.text(en.homePendingSyncCount(2)), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the book counts only the household shown; the sidebar counts '
        'every household', (tester) async {
      final pending = MemoryPendingChangesRepository()
        ..setCount('019b0000-0000-7000-8000-000000000009', 3);
      await pumpShell(tester, size: expandedSize, pendingChanges: pending);

      expect(find.byType(BookBody), findsOneWidget);
      expect(find.text(vi.homePendingSyncCount(3)), findsNothing);
      expect(
        find.descendant(
          of: _sidebar,
          matching: find.text(vi.pendingSyncCount(3)),
        ),
        findsOneWidget,
      );

      pending.setCount(testHouseholdId, 2);
      await tester.pumpAndSettle();
      expect(find.text(vi.homePendingSyncCount(2)), findsOneWidget);
      expect(
        find.descendant(
          of: _sidebar,
          matching: find.text(vi.pendingSyncCount(5)),
        ),
        findsOneWidget,
      );
    });

    testWidgets('in Safari on an iPhone, a change waiting for over a day: '
        'the warning band says it, and the book has no line', (tester) async {
      await pumpShell(
        tester,
        pendingChanges: MemoryPendingChangesRepository(
          count: 2,
          householdId: testHouseholdId,
          oldestPendingAt: testNow.subtract(const Duration(hours: 25)),
        ),
        homeScreenHint: FakeHomeScreenHintService(wasShown: true),
      );

      expect(find.text(vi.homePendingSyncCount(2)), findsNothing);
      expect(find.byType(PendingSyncPill), findsNothing);
      expect(find.textContaining(vi.staleSyncWarning(2)), findsOneWidget);
    });
  });

  group('"N thay đổi cần xem lại" (Story 3.12)', () {
    MemorySyncIssuesRepository twoToReview() => MemorySyncIssuesRepository(
      issues: SyncIssues(
        rejected: [
          refusedChange(
            'w1',
            reason: RejectReason.olderEdit,
            transactions: [bookExpense],
            announced: true,
          ),
          refusedChange(
            'w2',
            reason: RejectReason.unknown,
            transactions: [bookIncome],
            announced: true,
          ),
        ],
      ),
    );

    testWidgets('a row of at least 48dp with the error icon and the count; '
        'a tap opens the review', (tester) async {
      final router = await pumpBook(
        tester,
        overrides: [syncIssuesOverride(twoToReview())],
      );
      final row = find.byKey(const ValueKey('book-sync-review'));
      expect(row, findsOneWidget);
      expect(
        find.descendant(of: row, matching: find.text(vi.syncReviewCount(2))),
        findsOneWidget,
      );
      expect(vi.syncReviewCount(2), '2 thay đổi cần xem lại');
      expect(
        find.descendant(of: row, matching: find.byIcon(Symbols.error_rounded)),
        findsOneWidget,
      );
      expect(tester.getSize(row).height, greaterThanOrEqualTo(48));
      // One button for screen readers, as the other tappable rows.
      final semantics = tester.ensureSemantics();
      await tester.pump();
      expect(
        tester.getSemantics(row),
        isSemantics(
          label: vi.syncReviewCount(2),
          isButton: true,
          hasTapAction: true,
        ),
      );
      semantics.dispose();
      // Above the first section.
      expect(
        tester.getBottomLeft(row).dy,
        lessThan(tester.getTopLeft(find.byType(BookViewSwitcher)).dy),
      );

      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(currentPath(router), '/sync-review');
    });

    testWidgets('nothing to review: no row', (tester) async {
      await pumpBook(
        tester,
        overrides: [syncIssuesOverride(MemorySyncIssuesRepository())],
      );
      expect(find.byKey(const ValueKey('book-sync-review')), findsNothing);
    });

    testWidgets('the row shows with the Safari warning too', (tester) async {
      await pumpBook(
        tester,
        pending: MemoryPendingChangesRepository(
          count: 2,
          householdId: testHouseholdId,
          oldestPendingAt: testNow.subtract(const Duration(hours: 25)),
        ),
        overrides: [
          syncIssuesOverride(twoToReview()),
          homeScreenHintServiceProvider.overrideWithValue(
            FakeHomeScreenHintService(wasShown: true),
          ),
        ],
      );
      expect(find.byType(PendingSyncPill), findsNothing);
      expect(find.byKey(const ValueKey('book-sync-review')), findsOneWidget);
    });
  });
}
