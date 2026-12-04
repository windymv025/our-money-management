import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/private_funds.dart';
import 'package:our_money/domain/accounts/private_zone.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';

import '../../support/ledger_fixtures.dart';

const AccountVisibility _mine = AccountVisibility.private('m1');

final DateTime _deleted = DateTime.utc(2026, 11);

Account _fund(
  String id, {
  bool hidden = false,
  DateTime? deletedAt,
  int sortOrder = 0,
}) => account(
  id,
  type: AccountType.fund,
  visibility: _mine,
  hidden: hidden,
  deletedAt: deletedAt,
  sortOrder: sortOrder,
);

LedgerSnapshot _snapshot(String? fundId) => LedgerSnapshot(
  accounts: [
    _fund('B', sortOrder: 1),
    _fund('A'),
    _fund('H', hidden: true, sortOrder: 2),
    _fund('D', deletedAt: _deleted),
    account('S', type: AccountType.fund),
    account('C', type: AccountType.cash),
    // Private but not a fund: never one of the private funds.
    account('PC', type: AccountType.cash, visibility: _mine),
  ],
  privateZone: PrivateZone(membershipId: 'm1', defaultReceivingFundId: fundId),
);

void main() {
  test('ownPrivateFunds: the live private funds in display order, archived '
      'ones included', () {
    expect(ownPrivateFunds(_snapshot(null)).map((fund) => fund.id), [
      'A',
      'B',
      'H',
    ]);
  });

  test('receivingFundOf: the named fund when it is a live private fund that '
      'is not archived, otherwise null', () {
    expect(receivingFundOf(_snapshot('B'))?.id, 'B');
    for (final id in ['H', 'D', 'S', 'C', 'PC', 'missing', null]) {
      expect(receivingFundOf(_snapshot(id)), isNull, reason: '$id');
    }
    expect(receivingFundOf(LedgerSnapshot(accounts: [_fund('A')])), isNull);
  });

  test('receivingCandidates: the usable private funds without excludeId', () {
    expect(receivingCandidates(_snapshot('A')).map((fund) => fund.id), [
      'A',
      'B',
    ]);
    expect(
      receivingCandidates(
        _snapshot('A'),
        excludeId: 'A',
      ).map((fund) => fund.id),
      ['B'],
    );
  });
}
