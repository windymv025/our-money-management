import 'dart:async';

import 'package:our_money/services/feature_flags.dart';

/// A [FeatureFlags] for tests that the test drives: [watch] emits [current]
/// at once (unless [startLoading]), then every value passed to [emit].
class FakeFeatureFlags implements FeatureFlags {
  /// Creates the fake with [initial] values, the bundled defaults unless
  /// given. With [startLoading], nothing is emitted until [emit].
  new({FeatureFlagValues? initial, this.startLoading = false})
    : current = initial ?? FeatureFlagValues.defaults;

  /// Creates the fake whose `min_app_version` is [minAppVersion].
  factory withMinVersion(String minAppVersion) =>
      FakeFeatureFlags(initial: valuesWithMinVersion(minAppVersion));

  /// Whether [watch] waits for the first [emit].
  final bool startLoading;

  /// The values emitted last.
  FeatureFlagValues current;

  final StreamController<FeatureFlagValues> _changes =
      StreamController.broadcast();

  @override
  Stream<FeatureFlagValues> watch() async* {
    if (!startLoading) yield current;
    yield* _changes.stream;
  }

  /// Emits [values] to every watcher.
  void emit(FeatureFlagValues values) {
    current = values;
    _changes.add(values);
  }

  /// Emits values whose `min_app_version` is [minAppVersion].
  void setMinVersion(String minAppVersion) =>
      emit(valuesWithMinVersion(minAppVersion));
}

/// The bundled defaults with `min_app_version` [minAppVersion].
FeatureFlagValues valuesWithMinVersion(String minAppVersion) =>
    FeatureFlagValues.fromRaw({FeatureFlagKeys.minAppVersion: minAppVersion});
