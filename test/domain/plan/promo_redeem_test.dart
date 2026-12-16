import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/plan/promo_redeem.dart';

void main() {
  group('normalizePromoCode', () {
    test('upper-cases and drops spaces and dashes', () {
      expect(normalizePromoCode(' tet-ab12 cd34-ef56 '), 'TETAB12CD34EF56');
      expect(normalizePromoCode('TET-0000-0000-0000'), 'TET000000000000');
      expect(normalizePromoCode('  '), '');
    });
  });

  group('RedeemFailure.fromKind', () {
    test('maps every fixed kind', () {
      expect(RedeemFailure.fromKind('invalid'), RedeemFailure.invalid);
      expect(RedeemFailure.fromKind('expired'), RedeemFailure.expired);
      expect(RedeemFailure.fromKind('used_up'), RedeemFailure.usedUp);
      expect(
        RedeemFailure.fromKind('already_redeemed'),
        RedeemFailure.alreadyRedeemed,
      );
      expect(RedeemFailure.fromKind('blocked'), RedeemFailure.blocked);
      expect(RedeemFailure.fromKind('rate_limited'), RedeemFailure.rateLimited);
    });

    test('anything else is unknown', () {
      expect(RedeemFailure.fromKind('app_check'), RedeemFailure.unknown);
      expect(RedeemFailure.fromKind(null), RedeemFailure.unknown);
      expect(RedeemFailure.fromKind(3), RedeemFailure.unknown);
    });
  });

  group('RedeemOutcome.fromMap', () {
    test('reads the household and the months', () {
      final outcome = RedeemOutcome.fromMap(const {
        'applied_household_id': 'h1',
        'months': 3,
      });
      expect(outcome.appliedHouseholdId, 'h1');
      expect(outcome.months, 3);
    });

    test('a null household means the user must choose', () {
      final outcome = RedeemOutcome.fromMap(const {
        'applied_household_id': null,
        'months': 12,
      });
      expect(outcome.appliedHouseholdId, isNull);
      expect(outcome.months, 12);
    });

    test('a wrong shape gives no household and no months', () {
      expect(
        RedeemOutcome.fromMap('x'),
        const RedeemOutcome(appliedHouseholdId: null, months: 0),
      );
    });
  });
}
