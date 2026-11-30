import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart' show FirebaseFunctions;
import 'package:flutter/foundation.dart' show immutable, kIsWeb;
import 'package:our_money/data/firestore/command_errors.dart';
import 'package:our_money/domain/consent/consent.dart';
import 'package:our_money/domain/consent/consent_repository.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/services/connectivity_service.dart';
import 'package:our_money/services/error_reporter.dart';
import 'package:our_money/services/impl/firebase/firebase_backend_initializer.dart'
    show functionsRegion;
import 'package:package_info_plus/package_info_plus.dart';

/// Root collection of the consent records.
const String consentsCollection = 'consents';

/// Path of the app-wide settings document (`policy_version`,
/// `privacy_policy_url`).
const String appConfigPath = 'config/app';

/// Name of the Command that records consent.
const String recordConsentCommand = 'recordConsent';

/// Fixed `reason` of every [RecordConsentFailedError] report.
const String recordConsentFailedReason = 'record consent failed';

/// The `app_version` sent when the version cannot be read or does not fit.
const String unknownAppVersion = 'unknown';

/// What the Command accepts as `app_version`.
final RegExp _appVersionPattern = RegExp(r'^[0-9A-Za-z.+-]{1,32}$');

/// The [Failure] for a `recordConsent` error [code]: no connection, terms
/// changed in the meantime, or anything else.
Failure consentFailureFromCode(String code) {
  if (isCommandNetworkErrorCode(code)) return const NetworkRequiredFailure();
  if (code == 'failed-precondition') return const ConsentRequiredFailure();
  return const SyncRejectedFailure();
}

/// Whether a `recordConsent` error [code] is reported to the
/// `ErrorReporter`: only the unexpected ones (not the network or a terms
/// change).
bool isReportedConsentCode(String code) =>
    consentFailureFromCode(code) is SyncRejectedFailure;

/// Reported to the `ErrorReporter` when `recordConsent` fails for an
/// unexpected reason. Holds only the error [code], never the message, the
/// details or the request data (AD-15).
@immutable
final class RecordConsentFailedError implements Exception {
  /// Creates the report for [code].
  const new(this.code);

  /// The `FirebaseFunctionsException.code`, or [unexpectedCode].
  final String code;

  /// The [code] of an error that is not a `FirebaseException`.
  static const String unexpectedCode = 'unexpected';

  @override
  String toString() => 'RecordConsentFailedError($code)';
}

/// The `app_version` for [version] and [buildNumber] (`0.1.0+1`), or
/// [unknownAppVersion] when it does not fit what the Command accepts.
String appVersionLabel(String version, String buildNumber) {
  final label = buildNumber.isEmpty ? version : '$version+$buildNumber';
  return _appVersionPattern.hasMatch(label) ? label : unknownAppVersion;
}

/// The request data of `recordConsent`.
Map<String, Object> consentPayload({
  required ConsentChoices choices,
  required int policyVersion,
  required String locale,
  required bool isWeb,
  required String appVersion,
}) => {
  'policy_version': policyVersion,
  'locale': locale,
  'platform': isWeb ? 'web' : 'android',
  'app_version': appVersion,
  'choices': {
    ConsentPurpose.core.wireName: true,
    ConsentPurpose.analytics.wireName: choices.analytics,
    ConsentPurpose.errorReports.wireName: choices.errorReports,
  },
};

/// A [ConsentRecord] from the data of a `consents/{id}` document, or `null`
/// when the data does not look like a record.
ConsentRecord? consentRecordFrom(String id, Map<String, Object?> data) {
  final purpose = ConsentPurpose.fromWire(data['purpose']);
  final accepted = data['accepted'];
  final version = data['policy_version'];
  if (purpose == null || accepted is! bool || version is! num) return null;
  final time = data['server_time'];
  return ConsentRecord(
    id: id,
    purpose: purpose,
    accepted: accepted,
    policyVersion: version.toInt(),
    serverTime: time is Timestamp ? time.toDate().toUtc() : null,
  );
}

/// The [PolicyInfo] from the data of `config/app` (`null` when it does not
/// exist).
PolicyInfo policyInfoFrom(Map<String, Object?>? data) => PolicyInfo(
  version: policyVersionFrom(data?['policy_version']),
  privacyPolicyUrl: privacyPolicyUrlFrom(data?['privacy_policy_url']),
);

