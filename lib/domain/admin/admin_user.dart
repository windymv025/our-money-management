import 'package:meta/meta.dart';

/// How long a Premium gift lasts (Story 18.5, `adminGrantPlan`).
enum AdminGrantDuration {
  /// One month.
  month1('month_1'),

  /// Three months.
  month3('month_3'),

  /// Twelve months.
  month12('month_12'),

  /// No end date.
  lifetime('lifetime');

  new(this.wire);

  /// The value the Command takes.
  final String wire;
}

/// Where a Plan source comes from (AD-33).
enum AdminSourceKind {
  /// A store purchase; only the store can end it.
  store,

  /// A gift from OurMoney.
  grant,

  /// A promo code.
  promo,
}

/// Whether a source gives a Plan now.
enum AdminSourceState {
  /// It gives the Plan.
  active,

  /// Its end date passed.
  expired,

  /// An admin or a refund revoked it.
  revoked,
}

/// The Plan tiers the console shows.
enum AdminPlanTier {
  /// No paid source.
  free,

  /// Premium.
  premium,

  /// AI Ultra+.
  aiUltraPlus,
}

AdminPlanTier _tierOf(Object? value) => switch (value) {
  'premium' => AdminPlanTier.premium,
  'ai_ultra_plus' => AdminPlanTier.aiUltraPlus,
  _ => AdminPlanTier.free,
};

AdminSourceKind? _kindOf(Object? value) => switch (value) {
  'store' => AdminSourceKind.store,
  'grant' => AdminSourceKind.grant,
  'promo' => AdminSourceKind.promo,
  _ => null,
};

AdminSourceState _stateOf(Object? value) => switch (value) {
  'revoked' => AdminSourceState.revoked,
  'expired' => AdminSourceState.expired,
  _ => AdminSourceState.active,
};

String? _string(Object? value) => value is String ? value : null;

DateTime? _time(Object? value) =>
    value is String ? DateTime.tryParse(value)?.toUtc() : null;

int _int(Object? value) => value is int ? value : 0;

Map<Object?, Object?> _map(Object? value) =>
    value is Map ? value : const <Object?, Object?>{};

List<Object?> _list(Object? value) => value is List ? value : const [];

/// The Plan a user has from their own sources.
@immutable
class AdminPlanSummary {
  /// Creates the summary.
  const new({required this.tier, this.source});

  /// Reads the map the Commands return.
  factory fromMap(Object? map) {
    final data = _map(map);
    return AdminPlanSummary(
      tier: _tierOf(data['tier']),
      source: _kindOf(data['source']),
    );
  }

  /// The tier; free without an active source.
  final AdminPlanTier tier;

  /// The winning source, or `null` for free.
  final AdminSourceKind? source;
}

/// One result of `adminSearchUsers` (S57).
@immutable
class AdminUserHit {
  /// Creates the hit.
  const new({
    required this.uid,
    required this.email,
    required this.plan,
    this.createdAt,
    this.lastActiveOn,
  });

  /// Reads one entry of the `users` list.
  factory fromMap(Object? map) {
    final data = _map(map);
    return AdminUserHit(
      uid: _string(data['uid']) ?? '',
      email: _string(data['email']) ?? '',
      createdAt: _time(data['created_at']),
      lastActiveOn: _string(data['last_active_on']),
      plan: AdminPlanSummary.fromMap(data['plan']),
    );
  }

  /// The user ID.
  final String uid;

  /// The email.
  final String email;

  /// When the account was created (UTC).
  final DateTime? createdAt;

  /// The last day the user used the app (`YYYY-MM-DD`), or `null`.
  final String? lastActiveOn;

  /// The Plan from the user's own sources.
  final AdminPlanSummary plan;
}

/// A household of a user: a short ID (never the name), the role and the
/// member count.
@immutable
class AdminUserHousehold {
  /// Creates the household.
  const new({required this.id, required this.role, required this.memberCount});

  /// Reads one entry of `households`.
  factory fromMap(Object? map) {
    final data = _map(map);
    return AdminUserHousehold(
      id: _string(data['id']) ?? '',
      role: _string(data['role']) ?? 'viewer',
      memberCount: _int(data['member_count']),
    );
  }

  /// The first characters of the household ID.
  final String id;

  /// `owner`, `editor` or `viewer`.
  final String role;

  /// Active members.
  final int memberCount;
}

/// One Plan source of a user.
@immutable
class AdminUserSource {
  /// Creates the source.
  const new({
    required this.id,
    required this.kind,
    required this.tier,
    required this.state,
    this.startsAt,
    this.expiresAt,
    this.revokedAt,
    this.appliedHid,
    this.reason,
  });

  /// Reads one entry of `sources`; `null` when the source kind is unknown.
  static AdminUserSource? tryFromMap(Object? map) {
    final data = _map(map);
    final kind = _kindOf(data['source']);
    if (kind == null) return null;
    return AdminUserSource(
      id: _string(data['id']) ?? '',
      kind: kind,
      tier: _tierOf(data['tier']),
      state: _stateOf(data['state']),
      startsAt: _time(data['starts_at']),
      expiresAt: _time(data['expires_at']),
      revokedAt: _time(data['revoked_at']),
      appliedHid: _string(data['applied_hid']),
      reason: _string(data['reason']),
    );
  }

