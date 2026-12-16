import 'package:our_money/domain/admin/admin_user.dart';

/// A user with every kind and state of Plan source, plain sample values and
/// no real data.
AdminUserDetail sampleAdminUser({
  bool disabled = false,
  bool redeemBlocked = false,
  List<AdminUserSource>? sources,
}) => AdminUserDetail(
  uid: 'user-1',
  email: 'lan@example.com',
  createdAt: DateTime.utc(2026, 6, 1, 3),
  lastActiveOn: '2026-12-15',
  activeDays30: 12,
  platforms: const ['android', 'web'],
  disabled: disabled,
  redeemBlocked: redeemBlocked,
  plan: const AdminPlanSummary(
    tier: AdminPlanTier.premium,
    source: AdminSourceKind.grant,
  ),
  households: const [
    AdminUserHousehold(id: '01a27dc8', role: 'owner', memberCount: 3),
  ],
  sources:
      sources ??
      [
        AdminUserSource(
          id: 'grant-active',
          kind: AdminSourceKind.grant,
          tier: AdminPlanTier.premium,
          state: AdminSourceState.active,
          startsAt: DateTime.utc(2026, 12),
          expiresAt: DateTime.utc(2027, 3),
          appliedHid: '01a27dc8-0000-7000-8000-000000000000',
          reason: 'Family gift',
        ),
        AdminUserSource(
          id: 'promo-expired',
          kind: AdminSourceKind.promo,
          tier: AdminPlanTier.premium,
          state: AdminSourceState.expired,
          startsAt: DateTime.utc(2026),
          expiresAt: DateTime.utc(2026, 2),
        ),
        AdminUserSource(
          id: 'grant-revoked',
          kind: AdminSourceKind.grant,
          tier: AdminPlanTier.premium,
          state: AdminSourceState.revoked,
          startsAt: DateTime.utc(2026, 3),
          revokedAt: DateTime.utc(2026, 3, 5),
          reason: 'Abuse',
        ),
        AdminUserSource(
          id: 'store-active',
          kind: AdminSourceKind.store,
          tier: AdminPlanTier.premium,
          state: AdminSourceState.active,
          startsAt: DateTime.utc(2026, 9),
          expiresAt: DateTime.utc(2027, 9),
        ),
      ],
  fraudFlags: [
    AdminUserFlag(
      id: 'flag-1',
      kind: 'shared_device',
      createdAt: DateTime.utc(2026, 12, 10),
    ),
  ],
  audit: [
    AdminUserAuditRow(
      action: 'adminGrantPlan',
      result: 'succeeded',
      reason: 'Family gift',
      at: DateTime.utc(2026, 12, 1, 5),
    ),
    AdminUserAuditRow(
      action: 'adminRevokeEntitlement',
      result: 'failed',
      reason: 'Try',
      at: DateTime.utc(2026, 12, 2, 5),
    ),
  ],
);

/// Three search results.
List<AdminUserHit> sampleAdminHits() => [
  AdminUserHit(
    uid: 'user-1',
    email: 'lan@example.com',
    createdAt: DateTime.utc(2026, 6, 1, 3),
    lastActiveOn: '2026-12-15',
    plan: const AdminPlanSummary(
      tier: AdminPlanTier.premium,
      source: AdminSourceKind.grant,
    ),
  ),
  const AdminUserHit(
    uid: 'user-2',
    email: 'lanh@example.com',
    plan: AdminPlanSummary(tier: AdminPlanTier.free),
  ),
];
