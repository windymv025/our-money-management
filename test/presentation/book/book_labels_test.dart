import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/reports/book_days.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_labels.dart';

import '../../support/ledger_fixtures.dart';

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
  });

  /// The labels of a ledger with the account "A" and the expense category
  /// "Ăn uống" only.
  BookLabels labels() => BookLabels(
    l10n: vi,
    language: AppLanguage.vi,
    snapshot: LedgerSnapshot(
      accounts: [account('A', name: 'Ví')],
      categories: [category('food', name: 'Ăn uống')],
    ),
    memberNames: const {'u1': 'Lan'},
  );

  String spoken(BookLabels labels, Transaction transaction) => labels
      .spokenSentence(BookEntry(transaction), moment: '9:00', pending: false);

  group('a balance adjustment whose category is missing (Story 6.2)', () {
    for (final transaction in [
      income(
        'up',
        amount: vnd(200000),
        categoryId: 'adjustment-income',
        origin: TransactionOrigin.adjustment,
      ),
      expense(
        'down',
        amount: vnd(50000),
        categoryId: 'adjustment-expense',
        origin: TransactionOrigin.adjustment,
      ),
    ]) {
      test('${transaction.id}: "Điều chỉnh số dư" as category, title and in '
          'the spoken sentence', () {
        final book = labels();

        expect(book.categoryOf(transaction), vi.balanceAdjustmentCategoryName);
        expect(book.titleOf(transaction), vi.balanceAdjustmentCategoryName);
        expect(
          book.categoryIconNameOf(transaction),
          vi.balanceAdjustmentCategoryName,
        );
        final sentence = spoken(book, transaction);
        expect(sentence, contains(vi.balanceAdjustmentCategoryName));
        expect(sentence, isNot(contains(vi.bookMissingCategory)));
      });
    }
  });

  group("another member's private fund (Story 6.3)", () {
    final toLan = transfer(
      't1',
      amount: vnd(1000),
      from: owned('A'),
      to: const AccountRef.privateFundOf('m-lan'),
    );

    test(
      'with the name of the member: "Tài khoản riêng của Lan", read with the '
      'fund name and balance hidden',
      () {
        final book = BookLabels(
          l10n: vi,
          language: AppLanguage.vi,
          snapshot: LedgerSnapshot(accounts: [account('A', name: 'Ví')]),
          memberNames: const {'u1': 'Lan'},
          fundOwnerNames: const {'m-lan': 'Lan', 'm-x': null},
        );
        expect(
          book.accountName(const AccountRef.privateFundOf('m-lan')),
          vi.bookPrivateFundOf('Lan'),
        );
        expect(book.titleOf(toLan), 'Ví → ${vi.bookPrivateFundOf('Lan')}');
        expect(
          spoken(book, toLan),
          contains(vi.bookPrivateFundOfSpoken('Lan')),
        );
        // A member without a name, or one not known.
        for (final membershipId in ['m-x', 'm-gone']) {
          expect(
            book.accountName(AccountRef.privateFundOf(membershipId)),
            vi.bookOthersPrivateFund,
          );
        }
      },
    );

    test('without the names: "Tài khoản riêng của Thành viên khác"', () {
      final book = labels();
      expect(
        book.accountName(const AccountRef.privateFundOf('m-lan')),
        vi.bookOthersPrivateFund,
      );
      expect(spoken(book, toLan), contains(vi.bookOthersPrivateFund));
      expect(showsMemberFundBadge(toLan), isTrue);
      expect(showsMemberFundBadge(transfer('t2', amount: vnd(1))), isFalse);
    });
  });

  test('a balance adjustment whose category is there goes by its name', () {
    final book = BookLabels(
      l10n: vi,
      language: AppLanguage.vi,
      snapshot: LedgerSnapshot(
        accounts: [account('A', name: 'Ví')],
        categories: [
          category(
            'adjustment-income',
            name: 'Lệch',
            kind: CategoryKind.income,
          ),
        ],
      ),
      memberNames: const {},
    );
    final transaction = income(
      'up',
      amount: vnd(200000),
      categoryId: 'adjustment-income',
      origin: TransactionOrigin.adjustment,
    );

    expect(book.categoryOf(transaction), 'Lệch');
    expect(book.titleOf(transaction), 'Lệch');
  });

  test('a normal expense whose category is missing is still "Danh mục '
      'không còn"', () {
    final book = labels();
    final transaction = expense('chi', amount: vnd(50000), categoryId: 'gone');

    expect(book.categoryOf(transaction), vi.bookMissingCategory);
    expect(book.titleOf(transaction), vi.bookMissingCategory);
    expect(book.categoryIconNameOf(transaction), '');
    expect(book.categoryName('gone'), vi.bookMissingCategory);
    expect(spoken(book, transaction), contains(vi.bookMissingCategory));
    expect(book.categoryOf(expense('ok', amount: vnd(1))), 'Ăn uống');
  });
}
