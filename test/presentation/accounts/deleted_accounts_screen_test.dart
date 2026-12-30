import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_purger.dart';
import 'package:our_money/domain/accounts/account_use_cases.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/deleted_accounts_screen.dart';
import 'package:our_money/presentation/accounts/money_accounts_screen.dart';
import 'package:our_money/presentation/accounts/private_fund_badge.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/write_access_gate.dart';
import 'package:our_money/presentation/shell/app_bottom_nav.dart';
import 'package:our_money/presentation/shell/window_class.dart';

import '../../support/fake_household_repository.dart';
import '../../support/fake_private_receiving_publisher.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/shell_harness.dart';

/// The platforms whose golden files are kept: Windows (local) and Linux
/// (CI).
const Set<String> goldenPlatforms = {'linux', 'windows'};

const String _path = '/money-account/deleted';

/// Noon UTC, so the day is the same in every time zone of the tests.
final DateTime _firstDelete = DateTime.utc(2026, 10, 1, 12);
final DateTime _lastDelete = DateTime.utc(2026, 11, 20, 12);

Finder _row(String id) => find.byKey(ValueKey('deleted-account-$id'));

Finder _restore(String id) =>
    find.byKey(ValueKey('deleted-account-restore-$id'));

Map<String, Object?>? _doc(MemoryLedgerServer server, String path) =>
    server.document('households/$testHouseholdId/$path');

/// A live wallet; Ví cũ deleted first; bank N and its debit card D
/// deleted together later.
MemoryLedgerServer _seeded() {
  final server = MemoryLedgerServer();
  seedGroup(server, accountGroup('G', name: 'Ngân hàng'));
  for (final item in [
    account('W', name: 'Ví', type: AccountType.cash, groupId: 'G'),
    account(
      'old',
      name: 'Ví cũ',
      type: AccountType.cash,
      groupId: 'G',
      deletedAt: _firstDelete,
    ),
    account('N', name: 'Ngân hàng N', groupId: 'G', deletedAt: _lastDelete),
    account(
      'D',
      name: 'Thẻ N',
      type: AccountType.debitCard,
      groupId: 'G',
      sortOrder: 1,
      linkedAccountId: 'N',
      deletedAt: _lastDelete,
    ),
  ]) {
    seedAccount(server, item);
  }
  return server;
}

Future<GoRouter> _pump(
  WidgetTester tester,
  MemoryLedgerServer server, {
  HouseholdRole role = HouseholdRole.owner,
  String location = _path,
  Size size = compactSize,
  double textScale = 1,
  Locale locale = fallbackLocale,
  AccountUseCases? useCases,
  FakePrivateReceivingPublisher? receiving,
  AccountPurger? purger,
}) => pumpShell(
  tester,
  location: location,
  size: size,
  textScale: textScale,
  locale: locale,
  households: FakeHouseholdRepository.owner(testHousehold(role: role)),
  ledger: MemoryLedgerBackend(server),
  overrides: [
    if (useCases != null) accountUseCasesProvider.overrideWithValue(useCases),
    if (purger != null) accountPurgerProvider.overrideWithValue(purger),
    if (receiving != null)
      privateReceivingPublisherProvider.overrideWithValue(receiving),
  ],
);

final class _FailingWriter implements LedgerWriter {
  const new(this.failure);

  final Failure failure;

  @override
  Future<Result<List<LedgerBatch>, Failure>> write(
    List<LedgerOperation> operations,
  ) async => Err(failure);
}

/// Answers [result], and on success marks the account purged like the
/// Command.
final class _FakePurger implements AccountPurger {
  new(this.server, {this.result = const Ok(null)});

  final MemoryLedgerServer server;
  final Result<void, Failure> result;
  final List<String> purged = [];

