import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/templates/template.dart';
import 'package:our_money/domain/templates/template_layout.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../support/ledger_fixtures.dart';

void main() {
  final accounts = [
    account('wallet', name: 'Ví', type: AccountType.cash),
    account('bank', name: 'Bank'),
    account('fund', name: 'Quỹ chung', type: AccountType.fund),
    account('hidden', name: 'Ẩn', hidden: true),
    account('gone', name: 'Cũ', deletedAt: fixedMoment),
    account('usd', name: 'USD', initialBalance: usd(0)),
  ];
  final categories = [
    category('food', name: 'Ăn uống'),
    category('market', name: 'Chợ', parentId: 'food'),
    category('gift', name: 'Quà', hidden: true),
    category('under-hidden', name: 'Con', parentId: 'gift'),
    category('salary', name: 'Lương', kind: CategoryKind.income),
  ];
  LedgerSnapshot snapshotOf(List<TransactionTemplate> templates) =>
      LedgerSnapshot(
        accounts: accounts,
        categories: categories,
        templates: templates,
      );

  group('liveTemplates', () {
    test('leaves deleted ones out; orders by sortOrder, name, then id', () {
      final snapshot = snapshotOf([
        template('c', name: 'B', sortOrder: 1),
        template('b', name: 'A', sortOrder: 1),
        template('a', name: 'A', sortOrder: 1),
        template('z', name: 'Z'),
        template('d', name: 'D', deletedAt: fixedMoment),
      ]);
      expect(
        [for (final t in liveTemplates(snapshot)) t.id],
        ['z', 'a', 'b', 'c'],
      );
    });
  });

  group('templatePrefill', () {
    TemplatePrefill prefill(
      TransactionTemplate t, {
      bool subcategoriesEnabled = true,
    }) => templatePrefill(
      snapshotOf([t]),
      t,
      subcategoriesEnabled: subcategoriesEnabled,
    );

    test('takes every value of a usable expense template', () {
      final result = prefill(
        template(
          't',
          amount: vnd(45000),
          categoryId: 'market',
          note: 'sáng',
          tags: ['chợ'],
        ),
      );
      expect(result.kind, TransactionKind.expense);
      expect(result.amount, vnd(45000));
      expect(result.categoryId, 'market');
      expect(result.accountId, 'wallet');
      expect(result.toAccountId, isNull);
      expect(result.note, 'sáng');
      expect(result.tags, ['chợ']);
    });

    test('a shared fund is an account a new transaction may use', () {
      expect(prefill(template('t', accountId: 'fund')).accountId, 'fund');
    });

    test('drops a category the picker no longer offers', () {
      expect(prefill(template('t', categoryId: 'gift')).categoryId, isNull);
      expect(
        prefill(template('t', categoryId: 'under-hidden')).categoryId,
        isNull,
      );
      expect(prefill(template('t', categoryId: 'salary')).categoryId, isNull);
      expect(prefill(template('t', categoryId: 'missing')).categoryId, isNull);
      expect(
        prefill(
          template('t', categoryId: 'market'),
          subcategoriesEnabled: false,
        ).categoryId,
        isNull,
      );
    });

    test('drops a hidden or deleted account, and the amount with it', () {
      final hidden = prefill(
        template('t', accountId: 'hidden', amount: vnd(1)),
      );
      expect(hidden.accountId, isNull);
      expect(hidden.amount, isNull);
      expect(prefill(template('t', accountId: 'gone')).accountId, isNull);
    });

    test('keeps the amount only in the currency of the account', () {
      expect(
        prefill(template('t', accountId: 'usd', amount: vnd(45000))).amount,
        isNull,
      );
      expect(
        prefill(template('t', accountId: 'usd', amount: usd(500))).amount,
        usd(500),
      );
    });

    test('a transfer keeps the source and a usable destination', () {
      final transfer = template(
        't',
        kind: TransactionKind.transfer,
        accountId: 'bank',
        toAccountId: 'wallet',
        amount: vnd(2000000),
      );
      final result = prefill(transfer);
      expect(result.kind, TransactionKind.transfer);
      expect(result.accountId, 'bank');
      expect(result.toAccountId, 'wallet');
      expect(result.categoryId, isNull);
      expect(result.amount, vnd(2000000));

      expect(
        prefill(transfer.copyWith(toAccountId: 'gone')).toAccountId,
        isNull,
      );
      final noSource = prefill(transfer.copyWith(accountId: 'hidden'));
      expect(noSource.accountId, isNull);
      expect(noSource.toAccountId, 'wallet');
    });
  });
}
