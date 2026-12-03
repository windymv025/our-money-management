import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/templates/template.dart';
import 'package:our_money/domain/transactions/transaction.dart';

import '../../support/ledger_fixtures.dart';

void main() {
  bool valid(TransactionTemplate t) => validateTemplate(t).isOk;

  group('validateTemplate', () {
    test('takes an expense without an amount and a transfer with one', () {
      expect(valid(template('t1', name: 'Đi chợ')), isTrue);
      expect(
        valid(
          template(
            't2',
            kind: TransactionKind.transfer,
            amount: vnd(2000000),
            toAccountId: 'bank',
          ),
        ),
        isTrue,
      );
      expect(
        validateTemplate(template('t3', amount: vnd(-25000))),
        isA<Ok<TransactionTemplate, Failure>>(),
        reason: 'income and expense may be negative (a refund)',
      );
    });

    test('refuses a blank or too long name', () {
      expect(valid(template('t', name: '   ')), isFalse);
      expect(valid(template('t', name: 'a' * templateNameMaxLength)), isTrue);
      expect(
        valid(template('t', name: 'a' * (templateNameMaxLength + 1))),
        isFalse,
      );
    });

    test('income and expense need a category and no destination', () {
      final base = template('t');
      expect(valid(base.copyWith(categoryId: null)), isFalse);
      expect(valid(base.copyWith(categoryId: ' ')), isFalse);
      expect(valid(base.copyWith(toAccountId: 'bank')), isFalse);
    });

    test('a transfer has no category and another destination', () {
      final base = template('t', kind: TransactionKind.transfer);
      expect(valid(base), isTrue);
      expect(valid(base.copyWith(categoryId: 'food')), isFalse);
      expect(valid(base.copyWith(toAccountId: null)), isFalse);
      expect(valid(base.copyWith(toAccountId: base.accountId)), isFalse);
    });

    test('refuses an amount of 0, beyond the limit, or not above 0 for a '
        'transfer', () {
      expect(valid(template('t', amount: vnd(0))), isFalse);
      expect(valid(template('t', amount: vnd(maxMinorAmount))), isTrue);
      expect(valid(template('t', amount: vnd(maxMinorAmount + 1))), isFalse);
      expect(
        valid(
          template('t', kind: TransactionKind.transfer, amount: vnd(-1000)),
        ),
        isFalse,
      );
    });

    test('refuses a blank tag', () {
      expect(valid(template('t', tags: ['chợ'])), isTrue);
      expect(valid(template('t', tags: ['chợ', ' '])), isFalse);
    });

    test('refuses a note or a tag list over the limits', () {
      final tags = [for (var i = 0; i < maxTagCount; i++) 'tag$i'];
      expect(valid(template('t', tags: tags)), isTrue);
      expect(valid(template('t', tags: [...tags, 'one more'])), isFalse);
      expect(valid(template('t', note: 'a' * maxNoteLength)), isTrue);
      expect(valid(template('t', note: 'a' * (maxNoteLength + 1))), isFalse);
    });
  });
}
