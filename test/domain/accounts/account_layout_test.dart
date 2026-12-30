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

  test('isSectionCollapsed: groups open by default, "Đã ẩn" collapsed', () {
    expect(isSectionCollapsed('G', {}), isFalse);
    expect(isSectionCollapsed('G', {'G'}), isTrue);
    expect(isSectionCollapsed(hiddenSectionKey, {}), isTrue);
    expect(isSectionCollapsed(hiddenSectionKey, {hiddenSectionKey}), isFalse);
    expect(isSectionCollapsed(ungroupedSectionKey, {}), isFalse);
  });

  group('scopes (FR-13)', () {
    const mine = AccountVisibility.private('m1');
    final snapshot = LedgerSnapshot(
      accountGroups: [accountGroup('G'), accountGroup('E', sortOrder: 1)],
      accounts: [
        account('S', groupId: 'G', initialBalance: vnd(1000)),
        account('SN', type: AccountType.fund, initialBalance: vnd(200)),
        account('P', groupId: 'G', visibility: mine, initialBalance: vnd(30)),
        account(
          'PS',
          type: AccountType.savings,
          visibility: mine,
          initialBalance: vnd(4),
        ),
        account('PC', type: AccountType.cash, visibility: mine),
        account('PH', visibility: mine, hidden: true),
        account('PD', visibility: mine, deletedAt: _deleted),
      ],
    );

    test('shared: only what every member sees, and its total', () {
      final layout = accountLayout(snapshot, 'VND', scope: AccountScope.shared);
      expect(
        {for (final section in layout.sections) section.key: _ids(section)},
        {
          'G': ['S'],
          'E': <String>[],
          ungroupedSectionKey: ['SN'],
        },
      );
      expect(layout.hidden, isNull);
      expect(layout.total, vnd(1200));
    });

    test("private: the user's own accounts, by group, then by type when "
        'they have none', () {
      final layout = accountLayout(
        snapshot,
        'VND',
        scope: AccountScope.private,
      );
      expect(
        {
          for (final section in layout.sections)
            if (!section.isEmpty) section.key: _ids(section),
        },
        {
          'G': ['P'],
          typeSectionKey(AccountType.cash): ['PC'],
          typeSectionKey(AccountType.savings): ['PS'],
        },
      );
      expect(layout.sections.last.type, AccountType.savings);
      expect(_ids(layout.hidden!), ['PH']);
      expect(layout.total, vnd(34));
    });

    test('by default: both, with one "Chưa xếp nhóm" section', () {
      final layout = accountLayout(snapshot, 'VND');
      expect(layout.total, vnd(1234));
      expect(_ids(layout.sections.last), unorderedEquals(['SN', 'PC', 'PS']));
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
