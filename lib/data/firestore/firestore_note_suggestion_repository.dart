import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show immutable;
import 'package:our_money/data/firestore/firestore_user_settings_repository.dart'
    show usersCollection;
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/transactions/note_suggestion_repository.dart';
import 'package:our_money/domain/transactions/note_suggestions.dart';
import 'package:our_money/services/error_reporter.dart';

/// Sub-collection of `users/{uid}` holding the note suggestions (AD-3).
const String noteSuggestionsCollection = 'note_suggestions';

/// Field of a note suggestion: its ID, the same as the document ID.
const String noteSuggestionIdField = 'id';

/// Field of a note suggestion: the household whose notes it comes from.
const String noteSuggestionHouseholdIdField = 'household_id';

/// Field of a note suggestion: the note.
const String noteSuggestionTextField = 'text';

/// Field of a note suggestion: when the note was used last (a timestamp).
const String noteSuggestionLastUsedAtField = 'last_used_at';

/// Field of `users/{uid}`: when the user cleared their note suggestions
/// (a timestamp, Story 13.4).
const String noteSuggestionsClearedAtField = 'note_suggestions_cleared_at';

/// The most writes in one `WriteBatch` (a Firestore limit).
const int noteSuggestionBatchSize = 500;

/// Fixed `reason` of every [SaveNoteSuggestionsFailedError] report.
const String saveNoteSuggestionsFailedReason = 'save note suggestions failed';

/// Reported to the `ErrorReporter` when writing note suggestions fails.
/// Holds only the error [code], never a note (AD-15).
@immutable
final class SaveNoteSuggestionsFailedError implements Exception {
  /// Creates the report for [code].
  const new(this.code);

  /// The `FirebaseException.code`, or [unexpectedCode].
  final String code;

  /// The [code] of an error that is not a `FirebaseException`.
  static const String unexpectedCode = 'unexpected';

  @override
  String toString() => 'SaveNoteSuggestionsFailedError($code)';
}

/// The [NoteSuggestion] stored as [data], or `null` when [data] does not
/// have its shape: a non-empty `id` and `household_id`, a `text` of 1 to
/// [noteSuggestionMaxLength] code units and a timestamp `last_used_at`.
NoteSuggestion? noteSuggestionFromMap(Map<String, Object?> data) {
  final id = data[noteSuggestionIdField];
  final householdId = data[noteSuggestionHouseholdIdField];
  final text = data[noteSuggestionTextField];
  final lastUsedAt = data[noteSuggestionLastUsedAtField];
  if (id is! String || id.isEmpty) return null;
  if (householdId is! String || householdId.isEmpty) return null;
  if (text is! String || text.isEmpty) return null;
  if (text.length > noteSuggestionMaxLength) return null;
  if (lastUsedAt is! Timestamp) return null;
  return NoteSuggestion(
    id: id,
    householdId: householdId,
    text: text,
    lastUsedAt: lastUsedAt.toDate().toUtc(),
  );
}

/// The whole document of [suggestion]: exactly the four fields the Rules
/// allow.
Map<String, Object?> noteSuggestionToMap(NoteSuggestion suggestion) => {
  noteSuggestionIdField: suggestion.id,
  noteSuggestionHouseholdIdField: suggestion.householdId,
  noteSuggestionTextField: suggestion.text,
  noteSuggestionLastUsedAtField: Timestamp.fromDate(suggestion.lastUsedAt),
};

/// The stored suggestions of household [householdId] in one answer of the
/// query: each document of [docs] with the shape of [noteSuggestionFromMap],
/// whose `id` is its document ID and whose `household_id` is
/// [householdId], in order; the others left out. `fromServer` is
/// `!isFromCache`.
///
/// Pure: it knows nothing of Firestore, so it is tested without it.
StoredNoteSuggestions storedNoteSuggestionsFromDocs(
  Iterable<({String id, Map<String, Object?> data})> docs, {
  required String householdId,
  required bool isFromCache,
}) => StoredNoteSuggestions(
  items: List.unmodifiable([
    for (final doc in docs)
      if (noteSuggestionFromMap(doc.data) case final suggestion?
          when suggestion.id == doc.id && suggestion.householdId == householdId)
        suggestion,
  ]),
  fromServer: !isFromCache,
);

/// [suggestions] in batches of at most [noteSuggestionBatchSize], in order.
List<List<NoteSuggestion>> noteSuggestionBatches(
  List<NoteSuggestion> suggestions,
) => [
  for (
    var start = 0;
    start < suggestions.length;
    start += noteSuggestionBatchSize
  )
    suggestions.sublist(
      start,
      start + noteSuggestionBatchSize < suggestions.length
          ? start + noteSuggestionBatchSize
          : suggestions.length,
    ),
];

/// [NoteSuggestionRepository] on `users/{uid}/note_suggestions`.
///
/// - [watch] runs one query: `household_id == householdId`, newest
///   `last_used_at` first, at most [noteSuggestionLoadLimit] (the Rules
///   refuse a list without a limit), with metadata changes, so it tells
///   when the data came from the server. A document without the expected
///   shape is skipped. A read error goes on as a stream error.
/// - [save] writes each suggestion as a whole document (`set` without
///   merge) in `WriteBatch`es of at most [noteSuggestionBatchSize], and
///   returns once they are queued: the Firestore cache shows them at once,
///   and the server gets them when the device is online. A failed commit
///   goes to [reporter] as a [SaveNoteSuggestionsFailedError] with the
///   error code only. Never throws.
class FirestoreNoteSuggestionRepository implements NoteSuggestionRepository {
  /// Creates the repository. [firestore] defaults to the instance of the
  /// default Firebase app, read only when needed.
  new({this.reporter, FirebaseFirestore? firestore})
    : _firestoreOverride = firestore;

