import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/admin/admin_promo.dart';

AdminPromoBatchInput _input({
  String prefix = 'TET',
  int count = 2,
  String redeemBy = '2027-01-31',
  int maxUses = 1,
}) => AdminPromoBatchInput(
  prefix: prefix,
  count: count,
  duration: AdminPromoMonths.month3,
  redeemBy: redeemBy,
  maxUses: maxUses,
);

void main() {
  group('AdminPromoBatchInput.isValid', () {
    test('accepts the limits', () {
      expect(_input().isValid, isTrue);
      expect(_input(prefix: 'AB', count: 10000, maxUses: 1000).isValid, isTrue);
      expect(_input(prefix: 'ABCDEFGH').isValid, isTrue);
    });

    test('refuses a bad prefix, count, uses or day', () {
      expect(_input(prefix: 'A').isValid, isFalse);
      expect(_input(prefix: 'ABCDEFGHI').isValid, isFalse);
      expect(_input(prefix: 'tet').isValid, isFalse);
      expect(_input(prefix: 'TE5').isValid, isFalse);
      expect(_input(count: 0).isValid, isFalse);
      expect(_input(count: 10001).isValid, isFalse);
      expect(_input(maxUses: 0).isValid, isFalse);
      expect(_input(maxUses: 1001).isValid, isFalse);
      expect(_input(redeemBy: '2027-02-30').isValid, isFalse);
      expect(_input(redeemBy: 'soon').isValid, isFalse);
    });
  });

  test('the months of a duration match the wire value', () {
    expect(AdminPromoMonths.month1.wire, 'month_1');
    expect(AdminPromoMonths.month3.months, 3);
    expect(AdminPromoMonths.month12.wire, 'month_12');
  });

  test('AdminCreatedBatch reads the batch and its codes', () {
    final created = AdminCreatedBatch.fromMap(const {
      'batch_id': 'b1',
      'codes': ['TET-AAAA-BBBB-CCCC', 3, 'TET-DDDD-EEEE-FFFF'],
    });
    expect(created.batchId, 'b1');
    expect(created.codes, ['TET-AAAA-BBBB-CCCC', 'TET-DDDD-EEEE-FFFF']);
    expect(AdminCreatedBatch.fromMap(null).codes, isEmpty);
  });

  test('AdminPromoList reads batches and redemptions', () {
    final list = AdminPromoList.fromMap(const {
      'batches': [
        {
          'id': 'b1',
          'prefix': 'TET',
          'code_count': 2,
          'months': 3,
          'redeem_by': '2027-01-31',
          'max_uses': 1,
          'redeemed': 1,
          'created_at': '2026-12-16T01:00:00.000Z',
          'disabled_at': null,
        },
        {'id': 'b2', 'prefix': 'XM', 'disabled_at': '2026-12-17T01:00:00.000Z'},
      ],
      'redemptions': [
        {'email': 'a@example.com', 'redeemed_at': '2026-12-16T02:00:00.000Z'},
      ],
    });
    expect(list.batches, hasLength(2));
    expect(list.batches[0].redeemed, 1);
    expect(list.batches[0].isDisabled, isFalse);
    expect(list.batches[1].isDisabled, isTrue);
    expect(list.batches[1].maxUses, 1);
    expect(list.redemptions.single.email, 'a@example.com');
    expect(AdminPromoList.fromMap(3).batches, isEmpty);
  });

  test('isRealPromoDay', () {
    expect(isRealPromoDay('2028-02-29'), isTrue);
    expect(isRealPromoDay('2027-02-29'), isFalse);
    expect(isRealPromoDay('2027-2-3'), isFalse);
  });
}
