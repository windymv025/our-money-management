import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/recurring/recurring_rule.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/amount/amount_input.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/recurring/recurring_form_screen.dart';
import 'package:our_money/presentation/recurring/recurring_screen.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/app_sidebar_nav.dart';

import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/shell_harness.dart';

const String _path = '/household/recurring';

/// The platforms whose golden files are kept: Windows (local) and Linux
/// (CI).
const Set<String> goldenPlatforms = {'linux', 'windows'};

final AppLocalizations _vi = lookupAppLocalizations(fallbackLocale);

Finder _row(String id) => find.byKey(ValueKey('recurring-row-$id'));
Finder get _create => find.byKey(const ValueKey('recurring-create'));

/// Accounts "Ví" and "Bank", the category "Học phí", and three rules:
/// "Học phí" every month from 05/01 on Ví, the transfer Bank → Ví every 2
/// weeks from 10/02, and "Điện" yearly from 01/03 of a category that is no
/// longer there; a deleted rule too.
MemoryLedgerServer _seeded() {
  final server = MemoryLedgerServer();
  seedAccount(server, account('wallet', name: 'Ví', type: AccountType.cash));
  seedAccount(server, account('bank', name: 'Bank'));
  seedCategory(server, category('food', name: 'Học phí'));
  for (final rule in [
    recurringRule('tuition'),
    recurringRule(
      'save',
      kind: TransactionKind.transfer,
      accountId: 'bank',
      toAccountId: 'wallet',
      amount: vnd(500000),
      interval: 2,
      unit: RecurrenceUnit.week,
      startOn: CalendarDay(2026, 2, 10),
    ),
    recurringRule(
      'power',
      categoryId: 'gone-category',
      amount: vnd(900000),
      unit: RecurrenceUnit.year,
      startOn: CalendarDay(2026, 3, 1),
    ),
    recurringRule('removed', deletedAt: seededAt),
  ]) {
    seedRecurringRule(server, rule);
  }
  return server;
}

Future<GoRouter> _pump(
  WidgetTester tester,
  MemoryLedgerServer server, {
  HouseholdRole role = HouseholdRole.owner,
  bool writeLocked = false,
  Size size = compactSize,
  double textScale = 1,
  Locale locale = fallbackLocale,
}) => pumpShell(
  tester,
  location: _path,
  size: size,
  textScale: textScale,
  locale: locale,
  households: FakeHouseholdRepository.owner(
    testHousehold(role: role, writeLocked: writeLocked),
  ),
  ledger: MemoryLedgerBackend(server),
);

