import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_layout.dart';
import 'package:our_money/domain/accounts/collapsed_groups_repository.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/money.dart';

import '../../support/ledger_fixtures.dart';

final DateTime _deleted = DateTime.utc(2026, 10, 30);

List<String> _ids(AccountSection section) => [
  for (final entry in section.entries) entry.account.id,
];

void main() {
  group('accountLayout', () {
    test('groups in order with their accounts and totals; the total adds '
        'every section', () {
      final layout = accountLayout(
        LedgerSnapshot(
          accountGroups: [
            accountGroup('bank', name: 'Ngân hàng', sortOrder: 1),
            accountGroup('cash', name: 'Tiền mặt'),
          ],
          accounts: [
            account(
              'T',
              name: 'Techcombank',
              groupId: 'bank',
              initialBalance: vnd(1000000),
            ),
            account(
              'V',
              name: 'Vietcombank',
              groupId: 'bank',
              sortOrder: 1,
              initialBalance: vnd(500000),
            ),
            account(
              'W',
              name: 'Ví',
              type: AccountType.cash,
              groupId: 'cash',
              initialBalance: vnd(200000),
            ),
          ],
        ),
        'VND',
      );
      expect(layout.sections.map((s) => s.key), ['cash', 'bank']);
      expect(layout.sections.map((s) => s.kind), [
        AccountSectionKind.group,
        AccountSectionKind.group,
      ]);
      expect(_ids(layout.sections[1]), ['T', 'V']);
      expect(layout.sections[0].total, vnd(200000));
      expect(layout.sections[1].total, vnd(1500000));
      expect(layout.total, vnd(1700000));
      expect(layout.hidden, isNull);
      expect(layout.hasVisibleAccounts, isTrue);
    });

    test('sorts by (sort_order, name, id), groups and accounts', () {
      final layout = accountLayout(
        LedgerSnapshot(
          accountGroups: [
            accountGroup('g2', name: 'B'),
            accountGroup('g1', name: 'B'),
            accountGroup('g3', name: 'A'),
            accountGroup('g0', name: 'Z', sortOrder: -1),
          ],
          accounts: [
            account('c', name: 'Same', groupId: 'g1'),
            account('b', name: 'Same', groupId: 'g1'),
            account('a', name: 'Zed', groupId: 'g1'),
            account('d', name: 'Aaa', groupId: 'g1', sortOrder: 2),
          ],
        ),
        'VND',
      );
      expect(layout.sections.map((s) => s.key), ['g0', 'g3', 'g1', 'g2']);
      expect(_ids(layout.sections[2]), ['b', 'c', 'a', 'd']);
    });

    test('the first bank account: its new default group and a total of '
        '1.000.000 ₫', () {
      final layout = accountLayout(
        LedgerSnapshot(
          accountGroups: [
            accountGroup(
              'G',
              name: 'Ngân hàng',
              defaultForType: AccountType.bank,
            ),
          ],
          accounts: [
            account(
              'T',
              name: 'Techcombank',
              groupId: 'G',
              initialBalance: vnd(1000000),
            ),
          ],
        ),
        'VND',
      );
      expect(layout.sections.single.group!.name, 'Ngân hàng');
      expect(layout.sections.single.total, vnd(1000000));
      expect(layout.total, vnd(1000000));
    });

    test(
      'a debit card adds nothing: its spending lowers its linked account',
      () {
        final layout = accountLayout(
          LedgerSnapshot(
            accountGroups: [
              accountGroup('bank', defaultForType: AccountType.bank),
              accountGroup('card', defaultForType: AccountType.debitCard),
            ],
            accounts: [
              account(
                'T',
                name: 'Techcombank',
                groupId: 'bank',
                initialBalance: vnd(1000000),
              ),
              account(
                'D',
                type: AccountType.debitCard,
                linkedAccountId: 'T',
                groupId: 'card',
              ),
            ],
            transactions: [
              expense('1', amount: vnd(200000), account: owned('D')),
            ],
          ),
          'VND',
        );
        final bank = layout.sections.firstWhere((s) => s.key == 'bank');
        final card = layout.sections.firstWhere((s) => s.key == 'card');
        expect(bank.entries.single.balance, vnd(800000));
        expect(bank.total, vnd(800000));
        expect(card.total, vnd(0));
        expect(card.entries.single.linked?.name, 'Techcombank');
        expect(layout.total, vnd(800000));
      },
    );

    test('"not in total" stays in its group but out of every total', () {
      final layout = accountLayout(
        LedgerSnapshot(
          accountGroups: [accountGroup('G')],
          accounts: [
            account(
              'S',
              groupId: 'G',
              initialBalance: vnd(50000000),
            ).copyWith(includeInTotal: false),
            account('A', groupId: 'G', initialBalance: vnd(100)),
          ],
        ),
        'VND',
      );
      expect(_ids(layout.sections.single), ['A', 'S']);
      expect(layout.sections.single.total, vnd(100));
      expect(layout.total, vnd(100));
    });

    test('a negative group total stays negative', () {
      final layout = accountLayout(
        LedgerSnapshot(
          accountGroups: [accountGroup('G')],
          accounts: [
            account('A', groupId: 'G', initialBalance: vnd(-500000)),
            account('B', groupId: 'G', initialBalance: vnd(200000)),
          ],
        ),
        'VND',
      );
      expect(layout.sections.single.total, vnd(-300000));
      expect(layout.total, vnd(-300000));
    });

    test('hidden accounts leave their group for "Đã ẩn" at the end and still '
        'count in the total; unhidden, they go back', () {
      final momo = account(
        'M',
        name: 'MoMo',
        type: AccountType.eWallet,
        groupId: 'G',
        initialBalance: vnd(300),
      );
      LedgerSnapshot snapshotOf(Account wallet) => LedgerSnapshot(
        accountGroups: [accountGroup('G')],
        accounts: [
          wallet,
          account('A', groupId: 'G', initialBalance: vnd(100)),
          account('X', initialBalance: vnd(5)),
        ],
        transactions: [income('1', amount: vnd(20), account: owned('M'))],
      );
      final hidden = accountLayout(
        snapshotOf(momo.copyWith(hidden: true)),
        'VND',
      );
      expect(hidden.sections.map((s) => s.key), ['G', ungroupedSectionKey]);
      expect(_ids(hidden.sections.first), ['A']);
      expect(hidden.hidden!.key, hiddenSectionKey);
      expect(hidden.hidden!.kind, AccountSectionKind.hidden);
      expect(_ids(hidden.hidden!), ['M']);
      expect(hidden.hidden!.entries.single.balance, vnd(320));
      expect(hidden.hidden!.total, vnd(320));
      expect(hidden.total, vnd(425));
      expect(
        pickableAccounts(snapshotOf(momo.copyWith(hidden: true)))
            .map((a) => a.id),
        ['A', 'X'],
      );

      final shown = accountLayout(snapshotOf(momo), 'VND');
      expect(_ids(shown.sections.first), ['A', 'M']);
      expect(shown.hidden, isNull);
      expect(shown.total, vnd(425));
    });

    test('an account with no group, a missing group or a deleted group is in '
        '"Chưa xếp nhóm", just before the hidden ones', () {
      final layout = accountLayout(
        LedgerSnapshot(
          accountGroups: [
            accountGroup('G'),
            accountGroup('old', deletedAt: _deleted),
          ],
          accounts: [
            account('A', name: 'A'),
            account('B', name: 'B', groupId: 'missing'),
            account('C', name: 'C', groupId: 'old'),
            account('D', name: 'D', groupId: 'G'),
            account('H', name: 'H', hidden: true),
          ],
        ),
        'VND',
      );
      expect(layout.sections.map((s) => s.key), ['G', ungroupedSectionKey]);
      final ungrouped = layout.sections.last;
      expect(ungrouped.kind, AccountSectionKind.ungrouped);
      expect(ungrouped.group, isNull);
      expect(_ids(ungrouped), ['A', 'B', 'C']);
      expect(_ids(layout.hidden!), ['H']);
    });

    test('deleted accounts and deleted groups are left out; empty groups '
        'stay', () {
      final layout = accountLayout(
        LedgerSnapshot(
          accountGroups: [
            accountGroup('G'),
            accountGroup('E', sortOrder: 1),
            accountGroup('old', deletedAt: _deleted),
          ],
          accounts: [
            account('A', groupId: 'G', initialBalance: vnd(7)),
            account(
              'Z',
              groupId: 'G',
              initialBalance: vnd(9),
              deletedAt: _deleted,
            ),
          ],
        ),
        'VND',
      );
      expect(layout.sections.map((s) => s.key), ['G', 'E']);
      expect(_ids(layout.sections.first), ['A']);
      expect(layout.sections.last.isEmpty, isTrue);
      expect(layout.sections.last.total, vnd(0));
      expect(layout.total, vnd(7));
    });

    test('an account in another currency is in its group but in no total', () {
      final layout = accountLayout(
        LedgerSnapshot(
          accountGroups: [accountGroup('G')],
          accounts: [
            account('U', groupId: 'G', initialBalance: usd(10000)),
            account('V', groupId: 'G', initialBalance: vnd(100)),
          ],
        ),
        'VND',
      );
      expect(_ids(layout.sections.single), ['U', 'V']);
      expect(layout.sections.single.entries.first.balance, usd(10000));
      expect(layout.sections.single.total, vnd(100));
      expect(layout.total, const Money(100, 'VND'));
    });

    test('no live account: empty, even with groups', () {
      final layout = accountLayout(
        LedgerSnapshot(
          accountGroups: [accountGroup('G')],
          accounts: [account('Z', deletedAt: _deleted)],
        ),
        'VND',
      );
      expect(layout.isEmpty, isTrue);
      expect(layout.hasVisibleAccounts, isFalse);
      expect(layout.total, vnd(0));
      final onlyHidden = accountLayout(
        LedgerSnapshot(accounts: [account('H', hidden: true)]),
        'VND',
      );
      expect(onlyHidden.isEmpty, isFalse);
      expect(onlyHidden.hasVisibleAccounts, isFalse);
    });
  });

  group('pickers', () {
    final snapshot = LedgerSnapshot(
      accountGroups: [accountGroup('b', sortOrder: 1), accountGroup('a')],
      accounts: [
        account('B1', groupId: 'b'),
        account('A2', groupId: 'a', sortOrder: 2),
        account('A1', groupId: 'a', sortOrder: 1),
        account('N'),
        account('H', hidden: true, groupId: 'a'),
        account('Z', deletedAt: _deleted),
        account('C', type: AccountType.cash, groupId: 'a', sortOrder: 3),
        account(
          'F',
          type: AccountType.fund,
          visibility: const AccountVisibility.private('m1'),
        ),
      ],
    );

    test('pickableAccounts: live, not hidden, in layout order', () {
      expect(pickableAccounts(snapshot).map((a) => a.id), [
        'A1',
        'A2',
        'C',
        'B1',
        'F',
        'N',
      ]);
    });

    test('linkableBankAccounts: live shared bank accounts not hidden; the '
        'linked one stays even when hidden', () {
      expect(linkableBankAccounts(snapshot).map((a) => a.id), [
        'A1',
        'A2',
        'B1',
        'N',
      ]);
      // H has sort_order 0 in its group.
      expect(linkableBankAccounts(snapshot, keepId: 'H').map((a) => a.id), [
        'H',
        'A1',
        'A2',
        'B1',
        'N',
      ]);
      expect(
        linkableBankAccounts(snapshot, keepId: 'Z').map((a) => a.id),
        isNot(contains('Z')),
      );
    });

    test('defaultGroupFor: the first live group of the type in display '
        'order', () {
      final groups = LedgerSnapshot(
        accountGroups: [
          accountGroup('x', sortOrder: 2, defaultForType: AccountType.bank),
          accountGroup('y', sortOrder: 1, defaultForType: AccountType.bank),
          accountGroup(
            'z',
            defaultForType: AccountType.bank,
            deletedAt: _deleted,
          ),
          accountGroup('c', defaultForType: AccountType.cash),
        ],
      );
      expect(defaultGroupFor(AccountType.bank, groups)?.id, 'y');
      expect(defaultGroupFor(AccountType.cash, groups)?.id, 'c');
      expect(defaultGroupFor(AccountType.eWallet, groups), isNull);
    });
  });

  test('isSectionCollapsed: groups open by default, "Đã ẩn" and "Đã lưu '
      'trữ" collapsed', () {
    expect(isSectionCollapsed('G', {}), isFalse);
    expect(isSectionCollapsed('G', {'G'}), isTrue);
    expect(isSectionCollapsed(hiddenSectionKey, {}), isTrue);
    expect(isSectionCollapsed(hiddenSectionKey, {hiddenSectionKey}), isFalse);
    expect(isSectionCollapsed(ungroupedSectionKey, {}), isFalse);
    expect(isSectionCollapsed(archivedFundsSectionKey, {}), isTrue);
    expect(
      isSectionCollapsed(archivedFundsSectionKey, {archivedFundsSectionKey}),
      isFalse,
    );
  });

  group('fundLayout', () {
    List<String> activeIds(FundLayout layout) => [
      for (final entry in layout.active) entry.account.id,
    ];

    test('the first fund: one card and the total', () {
      final layout = fundLayout(
        LedgerSnapshot(
          accountGroups: [
            accountGroup('funds', defaultForType: AccountType.fund),
          ],
          accounts: [
            account(
              'F1',
              name: 'Quỹ chi tiêu nhà',
              type: AccountType.fund,
              groupId: 'funds',
              initialBalance: vnd(500000),
            ),
          ],
        ),
        'VND',
      );
      expect(activeIds(layout), ['F1']);
      expect(layout.active.single.balance, vnd(500000));
      expect(layout.archived, isNull);
      expect(layout.total, vnd(500000));
      expect(layout.isEmpty, isFalse);
    });

    test("live shared funds and the user's own private funds, in the order "
        'of liveAccountsInOrder; other types and deleted funds are left out '
        '(Story 6.1)', () {
      final snapshot = LedgerSnapshot(
        accountGroups: [
          accountGroup('cash'),
          accountGroup('funds', sortOrder: 1, defaultForType: AccountType.fund),
        ],
        accounts: [
          account('F2', type: AccountType.fund, groupId: 'funds', sortOrder: 1),
          account('F1', type: AccountType.fund, groupId: 'funds'),
          account('F0', type: AccountType.fund, groupId: 'cash'),
          account('FN', type: AccountType.fund),
          account(
            'C',
            type: AccountType.cash,
            groupId: 'cash',
            initialBalance: vnd(9000),
          ),
          account(
            'FD',
            type: AccountType.fund,
            groupId: 'funds',
            deletedAt: _deleted,
          ),
          account(
            'FP',
            type: AccountType.fund,
            visibility: const AccountVisibility.private('m1'),
            initialBalance: vnd(700),
          ),
        ],
      );
      final layout = fundLayout(snapshot, 'VND');
      expect(activeIds(layout), ['F0', 'F1', 'F2', 'FN', 'FP']);
      expect(
        activeIds(layout),
        liveAccountsInOrder(snapshot)
            .where((a) => a.type == AccountType.fund)
            .map((a) => a.id),
      );
      // The private fund's balance is in the total of its owner.
      expect(layout.total, vnd(700));
    });

    test('archived (hidden) funds are in "Đã lưu trữ" and still in the '
        'total', () {
      final layout = fundLayout(
        LedgerSnapshot(
          accountGroups: [accountGroup('funds')],
          accounts: [
            account(
              'F1',
              type: AccountType.fund,
              groupId: 'funds',
              initialBalance: vnd(300000),
            ),
            account(
              'F2',
              type: AccountType.fund,
              groupId: 'funds',
              sortOrder: 1,
              hidden: true,
              initialBalance: vnd(200000),
            ),
          ],
          transactions: [
            income('t1', amount: vnd(50000), account: owned('F2')),
          ],
        ),
        'VND',
      );
      expect(activeIds(layout), ['F1']);
      final archived = layout.archived!;
      expect(archived.kind, AccountSectionKind.hidden);
      expect(archived.key, archivedFundsSectionKey);
      expect(_ids(archived), ['F2']);
      expect(archived.entries.single.balance, vnd(250000));
      expect(archived.total, vnd(250000));
      expect(layout.total, vnd(550000));
    });

    test('every fund archived: not empty, nothing active', () {
      final layout = fundLayout(
        LedgerSnapshot(
          accounts: [
            account(
              'F1',
              type: AccountType.fund,
              hidden: true,
              initialBalance: vnd(100),
            ),
          ],
        ),
        'VND',
      );
      expect(layout.active, isEmpty);
      expect(layout.archived, isNotNull);
      expect(layout.isEmpty, isFalse);
      expect(layout.total, vnd(100));
    });

    test('no live fund: empty', () {
      final layout = fundLayout(
        LedgerSnapshot(
          accounts: [
            account('C', type: AccountType.cash),
            account('FD', type: AccountType.fund, deletedAt: _deleted),
            account(
              'FPD',
              type: AccountType.fund,
              visibility: const AccountVisibility.private('m1'),
              deletedAt: _deleted,
            ),
          ],
        ),
        'VND',
      );
      expect(layout.isEmpty, isTrue);
      expect(layout.total, vnd(0));
    });

    test('a fund in another currency or out of the total has a card but '
        'adds nothing to the total', () {
      final layout = fundLayout(
        LedgerSnapshot(
          accounts: [
            account('FU', type: AccountType.fund, initialBalance: usd(10000)),
            account(
              'FX',
              type: AccountType.fund,
              includeInTotal: false,
              initialBalance: vnd(700000),
            ),
            account('FV', type: AccountType.fund, initialBalance: vnd(1000)),
          ],
        ),
        'VND',
      );
      expect(activeIds(layout), containsAll(<String>['FU', 'FX', 'FV']));
      final fu = layout.active.firstWhere((e) => e.account.id == 'FU');
      expect(fu.balance, usd(10000));
      expect(layout.total, vnd(1000));
    });

    test('the fund total follows the accountLayout total rule', () {
      final snapshot = LedgerSnapshot(
        accounts: [
          account('F1', type: AccountType.fund, initialBalance: vnd(-300)),
          account(
            'F2',
            type: AccountType.fund,
            hidden: true,
            initialBalance: vnd(1000),
          ),
        ],
      );
      expect(
        fundLayout(snapshot, 'VND').total,
        accountLayout(snapshot, 'VND').total,
      );
    });
  });

  group('funds in the pickers', () {
    final snapshot = LedgerSnapshot(
      accountGroups: [
        accountGroup('cash'),
        accountGroup('funds', sortOrder: 1, defaultForType: AccountType.fund),
        accountGroup('bank', sortOrder: 2),
      ],
      accounts: [
        account('B', groupId: 'bank'),
        account(
          'FT',
          name: 'Quỹ du lịch',
          type: AccountType.fund,
          groupId: 'funds',
        ),
        account(
          'FA',
          type: AccountType.fund,
          groupId: 'funds',
          sortOrder: 1,
          hidden: true,
        ),
        account('C', type: AccountType.cash, groupId: 'cash'),
      ],
    );

    test('a fund in use is pickable at the place of its group; an archived '
        'one is not', () {
      expect(pickableAccounts(snapshot).map((a) => a.id), ['C', 'FT', 'B']);
    });

    test('an archived fund is in "Đã ẩn" on S24', () {
      final layout = accountLayout(snapshot, 'VND');
      expect(_ids(layout.hidden!), ['FA']);
      expect(_ids(layout.sections.firstWhere((s) => s.key == 'funds')), ['FT']);
    });
  });
}
