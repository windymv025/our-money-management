// Note suggestions (Gợi ý ghi chú, FR-16, Story 3.15): the notes the user
// already used, offered under the note field of S11 as they type.

import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';

part 'note_suggestions.freezed.dart';

/// How many suggestions the note field shows at most.
const int noteSuggestionShown = 5;

/// How many stored suggestions of one household the app reads, newest
/// first, and the most the background task keeps track of.
const int noteSuggestionLoadLimit = 500;

/// The longest note, in UTF-16 code units after trimming, that becomes a
/// suggestion.
const int noteSuggestionMaxLength = 500;

/// One distinct note a user used in one household, stored at
/// `users/{uid}/note_suggestions/{id}` (AD-3): only that user reads it.
@freezed
abstract class NoteSuggestion with _$NoteSuggestion {
  /// Creates a suggestion.
  const factory({
    /// A UUID v7 (AD-7: not one of the UUID v5 cases).
    required String id,

    /// The household whose transactions used the note.
    required String householdId,

    /// The note as used last, trimmed.
    required String text,

    /// The `editedAt` (UTC) of the latest transaction with the note.
    required DateTime lastUsedAt,
  }) = _NoteSuggestion;
}

/// The key two notes share when they are the same suggestion: trimmed, in
/// lower case, with each run of white space made one space. Diacritics
/// stay, so "Mua cá" and "Mua cà" are two suggestions.
String noteSuggestionKey(String text) =>
    text.trim().toLowerCase().replaceAll(_whiteSpace, ' ');

final RegExp _whiteSpace = RegExp(r'\s+');

/// [FoldedText.text] is a text in lower case without Vietnamese diacritics;
/// [FoldedText.sourceIndex] gives, for each of its code units, the index
/// of the code unit of the original text it came from.
@immutable
final class FoldedText {
  /// Creates a folded text.
  const new({required this.text, required this.sourceIndex});

  /// The folded text.
  final String text;

  /// For each code unit of [text], its index in the original text.
  final List<int> sourceIndex;
}

/// [text] in lower case without Vietnamese diacritics, to match what the
/// user types with or without them: every precomposed vowel becomes its
/// base letter, `đ` and `Đ` become `d`, and the combining marks U+0300 to
/// U+036F are dropped. The result keeps the index of each of its code
/// units in [text], to mark the matched part of the original.
FoldedText foldForSearch(String text) {
  final buffer = StringBuffer();
  final sourceIndex = <int>[];
  for (var i = 0; i < text.length; i++) {
    final lower = text[i].toLowerCase();
    for (final unit in lower.codeUnits) {
      if (_isCombiningMark(unit)) continue;
      buffer.writeCharCode(_baseLetters[unit] ?? unit);
      sourceIndex.add(i);
    }
  }
  return FoldedText(
    text: buffer.toString(),
    sourceIndex: List.unmodifiable(sourceIndex),
  );
}

bool _isCombiningMark(int unit) => unit >= 0x0300 && unit <= 0x036F;

/// The lower-case precomposed Vietnamese letters, by base letter.
const Map<String, String> _vietnameseLetters = {
  'a': 'àáảãạăằắẳẵặâầấẩẫậ',
  'd': 'đ',
  'e': 'èéẻẽẹêềếểễệ',
  'i': 'ìíỉĩị',
  'o': 'òóỏõọôồốổỗộơờớởỡợ',
  'u': 'ùúủũụưừứửữự',
  'y': 'ỳýỷỹỵ',
};

final Map<int, int> _baseLetters = {
  for (final MapEntry(key: base, value: letters) in _vietnameseLetters.entries)
    for (final unit in letters.codeUnits) unit: base.codeUnitAt(0),
};

/// One suggestion for what the user typed: [text] with the matched part
/// from [matchStart] (included) to [matchEnd] (excluded), in code units.
@immutable
final class NoteSuggestionMatch {
  /// Creates a match.
  const new({
    required this.text,
    required this.matchStart,
    required this.matchEnd,
  });

  /// The suggested note.
  final String text;

  /// Where the matched part of [text] starts.
  final int matchStart;

  /// Where the matched part of [text] ends (excluded).
  final int matchEnd;

  @override
  bool operator ==(Object other) =>
      other is NoteSuggestionMatch &&
      other.text == text &&
      other.matchStart == matchStart &&
      other.matchEnd == matchEnd;

  @override
  int get hashCode => Object.hash(text, matchStart, matchEnd);

  @override
  // The note stays out: logs and reports never carry notes.
  String toString() => 'NoteSuggestionMatch($matchStart, $matchEnd)';
}

/// At most [noteSuggestionShown] suggestions from [stored] for [query], the
/// text of the note field.
///
/// - A [query] that is blank once trimmed gives none.
/// - Suggestions with the same [noteSuggestionKey] count once: the one used
///   last.
/// - A suggestion matches when its folded text ([foldForSearch]) contains
///   the folded trimmed [query]; one equal to the trimmed [query] is left
///   out (it would change nothing).
/// - Order: a match at the start of the note, then at the start of a word,
///   then inside a word; in each group the one used last first.
List<NoteSuggestionMatch> suggestNotes(
  Iterable<NoteSuggestion> stored,
  String query,
) {
  final trimmed = query.trim();
  if (trimmed.isEmpty) return const [];
  final needle = foldForSearch(trimmed).text;
  if (needle.isEmpty) return const [];

  final latest = <String, NoteSuggestion>{};
  for (final suggestion in stored) {
    final key = noteSuggestionKey(suggestion.text);
    final kept = latest[key];
    if (kept == null || kept.lastUsedAt.isBefore(suggestion.lastUsedAt)) {
      latest[key] = suggestion;
    }
  }

  final ranked = <({NoteSuggestionMatch match, int rank, DateTime usedAt})>[];
  for (final suggestion in latest.values) {
    final text = suggestion.text;
    if (text == trimmed) continue;
    final found = _bestMatch(text, needle);
    if (found == null) continue;
    ranked.add((
      match: found.match,
      rank: found.rank,
      usedAt: suggestion.lastUsedAt,
    ));
  }
  ranked.sort((a, b) {
    final byRank = a.rank.compareTo(b.rank);
    if (byRank != 0) return byRank;
    final byTime = b.usedAt.compareTo(a.usedAt);
    if (byTime != 0) return byTime;
    return a.match.text.compareTo(b.match.text);
  });
  return List.unmodifiable(
    ranked.take(noteSuggestionShown).map((entry) => entry.match),
  );
}

