import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart' show FirebaseFunctions;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:our_money/data/firestore/command_errors.dart';
import 'package:our_money/data/firestore/firestore_consent_repository.dart'
    show appVersionLabel, recordConsentCommand, unknownAppVersion;
import 'package:our_money/data/firestore/nutrition/firestore_nutrition_repository.dart';
import 'package:our_money/data/firestore/nutrition/firestore_nutrition_writer.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_fields.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_settings_dto.dart';
import 'package:our_money/data/firestore/sync/firestore_values.dart';
import 'package:our_money/data/firestore/sync/sync_marks.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/nutrition/nutrition_repository.dart';
import 'package:our_money/domain/nutrition/nutrition_settings.dart';
import 'package:our_money/domain/nutrition/nutrition_writer.dart';
import 'package:our_money/services/connectivity_service.dart';
import 'package:our_money/services/error_reporter.dart';
import 'package:our_money/services/impl/firebase/firebase_backend_initializer.dart'
    show functionsRegion;
import 'package:package_info_plus/package_info_plus.dart';

/// [NutritionBackend] on Firestore: [FirestoreNutritionRepository] and
/// [FirestoreNutritionWriter], with the marks in [marks] (the same store the
/// local data repository clears with the cache, AD-21).
final class FirestoreNutritionBackend implements NutritionBackend {
  /// Creates the backend. [firestore] defaults to the instance of the default
  /// Firebase app, read only when a repository starts or a writer is made;
  /// `clock` to the device clock.
  new({
    required this.marks,
    this.reporter,
    FirebaseFirestore? firestore,
    this._clock,
    this.reconcileEvery = const Duration(hours: 1),
    this.connectivity,
    FirebaseFunctions? functions,
    this.isWeb = kIsWeb,
    Future<String> Function()? appVersion,
  }) : _firestoreOverride = firestore,
       _functionsOverride = functions,
       _appVersion = appVersion ?? _installedAppVersion;

  final FirebaseFirestore? _firestoreOverride;
  final FirebaseFunctions? _functionsOverride;
  final Future<String> Function() _appVersion;
  final DateTime Function()? _clock;

  /// Checked before `recordConsent`; `null` checks nothing.
  final ConnectivityService? connectivity;

  /// Whether the app runs on web (`platform: web`) or Android.
  final bool isWeb;

  /// Where the sync marks are kept.
  final SyncMarks marks;

  /// Receives the sync's error reports.
  final ErrorReporter? reporter;

  /// How often each repository reconciles its collections with the server.
  final Duration reconcileEvery;

  FirebaseFirestore _firestore() =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  @override
  NutritionRepository repository(NutritionScope scope) =>
      FirestoreNutritionRepository(
        firestore: _firestore,
        scope: scope,
        marks: marks,
        reporter: reporter,
        reconcileEvery: reconcileEvery,
      );

  @override
  NutritionWriter writer(NutritionScope scope) => FirestoreNutritionWriter(
    firestore: _firestore(),
    householdId: scope.householdId,
    uid: scope.uid,
    clock: _clock,
  );

  @override
  Stream<NutritionSettings> watchSettings(NutritionScope scope) {
    final DocumentReference<Map<String, dynamic>> reference;
    try {
      reference = _firestore().doc(nutritionSettingsPath(scope.householdId));
    } on Object {
      return const Stream.empty();
    }
    return reference
        .snapshots()
        .map((snapshot) {
          final data = snapshot.data();
          if (data == null) return _off;
          return switch (NutritionSettingsDto.fromMap(
            dataFromFirestore(data),
          )) {
            Ok(:final value) => value.settings,
            // A document this app cannot read counts as off.
            Err() => _off,
          };
        })
        .handleError((Object _) {});
  }