  @override
  Future<Result<void, Failure>> purge(Account account) async {
    purged.add(account.id);
    if (result.isOk) {
      seedAccount(server, account.copyWith(purgedAt: _lastDelete));
    }
    return result;
  }
}

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
  });

  testWidgets('"Xoá vĩnh viễn" asks with the count, "Huỷ" does nothing, '
      'confirming purges the account and it leaves the list', (tester) async {
    final server = _seeded();
    seedTransaction(
      server,
      expense('e1', amount: vnd(1), account: const Owned('old')),
    );
    seedTransaction(
      server,
      income('i1', amount: vnd(1), account: const Owned('old')),
    );
    seedTransaction(
      server,
      transfer(
        't1',
        amount: vnd(1),
        from: const Owned('old'),
        to: const Owned('W'),
      ),
    );
    final purger = _FakePurger(server);
    await _pump(tester, server, purger: purger);
    final button = find.byKey(const ValueKey('deleted-account-purge-old'));
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text(vi.deletedAccountsPurgeTitle('Ví cũ')), findsOneWidget);
    expect(find.text(vi.deletedAccountsPurgeBody(2)), findsOneWidget);
    await tester.tap(find.text(vi.commonCancel));
    await tester.pumpAndSettle();
    expect(purger.purged, isEmpty);

    await tester.tap(button);
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('deleted-account-purge-confirm')),
    );
    await tester.pumpAndSettle();
    expect(purger.purged, ['old']);
    expect(_row('old'), findsNothing);
    expect(find.text(vi.deletedAccountsPurged('Ví cũ')), findsOneWidget);
  });

  testWidgets('a failed purge keeps the account and says why', (tester) async {
    final server = _seeded();
    await _pump(
      tester,
      server,
      purger: _FakePurger(server, result: const Err(NetworkRequiredFailure())),
    );
    await tester.tap(find.byKey(const ValueKey('deleted-account-purge-N')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('deleted-account-purge-confirm')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('account-purge-snackbar')),
      findsOneWidget,
    );
    expect(_row('N'), findsOneWidget);
  });

  testWidgets('a root screen: ✕, no bottom bar; the intro, then the latest '
      'deleted first, with type and day, no balance', (tester) async {
    await _pump(tester, _seeded());
    expect(find.byType(DeletedAccountsScreen), findsOneWidget);
    expect(find.text(vi.deletedAccountsTitle), findsOneWidget);
    expect(find.byType(CloseButton), findsOneWidget);
    expect(find.byType(AppBottomNav), findsNothing);
    expect(find.text(vi.deletedAccountsIntro), findsOneWidget);
    expect(_row('W'), findsNothing);
    double top(Finder finder) => tester.getTopLeft(finder).dy;
    expect(top(_row('N')), lessThan(top(_row('D'))));
    expect(top(_row('D')), lessThan(top(_row('old'))));
    expect(
      find.descendant(of: _row('old'), matching: find.text('Ví cũ')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _row('old'), matching: find.text(vi.accountTypeCash)),
      findsOneWidget,
    );
    expect(
      find.text(
        vi.deletedAccountsDeletedOn(formatDay(2026, 10, 1, AppLanguage.vi)),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('₫'), findsNothing);
  });

  testWidgets('"Khôi phục" asks nothing: the row leaves, "Đã khôi phục …", '
      'the focus goes to the next button, and S24 has the account again', (
    tester,
  ) async {
    final server = _seeded();
    final router = await _pump(tester, server, location: '/accounts');
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('deleted-accounts-entry')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const ValueKey('deleted-accounts-entry')));
    await tester.pumpAndSettle();
    expect(currentPath(router), _path);

    await tester.tap(_restore('old'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(_row('old'), findsNothing);
    expect(
      find.byKey(const ValueKey('account-restored-snackbar')),
      findsOneWidget,
    );
    expect(find.text(vi.accountRestored('Ví cũ')), findsOneWidget);
    expect(_doc(server, 'accounts/old')!['deleted_at'], isNull);
    expect(_doc(server, 'accounts/old')!['write_op'], 'restore');
    // "old" was the last row: the focus goes to the one before it, the
    // card blocked by its bank has no button, so to N's.
    expect(
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<TextButton>(),
      same(tester.widget<TextButton>(_restore('N'))),
    );

    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(currentPath(router), '/accounts');
    expect(find.byKey(const ValueKey('account-card-old')), findsOneWidget);
  });

  testWidgets('offline: the row leaves at once, the server gets the '
      'restore later', (tester) async {
    final server = _seeded();
    await _pump(tester, server);
    server.reachable = false;
    await tester.tap(_restore('old'));
    await tester.pumpAndSettle();
    expect(_row('old'), findsNothing);
    expect(_doc(server, 'accounts/old')!['deleted_at'], isNotNull);
    server.reachable = true;
    await tester.pumpAndSettle();
    expect(_doc(server, 'accounts/old')!['deleted_at'], isNull);
  });

  testWidgets('a card whose bank is deleted waits for it; restoring the '
      'bank brings both back', (tester) async {
    final server = _seeded();
    await _pump(tester, server);
    expect(_restore('D'), findsNothing);
    expect(
      find.descendant(
        of: _row('D'),
        matching: find.text(vi.deletedAccountsRestoreFirst('Ngân hàng N')),
      ),
      findsOneWidget,
    );
    await tester.tap(_restore('N'));
    await tester.pumpAndSettle();
    expect(_row('N'), findsNothing);
    expect(_row('D'), findsNothing);
    expect(_doc(server, 'accounts/D')!['deleted_at'], isNull);
    expect(_row('old'), findsOneWidget);
  });

  testWidgets('the restore button reads with the account name', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, _seeded());
    expect(
      find.bySemanticsLabel(vi.deletedAccountsRestoreLabel('Ví cũ')),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('a failure shows in a snackbar and the row stays', (
    tester,
  ) async {
    final server = _seeded();
    await _pump(
      tester,
      server,
      useCases: AccountUseCases(
        const _FailingWriter(PermissionDeniedFailure()),
      ),
    );
    await tester.tap(_restore('old'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('account-restore-failed-snackbar')),
      findsOneWidget,
    );
    expect(_row('old'), findsOneWidget);
    expect(_doc(server, 'accounts/old')!['deleted_at'], isNotNull);
  });

  testWidgets('nothing deleted: the empty state', (tester) async {
    final server = MemoryLedgerServer();
    seedAccount(server, account('W', name: 'Ví'));
    await _pump(tester, server);
    expect(
      find.byKey(const ValueKey('deleted-accounts-empty')),
      findsOneWidget,
    );
    expect(find.byType(EmptyState), findsOneWidget);
    expect(find.text(vi.deletedAccountsEmptyTitle), findsOneWidget);
  });

  testWidgets('opened by its link, ✕ goes to S24', (tester) async {
    final router = await _pump(tester, _seeded());
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(currentPath(router), '/accounts');
    expect(find.byType(MoneyAccountsBody), findsOneWidget);
  });

  testWidgets('viewer: the gate says so and nothing restores', (tester) async {
    await _pump(tester, _seeded(), role: HouseholdRole.viewer);
    expect(find.byType(WriteAccessLostBand), findsOneWidget);
    expect(tester.widget<TextButton>(_restore('old')).onPressed, isNull);
  });

  testWidgets('editor: no band (they manage their own private funds), but a '
      'shared account does not restore (Story 6.1)', (tester) async {
    await _pump(tester, _seeded(), role: HouseholdRole.editor);
    expect(find.byType(WriteAccessLostBand), findsNothing);
    expect(tester.widget<TextButton>(_restore('old')).onPressed, isNull);
  });

  testWidgets('an editor restores their own deleted private fund, which has '
      'the badge and becomes the default receiving fund (Story 6.1)', (
    tester,
  ) async {
    final server = _seeded();
    seedPrivateAccount(
      server,
      account(
        'FP',
        name: 'Tiết kiệm',
        type: AccountType.fund,
        deletedAt: _lastDelete,
        visibility: const AccountVisibility.private(testMembershipId),
      ),
    );
    final receiving = FakePrivateReceivingPublisher();
    await _pump(
      tester,
      server,
      role: HouseholdRole.editor,
      receiving: receiving,
    );
    expect(
      find.descendant(of: _row('FP'), matching: find.byType(PrivateFundBadge)),
      findsOneWidget,
    );
    // Screen readers hear the name once, in the owner label of the badge.
    final handle = tester.ensureSemantics();
    final label = tester
        .getSemantics(
          find
              .descendant(of: _row('FP'), matching: find.byType(MergeSemantics))
              .first,
        )
        .label;
    expect(label, startsWith(vi.privateFundOwnerLabel('Tiết kiệm')));
    expect('Tiết kiệm'.allMatches(label), hasLength(1));
    handle.dispose();
    expect(tester.widget<TextButton>(_restore('FP')).onPressed, isNotNull);
    await tester.tap(_restore('FP'));
    await tester.pumpAndSettle();
    const zone = 'private/$testMembershipId';
    expect(_doc(server, '$zone/accounts/FP')!['deleted_at'], isNull);
    expect(_doc(server, zone)!['default_receiving_fund_id'], 'FP');
    expect(receiving.calls, [(accepts: true, currency: 'VND')]);
    expect(_row('FP'), findsNothing);
  });

  testWidgets('a progress ring until the ledger has loaded', (tester) async {
    final server = _seeded()..reachable = false;
    await pumpShell(
      tester,
      location: _path,
      households: FakeHouseholdRepository.owner(testHousehold()),
      ledger: MemoryLedgerBackend(server),
      settle: false,
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(_row('old'), findsNothing);
  });

  testWidgets('expanded: the cards are at most as wide as S25', (tester) async {
    await _pump(tester, _seeded(), size: expandedSize);
    expect(
      tester.getSize(_row('old')).width,
      lessThanOrEqualTo(mediumMaxContentWidth),
    );
  });

  testWidgets('200% text at 360, in both languages: no overflow', (
    tester,
  ) async {
    for (final locale in AppLocalizations.supportedLocales) {
      await _pump(tester, _seeded(), textScale: 2, locale: locale);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('S28 compact light golden', (tester) async {
    await _pump(tester, _seeded());
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/deleted_accounts_compact.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
}
