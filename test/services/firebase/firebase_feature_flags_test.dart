import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/flavor.dart';
import 'package:our_money/services/feature_flags.dart';
import 'package:our_money/services/impl/firebase/firebase_feature_flags.dart';

import '../../support/fake_error_reporter.dart';

/// A [RemoteConfigSource] that keeps the active values in [active], the
/// values a fetch brings in [fetched], and logs every call in [calls].
class _FakeSource implements RemoteConfigSource {
  /// The active values; [getAll] adds the defaults under them.
  Map<String, String> active = {};

  /// What [fetchAndActivate] makes active, or `null` for no change.
  Map<String, String>? fetched;

  /// Values fetched by the real-time listener, made active by [activate].
  Map<String, String>? pendingUpdate;

  final List<String> calls = [];
  Map<String, Object>? defaults;
  Duration? fetchTimeout;
  Duration? minimumFetchInterval;

  Exception? initError;
  Exception? fetchError;
  Exception? activateError;
  Completer<void>? fetchHold;

  final StreamController<void> updates = StreamController.broadcast();

  @override
  Future<void> setDefaults(Map<String, Object> defaults) async {
    calls.add('setDefaults');
    final error = initError;
    if (error != null) throw error;
    this.defaults = defaults;
  }

  @override
  Future<void> setConfigSettings({
    required Duration fetchTimeout,
    required Duration minimumFetchInterval,
  }) async {
    calls.add('setConfigSettings');
    this.fetchTimeout = fetchTimeout;
    this.minimumFetchInterval = minimumFetchInterval;
  }

  @override
  Future<void> ensureInitialized() async => calls.add('ensureInitialized');

  @override
  Future<bool> fetchAndActivate() async {
    calls.add('fetchAndActivate');
    await fetchHold?.future;
    final error = fetchError;
    if (error != null) throw error;
    final values = fetched;
    if (values == null) return false;
    active = values;
    return true;
  }

  @override
  Future<bool> activate() async {
    calls.add('activate');
    final error = activateError;
    if (error != null) throw error;
    final values = pendingUpdate;
    if (values == null) return false;
    active = values;
    pendingUpdate = null;
    return true;
  }

  @override
  Map<String, String> getAll() => {
    for (final MapEntry(:key, :value) in (defaults ?? const {}).entries)
      key: '$value',
    ...active,
  };

  @override
  Stream<void> get onConfigUpdated {
    calls.add('onConfigUpdated');
    return updates.stream;
  }
}

FeatureFlagValues _values(Map<String, String> raw) =>
    FeatureFlagValues.fromRaw(raw);