/// [ConsentRepository] on Firestore and the `recordConsent` Command.
///
/// - [watch] listens to the user's own `consents` (the rules allow only
///   those) and to `config/app`, and gives a [ConsentState] once both have
///   answered, then on every change. A read error goes on as a stream error.
/// - [record] calls `recordConsent` in [functionsRegion] with the platform
///   and the app version. It never throws; an unexpected error goes to
///   [reporter] as a [RecordConsentFailedError] with the error code only.
///   Offline ([connectivity]) it fails at once with
///   [NetworkRequiredFailure], without calling the Command.
class FirestoreConsentRepository implements ConsentRepository {
  /// Creates the repository. [firestore] and [functions] default to the
  /// instances of the default Firebase app, read only when needed; [isWeb]
  /// defaults to [kIsWeb]; [appVersion] defaults to the installed version.
  new({
    this.reporter,
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
    this.isWeb = kIsWeb,
    Future<String> Function()? appVersion,
    this.connectivity,
  }) : _firestoreOverride = firestore,
       _functionsOverride = functions,
       _appVersion = appVersion ?? _installedAppVersion;

  /// Checked before `recordConsent` ([mayReachCommands]): offline, [record]
  /// fails at once with [NetworkRequiredFailure]. `null` checks nothing.
  final ConnectivityService? connectivity;

  final FirebaseFirestore? _firestoreOverride;
  final FirebaseFunctions? _functionsOverride;
  final Future<String> Function() _appVersion;

  /// Receives a [RecordConsentFailedError] for every unexpected failure.
  final ErrorReporter? reporter;

  /// Whether the app runs on web (`platform: web`) or Android.
  final bool isWeb;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  FirebaseFunctions get _functions =>
      _functionsOverride ??
      FirebaseFunctions.instanceFor(region: functionsRegion);

  static Future<String> _installedAppVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      return appVersionLabel(info.version, info.buildNumber);
    } on Object {
      return unknownAppVersion;
    }
  }

  @override
  Stream<ConsentState> watch(String uid) {
    late final StreamController<ConsentState> controller;
    final subscriptions = <StreamSubscription<Object?>>[];
    List<ConsentRecord>? records;
    PolicyInfo? policy;
    // A listener that failed has stopped: the other one alone would build
    // a state from frozen data, so nothing is emitted after a failure.
    var failed = false;

    void emit() {
      if (failed || controller.isClosed) return;
      final currentRecords = records;
      final currentPolicy = policy;
      if (currentRecords == null || currentPolicy == null) return;
      controller.add(consentStateOf(currentRecords, currentPolicy));
    }

    void fail(Object error, StackTrace stack) {
      failed = true;
      for (final subscription in subscriptions) {
        unawaited(subscription.cancel());
      }
      subscriptions.clear();
      if (!controller.isClosed) controller.addError(error, stack);
    }

    controller = StreamController<ConsentState>(
      onListen: () {
        try {
          subscriptions
            ..add(
              _firestore
                  .collection(consentsCollection)
                  .where('uid', isEqualTo: uid)
                  .snapshots()
                  .listen((snapshot) {
                    records = [
                      for (final doc in snapshot.docs)
                        ?consentRecordFrom(doc.id, doc.data()),
                    ];
                    emit();
                  }, onError: fail),
            )
            ..add(
              _firestore.doc(appConfigPath).snapshots().listen((snapshot) {
                policy = policyInfoFrom(snapshot.data());
                emit();
              }, onError: fail),
            );
        } on Object catch (error, stack) {
          // Firebase did not start: the state cannot be read.
          fail(error, stack);
        }
      },
      onCancel: () async {
        for (final subscription in subscriptions) {
          await subscription.cancel();
        }
        subscriptions.clear();
      },
    );
    return controller.stream;
  }

  @override
  Future<Result<void, Failure>> record({
    required ConsentChoices choices,
    required int policyVersion,
    required String locale,
  }) async {
    if (!await mayReachCommands(connectivity)) {
      return const Err(NetworkRequiredFailure());
    }
    try {
      final payload = consentPayload(
        choices: choices,
        policyVersion: policyVersion,
        locale: locale,
        isWeb: isWeb,
        appVersion: await _appVersion(),
      );
      await _functions
          .httpsCallable(recordConsentCommand)
          .call<Object?>(payload);
      return const Ok(null);
    } on FirebaseException catch (error) {
      if (isWebOfflineError(
        isWeb: isWeb,
        code: error.code,
        message: error.message,
      )) {
        return const Err(NetworkRequiredFailure());
      }
      final failure = consentFailureFromCode(error.code);
      if (failure is SyncRejectedFailure) _report(error.code);
      return Err(failure);
    } on Object {
      _report(RecordConsentFailedError.unexpectedCode);
      return const Err(SyncRejectedFailure());
    }
  }

  /// Reports an unexpected failure with the error [code] only: never the
  /// exception, its message or the request data (AD-15).
  void _report(String code) {
    final sink = reporter;
    if (sink == null) return;
    try {
      unawaited(
        sink
            .recordError(
              RecordConsentFailedError(code),
              StackTrace.current,
              reason: recordConsentFailedReason,
            )
            .catchError((Object _) {}),
      );
    } on Object {
      // Reporting must never break the consent screen.
    }
  }
}
