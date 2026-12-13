import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/firestore_market_prices_repository.dart';
import 'package:our_money/domain/money/market_snapshot.dart';

import '../../contract/market_prices_contract.dart';

// Firestore marks its references sealed; a fake is fine in tests.
// ignore: subtype_of_sealed_class
class _Snapshot extends Fake implements DocumentSnapshot<Map<String, dynamic>> {
  new(this._data);

  final Map<String, dynamic>? _data;

  @override
  Map<String, dynamic>? data() => _data;
}

// Sealed too, see above.
// ignore: subtype_of_sealed_class
/// `market_prices/latest`: a listener gets the current data first, then
/// every [publish], as Firestore does.
// ignore: must_be_immutable
class _LatestDoc extends Fake
    implements DocumentReference<Map<String, dynamic>> {
  Map<String, dynamic>? current;
  final List<StreamController<DocumentSnapshot<Map<String, dynamic>>>> _open =
      [];

  void publish(Map<String, dynamic>? data) {
    current = data;
    for (final controller in _open) {
      controller.add(_Snapshot(data));
    }
  }

  @override
  Stream<DocumentSnapshot<Map<String, dynamic>>> snapshots({
    bool includeMetadataChanges = false,
    ListenSource source = ListenSource.defaultSource,
  }) {
    late final StreamController<DocumentSnapshot<Map<String, dynamic>>>
    controller;
    controller = StreamController(
      onListen: () => controller.add(_Snapshot(current)),
      onCancel: () => _open.remove(controller),
    );
    _open.add(controller);
    return controller.stream;
  }
}

// Sealed too, see above.
// ignore: subtype_of_sealed_class
class _Collection extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  new(this.latest, this.ids);

  final _LatestDoc latest;
  final List<String> ids;

  @override
  DocumentReference<Map<String, dynamic>> doc([String? path]) {
    ids.add(path!);
    return latest;
  }
}

class _Firestore extends Fake implements FirebaseFirestore {
  new(this.latest);

  final _LatestDoc latest;
  final List<String> paths = [];
  final List<String> ids = [];

  @override
  CollectionReference<Map<String, dynamic>> collection(String path) {
    paths.add(path);
    return _Collection(latest, ids);
  }
}

Timestamp? _stamp(DateTime? time) =>
    time == null ? null : Timestamp.fromDate(time);

/// The data the server writes for [snapshot] (functions/src/market-prices).
Map<String, dynamic> _dataOf(MarketSnapshot snapshot) => {
  'schema_version': 1,
  'updated_at': _stamp(snapshot.updatedAt),
  'gold': {
    for (final price in snapshot.gold.values)
      price.priceKey: {
        'label_vi': price.labelVi,
        'label_en': price.labelEn,
        'unit': 'chi',
        'buy': price.buy,
        'sell': price.sell,
        'source': price.source,
        'source_time': _stamp(price.sourceTime),
        'fetched_at': _stamp(price.fetchedAt),
      },
  },
  'fx': {
    for (final rate in snapshot.fx.values)
      rate.code: {
        'vnd_per_unit': rate.vndPerUnit,
        'source': rate.source,
        'source_time': _stamp(rate.sourceTime),
        'fetched_at': _stamp(rate.fetchedAt),
      },
  },
  'sources': {
    for (final status in snapshot.sources.values)
      status.id: {
        'status': status.ok ? 'ok' : 'error',
        'last_success_at': _stamp(status.lastSuccessAt),
        'consecutive_failures': status.consecutiveFailures,
      },
  },
};

class _Harness implements MarketPricesHarness {
  new() : firestore = _Firestore(_LatestDoc());

  final _Firestore firestore;

  @override
  late final FirestoreMarketPricesRepository repository =
      FirestoreMarketPricesRepository(firestore: firestore);

  @override
  Future<void> publish(MarketSnapshot snapshot) async =>
      firestore.latest.publish(_dataOf(snapshot));
}

void main() {
  marketPricesContract('firestore adapter', () async => _Harness());

  test('listens to market_prices/latest', () async {
    final harness = _Harness();
    await harness.repository.watch().first;
    expect(harness.firestore.paths, ['market_prices']);
    expect(harness.firestore.ids, ['latest']);
  });

  group('marketSnapshotFromData', () {
    final at = Timestamp.fromDate(DateTime.utc(2026, 12, 13, 3));

    test('no document gives an empty snapshot', () {
      expect(marketSnapshotFromData(null).isEmpty, isTrue);
      expect(marketSnapshotFromData({}).isEmpty, isTrue);
    });

    test('leaves out an entry that is not well formed, keeps the others', () {
      final snapshot = marketSnapshotFromData({
        'gold': {
          'good': {'buy': '1', 'sell': '2', 'source': 's', 'fetched_at': at},
          'no_time': {'buy': '1', 'sell': '2', 'source': 's'},
          'zero': {'buy': '0', 'sell': '2', 'source': 's', 'fetched_at': at},
          'text': {'buy': 'x', 'sell': '2', 'source': 's', 'fetched_at': at},
          'not_a_map': 5,
        },
        'fx': {
          'USD': {'vnd_per_unit': '25870', 'source': 's', 'fetched_at': at},
          'EUR': {'vnd_per_unit': '-1', 'source': 's', 'fetched_at': at},
        },
      });
      expect(snapshot.gold.keys, ['good']);
      expect(snapshot.fx.keys, ['USD']);
      // A missing label falls back to the key.
      expect(snapshot.gold['good']?.labelVi, 'good');
    });

    test('reads the status of a source', () {
      final snapshot = marketSnapshotFromData({
        'sources': {
          'sjc': {'status': 'error', 'consecutive_failures': 3},
          'pnj': {'status': 'ok', 'last_success_at': at},
        },
      });
      expect(snapshot.sources['sjc']?.ok, isFalse);
      expect(snapshot.sources['sjc']?.consecutiveFailures, 3);
      expect(snapshot.sources['pnj']?.lastSuccessAt, at.toDate().toUtc());
    });
  });
}