  static Future<String> _installedAppVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      return appVersionLabel(info.version, info.buildNumber);
    } on Object {
      return unknownAppVersion;
    }
  }

  @override
  Future<Result<String, Failure>> recordConsent(
    NutritionScope scope, {
    required int policyVersion,
    required String locale,
    String? subjectProfileId,
    bool subjectIsSelf = false,
  }) async {
    if (!await mayReachCommands(connectivity)) {
      return const Err(NetworkRequiredFailure());
    }
    try {
      final functions =
          _functionsOverride ??
          FirebaseFunctions.instanceFor(region: functionsRegion);
      final result = await functions
          .httpsCallable(recordConsentCommand)
          .call<Object?>(
            nutritionConsentPayload(
              householdId: scope.householdId,
              policyVersion: policyVersion,
              locale: locale,
              isWeb: isWeb,
              appVersion: await _appVersion(),
              subjectProfileId: subjectProfileId,
              subjectIsSelf: subjectIsSelf,
            ),
          );
      final id = nutritionConsentIdFrom(result.data);
      if (id == null) return const Err(SyncRejectedFailure());
      return Ok(id);
    } on FirebaseException catch (error) {
      if (isCommandNetworkErrorCode(error.code) ||
          isWebOfflineError(
            isWeb: isWeb,
            code: error.code,
            message: error.message,
          )) {
        return const Err(NetworkRequiredFailure());
      }
      return Err(switch (error.code) {
        'permission-denied' => const PermissionDeniedFailure(),
        'failed-precondition' => const ConsentRequiredFailure(),
        _ => const SyncRejectedFailure(),
      });
    } on Object {
      return const Err(SyncRejectedFailure());
    }
  }

  @override
  Future<Result<void, Failure>> setEnabled(
    NutritionScope scope, {
    required bool enabled,
    String? consentId,
  }) async {
    // The write would wait for the server while offline; turning on needs
    // the network (turning off is kept and sent later).
    if (enabled && !await mayReachCommands(connectivity)) {
      return const Err(NetworkRequiredFailure());
    }
    try {
      final write = _firestore()
          .doc(nutritionSettingsPath(scope.householdId))
          .set(
            nutritionSettingsData(enabled: enabled, consentId: consentId),
            SetOptions(merge: true),
          );
      if (enabled) {
        await write;
      } else {
        // Offline the write is queued but its future waits for the server.
        await write.timeout(const Duration(seconds: 5));
      }
      return const Ok(null);
    } on TimeoutException {
      return const Ok(null);
    } on FirebaseException catch (error) {
      return Err(
        error.code == 'permission-denied'
            ? const PermissionDeniedFailure()
            : const SyncRejectedFailure(),
      );
    } on Object {
      return const Err(SyncRejectedFailure());
    }
  }

  @override
  Future<Result<void, Failure>> setAiEnabled(
    NutritionScope scope, {
    required bool enabled,
  }) async {
    try {
      final write = _firestore()
          .doc(nutritionSettingsPath(scope.householdId))
          .set(nutritionAiSettingsData(enabled), SetOptions(merge: true));
      // Offline the write is queued but its future waits for the server.
      await write.timeout(const Duration(seconds: 5));
      return const Ok(null);
    } on TimeoutException {
      return const Ok(null);
    } on FirebaseException catch (error) {
      return Err(
        error.code == 'permission-denied'
            ? const PermissionDeniedFailure()
            : const SyncRejectedFailure(),
      );
    } on Object {
      return const Err(SyncRejectedFailure());
    }
  }

  @override
  Future<Result<void, Failure>> purgeProfile(
    NutritionScope scope,
    String profileId,
  ) async {
    if (!await mayReachCommands(connectivity)) {
      return const Err(NetworkRequiredFailure());
    }
    try {
      final functions =
          _functionsOverride ??
          FirebaseFunctions.instanceFor(region: functionsRegion);
      await functions
          .httpsCallable(purgeNutritionProfileCommand)
          .call<Object?>(
            purgeNutritionProfilePayload(
              householdId: scope.householdId,
              profileId: profileId,
            ),
          );
      return const Ok(null);
    } on FirebaseException catch (error) {
      if (isCommandNetworkErrorCode(error.code) ||
          isWebOfflineError(
            isWeb: isWeb,
            code: error.code,
            message: error.message,
          )) {
        return const Err(NetworkRequiredFailure());
      }
      return Err(switch (error.code) {
        'permission-denied' => const PermissionDeniedFailure(),
        'not-found' => const NotFoundFailure(),
        _ => const SyncRejectedFailure(),
      });
    } on Object {
      return const Err(SyncRejectedFailure());
    }
  }

  static final NutritionSettings _off = NutritionSettings(
    editedAt: DateTime.utc(1970),
  );
}

/// The request data of `recordConsent` for the `nutrition` purpose, or, with
/// [subjectProfileId], for the `nutrition_profile` purpose of that profile
/// (the extra keys `subject_profile_id` and `subject_is_self`).
Map<String, Object> nutritionConsentPayload({
  required String householdId,
  required int policyVersion,
  required String locale,
  required bool isWeb,
  required String appVersion,
  String? subjectProfileId,
  bool subjectIsSelf = false,
}) => {
  'policy_version': policyVersion,
  'locale': locale,
  'platform': isWeb ? 'web' : 'android',
  'app_version': appVersion,
  'purpose': subjectProfileId == null ? 'nutrition' : 'nutrition_profile',
  'household_id': householdId,
  'subject_profile_id': ?subjectProfileId,
  if (subjectProfileId != null) 'subject_is_self': subjectIsSelf,
};

/// The name of the Command that deletes a nutrition profile for good.
const String purgeNutritionProfileCommand = 'purgeNutritionProfile';

/// The request data of `purgeNutritionProfile`: exactly the household and the
/// profile.
Map<String, Object> purgeNutritionProfilePayload({
  required String householdId,
  required String profileId,
}) => {'household_id': householdId, 'profile_id': profileId};

/// The `consent_id` of the `recordConsent` answer, or `null` when it is
/// missing.
String? nutritionConsentIdFrom(Object? data) {
  if (data is! Map) return null;
  final id = data['consent_id'];
  return id is String && id.isNotEmpty ? id : null;
}

/// The fields written to `settings/nutrition` (merged): the switch, the
/// consent when given, and the server time the Rules ask for.
Map<String, Object> nutritionSettingsData({
  required bool enabled,
  String? consentId,
}) => {
  NutritionSettingsFields.enabled: enabled,
  NutritionSettingsFields.consentId: ?consentId,
  'server_updated_at': FieldValue.serverTimestamp(),
};

/// The fields written to `settings/nutrition` (merged) by the AI switch.
Map<String, Object> nutritionAiSettingsData(bool enabled) => {
  NutritionSettingsFields.aiEnabled: enabled,
  'server_updated_at': FieldValue.serverTimestamp(),
};