void main() {
  testWidgets('lists the live rules by start day, each with what it is, its '
      'amount and its schedule, read as one sentence', (tester) async {
    await _pump(tester, _seeded());

    expect(find.byType(RecurringBody), findsOneWidget);
    final tops = [
      for (final id in ['tuition', 'save', 'power'])
        tester.getTopLeft(_row(id)).dy,
    ];
    for (var i = 1; i < tops.length; i++) {
      expect(tops[i - 1], lessThan(tops[i]));
    }
    expect(_row('removed'), findsNothing);
    // The upcoming section repeats titles, so look inside the rows.
    Finder inRow(String id, String text) =>
        find.descendant(of: _row(id), matching: find.text(text));
    expect(inRow('tuition', 'Học phí'), findsOneWidget);
    expect(inRow('tuition', '2.000.000 ₫ · Ví'), findsOneWidget);
    expect(inRow('tuition', 'Mỗi 1 tháng, từ 05/01'), findsOneWidget);
    // A transfer: "Nguồn → Đích", the amount alone, every 2 weeks.
    expect(inRow('save', 'Bank → Ví'), findsOneWidget);
    expect(inRow('save', '500.000 ₫'), findsOneWidget);
    expect(inRow('save', 'Mỗi 2 tuần, từ 10/02'), findsOneWidget);
    expect(inRow('power', 'Mỗi 1 năm, từ 01/03'), findsOneWidget);
    // A category that is gone.
    expect(inRow('power', _vi.bookMissingCategory), findsOneWidget);
    expect(
      tester.getSemantics(_row('tuition')),
      matchesSemantics(
        label: 'Học phí, 2.000.000 đồng · Ví, Mỗi 1 tháng, từ 05/01',
        isButton: true,
        hasTapAction: true,
      ),
    );
  });

  testWidgets('a rule of the own private zone shows; none of another '
      "member's does", (tester) async {
    final server = _seeded();
    seedPrivateAccount(
      server,
      account(
        'mine',
        name: 'Quỹ riêng',
        type: AccountType.fund,
        visibility: const AccountVisibility.private(testMembershipId),
      ),
    );
    seedRecurringRule(
      server,
      recurringRule('private-one', accountId: 'mine'),
      membershipId: testMembershipId,
    );
    seedRecurringRule(
      server,
      recurringRule('theirs', accountId: 'theirs-fund'),
      membershipId: 'other-membership',
    );
    await _pump(tester, server);
    expect(_row('private-one'), findsOneWidget);
    expect(_row('theirs'), findsNothing);
  });

  testWidgets('the owner creates and opens a rule', (tester) async {
    final router = await _pump(tester, _seeded());

    await tester.tap(_create);
    await tester.pumpAndSettle();
    expect(currentPath(router), '/recurring/new');
    expect(find.byType(RecurringFormScreen), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();

    await tester.tap(_row('tuition'));
    await tester.pumpAndSettle();
    expect(currentPath(router), '/recurring/edit/tuition');
  });

  testWidgets('an editor manages rules too', (tester) async {
    await _pump(tester, _seeded(), role: HouseholdRole.editor);
    expect(_create, findsOneWidget);
  });

  for (final (name, role, locked) in [
    ('a viewer', HouseholdRole.viewer, false),
    ('a locked editor', HouseholdRole.editor, true),
  ]) {
    testWidgets('$name only reads: no button, rows do nothing', (tester) async {
      final router = await _pump(
        tester,
        _seeded(),
        role: role,
        writeLocked: locked,
      );
      expect(_create, findsNothing);
      expect(_row('tuition'), findsOneWidget);
      await tester.tap(_row('tuition'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(currentPath(router), _path);
      expect(
        tester.getSemantics(_row('tuition')),
        isNot(matchesSemantics(isButton: true)),
      );
    });
  }

  testWidgets('no rule: one sentence and the create button for the owner, the '
      'sentence alone for a viewer', (tester) async {
    await _pump(tester, MemoryLedgerServer());
    expect(find.byType(EmptyState), findsOneWidget);
    expect(find.text(_vi.recurringEmptyBody), findsOneWidget);
    expect(_create, findsOneWidget);

    await _pump(tester, MemoryLedgerServer(), role: HouseholdRole.viewer);
    expect(find.text(_vi.recurringEmptyBody), findsOneWidget);
    expect(_create, findsNothing);
  });

  testWidgets('expanded: the sidebar shows Settings selected, and Settings '
      'links to the recurring transactions', (tester) async {
    final router = await _pump(tester, _seeded(), size: expandedSize);
    expect(find.byType(RecurringBody), findsOneWidget);
    final sidebar = tester.widget<AppSidebarNav>(find.byType(AppSidebarNav));
    expect(sidebar.selected, AppDestination.settings);

    router.go(AppDestination.settings.path);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(_vi.navRecurring));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_vi.navRecurring));
    await tester.pumpAndSettle();
    expect(currentPath(router), _path);
  });

  testWidgets('200% text at 360 px does not overflow, vi and en', (
    tester,
  ) async {
    for (final locale in const [Locale('vi'), Locale('en')]) {
      await _pump(tester, _seeded(), textScale: 2, locale: locale);
      expect(tester.takeException(), isNull);
      await _pump(tester, MemoryLedgerServer(), textScale: 2, locale: locale);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('English: "Every 1 month, from Jan 5"', (tester) async {
    await _pump(tester, _seeded(), locale: const Locale('en'));
    expect(find.text('Every 1 month, from Jan 5'), findsOneWidget);
    expect(find.text('Every 2 weeks, from Feb 10'), findsOneWidget);
  });

  group('upcoming occurrences (Story 8.3)', () {
    // Today is 2026-11-24: the tuition (the 5th of each month) is next on
    // 2026-12-05.
    final nextTuition = CalendarDay(2026, 12, 5);
    String txId(String ruleId, CalendarDay day) =>
        recurringOccurrenceId(ruleId, day.iso);
    Finder upcoming(String id, CalendarDay day) =>
        find.byKey(ValueKey('recurring-upcoming-${txId(id, day)}'));
    Finder skip(String id, CalendarDay day) =>
        find.byKey(ValueKey('recurring-skip-$id-${day.iso}'));
    Finder editOne(String id, CalendarDay day) =>
        find.byKey(ValueKey('recurring-edit-occurrence-$id-${day.iso}'));
    String path(MemoryLedgerServer server, String id) =>
        'households/$testHouseholdId/transactions/$id';

    /// Scrolls [button] clear of the top bar, then taps it.
    Future<void> tapScrolled(WidgetTester tester, Finder button) async {
      await tester.ensureVisible(button);
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, 200),
      );
      await tester.pumpAndSettle();
      await tester.tap(button);
    }

    testWidgets('lists the next days of every live rule, sorted by day, '
        'with buttons for the owner', (tester) async {
      await _pump(tester, _seeded());
      expect(find.text(_vi.recurringUpcomingTitle), findsOneWidget);
      expect(upcoming('tuition', nextTuition), findsOneWidget);
      expect(upcoming('tuition', CalendarDay(2027, 2, 5)), findsOneWidget);
      expect(upcoming('tuition', CalendarDay(2027, 3, 5)), findsNothing);
      expect(upcoming('removed', nextTuition), findsNothing);
      expect(skip('tuition', nextTuition), findsOneWidget);
      expect(editOne('tuition', nextTuition), findsOneWidget);
      final tops = [
        for (final day in [
          nextTuition,
          CalendarDay(2027, 1, 5),
          CalendarDay(2027, 2, 5),
        ])
          tester.getTopLeft(upcoming('tuition', day)).dy,
      ];
      expect(tops[0], lessThan(tops[1]));
      expect(tops[1], lessThan(tops[2]));
    });

    testWidgets('a viewer sees the list but no button', (tester) async {
      await _pump(tester, _seeded(), role: HouseholdRole.viewer);
      expect(find.text(_vi.recurringUpcomingTitle), findsOneWidget);
      expect(upcoming('tuition', nextTuition), findsOneWidget);
      expect(find.text(_vi.recurringSkipOccurrence), findsNothing);
      expect(find.text(_vi.recurringEditOccurrence), findsNothing);
    });

    testWidgets('no rule: no upcoming section', (tester) async {
      await _pump(tester, MemoryLedgerServer());
      expect(find.text(_vi.recurringUpcomingTitle), findsNothing);
    });

    testWidgets('skip this one writes the deleted occurrence, shows a '
        'snackbar and leaves the list', (tester) async {
      final server = _seeded();
      await _pump(tester, server);
      final button = skip('tuition', nextTuition);
      await tapScrolled(tester, button);
      await tester.pumpAndSettle();
      final stored = server.document(
        path(server, txId('tuition', nextTuition)),
      );
      expect(stored, isNotNull);
      expect(stored!['deleted_at'], isNotNull);
      expect(stored['origin'], 'recurring');
      expect(find.text(_vi.recurringOccurrenceSkipped), findsOneWidget);
      expect(upcoming('tuition', nextTuition), findsNothing);
      // The next one takes its place in the three.
      expect(upcoming('tuition', CalendarDay(2027, 3, 5)), findsOneWidget);
    });

    testWidgets('edit this one makes the occurrence with the new amount and '
        'note; the others stay', (tester) async {
      final server = _seeded();
      await _pump(tester, server);
      final button = editOne('tuition', nextTuition);
      await tapScrolled(tester, button);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('recurring-occurrence-amount')),
        findsOneWidget,
      );
      // Empty the amount, type 2500000 and a note.
      final amount = tester.widget<AmountInput>(
        find.byKey(const ValueKey('recurring-occurrence-amount')),
      );
      amount.controller
        ..clear()
        ..replaceText('2500000', AppLanguage.vi);
      await tester.enterText(
        find.byKey(const ValueKey('recurring-occurrence-note')),
        'thêm phụ phí',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('recurring-occurrence-save')));
      await tester.pumpAndSettle();
      final stored = server.document(
        path(server, txId('tuition', nextTuition)),
      );
      expect(stored, isNotNull);
      expect(stored!['amount'], 2500000);
      expect(stored['note'], 'thêm phụ phí');
      expect(stored['deleted_at'], isNull);
      expect(
        server.document(path(server, txId('tuition', CalendarDay(2027, 1, 5)))),
        isNull,
      );
      expect(upcoming('tuition', nextTuition), findsNothing);
    });

    testWidgets('the edit dialog cancels without writing', (tester) async {
      final server = _seeded();
      await _pump(tester, server);
      final button = editOne('tuition', nextTuition);
      await tapScrolled(tester, button);
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('recurring-occurrence-cancel')),
      );
      await tester.pumpAndSettle();
      expect(
        server.document(path(server, txId('tuition', nextTuition))),
        isNull,
      );
      expect(upcoming('tuition', nextTuition), findsOneWidget);
    });
  });

  testWidgets('S32 compact light golden', (tester) async {
    await _pump(tester, _seeded());
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/recurring_compact.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
}
