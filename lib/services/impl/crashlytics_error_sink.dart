import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:our_money/services/error_reporter.dart';

/// The parts of Crashlytics the sink uses, so tests can fake the SDK.
abstract interface class CrashlyticsApi {
  /// Turns Crashlytics collection on or off.
  Future<void> setCollectionEnabled({required bool enabled});

  /// Deletes the crash reports cached on the device and not yet sent.
  Future<void> deleteUnsentReports();

  /// Sends one report.
  Future<void> recordError(
    Object error,
    StackTrace stack, {
    required bool fatal,
  });
}

/// [CrashlyticsApi] backed by the Firebase Crashlytics SDK (Android).
class FirebaseCrashlyticsApi implements CrashlyticsApi {
  /// Creates the adapter. Firebase must be initialized before it is used.
  const new();

  @override
  Future<void> setCollectionEnabled({required bool enabled}) =>
      FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(enabled);

  @override
  Future<void> deleteUnsentReports() =>
      FirebaseCrashlytics.instance.deleteUnsentReports();

  @override
  Future<void> recordError(
    Object error,
    StackTrace stack, {
    required bool fatal,
  }) => FirebaseCrashlytics.instance.recordError(
    error,
    stack,
    fatal: fatal,
    printDetails: false,
  );
}

/// [ErrorSink] that sends reports to Crashlytics (Android).
///
/// The reporter scrubs reports before they get here (AD-15), so no `reason`
/// is ever passed on. Crash reports cached while collection was off (before
/// consent) are deleted, never uploaded (AD-17).
class CrashlyticsErrorSink implements SwitchableErrorSink {
  /// Creates a sink that sends through `api`.
  new({this._api = const FirebaseCrashlyticsApi()});

  final CrashlyticsApi _api;

  @override
  Future<void> setCollectionEnabled({required bool enabled}) async {
    if (enabled) {
      // Reports cached before consent must not be sent once it is given.
      await _api.deleteUnsentReports();
      await _api.setCollectionEnabled(enabled: true);
    } else {
      await _api.setCollectionEnabled(enabled: false);
      await _api.deleteUnsentReports();
    }
  }

  @override
  Future<void> send(
    Object error,
    StackTrace stack, {
    required bool fatal,
    String? reason,
  }) => _api.recordError(error, stack, fatal: fatal);
}
