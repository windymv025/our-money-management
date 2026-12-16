import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/admin/admin_user.dart';

void main() {
  group('AdminUserDetail.fromMap', () {
    test('reads every part of an adminGetUser answer', () {
      final detail = AdminUserDetail.fromMap(const {
        'uid': 'u1',
        'email': 'lan@example.com',
        'created_at': '2026-06-01T03:00:00.000Z',
        'last_active_on': '2026-12-15',
        'active_days_30': 7,
        'platforms': ['web', 3],
        'disabled': true,
        'redeem_blocked': true,
        'plan': {'tier': 'premium', 'source': 'grant'},
        'households': [
          {'id': '01a27dc8', 'role': 'editor', 'member_count': 2},
        ],
        'sources': [
          {
            'id': 'e1',
            'source': 'grant',
            'tier': 'premium',
            'state': 'active',
            'starts_at': '2026-12-01T00:00:00.000Z',
            'expires_at': null,
            'applied_hid': 'h1',
            'reason': 'gift',
          },
          {'id': 'e2', 'source': 'mystery', 'tier': 'premium'},
        ],
        'fraud_flags': [
          {'id': 'f1', 'kind': 'redeem_burst', 'created_at': null},
        ],
        'audit': [
          {
            'action': 'adminGrantPlan',
            'result': 'succeeded',
            'reason': 'gift',
            'at': '2026-12-01T05:00:00.000Z',
          },
        ],
      });

      expect(detail.uid, 'u1');
      expect(detail.createdAt, DateTime.utc(2026, 6, 1, 3));
      expect(detail.activeDays30, 7);
      expect(detail.platforms, ['web']);
      expect(detail.disabled, isTrue);
      expect(detail.redeemBlocked, isTrue);
      expect(detail.plan.tier, AdminPlanTier.premium);
      expect(detail.plan.source, AdminSourceKind.grant);
      expect(detail.households.single.memberCount, 2);
      // A source of an unknown kind is dropped.
      expect(detail.sources.single.id, 'e1');
      expect(detail.sources.single.expiresAt, isNull);
      expect(detail.sources.single.canRevoke, isTrue);
      expect(detail.fraudFlags.single.kind, 'redeem_burst');
      expect(detail.audit.single.action, 'adminGrantPlan');
    });

    test('a wrong shape gives an empty user, never a throw', () {
      final detail = AdminUserDetail.fromMap('nope');

      expect(detail.email, '');
      expect(detail.plan.tier, AdminPlanTier.free);
      expect(detail.sources, isEmpty);
      expect(detail.disabled, isFalse);
    });
  });

  group('AdminUserSource.canRevoke', () {
    AdminUserSource of(AdminSourceKind kind, AdminSourceState state) =>
        AdminUserSource(
          id: 'x',
          kind: kind,
          tier: AdminPlanTier.premium,
          state: state,
        );

    test('only an active gift or promo source can be revoked', () {
      expect(
        of(AdminSourceKind.grant, AdminSourceState.active).canRevoke,
        isTrue,
      );
      expect(
        of(AdminSourceKind.promo, AdminSourceState.active).canRevoke,
        isTrue,
      );
      expect(
        of(AdminSourceKind.store, AdminSourceState.active).canRevoke,
        isFalse,
      );
      expect(
        of(AdminSourceKind.grant, AdminSourceState.revoked).canRevoke,
        isFalse,
      );
      expect(
        of(AdminSourceKind.grant, AdminSourceState.expired).canRevoke,
        isFalse,
      );
    });
  });

  test('the grant durations use the wire names of the Command', () {
    expect(AdminGrantDuration.values.map((d) => d.wire), [
      'month_1',
      'month_3',
      'month_12',
      'lifetime',
    ]);
  });
}
