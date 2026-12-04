import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/reports/book_days.dart';
import 'package:our_money/domain/reports/book_filter.dart';
import 'package:our_money/domain/reports/income_expense_totals.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../support/ledger_fixtures.dart';

/// The period of the tests: 05/11/2026 – 04/12/2026.
final DayRange _period = DayRange(
  CalendarDay(2026, 11, 5),
  CalendarDay(2026, 12, 4),
);

/// The period after [_period].
final DayRange _nextPeriod = DayRange(
  CalendarDay(2026, 12, 5),
  CalendarDay(2027, 1, 4),
);

CalendarDay _nov(int day) => CalendarDay(2026, 11, day);

/// The accounts: "Ví" (cash), "Techcombank" (bank, 10.000.000 at the
/// start), "MoMo" (e-wallet), "Quỹ du lịch" (fund) and a debit card of
/// Techcombank.
final List<Account> _accounts = [
  account('wallet', name: 'Ví', type: AccountType.cash),
  account('tcb', name: 'Techcombank', initialBalance: vnd(10000000)),
  account('momo', name: 'MoMo', type: AccountType.eWallet),
  account('fund', name: 'Quỹ du lịch', type: AccountType.fund),
  account(
    'card',
    name: 'Thẻ Techcombank',
    type: AccountType.debitCard,
    linkedAccountId: 'tcb',
  ),
];

/// "Ăn uống" › "Đi chợ", "Lương" (income) and "Phí".
final List<Category> _categories = [
  category('food', name: 'Ăn uống'),
  category('market', name: 'Đi chợ', parentId: 'food'),
  category('salary', name: 'Lương', kind: CategoryKind.income),
  category('fees', name: 'Phí'),
];

/// The transactions of the matrix, in [_period] unless said otherwise.
final List<Transaction> _matrix = [
  expense(
    'cho1',
    amount: vnd(92000),
    account: owned('tcb'),
    categoryId: 'market',
    note: 'Chợ',
    tags: ['nhà'],
    occurredOn: _nov(10),
  ),
  expense(
    'cho2',
    amount: vnd(50000),
    account: owned('wallet'),
    note: 'Đi chợ sáng',
    createdBy: 'u2',
    occurredOn: _nov(12),
  ),
  income(
    'thu',
    amount: vnd(5000000),
    account: owned('tcb'),
    note: 'Lương tháng 11',
    tags: ['lương'],
    occurredOn: _nov(15),
  ),
  transfer(
    'ck',
    amount: vnd(2000000),
    from: owned('tcb'),
    to: owned('momo'),
    note: 'Nạp MoMo',
    occurredOn: _nov(20),
  ),
  fee(
    'ck-fee',
    transferId: 'ck',
    amount: vnd(3300),
    account: owned('tcb'),
    occurredOn: _nov(20),
  ),
  transfer(
    'nap-quy',
    amount: vnd(500000),
    from: owned('wallet'),
    to: owned('fund'),
    occurredOn: _nov(22),
  ),
  transfer(
    'rut-quy',
    amount: vnd(100000),
    from: owned('fund'),
    to: owned('wallet'),
    occurredOn: _nov(23),
  ),
  transfer(
    'pf',
    amount: vnd(300000),
    from: owned('tcb'),
    to: const AccountRef.privateFundOf('m2'),
    occurredOn: _nov(24),
  ),
  expense(
    'the',
    amount: vnd(80000),
    account: owned('card'),
    occurredOn: _nov(25),
  ),
  expense(
    'before',
    amount: vnd(1000),
    account: owned('tcb'),
    note: 'Chợ',
    occurredOn: _nov(1),
  ),
  expense(
    'gone',
    amount: vnd(1000),
    account: owned('tcb'),
    note: 'Chợ',
    occurredOn: _nov(10),
    deletedAt: fixedMoment,
  ),
];

LedgerSnapshot _ledger([List<Transaction>? transactions]) => LedgerSnapshot(
  accounts: _accounts,
  categories: _categories,
  transactions: transactions ?? _matrix,
);

/// The results of [filter] over [shown], as the book builds them.
List<BookDay> _results(
  BookFilter filter, {
  LedgerSnapshot? snapshot,
  DayRange? shown,
}) {
  final ledger = snapshot ?? _ledger();
  final range = filter.effectiveRange(shown ?? _period);
  return bookDays(
    ledger,
    from: range.first,
    to: range.last,
    mainCurrency: 'VND',
    where: filter.matcher(ledger),
  );
}

/// The rows of [days], each as its transaction ID, with "+fee" when the
/// fee of a transfer is on it.
List<String> _rows(List<BookDay> days) => [
  for (final day in days)
    for (final entry in day.entries)
      if (entry.fee case final fee?)
        '${entry.transaction.id}+${fee.id}'
      else
        entry.transaction.id,
];

int _income(List<BookDay> days) => days.fold(0, (sum, day) => sum + day.income);

int _expense(List<BookDay> days) =>
    days.fold(0, (sum, day) => sum + day.expense);

