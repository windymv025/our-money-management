import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:our_money/domain/money/market_prices_repository.dart';
import 'package:our_money/domain/money/market_snapshot.dart';

/// The collection of the shared price snapshot.
const String marketPricesCollection = 'market_prices';

/// The document of the latest prices.
const String latestMarketPricesId = 'latest';

/// [MarketPricesRepository] on `market_prices/latest`: one listener, on a
/// document that holds nothing about a user. Offline the Firestore cache
/// answers; a document that was never written gives an empty snapshot.
class FirestoreMarketPricesRepository implements MarketPricesRepository {
  /// Creates the repository. [firestore] defaults to the instance of the
  /// default Firebase app, read only when needed.
  new({FirebaseFirestore? firestore}) : _firestoreOverride = firestore;

  final FirebaseFirestore? _firestoreOverride;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  @override
  Stream<MarketSnapshot> watch() => _firestore
      .collection(marketPricesCollection)
      .doc(latestMarketPricesId)
      .snapshots()
      .map((snapshot) => marketSnapshotFromData(snapshot.data()));
}

DateTime? _timeOf(Object? value) =>
    value is Timestamp ? value.toDate().toUtc() : null;

final RegExp _decimalFormat = RegExp(r'^\d+(\.\d+)?$');

/// A decimal string written as a plain, positive number, or `null`.
String? _priceOf(Object? value) {
  if (value is! String || !_decimalFormat.hasMatch(value)) return null;
  final parsed = double.parse(value);
  return parsed.isFinite && parsed > 0 ? value : null;
}

/// Reads the data of `market_prices/latest`; `null` (no document) gives an
/// empty snapshot. An entry that is not well formed (no price, no fetch
/// time) is left out, so one bad price never hides the others.
MarketSnapshot marketSnapshotFromData(Map<String, dynamic>? data) {
  if (data == null) return const MarketSnapshot();
  final gold = <String, MarketGoldPrice>{};
  final goldData = data['gold'];
  if (goldData is Map) {
    for (final MapEntry(:key, :value) in goldData.entries) {
      if (key is! String || value is! Map) continue;
      final buy = _priceOf(value['buy']);
      final sell = _priceOf(value['sell']);
      final fetchedAt = _timeOf(value['fetched_at']);
      final source = value['source'];
      if (buy == null || sell == null || fetchedAt == null) continue;
      if (source is! String) continue;
      gold[key] = MarketGoldPrice(
        priceKey: key,
        labelVi: value['label_vi'] is String
            ? value['label_vi'] as String
            : key,
        labelEn: value['label_en'] is String
            ? value['label_en'] as String
            : key,
        buy: buy,
        sell: sell,
        source: source,
        fetchedAt: fetchedAt,
        sourceTime: _timeOf(value['source_time']),
      );
    }
  }
  final fx = <String, MarketFxRate>{};
  final fxData = data['fx'];
  if (fxData is Map) {
    for (final MapEntry(:key, :value) in fxData.entries) {
      if (key is! String || value is! Map) continue;
      final rate = _priceOf(value['vnd_per_unit']);
      final fetchedAt = _timeOf(value['fetched_at']);
      final source = value['source'];
      if (rate == null || fetchedAt == null || source is! String) continue;
      fx[key] = MarketFxRate(
        code: key,
        vndPerUnit: rate,
        source: source,
        fetchedAt: fetchedAt,
        sourceTime: _timeOf(value['source_time']),
      );
    }
  }
  final sources = <String, MarketSourceStatus>{};
  final sourcesData = data['sources'];
  if (sourcesData is Map) {
    for (final MapEntry(:key, :value) in sourcesData.entries) {
      if (key is! String || value is! Map) continue;
      final failures = value['consecutive_failures'];
      sources[key] = MarketSourceStatus(
        id: key,
        ok: value['status'] == 'ok',
        consecutiveFailures: failures is int ? failures : 0,
        lastSuccessAt: _timeOf(value['last_success_at']),
      );
    }
  }
  return MarketSnapshot(
    gold: gold,
    fx: fx,
    sources: sources,
    updatedAt: _timeOf(data['updated_at']),
  );
}
