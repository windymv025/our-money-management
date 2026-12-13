import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:our_money/data/firestore/nutrition/firestore_nutrition_repository.dart';
import 'package:our_money/data/firestore/nutrition/firestore_nutrition_writer.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_fields.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_settings_dto.dart';
import 'package:our_money/data/firestore/sync/firestore_values.dart';
import 'package:our_money/data/firestore/sync/sync_marks.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/nutrition/nutrition_repository.dart';
import 'package:our_money/domain/nutrition/nutrition_settings.dart';
import 'package:our_money/domain/nutrition/nutrition_writer.dart';
import 'package:our_money/services/error_reporter.dart';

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
  }) : _firestoreOverride = firestore;

  final FirebaseFirestore? _firestoreOverride;
  final DateTime Function()? _clock;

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

  static final NutritionSettings _off = NutritionSettings(
    editedAt: DateTime.utc(1970),
  );
}