void main() {
  late RecordingErrorReporter reporter;

  setUp(() => reporter = RecordingErrorReporter());

  FirebaseFeatureFlags flagsFor(
    _FakeSource source, {
    Flavor flavor = Flavor.prod,
  }) =>
      FirebaseFeatureFlags(reporter: reporter, flavor: flavor, source: source);

  test(
    'sets the bundled defaults and the fetch settings, then reads',
    () async {
      final source = _FakeSource();
      final emitted = <FeatureFlagValues>[];
      final subscription = flagsFor(source).watch().listen(emitted.add);
      addTearDown(subscription.cancel);
      await pumpEventQueue();

      expect(source.defaults, same(featureFlagDefaults));
      expect(source.fetchTimeout, const Duration(seconds: 10));
      expect(source.calls.take(4), [
        'setDefaults',
        'setConfigSettings',
        'ensureInitialized',
        'fetchAndActivate',
      ]);
      expect(emitted, [FeatureFlagValues.defaults]);
      expect(reporter.recorded, isEmpty);
    },
  );

  test('minimum fetch interval: 5 minutes on dev, 1 hour on prod', () async {
    for (final (flavor, interval) in [
      (Flavor.dev, const Duration(minutes: 5)),
      (Flavor.prod, const Duration(hours: 1)),
    ]) {
      final source = _FakeSource();
      final subscription = flagsFor(
        source,
        flavor: flavor,
      ).watch().listen((_) {});
      await pumpEventQueue();
      await subscription.cancel();

      expect(source.minimumFetchInterval, interval);
      expect(minimumFetchIntervalOf(flavor), interval);
    }
  });

  test('emits the values activated before at once, then the fetched ones, '
      'without waiting for the fetch', () async {
    final source = _FakeSource()
      ..active = {'min_app_version': '9.0.0'}
      ..fetched = {'min_app_version': '0.2.0'}
      ..fetchHold = Completer<void>();
    final emitted = <FeatureFlagValues>[];
    final subscription = flagsFor(source).watch().listen(emitted.add);
    addTearDown(subscription.cancel);
    await pumpEventQueue();

    expect(emitted, [
      _values({'min_app_version': '9.0.0'}),
    ]);

    source.fetchHold!.complete();
    await pumpEventQueue();

    expect(emitted, [
      _values({'min_app_version': '9.0.0'}),
      _values({'min_app_version': '0.2.0'}),
    ]);
  });

  test('a fetch that changes nothing emits nothing new', () async {
    final source = _FakeSource()..fetched = {};
    final emitted = <FeatureFlagValues>[];
    final subscription = flagsFor(source).watch().listen(emitted.add);
    addTearDown(subscription.cancel);
    await pumpEventQueue();

    expect(emitted, [FeatureFlagValues.defaults]);
  });

  test('a real-time update is activated and emitted', () async {
    final source = _FakeSource();
    final emitted = <FeatureFlagValues>[];
    final subscription = flagsFor(source).watch().listen(emitted.add);
    addTearDown(subscription.cancel);
    await pumpEventQueue();
    expect(source.calls, contains('onConfigUpdated'));

    source
      ..pendingUpdate = {'min_app_version': '1.0.0'}
      ..updates.add(null);
    await pumpEventQueue();

    expect(source.calls.last, 'activate');
    expect(emitted.last, _values({'min_app_version': '1.0.0'}));

    // Lowered again.
    source
      ..pendingUpdate = {'min_app_version': '0.0.1'}
      ..updates.add(null);
    await pumpEventQueue();

    expect(emitted, hasLength(3));
    expect(emitted.last.minAppVersion, const AppVersion(0, 0, 1));
  });

  test(
    'a failed fetch (offline) is not reported and the values stay',
    () async {
      final source = _FakeSource()
        ..active = {'ads_enabled': 'true'}
        ..fetchError = Exception('offline');
      final emitted = <FeatureFlagValues>[];
      final subscription = flagsFor(source).watch().listen(emitted.add);
      addTearDown(subscription.cancel);
      await pumpEventQueue();

      expect(emitted, [
        _values({'ads_enabled': 'true'}),
      ]);
      expect(reporter.recorded, isEmpty);
      // Real-time updates still start.
      expect(source.calls, contains('onConfigUpdated'));
    },
  );

  test('real-time errors and failed activations are not reported', () async {
    final source = _FakeSource();
    final emitted = <FeatureFlagValues>[];
    final subscription = flagsFor(source).watch().listen(emitted.add);
    addTearDown(subscription.cancel);
    await pumpEventQueue();

    source.updates.addError(Exception('stream closed'));
    source
      ..activateError = Exception('activate failed')
      ..pendingUpdate = {'min_app_version': '5.0.0'}
      ..updates.add(null);
    await pumpEventQueue();

    expect(emitted, [FeatureFlagValues.defaults]);
    expect(reporter.recorded, isEmpty);

    // Later updates still arrive.
    source
      ..activateError = null
      ..updates.add(null);
    await pumpEventQueue();
    expect(emitted.last.minAppVersion, const AppVersion(5));
  });

  test(
    'a start failure is reported and the bundled defaults are emitted',
    () async {
      final failure = Exception('no Firebase app');
      final source = _FakeSource()..initError = failure;
      final emitted = <FeatureFlagValues>[];
      final subscription = flagsFor(source).watch().listen(emitted.add);
      addTearDown(subscription.cancel);
      await pumpEventQueue();

      expect(emitted, [FeatureFlagValues.defaults]);
      expect(reporter.recorded.single.error, same(failure));
      expect(reporter.recorded.single.reason, 'while reading remote config');
      expect(reporter.recorded.single.fatal, isFalse);
      expect(source.calls, isNot(contains('fetchAndActivate')));
    },
  );

  test('unreadable values are reported once per set of keys, without '
      'values', () async {
    final source = _FakeSource()
      ..active = {'min_app_version': 'abc', 'plan_free_max_members': 'x'}
      ..fetched = {
        'min_app_version': 'abc',
        'plan_free_max_members': 'x',
        'ads_enabled': 'true',
      };
    final flags = flagsFor(source);
    final emitted = <FeatureFlagValues>[];
    final subscription = flags.watch().listen(emitted.add);
    addTearDown(subscription.cancel);
    await pumpEventQueue();

    // Two emissions with the same broken keys: one report.
    expect(emitted, hasLength(2));
    expect(emitted.last.minAppVersion, const AppVersion(0));
    final report = reporter.recorded.single;
    expect(report.reason, 'invalid remote config');
    expect(report.error, isA<InvalidRemoteConfigError>());
    final error = report.error as InvalidRemoteConfigError;
    expect(error.keys, ['min_app_version', 'plan_free_max_members']);
    expect('$error', isNot(contains('abc')));

    // Another set of broken keys is reported too.
    source
      ..pendingUpdate = {'ads_enabled': 'maybe'}
      ..updates.add(null);
    await pumpEventQueue();

    expect(reporter.recorded, hasLength(2));
    expect((reporter.recorded.last.error as InvalidRemoteConfigError).keys, [
      'ads_enabled',
    ]);
  });

  test('cancelling stops the real-time listener', () async {
    final source = _FakeSource();
    final subscription = flagsFor(source).watch().listen((_) {});
    await pumpEventQueue();
    expect(source.updates.hasListener, isTrue);

    await subscription.cancel();

    expect(source.updates.hasListener, isFalse);
  });

  test('FirebaseRemoteConfigSource is the default source', () {
    final flags = FirebaseFeatureFlags(reporter: reporter, flavor: Flavor.dev);

    expect(flags.source, isA<FirebaseRemoteConfigSource>());
    expect(flags.reporter, same(reporter));
    expect(flags.flavor, Flavor.dev);
  });

  test('without a Firebase app, watching reports the start failure and '
      'emits the defaults', () async {
    final flags = FirebaseFeatureFlags(reporter: reporter, flavor: Flavor.dev);

    final first = await flags.watch().first;

    expect(first, FeatureFlagValues.defaults);
    expect(reporter.recorded.single.reason, 'while reading remote config');
  });
}
