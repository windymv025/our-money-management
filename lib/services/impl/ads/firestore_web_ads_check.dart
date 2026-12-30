import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_fields.dart';
import 'package:our_money/domain/ads/web_ads_check.dart';
import 'package:our_money/services/impl/plan/firestore_household_plan_reader.dart';

/// Whether the plan document [plan] and the `settings/nutrition` document
/// [nutrition] (`null`: there is none) allow the ads of the web app at [now].
/// Anything that is not well formed does not.
bool webAdsClear({
  required Map<String, dynamic>? plan,
  required Map<String, dynamic>? nutrition,
  required DateTime now,
}) {
  if (nutrition != null && nutrition['enabled'] != false) return false;
  if (plan == null) return true;
  final sources = plan['sources'];
  if (sources is! List) return false;
  final summary = planSummaryFromData(plan);
  return summary.sources.length == sources.length && !summary.at(now).isPaid;
}

/// [WebAdsCheck] that reads both documents from the server, never from the
/// cache. It reads the plan document also while `plan_source_enabled` is off,
/// so a gifted household never loads ads.
final class FirestoreWebAdsCheck implements WebAdsCheck {
  /// Creates the check. [read] reads the document at a path from the server;
  /// tests replace it.
  new({
    Future<Map<String, dynamic>?> Function(String path)? read,
    DateTime Function()? clock,
  }) : _read = read ?? _fromServer,
       _clock = clock ?? DateTime.now;

  final Future<Map<String, dynamic>?> Function(String path) _read;
  final DateTime Function() _clock;

  static Future<Map<String, dynamic>?> _fromServer(String path) async {
    final snapshot = await FirebaseFirestore.instance
        .doc(path)
        .get(const GetOptions(source: Source.server));
    return snapshot.data();
  }

  @override
  Future<bool> isClear(String householdId) async {
    try {
      final [plan, nutrition] = await Future.wait([
        _read('households/$householdId/server/plan'),
        _read(nutritionSettingsPath(householdId)),
      ]);
      return webAdsClear(plan: plan, nutrition: nutrition, now: _clock());
    } on Object {
      return false;
    }
  }
}
