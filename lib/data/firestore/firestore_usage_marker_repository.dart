import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:our_money/domain/admin/usage_marker.dart';
import 'package:our_money/domain/admin/usage_marker_ports.dart';

/// Root collection of the per-user documents.
const String _usersCollection = 'users';

/// Sub-collection of `users/{uid}` with one document per month.
const String activityCollection = 'activity';

/// Field of `users/{uid}`: the Vietnam day of the last use, `YYYY-MM-DD`.
const String lastActiveOnField = 'last_active_on';

/// [UsageMarkerRepository] over Firestore (Story 18.4, AD-34): the day of use
/// in `users/{uid}.last_active_on` and the month's `activity/{YYYY-MM}`
/// document, with `arrayUnion` so a write never undoes another device's. It
/// writes no amount and no content. The Rules allow only the user to write it,
/// with these fields only.
///
/// Offline-first: the returned future completes when the write reaches the
/// server, which may be much later; the write itself is queued at once.
class FirestoreUsageMarkerRepository implements UsageMarkerRepository {
  /// Creates the repository. [firestore] defaults to the instance of the
  /// default Firebase app, read only when needed.
  new({FirebaseFirestore? firestore}) : _firestoreOverride = firestore;

  final FirebaseFirestore? _firestoreOverride;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> _activity(String uid, String day) =>
      _firestore
          .collection(_usersCollection)
          .doc(uid)
          .collection(activityCollection)
          .doc(usageMonthOf(day));

  @override
  Future<void> writeActive({
    required String uid,
    required String day,
    required UsagePlatform platform,
  }) {
    final batch = _firestore.batch()
      ..set(_firestore.collection(_usersCollection).doc(uid), {
        lastActiveOnField: day,
      }, SetOptions(merge: true))
      ..set(_activity(uid, day), {
        'days': FieldValue.arrayUnion([usageDayNumberOf(day)]),
        'platforms': FieldValue.arrayUnion([platform.wireName]),
      }, SetOptions(merge: true));
    return batch.commit();
  }

  @override
  Future<void> writeRecorded({required String uid, required String day}) =>
      _activity(uid, day).set({
        'recorded_days': FieldValue.arrayUnion([usageDayNumberOf(day)]),
      }, SetOptions(merge: true));
}
