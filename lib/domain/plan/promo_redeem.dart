import 'package:meta/meta.dart';

/// Why a promo code could not be redeemed (Story 18.6, `redeemCode`). The
/// kinds are fixed: none tells whether another code exists.
enum RedeemFailure {
  /// The code is wrong, disabled or its batch is.
  invalid,

  /// The last redeem day passed.
  expired,

  /// The code has no uses left.
  usedUp,

  /// The user already redeemed a code of this batch.
  alreadyRedeemed,

  /// The account may not redeem codes.
  blocked,

  /// Too many attempts: 5 an hour, or 10 a day from one device.
  rateLimited,

  /// The device has no connection to the Command.
  networkRequired,

  /// Anything else.
  unknown;

  /// The failure of the server's `details.kind` [kind], or [unknown].
  static RedeemFailure fromKind(Object? kind) => switch (kind) {
    'invalid' => invalid,
    'expired' => expired,
    'used_up' => usedUp,
    'already_redeemed' => alreadyRedeemed,
    'blocked' => blocked,
    'rate_limited' => rateLimited,
    _ => unknown,
  };
}

/// What a redeem gave: Premium for [months] months.
@immutable
class RedeemOutcome {
  /// Creates the outcome.
  const new({required this.appliedHouseholdId, required this.months});

  /// Reads the map `redeemCode` returns.
  factory fromMap(Object? map) {
    final data = map is Map ? map : const <Object?, Object?>{};
    final applied = data['applied_household_id'];
    final months = data['months'];
    return RedeemOutcome(
      appliedHouseholdId: applied is String && applied.isNotEmpty
          ? applied
          : null,
      months: months is int ? months : 0,
    );
  }

  /// The household the Premium applies to, or `null` when the user must
  /// choose one (S55 "Áp cho Hộ").
  final String? appliedHouseholdId;

  /// How many months the source lasts.
  final int months;

  @override
  bool operator ==(Object other) =>
      other is RedeemOutcome &&
      other.appliedHouseholdId == appliedHouseholdId &&
      other.months == months;

  @override
  int get hashCode => Object.hash(appliedHouseholdId, months);
}

/// [input] as the server reads a code: upper case, without spaces and
/// dashes. The server normalizes again; this is for the field only.
String normalizePromoCode(String input) =>
    input.toUpperCase().replaceAll(RegExp(r'[\s-]'), '');