  final FirebaseFirestore? _firestoreOverride;

  /// Receives a [SaveNoteSuggestionsFailedError] for every failed write.
  final ErrorReporter? reporter;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _collection(String uid) =>
      _firestore
          .collection(usersCollection)
          .doc(uid)
          .collection(noteSuggestionsCollection);

  @override
  Stream<StoredNoteSuggestions> watch(String uid, String householdId) {
    final Stream<QuerySnapshot<Map<String, dynamic>>> snapshots;
    try {
      snapshots = _collection(uid)
          .where(noteSuggestionHouseholdIdField, isEqualTo: householdId)
          .orderBy(noteSuggestionLastUsedAtField, descending: true)
          .limit(noteSuggestionLoadLimit)
          .snapshots(includeMetadataChanges: true);
    } on Object catch (error, stack) {
      // Firebase did not start: the suggestions cannot be read.
      return Stream.error(error, stack);
    }
    return snapshots.map(
      (snapshot) => storedNoteSuggestionsFromDocs(
        [for (final doc in snapshot.docs) (id: doc.id, data: doc.data())],
        householdId: householdId,
        isFromCache: snapshot.metadata.isFromCache,
      ),
    );
  }

  @override
  Future<Result<void, Failure>> save(
    String uid,
    List<NoteSuggestion> suggestions,
  ) async {
    if (suggestions.isEmpty) return const Ok(null);
    try {
      final collection = _collection(uid);
      for (final chunk in noteSuggestionBatches(suggestions)) {
        final batch = _firestore.batch();
        for (final suggestion in chunk) {
          batch.set(
            collection.doc(suggestion.id),
            noteSuggestionToMap(suggestion),
          );
        }
        // Not awaited: the commit completes only once the server took it,
        // which never happens offline.
        unawaited(
          batch.commit().then<void>(
            (_) {},
            onError: (Object error) => _report(
              error is FirebaseException
                  ? error.code
                  : SaveNoteSuggestionsFailedError.unexpectedCode,
            ),
          ),
        );
      }
      return const Ok(null);
    } on FirebaseException catch (error) {
      _report(error.code);
      return const Err(SyncRejectedFailure());
    } on Object {
      _report(SaveNoteSuggestionsFailedError.unexpectedCode);
      return const Err(SyncRejectedFailure());
    }
  }

  @override
  Stream<DateTime?> watchClearedAt(String uid) {
    final Stream<DocumentSnapshot<Map<String, dynamic>>> snapshots;
    try {
      snapshots = _firestore.collection(usersCollection).doc(uid).snapshots();
    } on Object catch (error, stack) {
      return Stream.error(error, stack);
    }
    return snapshots.map((snapshot) {
      final value = snapshot.data()?[noteSuggestionsClearedAtField];
      return value is Timestamp ? value.toDate().toUtc() : null;
    });
  }

  @override
  Future<Result<void, Failure>> clear(String uid, DateTime at) async {
    try {
      final collection = _collection(uid);
      // Every ID first, in pages: a read after the first delete would go to
      // the server, which has not seen the queued deletes yet.
      final refs = <DocumentReference<Map<String, dynamic>>>[];
      DocumentSnapshot<Map<String, dynamic>>? last;
      while (true) {
        var query = collection
            .orderBy(FieldPath.documentId)
            .limit(noteSuggestionBatchSize);
        if (last != null) query = query.startAfterDocument(last);
        final page = await query.get();
        refs.addAll(page.docs.map((doc) => doc.reference));
        if (page.docs.length < noteSuggestionBatchSize) break;
        last = page.docs.last;
      }
      // The cut-off goes in the first batch, so it never lands without
      // deletes, nor the deletes without it. Batches hold at most
      // [noteSuggestionBatchSize] writes, the cut-off included.
      const firstSize = noteSuggestionBatchSize - 1;
      final chunks = <List<DocumentReference<Map<String, dynamic>>>>[
        refs.take(firstSize).toList(),
        for (var start = firstSize; start < refs.length; start += 500)
          refs.skip(start).take(500).toList(),
      ];
      for (final (index, chunk) in chunks.indexed) {
        final batch = _firestore.batch();
        if (index == 0) {
          batch.set(_firestore.collection(usersCollection).doc(uid), {
            noteSuggestionsClearedAtField: Timestamp.fromDate(at),
          }, SetOptions(merge: true));
        }
        chunk.forEach(batch.delete);
        unawaited(
          batch.commit().then<void>(
            (_) {},
            onError: (Object error) => _report(
              error is FirebaseException
                  ? error.code
                  : SaveNoteSuggestionsFailedError.unexpectedCode,
            ),
          ),
        );
      }
      return const Ok(null);
    } on FirebaseException catch (error) {
      _report(error.code);
      return const Err(SyncRejectedFailure());
    } on Object {
      _report(SaveNoteSuggestionsFailedError.unexpectedCode);
      return const Err(SyncRejectedFailure());
    }
  }

  /// Reports a failed write with the error [code] only: never the
  /// exception, its message or a note (AD-15).
  void _report(String code) {
    final sink = reporter;
    if (sink == null) return;
    try {
      unawaited(
        sink
            .recordError(
              SaveNoteSuggestionsFailedError(code),
              StackTrace.current,
              reason: saveNoteSuggestionsFailedReason,
            )
            .catchError((Object _) {}),
      );
    } on Object {
      // Reporting must never break the background task.
    }
  }
}
