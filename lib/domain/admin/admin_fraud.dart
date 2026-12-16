import 'package:meta/meta.dart';

/// How an admin closes a fraud flag (Story 18.7, `adminResolveFraudFlag`).
enum AdminFlagResolution {
  /// "Bỏ qua": the flag is not a problem.
  dismissed('dismissed'),

  /// "Đã xử lý": the admin dealt with it.
  resolved('resolved');

  new(this.wire);

  /// The value the Command takes.
  final String wire;
}

/// One open fraud flag in S60 (`adminListFraudFlags`). Nothing about it acts
/// on the user: the admin decides.
@immutable
class AdminFraudFlag {
  /// Creates the flag.
  const new({
    required this.id,
    required this.kind,
    required this.uid,
    required this.email,
    this.createdAt,
    this.counts = const {},
  });

  /// Reads one entry of `flags`.
  factory fromMap(Object? map) {
    final data = map is Map ? map : const <Object?, Object?>{};
    final counts = data['counts'];
    return AdminFraudFlag(
      id: data['id'] is String ? data['id']! as String : '',
      kind: data['kind'] is String ? data['kind']! as String : 'unknown',
      uid: data['uid'] is String ? data['uid']! as String : '',
      email: data['email'] is String ? data['email']! as String : '',
      createdAt: data['created_at'] is String
          ? DateTime.tryParse(data['created_at']! as String)?.toUtc()
          : null,
      counts: {
        if (counts is Map)
          for (final entry in counts.entries)
            if (entry.key is String && _whole(entry.value) != null)
              entry.key! as String: _whole(entry.value)!,
      },
    );
  }

  /// The flag ID.
  final String id;

  /// `shared_device`, `redeem_burst`, `app_check_failures`,
  /// `refund_after_use` or `plan_mismatch`.
  final String kind;

  /// The user the flag is about.
  final String uid;

  /// The user's email, empty when unknown.
  final String email;

  /// When it was raised.
  final DateTime? createdAt;

  /// The counts of the evidence (`account_count`, `count`, `active_days`…).
  final Map<String, int> counts;

  /// The count [key], or [fallback].
  int count(String key, [int fallback = 0]) => counts[key] ?? fallback;
}

/// Reads the answer of `adminListFraudFlags`.
List<AdminFraudFlag> adminFraudFlagsFromMap(Object? map) {
  final flags = map is Map ? map['flags'] : null;
  return [
    if (flags is List)
      for (final flag in flags) AdminFraudFlag.fromMap(flag),
  ];
}

/// A whole count from a JSON number; the web may hand over `30.0` for 30.
int? _whole(Object? value) {
  if (value is int) return value;
  if (value is String || value is bool || value == null) return null;
  return int.tryParse(value.toString().split('.').first);
}