void main() {
  group('the matrix', () {
    test('a search without diacritics or case: " cho " matches "Chợ" and '
        '"Đi chợ sáng", not a deleted one or one outside the range', () {
      final days = _results(BookFilter(query: ' cho '));

      expect(_rows(days), ['cho2', 'cho1']);
      expect(_income(days), 0);
      expect(_expense(days), 142000);
      expect(_rows(_results(BookFilter(query: 'CHỢ'))), ['cho2', 'cho1']);
      expect(_rows(_results(BookFilter(query: 'đi chợ'))), ['cho2']);
    });

    test('one account: its transfer with its fee on the row and its '
        'expense; the fee counts as an expense', () {
      final snapshot = _ledger([_matrix[0], _matrix[3], _matrix[4]]);

      final days = _results(
        BookFilter(accountIds: const {'tcb'}),
        snapshot: snapshot,
      );

      expect(_rows(days), ['ck+ck-fee', 'cho1']);
      expect(_expense(days), 95300);
      expect(_income(days), 0);
    });

    test('"Chi": the transfer is left out, its fee is an expense row of its '
        'own and in the expense', () {
      final days = _results(BookFilter(kinds: const {TransactionKind.expense}));

      expect(_rows(days), ['the', 'ck-fee', 'cho2', 'cho1']);
      expect(_expense(days), 80000 + 3300 + 50000 + 92000);
    });

    test('"Chuyển khoản": the transfer without its fee, nothing counts', () {
      final days = _results(
        BookFilter(kinds: const {TransactionKind.transfer}),
      );

      expect(_rows(days), ['pf', 'rut-quy', 'nap-quy', 'ck']);
      expect(_income(days), 0);
      expect(_expense(days), 0);
    });

    test('"and" between chips: Techcombank and "Thu" keep its income only', () {
      final days = _results(
        BookFilter(
          accountIds: const {'tcb'},
          kinds: const {TransactionKind.income},
        ),
      );

      expect(_rows(days), ['thu']);
      expect(_income(days), 5000000);
    });

    test('"or" within a chip: Techcombank or MoMo', () {
      final days = _results(
        BookFilter(
          accountIds: const {'tcb', 'momo'},
          kinds: const {TransactionKind.transfer},
        ),
      );

      expect(_rows(days), ['pf', 'ck']);
    });

    test('"Mọi Quỹ": the transfers into and out of a fund', () {
      final days = _results(BookFilter(accountTypes: const {AccountType.fund}));

      expect(_rows(days), ['rut-quy', 'nap-quy']);
      expect(_expense(days), 0);
    });

    test('a parent category holds its subcategories; a transfer never '
        'matches a category', () {
      final days = _results(BookFilter(categoryIds: const {'food'}));

      expect(_rows(days), ['the', 'cho2', 'cho1']);
      expect(_rows(_results(BookFilter(categoryIds: const {'market'}))), [
        'cho1',
      ]);
    });

    test('some days within the period, then the next period: the days no '
        'longer apply', () {
      final days = DayRange(_nov(10), _nov(15));
      final filter = BookFilter(days: days);

      expect(filter.effectiveRange(_period), days);
      expect(filter.within(_period), filter);
      expect(_rows(_results(filter)), ['thu', 'cho2', 'cho1']);

      expect(filter.effectiveRange(_nextPeriod), _nextPeriod);
      expect(filter.within(_nextPeriod).days, isNull);
      expect(filter.within(_nextPeriod).isActive, isFalse);
      // Partly outside the range shown: not applied either.
      final across = BookFilter(days: DayRange(_nov(1), _nov(10)));
      expect(across.effectiveRange(_period), _period);
    });

    test('no match: no day', () {
      expect(_results(BookFilter(query: 'xyz')), isEmpty);
    });

    test("another member's private fund never matches a chip; the source "
        'account still keeps that transfer', () {
      expect(_rows(_results(BookFilter(accountIds: const {'tcb'}))), [
        'pf',
        'ck+ck-fee',
        'thu',
        'cho1',
      ]);
      expect(
        _rows(_results(BookFilter(accountTypes: const {AccountType.fund}))),
        isNot(contains('pf')),
      );
    });

    test('a debit card is an account of its own: Techcombank does not keep '
        'its expenses, "Mọi Thẻ ghi nợ" does', () {
      expect(
        _rows(_results(BookFilter(accountIds: const {'tcb'}))),
        isNot(contains('the')),
      );
      expect(_rows(_results(BookFilter(accountIds: const {'card'}))), ['the']);
      expect(
        _rows(
          _results(BookFilter(accountTypes: const {AccountType.debitCard})),
        ),
        ['the'],
      );
    });

    test('creators and tags', () {
      expect(_rows(_results(BookFilter(creators: const {'u2'}))), ['cho2']);
      expect(_rows(_results(BookFilter(tags: const {'nhà', 'lương'}))), [
        'thu',
        'cho1',
      ]);
      expect(_results(BookFilter(tags: const {'Nhà'})), isEmpty);
    });

    test('the fee alone matches: an expense row of its own', () {
      final days = _results(BookFilter(categoryIds: const {'fees'}));

      expect(_rows(days), ['ck-fee']);
      expect(_expense(days), 3300);
    });
  });

  test('without where, bookDays is as before: the fee on its transfer and '
      'every transaction that shows', () {
    final snapshot = _ledger();
    final plain = bookDays(
      snapshot,
      from: _period.first,
      to: _period.last,
      mainCurrency: 'VND',
    );
    final all = bookDays(
      snapshot,
      from: _period.first,
      to: _period.last,
      mainCurrency: 'VND',
      where: (_) => true,
    );

    expect(all, plain);
    expect(_rows(plain), [
      'the',
      'pf',
      'rut-quy',
      'nap-quy',
      'ck+ck-fee',
      'thu',
      'cho2',
      'cho1',
    ]);
    expect(_rows(_results(BookFilter())), _rows(plain));
  });

  test('the totals of the results are those of the transactions that '
      'match (incomeExpenseShare)', () {
    final snapshot = _ledger();
    for (final filter in [
      BookFilter(query: 'cho'),
      BookFilter(accountIds: const {'tcb'}),
      BookFilter(kinds: const {TransactionKind.expense}),
      BookFilter(categoryIds: const {'food', 'salary'}),
    ]) {
      final match = filter.matcher(snapshot);
      var income = 0;
      var expense = 0;
      for (final transaction in snapshot.transactions) {
        if (!_period.contains(transaction.occurredOn)) continue;
        if (!match(transaction)) continue;
        final share = incomeExpenseShare(transaction, snapshot, 'VND');
        income += share?.income ?? 0;
        expense += share?.expense ?? 0;
      }
      final days = _results(filter);
      expect(_income(days), income, reason: '$filter');
      expect(_expense(days), expense, reason: '$filter');
    }
  });

  test('an amount in another currency counts at its stored rate', () {
    final snapshot = _ledger([
      expense(
        'usd',
        amount: usd(1000),
        account: owned('tcb'),
        note: 'Chợ đêm',
        fxToMain: '25000',
        occurredOn: _nov(10),
      ),
    ]);

    final days = _results(BookFilter(query: 'cho'), snapshot: snapshot);

    expect(_expense(days), 250000);
  });

  group('BookFilter', () {
    test('isActive and isSet: an empty or blank query and empty chips keep '
        'everything', () {
      expect(BookFilter().isActive, isFalse);
      expect(BookFilter(query: '   ').isActive, isFalse);
      expect(BookFilter(query: 'a').isActive, isTrue);
      for (final (field, filter) in [
        (BookFilterField.accounts, BookFilter(accountIds: const {'tcb'})),
        (
          BookFilterField.accounts,
          BookFilter(accountTypes: const {AccountType.fund}),
        ),
        (BookFilterField.categories, BookFilter(categoryIds: const {'food'})),
        (BookFilterField.creators, BookFilter(creators: const {'u1'})),
        (BookFilterField.tags, BookFilter(tags: const {'nhà'})),
        (
          BookFilterField.kinds,
          BookFilter(kinds: const {TransactionKind.income}),
        ),
        (BookFilterField.days, BookFilter(days: DayRange(_nov(5), _nov(6)))),
      ]) {
        expect(filter.isActive, isTrue, reason: '$field');
        expect(filter.isSet(field), isTrue, reason: '$field');
        expect(filter.without(field).isActive, isFalse, reason: '$field');
      }
    });

    test('equal by value, whatever the order of the sets', () {
      final a = BookFilter(
        query: 'cho',
        accountIds: const {'tcb', 'momo'},
        kinds: const {TransactionKind.expense, TransactionKind.income},
      );
      final b = BookFilter(
        query: 'cho',
        accountIds: const {'momo', 'tcb'},
        kinds: const {TransactionKind.income, TransactionKind.expense},
      );

      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(BookFilter(query: 'cho')));
      expect(a.copyWith(query: 'x').query, 'x');
      expect(a.copyWith(query: 'x').accountIds, {'tcb', 'momo'});
    });

    test('toString keeps the query, names and tags out', () {
      final text = BookFilter(
        query: 'Chợ',
        accountIds: const {'tcb'},
        tags: const {'nhà'},
      ).toString();

      expect(text, isNot(contains('Chợ')));
      expect(text, isNot(contains('tcb')));
      expect(text, isNot(contains('nhà')));
    });
  });

  test('bookCreatorsOf: each creator of a transaction that shows once, a '
      'member who left included', () {
    final snapshot = _ledger([
      ..._matrix,
      expense('left', amount: vnd(1), createdBy: 'uid-left'),
      expense(
        'hidden',
        amount: vnd(1),
        createdBy: 'u9',
        deletedAt: fixedMoment,
      ),
    ]);

    expect(bookCreatorsOf(snapshot), ['u1', 'u2', 'uid-left']);
  });
}
