import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/recurring/recurring_rule.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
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
    expect(find.text('Học phí'), findsOneWidget);
    expect(find.text('2.000.000 ₫ · Ví'), findsOneWidget);
    expect(find.text('Mỗi 1 tháng, từ 05/01'), findsOneWidget);
    // A transfer: "Nguồn → Đích", the amount alone, every 2 weeks.
    expect(find.text('Bank → Ví'), findsOneWidget);
    expect(find.text('500.000 ₫'), findsOneWidget);
    expect(find.text('Mỗi 2 tuần, từ 10/02'), findsOneWidget);
    expect(find.text('Mỗi 1 năm, từ 01/03'), findsOneWidget);
    // A category that is gone.
    expect(find.text(_vi.bookMissingCategory), findsOneWidget);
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
