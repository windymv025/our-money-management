import 'dart:async';

import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:our_money/app/flavor.dart';
import 'package:our_money/services/error_reporter.dart';
import 'package:our_money/services/feature_flags.dart';

/// Fixed `reason` of a Remote Config start failure report.
const String remoteConfigFailedReason = 'while reading remote config';

/// Fixed `reason` of every [InvalidRemoteConfigError] report.
const String invalidRemoteConfigReason = 'invalid remote config';

/// How long one fetch may take before the app goes on with what it has.
const Duration remoteConfigFetchTimeout = Duration(seconds: 10);

/// How old fetched values may get before a new fetch goes to the server:
/// short on `dev`, so a changed value shows quickly while testing.
Duration minimumFetchIntervalOf(Flavor flavor) => switch (flavor) {
  Flavor.dev => const Duration(minutes: 5),
  Flavor.prod => const Duration(hours: 1),
};

/// The part of Firebase Remote Config that [FirebaseFeatureFlags] uses, so
/// tests can stand in for it.
abstract interface class RemoteConfigSource {
  /// Sets the values used before anything was fetched.
  Future<void> setDefaults(Map<String, Object> defaults);

  /// Sets the fetch timeout and how often a fetch may reach the server.
  Future<void> setConfigSettings({
    required Duration fetchTimeout,
    required Duration minimumFetchInterval,
  });

  /// Loads the values activated at an earlier start.
  Future<void> ensureInitialized();

  /// Fetches the newest values and activates them; returns whether they
  /// changed.
  Future<bool> fetchAndActivate();

  /// Activates the values fetched last; returns whether they changed.
  Future<bool> activate();

  /// Every active value (fetched or default) as a string, by key.
  Map<String, String> getAll();

  /// Fires when the server has new values (real-time updates).
  Stream<void> get onConfigUpdated;
}

/// [RemoteConfigSource] on `FirebaseRemoteConfig.instance`, read only when
/// first used (after Firebase is initialized).
class FirebaseRemoteConfigSource implements RemoteConfigSource {
  /// Creates the source.
  const new();

  FirebaseRemoteConfig get _config => FirebaseRemoteConfig.instance;

  @override
  Future<void> setDefaults(Map<String, Object> defaults) =>
      _config.setDefaults(defaults);

  @override
  Future<void> setConfigSettings({
    required Duration fetchTimeout,
    required Duration minimumFetchInterval,
  }) => _config.setConfigSettings(
    RemoteConfigSettings(
      fetchTimeout: fetchTimeout,
      minimumFetchInterval: minimumFetchInterval,
    ),
  );

  @override
  Future<void> ensureInitialized() => _config.ensureInitialized();

  @override
  Future<bool> fetchAndActivate() => _config.fetchAndActivate();

  @override
  Future<bool> activate() => _config.activate();

  @override
  Map<String, String> getAll() => {
    for (final MapEntry(:key, :value) in _config.getAll().entries)
      key: value.asString(),
  };

  @override
  Stream<void> get onConfigUpdated => _config.onConfigUpdated;
}

/// [FeatureFlags] on Firebase Remote Config (AD-14).
///
/// [watch] first emits the values activated at an earlier start (or the
/// bundled defaults the first time), then fetches in the background and
/// emits again when the values change, and after that activates and emits
/// every real-time update. Nothing waits for the network: a failed fetch or
/// real-time connection (offline) is not reported and the app keeps its
/// values. A failure to start Remote Config is reported with
/// [remoteConfigFailedReason] and the bundled defaults are emitted. Values
/// that cannot be read are reported as [InvalidRemoteConfigError] with the
/// keys only, once per set of keys.
///
/// Remote Config runs before consent: it is needed to run the app (S7). A
/// fetch sends the Firebase Installation ID and basic app and device facts
/// (app ID and version, language, time zone, platform), but no account or
/// ledger data, and nothing to Analytics.
class FirebaseFeatureFlags implements FeatureFlags {
  /// Creates the flags for [flavor], reporting to [reporter]. [source]
  /// defaults to [FirebaseRemoteConfigSource].
  new({
    required this.reporter,
    required this.flavor,
    RemoteConfigSource? source,
  }) : source = source ?? const FirebaseRemoteConfigSource();

  /// Where start failures and unreadable values are reported.
  final ErrorReporter reporter;

  /// The flavor, which sets the minimum fetch interval.
  final Flavor flavor;

  /// The Remote Config behind the flags.
  final RemoteConfigSource source;

  final Set<String> _reportedKeySets = {};

  @override
  Stream<FeatureFlagValues> watch() {
    StreamSubscription<void>? updates;
    var cancelled = false;
    late final StreamController<FeatureFlagValues> controller;
    FeatureFlagValues? last;

    void emit(FeatureFlagValues values) {
      if (cancelled || values == last) return;
      last = values;
      _reportInvalid(values);
      controller.add(values);
    }

    void emitActive() {
      try {
        emit(FeatureFlagValues.fromRaw(source.getAll()));
      } on Object {
        // Nothing new to read; keep the values the app has.
      }
    }

    Future<void> run() async {
      try {
        await source.setDefaults(featureFlagDefaults);
        await source.setConfigSettings(
          fetchTimeout: remoteConfigFetchTimeout,
          minimumFetchInterval: minimumFetchIntervalOf(flavor),
        );
        await source.ensureInitialized();
      } on Object catch (error, stack) {
        await reporter.recordError(
          error,
          stack,
          reason: remoteConfigFailedReason,
        );
        emit(FeatureFlagValues.defaults);
        return;
      }
      emitActive();
      try {
        await source.fetchAndActivate();
      } on Object {
        // Offline or throttled: not an error, the active values stay.
      }
      if (cancelled) return;
      emitActive();
      try {
        updates = source.onConfigUpdated.listen(
          (_) => unawaited(_activateThen(emitActive)),
          onError: (Object _) {
            // Real-time updates are best effort.
          },
          cancelOnError: false,
        );
      } on Object {
        // No real-time updates on this platform: fetches still work.
      }
    }

    controller = StreamController<FeatureFlagValues>(
      onListen: () => unawaited(run()),
      onCancel: () async {
        cancelled = true;
        await updates?.cancel();
      },
    );
    return controller.stream;
  }

  Future<void> _activateThen(void Function() emitActive) async {
    try {
      await source.activate();
    } on Object {
      return;
    }
    emitActive();
  }

  void _reportInvalid(FeatureFlagValues values) {
    if (values.invalidKeys.isEmpty) return;
    final error = InvalidRemoteConfigError(values.invalidKeys);
    if (!_reportedKeySets.add(error.keys.join(','))) return;
    unawaited(
      reporter.recordError(
        error,
        StackTrace.current,
        reason: invalidRemoteConfigReason,
      ),
    );
  }
}
