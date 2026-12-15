import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/household/household_member.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/presentation/book/book_providers.dart';

import '../../support/book_harness.dart';
import '../../support/fake_household_repository.dart';
import '../../support/fake_members_repository.dart';
import '../../support/ledger_fixtures.dart';

void main() {
  test(
    'the label source changes with a name, not with a transaction',
    () async {
      final ledger = TestLedger(bookLedger());
      final members = FakeMembersRepository();
      final container = ProviderContainer(
        overrides: [
          ledger.override,
          currentHouseholdProvider.overrideWith(
            (_) => Stream.value(testHousehold()),
          ),
          membersRepositoryProvider.overrideWithValue(members),
        ],
      );
      addTearDown(container.dispose);
      var told = 0;
      container.listen(bookLabelSourceProvider, (_, _) => told++);
      await pumpEventQueue();
      final settled = told;

      // A transaction edit.
      ledger.emit(
        bookLedger([
          bookExpense.copyWith(note: 'Chợ Tết'),
          bookIncome,
          bookTransfer,
          bookFee,
        ]),
      );
      await pumpEventQueue();
      expect(told, settled);

      // The members stream sends the same names again.
      members.emitMembers([...testMembers]);
      await pumpEventQueue();
      expect(told, settled);

      // An account is renamed.
      ledger.emit(
        bookLedger(
          [bookExpense, bookIncome, bookTransfer, bookFee],
          [account('acc-extra', name: 'Mới')],
        ),
      );
      await pumpEventQueue();
      expect(told, settled + 1);
    },
  );

  test('a renamed category or event, or another member name, is a new '
      'source', () async {
    final ledger = TestLedger(bookLedger());
    final members = FakeMembersRepository();
    final container = ProviderContainer(
      overrides: [
        ledger.override,
        currentHouseholdProvider.overrideWith(
          (_) => Stream.value(testHousehold()),
        ),
        membersRepositoryProvider.overrideWithValue(members),
      ],
    );
    addTearDown(container.dispose);
    var told = 0;
    container.listen(bookLabelSourceProvider, (_, _) => told++);
    await pumpEventQueue();
    final transactions = [bookExpense, bookIncome, bookTransfer, bookFee];

    var expected = told;
    ledger.emit(
      LedgerSnapshot(
        accounts: bookAccounts,
        categories: [
          category(bookFoodId, name: 'Ăn uống đổi'),
          ...bookCategories.skip(1),
        ],
        transactions: transactions,
      ),
    );
    await pumpEventQueue();
    expect(told, ++expected, reason: 'category renamed');

    ledger.emit(
      LedgerSnapshot(
        accounts: bookAccounts,
        categories: [
          category(bookFoodId, name: 'Ăn uống đổi'),
          ...bookCategories.skip(1),
        ],
        events: [event('ev-1')],
        transactions: transactions,
      ),
    );
    await pumpEventQueue();
    expect(told, ++expected, reason: 'event added');

    ledger.emit(
      LedgerSnapshot(
        accounts: bookAccounts,
        categories: [
          category(bookFoodId, name: 'Ăn uống đổi'),
          ...bookCategories.skip(1),
        ],
        events: [event('ev-1', name: 'Đám cưới Bình')],
        transactions: transactions,
      ),
    );
    await pumpEventQueue();
    expect(told, ++expected, reason: 'event renamed');

    members.emitMembers([
      for (final member in testMembers)
        if (member.uid == 'uid-lan')
          HouseholdMember(
            uid: member.uid,
            displayName: 'Lan B',
            role: member.role,
            status: member.status,
            membershipId: member.membershipId,
          )
        else
          member,
    ]);
    await pumpEventQueue();
    // The member and fund-owner name providers each tell once.
    expect(told, greaterThan(expected), reason: 'member renamed');
  });
}
