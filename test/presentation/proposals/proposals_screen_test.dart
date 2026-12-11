import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/proposals/ai_proposal.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/proposals/proposal_banner.dart';
import 'package:our_money/presentation/proposals/proposal_card_view.dart';
import 'package:our_money/presentation/proposals/proposal_edit_sheet.dart';
import 'package:our_money/presentation/proposals/proposals_screen.dart';
import 'package:our_money/presentation/settings/ai_connections_screen.dart';

import '../../support/book_harness.dart';
import '../../support/fake_household_repository.dart';
import '../../support/fake_proposal_repository.dart';
import '../../support/ledger_seed.dart';
import '../../support/shell_harness.dart';

AiProposal _create(
  String id, {
  int amount = 150000,
  String account = bookWalletId,
  String category = bookFoodId,
  DateTime? expiresAt,
}) => AiProposal(
  id: id,
  action: ProposalAction.create,
  payload: {
    'kind': 'expense',
    'amount': amount,
    'account_id': account,
    'to_account_id': null,
    'category_id': category,
    'occurred_on': '2026-11-23',
    'occurred_time': '08:15',
    'note': 'Phở $id',
    'currency': 'VND',
  },
  clientName: 'Claude Code',
  createdAt: DateTime.utc(2026, 11, 23, 2),
  expiresAt: expiresAt ?? DateTime.utc(2026, 11, 30, 2),
);

AiProposal _edit(
  String id, {
  String target = 'tx-chi',
  DateTime? base,
  Map<String, Object?> payload = const {'amount': 400000},
}) => AiProposal(
  id: id,
  action: ProposalAction.edit,
  targetId: target,
  targetZone: ProposalZone.shared,
  baseEditedAt: base ?? seededAt,
  payload: payload,
  clientName: 'Claude Desktop',
  createdAt: DateTime.utc(2026, 11, 23, 3),
  expiresAt: DateTime.utc(2026, 11, 30, 3),
);

