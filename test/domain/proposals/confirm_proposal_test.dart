import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/proposals/ai_proposal.dart';
import 'package:our_money/domain/proposals/confirm_proposal.dart';
import 'package:our_money/domain/proposals/proposal_card.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/edit_history.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transaction_use_cases.dart';

import '../../support/fake_proposal_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';

const LedgerScope _scope = LedgerScope(
  householdId: 'h1',
  uid: 'u1',
  membershipId: 'm1',
);

final DateTime _now = DateTime(2026, 12, 11, 9, 30);

AiProposal _proposal(
  String id,
  ProposalAction action, {
  Map<String, Object?> payload = const {},
  String? targetId,
  DateTime? baseEditedAt,
  DateTime? expiresAt,
}) => AiProposal(
  id: id,
  action: action,
  targetId: targetId,
  targetZone: targetId == null ? null : ProposalZone.shared,
  baseEditedAt: baseEditedAt,
  payload: payload,
  clientName: 'Claude Code',
  createdAt: DateTime.utc(2026, 12, 11, 2),
  expiresAt: expiresAt ?? DateTime.utc(2026, 12, 18, 2),
);

Map<String, Object?> _newExpense({
  int amount = 150000,
  String account = 'vi',
  String category = 'food',
  String? time = '08:15',
}) => {
  'kind': 'expense',
  'amount': amount,
  'account_id': account,
  'to_account_id': null,
  'category_id': category,
  'occurred_on': '2026-12-10',
  'occurred_time': time,
  'note': 'Phở',
  'currency': 'VND',
};

/// The use case on a memory backend with "vi" and "vi2" (VND), "gone" (a
/// deleted account), the expense categories "food" and "dropped" (deleted),
/// the income category "salary".
final class _Env {
  new() {
    for (final item in [
      account('vi'),
      account('vi2'),
      account('gone', deletedAt: DateTime.utc(2026)),
    ]) {
      seedAccount(server, item, householdId: 'h1');
    }
    for (final item in [
      category('food'),
      category('dropped', deletedAt: DateTime.utc(2026)),
      category('salary', kind: CategoryKind.income),
    ]) {
      seedCategory(server, item, householdId: 'h1');
    }
    var clock = DateTime.now().toUtc();
    final backend = MemoryLedgerBackend(
      server,
      clock: () => clock = clock.add(const Duration(milliseconds: 1)),
    );
    store = LedgerStore(backend.source(_scope));
    final writer = OptimisticLedgerWriter(
      backend.writer(_scope, (id) => store.current.snapshot.account(id)),
      store,
    );
    var count = 0;
    confirm = ConfirmProposal(
      TransactionUseCases(writer, newId: () => 'tx${++count}', uid: 'u1'),
      repository,
      householdId: 'h1',
      membershipId: 'm1',
      uid: 'u1',
    );
  }

  final MemoryLedgerServer server = MemoryLedgerServer();
  final FakeProposalRepository repository = FakeProposalRepository();
  late final LedgerStore store;
  late final ConfirmProposal confirm;

  Future<void> loaded() => store.watch().firstWhere((state) => state.loaded);

  LedgerSnapshot get snapshot => store.current.snapshot;

  Future<void> seeded(Transaction transaction) async {
    seedTransaction(server, transaction, householdId: 'h1');
    await store.watch().firstWhere(
      (state) => state.snapshot.transaction(transaction.id) != null,
    );
  }

  Future<Result<void, Failure>> run(
    AiProposal proposal, {
    ProposalValues? values,
    bool reviewed = false,
    bool canRecord = true,
  }) => confirm(
    snapshot: snapshot,
    proposal: proposal,
    canRecord: canRecord,
    now: _now,
    values: values,
    reviewed: reviewed,
  );

  List<Transaction> byProposal(String id) => [
    for (final tx in snapshot.transactions)
      if (tx.proposalId == id) tx,
  ];

  Future<List<HistoryEntry>> historyOf(String id) async {
    final state = await store.watch().firstWhere(
      (state) => state.snapshot.historyOf(id).isNotEmpty,
    );
    return state.snapshot.historyOf(id);
  }
}

