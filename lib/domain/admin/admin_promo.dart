import 'package:meta/meta.dart';

/// How many months of Premium a promo batch gives (Story 18.6).
enum AdminPromoMonths {
  /// One month.
  month1('month_1', 1),

  /// Three months.
  month3('month_3', 3),

  /// Twelve months.
  month12('month_12', 12);

  new(this.wire, this.months);

  /// The value the Command takes.
  final String wire;

  /// The number of months.
  final int months;
}

/// The most codes one batch holds.
const int adminPromoMaxCodes = 10000;

/// The most redemptions one code allows.
const int adminPromoMaxUses = 1000;

/// What the admin types to make a batch (`adminCreatePromoBatch`).
@immutable
class AdminPromoBatchInput {
  /// Creates the input.
  const new({
    required this.prefix,
    required this.count,
    required this.duration,
    required this.redeemBy,
    required this.maxUses,
  });

  /// 2 to 8 letters A to Z.
  final String prefix;

  /// 1 to [adminPromoMaxCodes].
  final int count;

  /// The Premium length.
  final AdminPromoMonths duration;

  /// The last day a code can be redeemed (`YYYY-MM-DD`, Vietnam time).
  final String redeemBy;

  /// 1 to [adminPromoMaxUses] redemptions per code.
  final int maxUses;

  /// Whether the fields fit the server's limits. The server checks again, and
  /// that the day is not past.
  bool get isValid =>
      RegExp(r'^[A-Z]{2,8}$').hasMatch(prefix) &&
      count >= 1 &&
      count <= adminPromoMaxCodes &&
      maxUses >= 1 &&
      maxUses <= adminPromoMaxUses &&
      isRealPromoDay(redeemBy);
}

/// Whether [day] is a real calendar day `YYYY-MM-DD`.
bool isRealPromoDay(String day) {
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(day);
  if (match == null) return false;
  final year = int.parse(match.group(1)!);
  final month = int.parse(match.group(2)!);
  final date = int.parse(match.group(3)!);
  final parsed = DateTime.utc(year, month, date);
  return parsed.year == year && parsed.month == month && parsed.day == date;
}

/// What `adminCreatePromoBatch` answers: the batch and its raw codes, once.
@immutable
class AdminCreatedBatch {
  /// Creates the answer.
  const new({required this.batchId, required this.codes});

  /// Reads the map the Command returns.
  factory fromMap(Object? map) {
    final data = map is Map ? map : const <Object?, Object?>{};
    final codes = data['codes'];
    final id = data['batch_id'];
    return AdminCreatedBatch(
      batchId: id is String ? id : '',
      codes: [
        if (codes is List)
          for (final code in codes)
            if (code is String) code,
      ],
    );
  }

  /// The batch ID.
  final String batchId;

  /// The raw codes. They exist nowhere else: the page shows them once.
  final List<String> codes;
}

DateTime? _time(Object? value) =>
    value is String ? DateTime.tryParse(value)?.toUtc() : null;

int _int(Object? value, int fallback) => value is int ? value : fallback;

/// One batch in the list of S59.
@immutable
class AdminPromoBatch {
  /// Creates the batch.
  const new({
    required this.id,
    required this.prefix,
    required this.codeCount,
    required this.months,
    required this.redeemBy,
    required this.maxUses,
    required this.redeemed,
    this.createdAt,
    this.disabledAt,
  });

  /// Reads one entry of `batches`.
  factory fromMap(Object? map) {
    final data = map is Map ? map : const <Object?, Object?>{};
    return AdminPromoBatch(
      id: data['id'] is String ? data['id']! as String : '',
      prefix: data['prefix'] is String ? data['prefix']! as String : '',
      codeCount: _int(data['code_count'], 0),
      months: _int(data['months'], 0),
      redeemBy: data['redeem_by'] is String ? data['redeem_by']! as String : '',
      maxUses: _int(data['max_uses'], 1),
      redeemed: _int(data['redeemed'], 0),
      createdAt: _time(data['created_at']),
      disabledAt: _time(data['disabled_at']),
    );
  }

  /// The batch ID.
  final String id;

  /// The code prefix.
  final String prefix;

  /// How many codes it has.
  final int codeCount;

  /// The months of Premium a code gives.
  final int months;

  /// The last redeem day.
  final String redeemBy;

  /// The redemptions each code allows.
  final int maxUses;

  /// How many times its codes were redeemed.
  final int redeemed;

  /// When it was made.
  final DateTime? createdAt;

  /// When it was disabled, or `null`.
  final DateTime? disabledAt;

  /// Whether the batch is disabled.
  bool get isDisabled => disabledAt != null;
}

/// One redemption of a batch: who and when.
@immutable
class AdminPromoRedemption {
  /// Creates the redemption.
  const new({required this.email, this.redeemedAt});

  /// Reads one entry of `redemptions`.
  factory fromMap(Object? map) {
    final data = map is Map ? map : const <Object?, Object?>{};
    return AdminPromoRedemption(
      email: data['email'] is String ? data['email']! as String : '',
      redeemedAt: _time(data['redeemed_at']),
    );
  }

  /// The email of the user.
  final String email;

  /// When it was redeemed.
  final DateTime? redeemedAt;
}

/// What `adminListPromoBatches` answers.
@immutable
class AdminPromoList {
  /// Creates the list.
  const new({this.batches = const [], this.redemptions = const []});

  /// Reads the map the Command returns.
  factory fromMap(Object? map) {
    final data = map is Map ? map : const <Object?, Object?>{};
    final batches = data['batches'];
    final redemptions = data['redemptions'];
    return AdminPromoList(
      batches: [if (batches is List) ...batches.map(AdminPromoBatch.fromMap)],
      redemptions: [
        if (redemptions is List)
          ...redemptions.map(AdminPromoRedemption.fromMap),
      ],
    );
  }

  /// The newest batches, at most 50.
  final List<AdminPromoBatch> batches;

  /// The newest redemptions of the batch asked for, at most 100.
  final List<AdminPromoRedemption> redemptions;
}