AiProposal _delete(String id, {String target = 'tx-thu', DateTime? base}) =>
    AiProposal(
      id: id,
      action: ProposalAction.delete,
      targetId: target,
      targetZone: ProposalZone.shared,
      baseEditedAt: base ?? seededAt,
      payload: const {},
      clientName: 'Claude Code',
      createdAt: DateTime.utc(2026, 11, 23, 4),
      expiresAt: DateTime.utc(2026, 11, 30, 4),
    );

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
  });

  Future<MemoryLedgerServer> pump(
    WidgetTester tester,
    FakeProposalRepository repository, {
    String? location,
    HouseholdRole role = HouseholdRole.owner,
    Size size = compactSize,
  }) async {
    final server = bookServer();
    await pumpShell(
      tester,
      location: location ?? AppRoutes.proposals,
      size: size,
      households: FakeHouseholdRepository.owner(testHousehold(role: role)),
      ledger: MemoryLedgerBackend(server),
      overrides: [proposalRepositoryProvider.overrideWithValue(repository)],
    );
    // The ledger reads the server a moment after the first frame.
    await tester.pumpAndSettle();
    return server;
  }

  Finder key(Key key) => find.byKey(key);
  Finder card(String id) => find.byKey(ValueKey('proposal-card-$id'));
  Finder inCard(String id, Key key) =>
      find.descendant(of: card(id), matching: find.byKey(key));

  group('the Home banner', () {
    testWidgets('shows how many wait, below the Period card, and opens S42', (
      tester,
    ) async {
      final repository = FakeProposalRepository(
        pending: [
          _create('p1'),
          _edit('p2'),
          _create('old', expiresAt: DateTime.utc(2026, 11, 24)),
        ],
      );
      await pump(tester, repository, location: '/home');
      expect(key(proposalBannerKey), findsOneWidget);
      expect(find.text(vi.proposalBannerCount(2)), findsOneWidget);

      await tester.tap(key(proposalBannerKey));
      await tester.pumpAndSettle();
      expect(card('p1'), findsOneWidget);
      expect(card('p2'), findsOneWidget);
      expect(card('old'), findsNothing);
    });

    testWidgets('is not there when nothing waits', (tester) async {
      await pump(tester, FakeProposalRepository(), location: '/home');
      expect(key(proposalBannerKey), findsNothing);
    });

    testWidgets('a viewer sees it too', (tester) async {
      await pump(
        tester,
        FakeProposalRepository(pending: [_create('p1')]),
        location: '/home',
        role: HouseholdRole.viewer,
      );
      expect(find.text(vi.proposalBannerCount(1)), findsOneWidget);
    });
  });

  testWidgets('S41 has a row that opens S42', (tester) async {
    await pump(
      tester,
      FakeProposalRepository(pending: [_create('p1')]),
      location: AppRoutes.aiConnections,
    );
    expect(key(aiConnectionsProposalsKey), findsOneWidget);
    await tester.tap(key(aiConnectionsProposalsKey));
    await tester.pumpAndSettle();
    expect(card('p1'), findsOneWidget);
  });

  group('S42 cards', () {
    testWidgets('each card has the action, the AI app, the time and the '
        'values; an edit shows before and after', (tester) async {
      await pump(
        tester,
        FakeProposalRepository(
          pending: [_create('p1'), _edit('p2'), _delete('p3')],
        ),
      );
      expect(find.text(vi.proposalActionCreate), findsOneWidget);
      expect(find.text(vi.proposalActionEdit), findsOneWidget);
      expect(find.text(vi.proposalActionDelete), findsOneWidget);
      expect(find.textContaining('Claude Code'), findsNWidgets(2));
      expect(find.textContaining('Claude Desktop'), findsOneWidget);
      expect(find.textContaining('Phở p1'), findsOneWidget);
      // The edit of 392.000 ₫ to 400.000 ₫: "Số tiền: before → after".
      expect(find.textContaining('392.000'), findsOneWidget);
      expect(find.textContaining('400.000'), findsOneWidget);
      expect(find.textContaining('→'), findsWidgets);
      expect(find.text(vi.proposalDeleteSummary), findsOneWidget);
    });

    testWidgets('an empty box says so', (tester) async {
      await pump(tester, FakeProposalRepository());
      expect(key(proposalsEmptyKey), findsOneWidget);
    });

    testWidgets('Xác nhận writes the transaction with origin ai and the '
        'proposal ID, marks it confirmed and says Đã lưu', (tester) async {
      final repository = FakeProposalRepository(pending: [_create('p1')]);
      final server = await pump(tester, repository);
      await tester.tap(inCard('p1', proposalConfirmKey));
      await tester.pumpAndSettle();

      expect(repository.confirmed, ['p1']);
      expect(find.text(vi.proposalSaved), findsOneWidget);
      expect(card('p1'), findsNothing);
      final written = server.paths
          .where((path) => path.contains('/transactions/'))
          .map(server.document)
          .where((doc) => doc!['proposal_id'] == 'p1')
          .single!;
      expect(written['origin'], 'ai');
      expect(written['amount'], 150000);
      expect(written['created_by'], 'test-uid');
    });

    testWidgets('a failed marking keeps the card and says why', (tester) async {
      final repository = FakeProposalRepository(pending: [_create('p1')])
        ..confirmResult = const Err(SyncRejectedFailure());
      await pump(tester, repository);
      await tester.tap(inCard('p1', proposalConfirmKey));
      await tester.pumpAndSettle();
      expect(key(const ValueKey('proposal-failed-snackbar')), findsOneWidget);
      expect(card('p1'), findsOneWidget);
    });

    testWidgets('the values can be edited before confirming', (tester) async {
      final repository = FakeProposalRepository(pending: [_create('p1')]);
      final server = await pump(tester, repository);
      await tester.tap(inCard('p1', proposalEditKey));
      await tester.pumpAndSettle();
      await tester.enterText(key(proposalEditAmountKey), '99000');
      await tester.enterText(key(proposalEditNoteKey), 'Bún');
      await tester.tap(key(proposalEditDoneKey));
      await tester.pumpAndSettle();
      expect(find.textContaining('99.000'), findsOneWidget);

      await tester.tap(inCard('p1', proposalConfirmKey));
      await tester.pumpAndSettle();
      final written = server.paths
          .where((path) => path.contains('/transactions/'))
          .map(server.document)
          .singleWhere((doc) => doc!['proposal_id'] == 'p1')!;
      expect(written['amount'], 99000);
      expect(written['note'], 'Bún');
    });

    testWidgets('a zero amount is refused in the sheet', (tester) async {
      await pump(tester, FakeProposalRepository(pending: [_create('p1')]));
      await tester.tap(inCard('p1', proposalEditKey));
      await tester.pumpAndSettle();
      await tester.enterText(key(proposalEditAmountKey), '0');
      await tester.tap(key(proposalEditDoneKey));
      await tester.pumpAndSettle();
      expect(find.text(vi.proposalAmountInvalid), findsOneWidget);
    });

    testWidgets('Xác nhận of an edit and of a delete write through the '
        'ledger', (tester) async {
      final repository = FakeProposalRepository(
        pending: [_edit('p2'), _delete('p3')],
      );
      final server = await pump(tester, repository);
      await tester.tap(inCard('p2', proposalConfirmKey));
      await tester.pumpAndSettle();
      await tester.tap(inCard('p3', proposalConfirmKey));
      await tester.pumpAndSettle();
      expect(repository.confirmed, ['p2', 'p3']);
      expect(storedTransaction(server, 'tx-chi')!['amount'], 400000);
      expect(storedTransaction(server, 'tx-thu')!['deleted_at'], isNotNull);
    });

    testWidgets('a target edited since warns and needs the review first', (
      tester,
    ) async {
      final repository = FakeProposalRepository(
        pending: [
          _edit('p2', base: seededAt.subtract(const Duration(days: 1))),
        ],
      );
      await pump(tester, repository);
      expect(inCard('p2', proposalWarningKey), findsOneWidget);
      expect(find.text(vi.proposalChangedWarning), findsOneWidget);
      var confirm = tester.widget<FilledButton>(
        inCard('p2', proposalConfirmKey),
      );
      expect(confirm.onPressed, isNull);

      await tester.tap(inCard('p2', proposalReviewedKey));
      await tester.pumpAndSettle();
      confirm = tester.widget<FilledButton>(inCard('p2', proposalConfirmKey));
      expect(confirm.onPressed, isNotNull);
      await tester.tap(inCard('p2', proposalConfirmKey));
      await tester.pumpAndSettle();
      expect(repository.confirmed, ['p2']);
    });

    testWidgets('a card whose target is gone, or whose account is gone, only '
        'offers Bỏ, with the reason', (tester) async {
      await pump(
        tester,
        FakeProposalRepository(
          pending: [
            _delete('p1', target: 'nope'),
            _create('p2', account: 'acc-missing'),
            _create('p3', category: 'cat-missing'),
          ],
        ),
      );
      expect(find.text(vi.proposalBlockTargetGone), findsOneWidget);
      expect(find.text(vi.proposalBlockAccountGone), findsOneWidget);
      expect(find.text(vi.proposalBlockCategoryGone), findsOneWidget);
      expect(key(proposalConfirmKey), findsNothing);
      expect(key(proposalDismissKey), findsNWidgets(3));
      expect(key(proposalsConfirmAllKey), findsNothing);
    });

    testWidgets('a viewer cannot confirm, only dismiss', (tester) async {
      await pump(
        tester,
        FakeProposalRepository(pending: [_create('p1')]),
        role: HouseholdRole.viewer,
      );
      expect(find.text(vi.proposalBlockNoPermission), findsOneWidget);
      expect(key(proposalConfirmKey), findsNothing);
    });
  });

  group('Bỏ', () {
    testWidgets('hides the card, and marks it dismissed after 5 seconds', (
      tester,
    ) async {
      final repository = FakeProposalRepository(
        pending: [_create('p1'), _create('p2')],
      );
      await pump(tester, repository);
      await tester.tap(inCard('p1', proposalDismissKey));
      await tester.pump();
      expect(card('p1'), findsNothing);
      expect(card('p2'), findsOneWidget);
      expect(find.text(vi.proposalDismissedSnack), findsOneWidget);

      await tester.pump(const Duration(seconds: 4));
      expect(repository.dismissed, isEmpty);
      await tester.pump(const Duration(seconds: 2));
      expect(repository.dismissed, ['p1']);
    });

    testWidgets('Hoàn tác inside the 5 seconds brings the card back and '
        'writes nothing', (tester) async {
      final repository = FakeProposalRepository(pending: [_create('p1')]);
      await pump(tester, repository);
      await tester.tap(inCard('p1', proposalDismissKey));
      await tester.pump();
      expect(card('p1'), findsNothing);

      // The snackbar slides in.
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text(vi.proposalUndo));
      await tester.pump();
      expect(card('p1'), findsOneWidget);
      await tester.pump(const Duration(seconds: 6));
      expect(repository.dismissed, isEmpty);
      expect(card('p1'), findsOneWidget);
    });

    testWidgets('a refused write shows the card again', (tester) async {
      final repository = FakeProposalRepository(pending: [_create('p1')])
        ..dismissResult = const Err(SyncRejectedFailure());
      await pump(tester, repository);
      await tester.tap(inCard('p1', proposalDismissKey));
      await tester.pump();
      await tester.pump(const Duration(seconds: 6));
      await tester.pump();
      expect(card('p1'), findsOneWidget);
    });
  });

  group('Xác nhận tất cả', () {
    testWidgets('applies the cards without a warning and says how many were '
        'left', (tester) async {
      final repository = FakeProposalRepository(
        pending: [
          _create('p1'),
          _create('p2', amount: 20000),
          _edit('p3', base: seededAt.subtract(const Duration(days: 1))),
          _create('p4', account: 'acc-missing'),
        ],
      );
      await pump(tester, repository);
      await tester.tap(key(proposalsConfirmAllKey));
      await tester.pumpAndSettle();

      expect(repository.confirmed, unorderedEquals(['p1', 'p2']));
      expect(find.text(vi.proposalConfirmAllPartial(2, 2)), findsOneWidget);
      expect(card('p3'), findsOneWidget);
      expect(card('p4'), findsOneWidget);
    });

    testWidgets('all clean cards: the count of saved ones', (tester) async {
      final repository = FakeProposalRepository(
        pending: [_create('p1'), _create('p2')],
      );
      await pump(tester, repository);
      await tester.tap(key(proposalsConfirmAllKey));
      await tester.pumpAndSettle();
      expect(find.text(vi.proposalConfirmAllDone(2)), findsOneWidget);
    });
  });

  group('goldens', () {
    const platforms = {'linux', 'windows'};
    final os = Platform.operatingSystem;

    testWidgets('S42 with a new, an edited, a warned and a blocked card', (
      tester,
    ) async {
      await pump(
        tester,
        FakeProposalRepository(
          pending: [
            _create('p1'),
            _edit('p2'),
            _edit(
              'p3',
              target: 'tx-thu',
              base: seededAt.subtract(const Duration(days: 1)),
              payload: const {'note': 'Thưởng'},
            ),
            _delete('p4', target: 'nope'),
          ],
        ),
        size: const Size(360, 1400),
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/$os/proposals_screen.png'),
      );
    }, skip: !platforms.contains(os));

    testWidgets('the Home banner', (tester) async {
      await pump(
        tester,
        FakeProposalRepository(pending: [_create('p1'), _edit('p2')]),
        location: '/home',
      );
      await expectLater(
        find.byKey(proposalBannerKey),
        matchesGoldenFile('goldens/$os/proposal_banner.png'),
      );
    }, skip: !platforms.contains(os));
  });
}
