import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/firestore_plan_entitlements_repository.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/plan/effective_plan.dart';
import 'package:our_money/domain/plan/plan_entitlement.dart';

/// The pure parts of the entitlements adapter: reading a document, the data
/// of the Command and its failures. The rules are tested in `test/rules/`,
/// the Command in `functions/test/`.
void main() {
  group('entitlementFromData', () {
    test('reads a gift that applies to a household', () {
      final starts = DateTime.utc(2026, 12);
      final ends = DateTime.utc(2027, 3);
      expect(
        entitlementFromData('e1', {
          'owner_uid': 'u1',
          'source': 'grant',
          'tier': 'ai_ultra_plus',
          'applied_hid': 'h1',
          'starts_at': Timestamp.fromDate(starts),
          'expires_at': Timestamp.fromDate(ends),
          'revoked_at': null,
        }),
        PlanEntitlement(
          id: 'e1',
          kind: PlanSourceKind.grant,
          tier: PlanTier.aiUltraPlus,
          appliedHouseholdId: 'h1',
          startsAt: starts,
          expiresAt: ends,
          revokedAt: null,
        ),
      );
    });

    test('a lifetime, unapplied, revoked source', () {
      final revoked = DateTime.utc(2026, 12, 5);
      final entitlement = entitlementFromData('e2', {
        'source': 'promo',
        'tier': 'premium',
        'applied_hid': null,
        'expires_at': null,
        'revoked_at': Timestamp.fromDate(revoked),
      })!;

      expect(entitlement.appliedHouseholdId, isNull);
      expect(entitlement.expiresAt, isNull);
      expect(entitlement.isRevoked, isTrue);
      expect(entitlement.isOpenAt(DateTime.utc(2026, 12, 6)), isFalse);
    });

    test('leaves out a source with an unknown kind or tier', () {
      expect(
        entitlementFromData('e', {'source': 'gold', 'tier': 'premium'}),
        isNull,
      );
      expect(
        entitlementFromData('e', {'source': 'grant', 'tier': 'free'}),
        isNull,
      );
      expect(entitlementFromData('e', const {}), isNull);
    });
  });

  group('PlanEntitlement', () {
    final entitlement = PlanEntitlement(
      id: 'e',
      kind: PlanSourceKind.store,
      tier: PlanTier.premium,
      appliedHouseholdId: null,
      startsAt: null,
      expiresAt: DateTime.utc(2027),
      revokedAt: null,
    );

    test('is open until its expiry, which is already over', () {
      expect(entitlement.isOpenAt(DateTime.utc(2026, 12, 31)), isTrue);
      expect(entitlement.isOpenAt(DateTime.utc(2027)), isFalse);
      expect(entitlement.isExpiredAt(DateTime.utc(2027)), isTrue);
    });
  });

  test('the request data of applyEntitlement', () {
    expect(applyEntitlementPayload(entitlementId: 'e1', householdId: 'h1'), {
      'entitlement_id': 'e1',
      'household_id': 'h1',
    });
  });

  test('applyEntitlement error codes become failures', () {
    expect(
      applyEntitlementFailureFromCode('unavailable'),
      const NetworkRequiredFailure(),
    );
    expect(
      applyEntitlementFailureFromCode('permission-denied'),
      const PermissionDeniedFailure(),
    );
    expect(
      applyEntitlementFailureFromCode('failed-precondition'),
      const ConflictFailure(),
    );
    expect(
      applyEntitlementFailureFromCode('internal'),
      const SyncRejectedFailure(),
    );
  });
}
