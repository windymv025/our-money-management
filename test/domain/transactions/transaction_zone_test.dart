import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction_zone.dart';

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
}
