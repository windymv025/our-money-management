/// What every ad request carries, whatever the placement. Built only by
/// [buildAdRequestOptions], so nothing of the ledger can reach the ad network.
final class AdRequestOptions {
  const new _();

  /// Requests are never personalized: the `npa=1` extra.
  Map<String, String> get extras => const {'npa': '1'};

  /// Always `true`.
  bool get nonPersonalized => true;

  /// The highest content rating: `PG`.
  String get maxAdContentRating => 'PG';

  /// No keywords, ever.
  List<String> get keywords => const [];

  /// No content URL, ever.
  String? get contentUrl => null;

  /// No custom targeting, ever.
  Map<String, String> get customTargeting => const {};
}

/// The options of an ad request: `npa=1`, rating `PG`, no keyword, content
/// URL or custom targeting.
AdRequestOptions buildAdRequestOptions() => const AdRequestOptions._();
