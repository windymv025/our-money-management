import 'package:meta/meta.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/transactions/note_suggestions.dart';

/// The stored note suggestions of one user in one household.
@immutable
final class StoredNoteSuggestions {
  /// Creates the stored suggestions.
  const new({required this.items, required this.fromServer});

  /// At most [noteSuggestionLoadLimit] suggestions, used last first.
  final List<NoteSuggestion> items;

  /// Whether [items] came from the server, not only from the device cache.
  final bool fromServer;
}

/// Reads and writes the note suggestions of a user
/// (`users/{uid}/note_suggestions`, Story 3.15).
///
/// The Firestore adapter lives in `data/firestore/`. Suggestions are not
/// ledger data: they are written straight from the client, never through
/// `LedgerWriter`, and work offline.
abstract interface class NoteSuggestionRepository {
  /// The suggestions of [uid] for household [householdId], then every
  /// change, including a [save] on this device at once. A failure to read
  /// comes as a stream error.
  Stream<StoredNoteSuggestions> watch(String uid, String householdId);

  /// Writes [suggestions] of [uid], each as a whole document.
  ///
  /// Never throws. Completes once the writes are queued, without waiting
  /// for the server, so it never hangs offline; [Err] when they could not
  /// be queued.
  Future<Result<void, Failure>> save(
    String uid,
    List<NoteSuggestion> suggestions,
  );
}
