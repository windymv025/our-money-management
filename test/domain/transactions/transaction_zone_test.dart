import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transaction_zone.dart';
import 'package:our_money/domain/transactions/transfer_fee.dart';

import '../../support/ledger_fixtures.dart';

void main() {
  // X and Y are shared accounts; A and B are private funds of the signed-in
  // member, the only private funds a snapshot holds.
  final snapshot = LedgerSnapshot(
    accounts: [
      account('X'),
      account('Y'),
      account('A', visibility: const AccountVisibility.private('m1')),
      account('B', visibility: const AccountVisibility.private('m1')),
    ],
  );

  group('isOwnPrivate', () {
    test('is true for a private fund of the snapshot', () {
      expect(isOwnPrivate(snapshot, 'A'), isTrue);
    });

    test('is false for a shared account', () {
      expect(isOwnPrivate(snapshot, 'X'), isFalse);
    });

    test('is false for an account the snapshot does not have', () {
      expect(isOwnPrivate(snapshot, 'missing'), isFalse);
    });
  });

  group('keepsZone of an income or expense', () {
    final onShared = expense('e1', amount: vnd(50000), account: owned('X'));
    final onFund = expense('e2', amount: vnd(50000), account: owned('A'));

    test('keeps it from a shared account to another one', () {
      expect(keepsZone(snapshot, onShared, accountId: 'Y'), isTrue);
    });

    test('refuses a shared account changed to an own fund', () {
      expect(keepsZone(snapshot, onShared, accountId: 'A'), isFalse);
    });

    test('keeps it from an own fund to another own fund', () {
      expect(keepsZone(snapshot, onFund, accountId: 'B'), isTrue);
    });

    test('refuses an own fund changed to a shared account', () {
      expect(keepsZone(snapshot, onFund, accountId: 'X'), isFalse);
    });

    test('works the same for an income', () {
      final salary = income('i1', amount: vnd(1000), account: owned('A'));
      expect(keepsZone(snapshot, salary, accountId: 'B'), isTrue);
      expect(keepsZone(snapshot, salary, accountId: 'X'), isFalse);
    });

    test('counts an account missing from the snapshot as not own', () {
      expect(keepsZone(snapshot, onShared, accountId: 'missing'), isTrue);
      expect(keepsZone(snapshot, onFund, accountId: 'missing'), isFalse);
    });

    test('takes an empty account as no change', () {
      expect(keepsZone(snapshot, onFund, accountId: null), isTrue);
    });

    test('keeps a private fund of another member only when left empty', () {
      final other = expense(
        'e3',
        amount: vnd(1000),
        account: const AccountRef.privateFundOf('m2'),
      );
      expect(keepsZone(snapshot, other, accountId: null), isTrue);
      expect(keepsZone(snapshot, other, accountId: 'X'), isFalse);
      expect(keepsZone(snapshot, other, accountId: 'A'), isFalse);
    });
  });

  group('keepsZone of a transfer between two own funds', () {
    final between = transfer(
      't1',
      amount: vnd(1000),
      from: owned('A'),
      to: owned('B'),
    );

    test('keeps it while both sides stay own funds', () {
      expect(
        keepsZone(snapshot, between, accountId: 'B', toAccountId: 'A'),
        isTrue,
      );
    });

    test('refuses a source that becomes shared', () {
      expect(
        keepsZone(snapshot, between, accountId: 'X', toAccountId: 'B'),
        isFalse,
      );
    });

    test('refuses a destination that becomes shared', () {
      expect(
        keepsZone(snapshot, between, accountId: 'A', toAccountId: 'X'),
        isFalse,
      );
    });

    test('takes empty sides as no change', () {
      expect(
        keepsZone(snapshot, between, accountId: null, toAccountId: 'A'),
        isTrue,
      );
      expect(keepsZone(snapshot, between, accountId: 'B'), isTrue);
    });
  });

  group('keepsZone of a transfer with no own fund', () {
    final shared = transfer(
      't2',
      amount: vnd(1000),
      from: owned('X'),
      to: owned('Y'),
    );

    test('keeps it between shared accounts, swapped included', () {
      expect(
        keepsZone(snapshot, shared, accountId: 'Y', toAccountId: 'X'),
        isTrue,
      );
    });

    test('refuses a source that becomes an own fund', () {
      expect(
        keepsZone(snapshot, shared, accountId: 'A', toAccountId: 'Y'),
        isFalse,
      );
    });

    test('refuses a destination that becomes an own fund', () {
      expect(
        keepsZone(snapshot, shared, accountId: 'X', toAccountId: 'A'),
        isFalse,
      );
    });

    test('takes empty sides as no change', () {
      expect(keepsZone(snapshot, shared, accountId: null), isTrue);
    });
  });

  group('keepsZone of a transfer from an own fund', () {
    final fromFund = transfer(
      't3',
      amount: vnd(1000),
      from: owned('A'),
      to: owned('X'),
    );

    test('keeps the same fund with another shared destination', () {
      expect(
        keepsZone(snapshot, fromFund, accountId: 'A', toAccountId: 'Y'),
        isTrue,
      );
    });

    test('refuses another own fund as the source', () {
      expect(
        keepsZone(snapshot, fromFund, accountId: 'B', toAccountId: 'X'),
        isFalse,
      );
    });

    test('refuses a shared source', () {
      expect(
        keepsZone(snapshot, fromFund, accountId: 'Y', toAccountId: 'X'),
        isFalse,
      );
    });

    test('refuses a destination that becomes an own fund', () {
      expect(
        keepsZone(snapshot, fromFund, accountId: 'A', toAccountId: 'B'),
        isFalse,
      );
    });

    test('refuses a swap', () {
      expect(
        keepsZone(snapshot, fromFund, accountId: 'X', toAccountId: 'A'),
        isFalse,
      );
    });

    test('takes empty sides as no change', () {
      expect(
        keepsZone(snapshot, fromFund, accountId: null, toAccountId: 'Y'),
        isTrue,
      );
      expect(keepsZone(snapshot, fromFund, accountId: 'A'), isTrue);
    });
  });

  group('keepsZone of a transfer to an own fund', () {
    final toFund = transfer(
      't4',
      amount: vnd(1000),
      from: owned('X'),
      to: owned('A'),
    );

    test('keeps the same fund with another shared source', () {
      expect(
        keepsZone(snapshot, toFund, accountId: 'Y', toAccountId: 'A'),
        isTrue,
      );
    });

    test('refuses another own fund as the destination', () {
      expect(
        keepsZone(snapshot, toFund, accountId: 'X', toAccountId: 'B'),
        isFalse,
      );
    });

    test('refuses a shared destination', () {
      expect(
        keepsZone(snapshot, toFund, accountId: 'X', toAccountId: 'Y'),
        isFalse,
      );
    });

    test('refuses a source that becomes an own fund', () {
      expect(
        keepsZone(snapshot, toFund, accountId: 'B', toAccountId: 'A'),
        isFalse,
      );
    });

    test('refuses a swap', () {
      expect(
        keepsZone(snapshot, toFund, accountId: 'A', toAccountId: 'X'),
        isFalse,
      );
    });
  });

  group('keepsZone of a transfer with a fund of another member', () {
    final toOther = transfer(
      't5',
      amount: vnd(1000),
      from: owned('X'),
      to: const AccountRef.privateFundOf('m2'),
    );
    final fromOther = transfer(
      't6',
      amount: vnd(1000),
      from: const AccountRef.privateFundOf('m2'),
      to: owned('X'),
    );

    test('keeps it while that side is left empty', () {
      expect(keepsZone(snapshot, toOther, accountId: 'Y'), isTrue);
      expect(
        keepsZone(snapshot, fromOther, accountId: null, toAccountId: 'Y'),
        isTrue,
      );
    });

    test('refuses any account on that side', () {
      expect(
        keepsZone(snapshot, toOther, accountId: 'X', toAccountId: 'Y'),
        isFalse,
      );
      expect(
        keepsZone(snapshot, fromOther, accountId: 'Y', toAccountId: 'X'),
        isFalse,
      );
    });

    test('refuses the other side becoming an own fund', () {
      expect(keepsZone(snapshot, toOther, accountId: 'A'), isFalse);
    });
  });

  group('zoneEditOf (Story 6.5)', () {
    final onShared = expense('e1', amount: vnd(1000), account: owned('X'));
    final onFund = expense('e2', amount: vnd(1000));
    final between = transfer(
      't1',
      amount: vnd(1000),
      from: owned('A'),
      to: owned('B'),
    );

    test('keeps an edit that keeps the zone, whoever made it', () {
      expect(
        zoneEditOf(snapshot, onShared, uid: 'u2', accountId: 'Y'),
        ZoneEdit.keep,
      );
    });

    test('moves an income or expense of its creator between a shared '
        'account and an own fund, both ways', () {
      expect(
        zoneEditOf(snapshot, onShared, uid: 'u1', accountId: 'A'),
        ZoneEdit.move,
      );
      expect(
        zoneEditOf(snapshot, onFund, uid: 'u1', accountId: 'X'),
        ZoneEdit.move,
      );
    });

    test('refuses a move by anyone but the creator, or without a user', () {
      expect(
        zoneEditOf(snapshot, onShared, uid: 'u2', accountId: 'A'),
        ZoneEdit.refused,
      );
      expect(
        zoneEditOf(snapshot, onShared, uid: null, accountId: 'A'),
        ZoneEdit.refused,
      );
    });

    test('refuses a move of a deleted transaction, a balance adjustment or '
        'a fee', () {
      for (final tx in [
        expense(
          'e3',
          amount: vnd(1000),
          account: owned('X'),
          deletedAt: DateTime.utc(2026),
        ),
        expense(
          'e4',
          amount: vnd(1000),
          account: owned('X'),
          origin: TransactionOrigin.adjustment,
        ),
        expense(
          'e5',
          amount: vnd(1000),
          account: owned('X'),
          origin: TransactionOrigin.fee,
          feeOf: 't1',
        ),
      ]) {
        expect(
          zoneEditOf(snapshot, tx, uid: 'u1', accountId: 'A'),
          ZoneEdit.refused,
          reason: tx.id,
        );
      }
    });

    test('moves a transfer between own funds into the shared book and '
        'back', () {
      final out = transfer(
        't2',
        amount: vnd(1000),
        from: owned('A'),
        to: owned('X'),
      );
      for (final (before, from, to) in [
        (between, 'X', 'B'),
        (between, 'X', 'Y'),
        (out, 'A', 'B'),
      ]) {
        expect(
          zoneEditOf(
            snapshot,
            before,
            uid: 'u1',
            accountId: from,
            toAccountId: to,
          ),
          ZoneEdit.move,
          reason: '$from → $to',
        );
      }
      // One account on both sides moves nothing.
      expect(
        zoneEditOf(
          snapshot,
          between,
          uid: 'u1',
          accountId: 'X',
          toAccountId: 'X',
        ),
        ZoneEdit.refused,
      );
    });

    test('refuses a pf: side added, dropped or changed in the shared '
        'book', () {
      final shared = transfer(
        't3',
        amount: vnd(1000),
        from: owned('X'),
        to: owned('Y'),
      );
      final toFund = transfer(
        't4',
        amount: vnd(1000),
        from: owned('X'),
        to: owned('A'),
      );
      for (final (before, from, to) in [
        (shared, 'X', 'A'),
        (toFund, 'X', 'Y'),
        (toFund, 'X', 'B'),
        (toFund, 'A', 'X'),
      ]) {
        expect(
          zoneEditOf(
            snapshot,
            before,
            uid: 'u1',
            accountId: from,
            toAccountId: to,
          ),
          ZoneEdit.refused,
          reason: '${before.id}: $from → $to',
        );
      }
    });

    test('into the shared book, a stored transfer side of the other side '
        'refuses the move; one of the same side does not', () {
      final pinned = LedgerSnapshot(
        accounts: snapshot.accounts,
        transactions: [between],
        transferSides: {
          't1': TransferSidePin(
            transactionId: 't1',
            side: FundSide.source,
            fundId: 'A',
            createdBy: 'u1',
            createdAt: DateTime.utc(2026),
          ),
        },
      );
      expect(
        zoneEditOf(
          pinned,
          between,
          uid: 'u1',
          accountId: 'X',
          toAccountId: 'A',
        ),
        ZoneEdit.refused,
      );
      expect(
        zoneEditOf(
          pinned,
          between,
          uid: 'u1',
          accountId: 'B',
          toAccountId: 'X',
        ),
        ZoneEdit.move,
      );
    });

    test('refuses moving a transfer whose fee changes zone and was made by '
        'someone else', () {
      final withFee = LedgerSnapshot(
        accounts: snapshot.accounts,
        transactions: [
          between,
          expense(
            transferFeeId('t1'),
            amount: vnd(100),
            createdBy: 'u2',
            origin: TransactionOrigin.fee,
            feeOf: 't1',
          ),
        ],
      );
      expect(
        zoneEditOf(
          withFee,
          between,
          uid: 'u1',
          accountId: 'X',
          toAccountId: 'B',
        ),
        ZoneEdit.refused,
      );
      // The fee stays in the zone with its source: the transfer moves.
      expect(
        zoneEditOf(
          withFee,
          between,
          uid: 'u1',
          accountId: 'A',
          toAccountId: 'X',
        ),
        ZoneEdit.move,
      );
    });

    test('refuses a side that is the fund of another member', () {
      final toOther = transfer(
        't5',
        amount: vnd(1000),
        from: owned('X'),
        to: const AccountRef.privateFundOf('m2'),
      );
      expect(
        zoneEditOf(snapshot, toOther, uid: 'u1', accountId: 'A'),
        ZoneEdit.refused,
      );
    });
  });

  group('moveSideChangeOf (Story 6.5)', () {
    final into = transfer(
      't1',
      amount: vnd(1000),
      from: owned('X'),
      to: owned('B'),
    );
    final stored = TransferSidePin(
      transactionId: 't1',
      side: FundSide.dest,
      fundId: 'A',
      createdBy: 'u1',
      createdAt: DateTime.utc(2026),
    );

    test('pins the own side when no side is stored', () {
      final change = moveSideChangeOf(snapshot, into)!;
      expect(change.op, WriteOp.create);
      expect(change.after.side, FundSide.dest);
      expect(change.after.fundId, 'B');
    });

    test('repins a stored side of the same side on another fund; nothing '
        'for one on the same fund', () {
      final change = moveSideChangeOf(
        LedgerSnapshot(
          accounts: snapshot.accounts,
          transferSides: {'t1': stored},
        ),
        into,
      )!;
      expect(change.op, WriteOp.repin);
      expect(change.before, stored);
      expect(change.after.fundId, 'B');
      expect(change.after.createdAt, stored.createdAt);
      expect(
        moveSideChangeOf(
          LedgerSnapshot(
            accounts: snapshot.accounts,
            transferSides: {'t1': stored.repinned(fundId: 'B')},
          ),
          into,
        ),
        isNull,
      );
    });

    test('nothing for a transfer with no own side, or an income', () {
      expect(
        moveSideChangeOf(
          snapshot,
          transfer('t2', amount: vnd(1000), from: owned('X'), to: owned('Y')),
        ),
        isNull,
      );
      expect(
        moveSideChangeOf(snapshot, income('i1', amount: vnd(1000))),
        isNull,
      );
    });
  });
}