void main() {
  late _Env env;

  setUp(() async {
    env = _Env();
    await env.loaded();
  });

  group('buildProposalCard', () {
    ProposalCard card(AiProposal proposal, {bool canRecord = true}) =>
        buildProposalCard(
          proposal,
          env.snapshot,
          uid: 'u1',
          canRecord: canRecord,
        );

    test('a valid new transaction can be confirmed and has its values', () {
      final result = card(
        _proposal('p1', ProposalAction.create, payload: _newExpense()),
      );
      expect(result.block, isNull);
      expect(result.canConfirm, isTrue);
      expect(result.appliesInBulk, isTrue);
      final values = result.values!;
      expect(values.kind, TransactionKind.expense);
      expect(values.amount, 150000);
      expect(values.accountId, 'vi');
      expect(values.categoryId, 'food');
      expect(values.occurredOn, CalendarDay(2026, 12, 10));
      expect(values.occurredTime, '08:15');
      expect(values.note, 'Phở');
    });

    test('only Bỏ: a deleted account, a deleted or wrong-kind category, a '
        'viewer, an unreadable payload', () {
      expect(
        card(
          _proposal(
            'p',
            ProposalAction.create,
            payload: _newExpense(account: 'gone'),
          ),
        ).block,
        ProposalBlock.accountGone,
      );
      expect(
        card(
          _proposal(
            'p',
            ProposalAction.create,
            payload: _newExpense(account: 'nope'),
          ),
        ).block,
        ProposalBlock.accountGone,
      );
      expect(
        card(
          _proposal(
            'p',
            ProposalAction.create,
            payload: _newExpense(category: 'dropped'),
          ),
        ).block,
        ProposalBlock.categoryGone,
      );
      expect(
        card(
          _proposal(
            'p',
            ProposalAction.create,
            payload: _newExpense(category: 'salary'),
          ),
        ).block,
        ProposalBlock.categoryGone,
      );
      expect(
        card(
          _proposal('p', ProposalAction.create, payload: _newExpense()),
          canRecord: false,
        ).block,
        ProposalBlock.noPermission,
      );
      expect(
        card(
          _proposal('p', ProposalAction.create, payload: {'kind': 'expense'}),
        ).block,
        ProposalBlock.invalid,
      );
    });

    test('an edit shows the target with the changes; the target gone, '
        'deleted or not changeable leaves only Bỏ', () async {
      await env.seeded(expense('t1', account: owned('vi'), amount: vnd(50000)));
      await env.seeded(
        expense('t2', amount: vnd(5), deletedAt: DateTime.utc(2026, 12)),
      );
      final edit = card(
        _proposal(
          'p1',
          ProposalAction.edit,
          targetId: 't1',
          baseEditedAt: seededAt,
          payload: {'amount': 75000, 'note': 'Cà phê'},
        ),
      );
      expect(edit.block, isNull);
      expect(edit.changedSince, isFalse);
      expect(edit.current!.amount, 50000);
      expect(edit.values!.amount, 75000);
      expect(edit.values!.accountId, 'vi');
      expect(proposalChanges(edit.current!, edit.values!).map((c) => c.field), [
        ProposalField.amount,
        ProposalField.note,
      ]);
      for (final target in ['t2', 'missing']) {
        expect(
          card(_proposal('p', ProposalAction.delete, targetId: target)).block,
          ProposalBlock.targetGone,
        );
      }
    });

    test('a target edited after base_edited_at warns and is left out of '
        '"confirm all"', () async {
      await env.seeded(expense('t1', account: owned('vi'), amount: vnd(50000)));
      final result = card(
        _proposal(
          'p1',
          ProposalAction.delete,
          targetId: 't1',
          baseEditedAt: seededAt.subtract(const Duration(hours: 1)),
        ),
      );
      expect(result.block, isNull);
      expect(result.changedSince, isTrue);
      expect(result.canConfirm, isTrue);
      expect(result.appliesInBulk, isFalse);
    });

    test("a balance adjustment or another member's private fund "
        'transaction cannot be changed', () async {
      await env.seeded(
        expense('adj', amount: vnd(5), origin: TransactionOrigin.adjustment),
      );
      expect(
        card(_proposal('p', ProposalAction.delete, targetId: 'adj')).block,
        ProposalBlock.noPermission,
      );
      await env.seeded(
        transfer(
          'pf',
          amount: vnd(100),
          createdBy: 'other',
          from: owned('A'),
          to: const AccountRef.privateFundOf('m9'),
        ),
      );
      expect(
        card(_proposal('p', ProposalAction.delete, targetId: 'pf')).block,
        ProposalBlock.noPermission,
      );
    });
  });

  group('ConfirmProposal', () {
    test('a new expense is written with origin ai and the proposal ID; the '
        'confirmer is the creator; the proposal is marked confirmed', () async {
      final result = await env.run(
        _proposal('p1', ProposalAction.create, payload: _newExpense()),
      );
      expect(result.isOk, isTrue, reason: '$result');
      final written = env.byProposal('p1').single;
      expect(written, isA<Expense>());
      expect(written.origin, TransactionOrigin.ai);
      expect(written.createdBy, 'u1');
      expect(written.amount.minor, 150000);
      expect(written.occurredOn, CalendarDay(2026, 12, 10));
      expect(written.occurredAt, DateTime(2026, 12, 10, 8, 15).toUtc());
      expect(written.note, 'Phở');
      final doc = env.server.document(
        'households/h1/transactions/${written.id}',
      )!;
      expect(doc['origin'], 'ai');
      expect(doc['proposal_id'], 'p1');
      expect(env.repository.confirmed, ['p1']);
    });

    test('without a time it takes the time of the confirmation on that '
        'day', () async {
      await env.run(
        _proposal(
          'p1',
          ProposalAction.create,
          payload: _newExpense(time: null),
        ),
      );
      expect(
        env.byProposal('p1').single.occurredAt,
        DateTime(2026, 12, 10, 9, 30).toUtc(),
      );
    });

    test('a new income and a new transfer', () async {
      final income = await env.run(
        _proposal(
          'p1',
          ProposalAction.create,
          payload: {
            ..._newExpense(category: 'salary'),
            'kind': 'income',
          },
        ),
      );
      expect(income.isOk, isTrue, reason: '$income');
      expect(env.byProposal('p1').single, isA<Income>());
      final moved = await env.run(
        _proposal(
          'p2',
          ProposalAction.create,
          payload: {
            'kind': 'transfer',
            'amount': 20000,
            'account_id': 'vi',
            'to_account_id': 'vi2',
            'category_id': null,
            'occurred_on': '2026-12-10',
            'occurred_time': null,
            'note': '',
            'currency': 'VND',
          },
        ),
      );
      expect(moved.isOk, isTrue, reason: '$moved');
      final transfer = env.byProposal('p2').single as Transfer;
      expect(transfer.origin, TransactionOrigin.ai);
      expect(env.repository.confirmed, ['p1', 'p2']);
    });

    test('the values edited on the card are what is written', () async {
      final proposal = _proposal(
        'p1',
        ProposalAction.create,
        payload: _newExpense(),
      );
      final card = buildProposalCard(
        proposal,
        env.snapshot,
        uid: 'u1',
        canRecord: true,
      );
      final result = await env.run(
        proposal,
        values: card.values!.copyWith(
          amount: 99000,
          accountId: 'vi2',
          note: 'Bún',
        ),
      );
      expect(result.isOk, isTrue, reason: '$result');
      final written = env.byProposal('p1').single;
      expect(written.amount.minor, 99000);
      expect((written as Expense).account, owned('vi2'));
      expect(written.note, 'Bún');
    });

    test(
      'confirming again after a failed marking writes nothing twice',
      () async {
        env.repository.confirmResult = const Err(SyncRejectedFailure());
        final proposal = _proposal(
          'p1',
          ProposalAction.create,
          payload: _newExpense(),
        );
        final first = await env.run(proposal);
        expect(first, const Err<void, Failure>(SyncRejectedFailure()));
        expect(env.byProposal('p1'), hasLength(1));

        env.repository.confirmResult = const Ok(null);
        final second = await env.run(proposal);
        expect(second.isOk, isTrue);
        expect(env.byProposal('p1'), hasLength(1));
        expect(env.repository.confirmed, ['p1', 'p1']);
      },
    );

    test('a blocked card, a stale review and bad values write nothing and '
        'mark nothing', () async {
      final blocked = await env.run(
        _proposal(
          'p1',
          ProposalAction.create,
          payload: _newExpense(account: 'gone'),
        ),
      );
      expect(blocked, const Err<void, Failure>(InvalidDataFailure()));
      final viewer = await env.run(
        _proposal('p2', ProposalAction.create, payload: _newExpense()),
        canRecord: false,
      );
      expect(viewer, const Err<void, Failure>(InvalidDataFailure()));
      final zero = await env.run(
        _proposal('p3', ProposalAction.create, payload: _newExpense()),
        values: buildProposalCard(
          _proposal('p3', ProposalAction.create, payload: _newExpense()),
          env.snapshot,
          uid: 'u1',
          canRecord: true,
        ).values!.copyWith(amount: 0),
      );
      expect(zero, const Err<void, Failure>(InvalidDataFailure()));
      expect(
        env.snapshot.transactions.where((tx) => tx.proposalId != null),
        isEmpty,
      );
      expect(env.repository.confirmed, isEmpty);
    });

    test(
      'an edit is an ordinary edit whose history entry says via ai',
      () async {
        await env.seeded(
          expense('t1', account: owned('vi'), amount: vnd(50000), note: 'cũ'),
        );
        final result = await env.run(
          _proposal(
            'p1',
            ProposalAction.edit,
            targetId: 't1',
            baseEditedAt: seededAt,
            payload: {'amount': 75000, 'note': 'mới'},
          ),
        );
        expect(result.isOk, isTrue, reason: '$result');
        final after = env.snapshot.transaction('t1')!;
        expect(after.amount.minor, 75000);
        expect(after.note, 'mới');
        expect(after.origin, TransactionOrigin.normal);
        final entries = await env.historyOf('t1');
        expect(entries.single.via, 'ai');
        expect(entries.single.editedBy, 'u1');
        expect(env.repository.confirmed, ['p1']);
      },
    );

    test('an edit of a target changed since needs the review first', () async {
      await env.seeded(expense('t1', account: owned('vi'), amount: vnd(50000)));
      final proposal = _proposal(
        'p1',
        ProposalAction.edit,
        targetId: 't1',
        baseEditedAt: seededAt.subtract(const Duration(days: 1)),
        payload: {'note': 'mới'},
      );
      final early = await env.run(proposal);
      expect(early, const Err<void, Failure>(ConflictFailure()));
      expect(env.snapshot.transaction('t1')!.note, '');
      final reviewed = await env.run(proposal, reviewed: true);
      expect(reviewed.isOk, isTrue, reason: '$reviewed');
      expect(env.snapshot.transaction('t1')!.note, 'mới');
    });

    test('an edit of a transaction keeps the event it is linked to '
        '(Story 15.3)', () async {
      await env.seeded(
        expense(
          't1',
          account: owned('vi'),
          amount: vnd(50000),
          eventId: 'ev-1',
        ),
      );
      final result = await env.run(
        _proposal(
          'p1',
          ProposalAction.edit,
          targetId: 't1',
          baseEditedAt: seededAt,
          payload: {'note': 'mới'},
        ),
      );
      expect(result.isOk, isTrue, reason: '$result');
      final edited = env.snapshot.transaction('t1')! as Expense;
      expect(edited.note, 'mới');
      expect(edited.eventId, 'ev-1');
    });

    test('an edit of a transfer keeps its fee', () async {
      await env.seeded(
        transfer('t1', amount: vnd(1000), from: owned('vi'), to: owned('vi2')),
      );
      await env.seeded(
        fee('t1-fee', transferId: 't1', amount: vnd(10), account: owned('vi')),
      );
      final result = await env.run(
        _proposal(
          'p1',
          ProposalAction.edit,
          targetId: 't1',
          baseEditedAt: seededAt,
          payload: {'amount': 2000},
        ),
      );
      expect(result.isOk, isTrue, reason: '$result');
      expect(env.snapshot.transaction('t1')!.amount.minor, 2000);
      expect(env.snapshot.transaction('t1-fee')!.deletedAt, isNull);
    });

    test('a delete is a soft delete whose history entry says via ai', () async {
      await env.seeded(expense('t1', account: owned('vi'), amount: vnd(50000)));
      final result = await env.run(
        _proposal(
          'p1',
          ProposalAction.delete,
          targetId: 't1',
          baseEditedAt: seededAt,
        ),
      );
      expect(result.isOk, isTrue, reason: '$result');
      expect(env.snapshot.transaction('t1')!.deletedAt, isNotNull);
      final entries = await env.historyOf('t1');
      expect(entries.single.via, 'ai');
      expect(entries.single.op, WriteOp.delete);
      expect(env.repository.confirmed, ['p1']);
    });

    test('a delete whose target is already gone only offers Bỏ', () async {
      await env.seeded(
        expense('t1', amount: vnd(5), deletedAt: DateTime.utc(2026, 12)),
      );
      final result = await env.run(
        _proposal('p1', ProposalAction.delete, targetId: 't1'),
      );
      expect(result, const Err<void, Failure>(InvalidDataFailure()));
      expect(env.repository.confirmed, isEmpty);
    });
  });

  group('expiry and repeats', () {
    test('an expired proposal writes nothing and marks nothing', () async {
      final result = await env.run(
        _proposal(
          'p1',
          ProposalAction.create,
          payload: _newExpense(),
          expiresAt: DateTime.utc(2026, 12, 11),
        ),
      );
      expect(result, const Err<void, Failure>(ConflictFailure()));
      expect(env.byProposal('p1'), isEmpty);
      expect(env.repository.confirmed, isEmpty);
    });

    test('a written but unmarked proposal is marked even when its '
        'account is gone since', () async {
      final proposal = _proposal(
        'p1',
        ProposalAction.create,
        payload: _newExpense(),
      );
      env.repository.confirmResult = const Err(SyncRejectedFailure());
      await env.run(proposal);
      expect(env.byProposal('p1'), hasLength(1));

      env.repository.confirmResult = const Ok(null);
      final gone = _proposal(
        'p1',
        ProposalAction.create,
        payload: _newExpense(account: 'gone'),
      );
      final again = await env.run(gone);
      expect(again.isOk, isTrue);
      expect(env.byProposal('p1'), hasLength(1));
      expect(env.repository.confirmed, ['p1', 'p1']);
    });
  });

  group('helpers', () {
    test('parseAmountMinor reads digits with the decimals of the currency', () {
      expect(parseAmountMinor('150000', 'VND'), 150000);
      expect(parseAmountMinor('-5000', 'VND'), -5000);
      expect(parseAmountMinor('1.5', 'VND'), isNull);
      expect(parseAmountMinor('12.5', 'USD'), 1250);
      expect(parseAmountMinor('12.345', 'USD'), isNull);
      expect(parseAmountMinor('12', 'USD'), 1200);
      expect(parseAmountMinor('abc', 'VND'), isNull);
      expect(parseAmountMinor('', 'VND'), isNull);
      expect(parseAmountMinor('9007199254740990', 'VND'), isNotNull);
      expect(parseAmountMinor('9007199254740991', 'USD'), isNull);
      expect(parseAmountMinor('99999999999999999999', 'VND'), isNull);
    });

    test('occurredAtOf joins the day and the time', () {
      final values = ProposalValues(
        kind: TransactionKind.expense,
        amount: 1,
        currency: 'VND',
        accountId: 'vi',
        occurredOn: CalendarDay(2026, 12, 10),
        occurredTime: '23:05',
      );
      expect(occurredAtOf(values, _now), DateTime(2026, 12, 10, 23, 5).toUtc());
      expect(
        occurredAtOf(values.copyWith(clearTime: true), _now),
        DateTime(2026, 12, 10, 9, 30).toUtc(),
      );
    });

    test('an expired proposal does not show', () {
      final live = _proposal('a', ProposalAction.create);
      final old = _proposal(
        'b',
        ProposalAction.create,
        expiresAt: DateTime.utc(2026, 12, 11),
      );
      expect(liveProposals([live, old], DateTime.utc(2026, 12, 11, 5)), [live]);
    });
  });
}