  /// The entitlement ID.
  final String id;

  /// Store, gift or promo code.
  final AdminSourceKind kind;

  /// The tier it gives.
  final AdminPlanTier tier;

  /// Whether it gives the Plan now.
  final AdminSourceState state;

  /// When it started.
  final DateTime? startsAt;

  /// When it ends; `null` for lifetime.
  final DateTime? expiresAt;

  /// When it was revoked.
  final DateTime? revokedAt;

  /// The household it applies to (a full ID), or `null` when unapplied.
  final String? appliedHid;

  /// The reason the admin gave, when there is one.
  final String? reason;

  /// Whether the console may offer "Thu hồi": a gift or promo source that
  /// gives the Plan now. A store source never, and an expired or revoked one
  /// has nothing left to revoke.
  bool get canRevoke =>
      kind != AdminSourceKind.store && state == AdminSourceState.active;
}

/// One open fraud flag.
@immutable
class AdminUserFlag {
  /// Creates the flag.
  const new({required this.id, required this.kind, this.createdAt});

  /// Reads one entry of `fraud_flags`.
  factory fromMap(Object? map) {
    final data = _map(map);
    return AdminUserFlag(
      id: _string(data['id']) ?? '',
      kind: _string(data['kind']) ?? 'unknown',
      createdAt: _time(data['created_at']),
    );
  }

  /// The flag ID.
  final String id;

  /// `shared_device`, `redeem_burst`, `app_check_failures`,
  /// `refund_after_use` or `plan_mismatch`.
  final String kind;

  /// When it was raised.
  final DateTime? createdAt;
}

/// One row of the admin log about a user.
@immutable
class AdminUserAuditRow {
  /// Creates the row.
  const new({required this.action, required this.result, this.reason, this.at});

  /// Reads one entry of `audit`.
  factory fromMap(Object? map) {
    final data = _map(map);
    return AdminUserAuditRow(
      action: _string(data['action']) ?? 'unknown',
      result: _string(data['result']) ?? 'succeeded',
      reason: _string(data['reason']),
      at: _time(data['at']),
    );
  }

  /// The Command name, for example `adminGrantPlan`.
  final String action;

  /// `succeeded` or `failed`.
  final String result;

  /// The reason the admin gave.
  final String? reason;

  /// When it happened.
  final DateTime? at;
}

/// Everything S58 shows about one user (`adminGetUser`). No household name,
/// no ledger figure.
@immutable
class AdminUserDetail {
  /// Creates the detail.
  const new({
    required this.uid,
    required this.email,
    required this.plan,
    this.createdAt,
    this.lastActiveOn,
    this.activeDays30 = 0,
    this.platforms = const [],
    this.disabled = false,
    this.redeemBlocked = false,
    this.households = const [],
    this.sources = const [],
    this.fraudFlags = const [],
    this.audit = const [],
  });

  /// Reads the map `adminGetUser` returns.
  factory fromMap(Object? map) {
    final data = _map(map);
    return AdminUserDetail(
      uid: _string(data['uid']) ?? '',
      email: _string(data['email']) ?? '',
      createdAt: _time(data['created_at']),
      lastActiveOn: _string(data['last_active_on']),
      activeDays30: _int(data['active_days_30']),
      platforms: [
        for (final platform in _list(data['platforms']))
          if (platform is String) platform,
      ],
      disabled: data['disabled'] == true,
      redeemBlocked: data['redeem_blocked'] == true,
      plan: AdminPlanSummary.fromMap(data['plan']),
      households: _list(data['households'])
          .map(AdminUserHousehold.fromMap)
          .toList(),
      sources: [
        for (final entry in _list(data['sources']))
          ?AdminUserSource.tryFromMap(entry),
      ],
      fraudFlags: _list(data['fraud_flags'])
          .map(AdminUserFlag.fromMap)
          .toList(),
      audit: _list(data['audit']).map(AdminUserAuditRow.fromMap).toList(),
    );
  }

  /// The user ID.
  final String uid;

  /// The email.
  final String email;

  /// When the account was created (UTC).
  final DateTime? createdAt;

  /// The last active day (`YYYY-MM-DD`).
  final String? lastActiveOn;

  /// Active days in the last 30.
  final int activeDays30;

  /// `android`, `web` or `ios`.
  final List<String> platforms;

  /// Whether the account is locked.
  final bool disabled;

  /// Whether the user cannot redeem codes.
  final bool redeemBlocked;

  /// The Plan from the user's own sources.
  final AdminPlanSummary plan;

  /// The households, by short ID.
  final List<AdminUserHousehold> households;

  /// The Plan sources, newest first.
  final List<AdminUserSource> sources;

  /// The open fraud flags.
  final List<AdminUserFlag> fraudFlags;

  /// The last admin log rows about the user.
  final List<AdminUserAuditRow> audit;
}
