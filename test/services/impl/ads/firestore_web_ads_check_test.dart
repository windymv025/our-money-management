import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/services/impl/ads/firestore_web_ads_check.dart';

final DateTime _now = DateTime.utc(2027, 1, 10);

Map<String, dynamic> _plan(DateTime? expiresAt) => {
  'sources': [
    {
      'source': 'grant',
      'tier': 'premium',
      'expires_at': expiresAt == null ? null : Timestamp.fromDate(expiresAt),
    },
  ],
};

void main() {
  bool clear({Map<String, dynamic>? plan, Map<String, dynamic>? nutrition}) =>
      webAdsClear(plan: plan, nutrition: nutrition, now: _now);

  test('clear without a paid plan and with Ăn uống off', () {
    expect(clear(), isTrue);
    expect(clear(plan: {'sources': <Object>[]}), isTrue);
    expect(clear(plan: _plan(DateTime.utc(2027, 1, 9))), isTrue);
    expect(clear(nutrition: {'enabled': false}), isTrue);
  });

  test('not clear with a gift or with Ăn uống on', () {
    expect(clear(plan: _plan(null)), isFalse);
    expect(clear(plan: _plan(DateTime.utc(2027, 2))), isFalse);
    expect(clear(nutrition: {'enabled': true}), isFalse);
  });

  test('not clear with data that is not well formed', () {
    expect(clear(plan: const {}), isFalse);
    expect(
      clear(
        plan: {
          'sources': ['premium'],
        },
      ),
      isFalse,
    );
    expect(clear(nutrition: const {}), isFalse);
  });

  test('reads both documents, and a failed read is not clear', () async {
    final paths = <String>[];
    final ok = FirestoreWebAdsCheck(
      read: (path) async {
        paths.add(path);
        return null;
      },
      clock: () => _now,
    );
    expect(await ok.isClear('h1'), isTrue);
    expect(paths, [
      'households/h1/server/plan',
      'households/h1/settings/nutrition',
    ]);

    final failing = FirestoreWebAdsCheck(
      read: (path) async => path.endsWith('plan')
          ? null
          : throw FirebaseException(plugin: 'firestore', code: 'unavailable'),
    );
    expect(await failing.isClear('h1'), isFalse);
  });
}