/// The best place of [needle] (folded) in [text]: rank 0 at the start,
/// 1 at the start of a word, 2 inside a word; `null` when it is not there.
({NoteSuggestionMatch match, int rank})? _bestMatch(
  String text,
  String needle,
) {
  final folded = foldForSearch(text);
  int? first;
  int? wordStart;
  var at = folded.text.indexOf(needle);
  while (at >= 0) {
    first ??= at;
    if (at == 0 || !_isWordCharacter(folded.text[at - 1])) {
      wordStart = at;
      break;
    }
    at = folded.text.indexOf(needle, at + 1);
  }
  if (first == null) return null;
  final start = wordStart ?? first;
  final rank = start == 0 ? 0 : (wordStart != null ? 1 : 2);
  final sourceStart = folded.sourceIndex[start];
  var sourceEnd = folded.sourceIndex[start + needle.length - 1] + 1;
  // A decomposed letter keeps its combining marks inside the match.
  while (sourceEnd < text.length &&
      _isCombiningMark(text.codeUnitAt(sourceEnd))) {
    sourceEnd++;
  }
  return (
    match: NoteSuggestionMatch(
      text: text,
      matchStart: sourceStart,
      matchEnd: sourceEnd,
    ),
    rank: rank,
  );
}

final RegExp _wordCharacter = RegExp(r'[\p{L}\p{N}]', unicode: true);

bool _isWordCharacter(String character) => _wordCharacter.hasMatch(character);

/// The suggestions to write so the stored suggestions [stored] of household
/// [householdId] hold the notes of [snapshot], its ledger as the user sees
/// it (the private funds of others are never in it, AD-4).
///
/// - Sources: the transactions that show ([ledgerVisibility]) with a note
///   that, trimmed, is not empty and is at most [noteSuggestionMaxLength]
///   long.
/// - Per [noteSuggestionKey]: the trimmed note and the `editedAt` of the
///   transaction edited last; only the [noteSuggestionLoadLimit] keys used
///   last count.
/// - With [clearedAt] (Story 13.4), transactions edited at or before it
///   are left out: the user cleared the suggestions after them.
/// - A key not in [stored] gives a new suggestion with the ID [newId]
///   returns; a key in [stored] used since gives that suggestion (same
///   `id`) with the new text and time; any other key gives nothing.
/// - While [stored] holds [noteSuggestionLoadLimit] suggestions, a new key
///   used no later than the oldest of them is left out: it would not be
///   read back.
List<NoteSuggestion> harvestNoteSuggestions({
  required LedgerSnapshot snapshot,
  required Iterable<NoteSuggestion> stored,
  required String householdId,
  required String Function() newId,
  DateTime? clearedAt,
}) {
  final used = <String, ({String text, DateTime at})>{};
  for (final transaction in snapshot.transactions) {
    final text = transaction.note.trim();
    if (text.isEmpty || text.length > noteSuggestionMaxLength) continue;
    if (!ledgerVisibility(transaction, snapshot).isShown) continue;
    final at = transaction.editedAt.toUtc();
    if (clearedAt != null && !at.isAfter(clearedAt)) continue;
    final key = noteSuggestionKey(text);
    final kept = used[key];
    if (kept == null ||
        kept.at.isBefore(at) ||
        (kept.at == at && text.compareTo(kept.text) < 0)) {
      used[key] = (text: text, at: at);
    }
  }
  final keys = used.keys.toList()
    ..sort((a, b) {
      final byTime = used[b]!.at.compareTo(used[a]!.at);
      return byTime != 0 ? byTime : a.compareTo(b);
    });

  final storedByKey = <String, NoteSuggestion>{};
  var storedCount = 0;
  DateTime? oldestStored;
  for (final suggestion in stored) {
    if (suggestion.householdId != householdId) continue;
    storedCount++;
    final usedAt = suggestion.lastUsedAt;
    if (oldestStored == null || usedAt.isBefore(oldestStored)) {
      oldestStored = usedAt;
    }
    final key = noteSuggestionKey(suggestion.text);
    final kept = storedByKey[key];
    if (kept == null || kept.lastUsedAt.isBefore(usedAt)) {
      storedByKey[key] = suggestion;
    }
  }
  final full = storedCount >= noteSuggestionLoadLimit;

  final writes = <NoteSuggestion>[];
  for (final key in keys.take(noteSuggestionLoadLimit)) {
    final (:text, :at) = used[key]!;
    final existing = storedByKey[key];
    if (existing == null) {
      if (full && oldestStored != null && !at.isAfter(oldestStored)) continue;
      writes.add(
        NoteSuggestion(
          id: newId(),
          householdId: householdId,
          text: text,
          lastUsedAt: at,
        ),
      );
    } else if (existing.lastUsedAt.isBefore(at)) {
      writes.add(existing.copyWith(text: text, lastUsedAt: at));
    }
  }
  return List.unmodifiable(writes);
}
