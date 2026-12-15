// The search and the filters of the book (Story 4.5, FR-25): which
// transactions of the range the day list (S13) and the book table (S14)
// keep. Computed from the ledger every time, never stored (AD-11).

import 'package:meta/meta.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/categories/category_layout.dart';
import 'package:our_money/domain/day_notes/day_note.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/period/day_range.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/note_suggestions.dart';
import 'package:our_money/domain/transactions/transaction.dart';

export 'package:our_money/domain/period/day_range.dart';

/// The filter chips of the book, in the order they show (UX-DR196).
enum BookFilterField {
  /// "Tài khoản tiền": accounts, or every account of a type.
  accounts,

  /// "Danh mục": categories (a parent holds its subcategories).
  categories,

  /// "Người tạo": the members who created the transactions.
  creators,

  /// "Tag".
  tags,

  /// "Đám tiệc": the events the transactions are linked to (Story 15.3).
  events,

  /// "Loại": income, expense, transfer.
  kinds,

  /// "Khoảng thời gian": some days of the range shown.
  days,
}

/// What the user searches and filters the book by in this session: the
/// [query] typed in "Tìm theo ghi chú" and one condition per
/// [BookFilterField]. An empty condition keeps everything.
///
/// A transaction matches when it meets the query and every condition ("and"
/// between them); within a condition, any of its choices will do ("or").
@immutable
final class BookFilter {
  /// Creates the filter; by default it keeps everything.
  new({
    this.query = '',
    Set<String> accountIds = const {},
    Set<AccountType> accountTypes = const {},
    Set<String> categoryIds = const {},
    Set<String> creators = const {},
    Set<String> tags = const {},
    Set<String> eventIds = const {},
    Set<TransactionKind> kinds = const {},
    this.days,
  }) : accountIds = Set.unmodifiable(accountIds),
       accountTypes = Set.unmodifiable(accountTypes),
       categoryIds = Set.unmodifiable(categoryIds),
       creators = Set.unmodifiable(creators),
       tags = Set.unmodifiable(tags),
       eventIds = Set.unmodifiable(eventIds),
       kinds = Set.unmodifiable(kinds);

  /// The text typed in the search field, as typed (it is trimmed when
  /// matched).
  final String query;

  /// The IDs of the accounts chosen.
  final Set<String> accountIds;

  /// The types chosen ("Mọi Quỹ" is [AccountType.fund]).
  final Set<AccountType> accountTypes;

  /// The IDs of the categories chosen.
  final Set<String> categoryIds;

  /// The uids of the members chosen (`createdBy`).
  final Set<String> creators;

  /// The tags chosen.
  final Set<String> tags;

  /// The IDs of the events (Đám tiệc) chosen.
  final Set<String> eventIds;

  /// The kinds chosen.
  final Set<TransactionKind> kinds;

  /// The days chosen ("Chọn ngày…"), or `null` for the whole range shown.
  final DayRange? days;

  /// Whether the query has text once trimmed.
  bool get hasQuery => query.trim().isNotEmpty;

  /// Whether the condition of [field] is set.
  bool isSet(BookFilterField field) => switch (field) {
    BookFilterField.accounts =>
      accountIds.isNotEmpty || accountTypes.isNotEmpty,
    BookFilterField.categories => categoryIds.isNotEmpty,
    BookFilterField.creators => creators.isNotEmpty,
    BookFilterField.tags => tags.isNotEmpty,
    BookFilterField.events => eventIds.isNotEmpty,
    BookFilterField.kinds => kinds.isNotEmpty,
    BookFilterField.days => days != null,
  };

  /// Whether the filter keeps less than everything: a query or a condition.
  bool get isActive => hasQuery || BookFilterField.values.any(isSet);

  /// The days the results come from when the book shows [shown]: [days]
  /// when they lie wholly within [shown], otherwise all of [shown].
  DayRange effectiveRange(DayRange shown) {
    final chosen = days;
    if (chosen == null) return shown;
    return shown.contains(chosen.first) && shown.contains(chosen.last)
        ? chosen
        : shown;
  }

  /// This filter as it applies to [shown]: without its [days] when they do
  /// not lie wholly within [shown] ([effectiveRange]).
  BookFilter within(DayRange shown) {
    final chosen = days;
    if (chosen == null || effectiveRange(shown) == chosen) return this;
    return without(BookFilterField.days);
  }

  /// A copy with the values given.
  BookFilter copyWith({
    String? query,
    Set<String>? accountIds,
    Set<AccountType>? accountTypes,
    Set<String>? categoryIds,
    Set<String>? creators,
    Set<String>? tags,
    Set<String>? eventIds,
    Set<TransactionKind>? kinds,
    DayRange? days,
  }) => BookFilter(
    query: query ?? this.query,
    accountIds: accountIds ?? this.accountIds,
    accountTypes: accountTypes ?? this.accountTypes,
    categoryIds: categoryIds ?? this.categoryIds,
    creators: creators ?? this.creators,
    tags: tags ?? this.tags,
    eventIds: eventIds ?? this.eventIds,
    kinds: kinds ?? this.kinds,
    days: days ?? this.days,
  );

  /// A copy without the condition of [field].
  BookFilter without(BookFilterField field) => BookFilter(
    query: query,
    accountIds: field == BookFilterField.accounts ? const {} : accountIds,
    accountTypes: field == BookFilterField.accounts ? const {} : accountTypes,
    categoryIds: field == BookFilterField.categories ? const {} : categoryIds,
    creators: field == BookFilterField.creators ? const {} : creators,
    tags: field == BookFilterField.tags ? const {} : tags,
    eventIds: field == BookFilterField.events ? const {} : eventIds,
    kinds: field == BookFilterField.kinds ? const {} : kinds,
    days: field == BookFilterField.days ? null : days,
  );

  /// Whether a transaction of [snapshot] meets the query and every
  /// condition but [days] (the range is the caller's, [effectiveRange]):
  ///
  /// - the query: the note, trimmed query and note compared without case
  ///   or diacritics ([foldForSearch]), holds the query; only the note of
  ///   the transaction is searched;
  /// - accounts: one [Owned] side (income and expense: the account; a
  ///   transfer: its source or destination) is one of [accountIds] or has
  ///   one of [accountTypes]; the side of another member's private fund
  ///   never matches;
  /// - categories: the category, or its parent ([parentOf]), is one of
  ///   [categoryIds]; a transfer never matches;
  /// - creators: `createdBy` is one of [creators];
  /// - tags: at least one tag is one of [tags];
  /// - events: an income or expense whose `eventId` is one of [eventIds]; a
  ///   transfer never matches;
  /// - kinds: the kind is one of [kinds] (a transfer fee is an expense).
  ///
  /// The query is folded once, here.
  bool Function(Transaction transaction) matcher(LedgerSnapshot snapshot) {
    final needle = foldForSearch(query.trim()).text;
    final byAccount = isSet(BookFilterField.accounts);
    bool accountMatches(AccountRef side) {
      if (side is! Owned) return false;
      if (accountIds.contains(side.accountId)) return true;
      final type = snapshot.account(side.accountId)?.type;
      return type != null && accountTypes.contains(type);
    }

    bool categoryMatches(String id) {
      if (categoryIds.contains(id)) return true;
      final category = snapshot.category(id);
      if (category == null) return false;
      final parent = parentOf(snapshot, category);
      return parent != null && categoryIds.contains(parent.id);
    }

    return (transaction) {
      if (needle.isNotEmpty &&
          !foldForSearch(transaction.note).text.contains(needle)) {
        return false;
      }
      if (kinds.isNotEmpty && !kinds.contains(transaction.kind)) return false;
      if (creators.isNotEmpty && !creators.contains(transaction.createdBy)) {
        return false;
      }
      if (tags.isNotEmpty && !transaction.tags.any(tags.contains)) {
        return false;
      }
      if (eventIds.isNotEmpty) {
        final matches = switch (transaction) {
          Income(:final eventId) || Expense(:final eventId) =>
            eventId != null && eventIds.contains(eventId),
          Transfer() => false,
        };
        if (!matches) return false;
      }
      if (byAccount) {
        final matches = switch (transaction) {
          Income(:final account) ||
          Expense(:final account) => accountMatches(account),
          Transfer(:final from, :final to) =>
            accountMatches(from) || accountMatches(to),
        };
        if (!matches) return false;
      }
      if (categoryIds.isNotEmpty) {
        final matches = switch (transaction) {
          Income(:final categoryId) ||
          Expense(:final categoryId) => categoryMatches(categoryId),
          Transfer() => false,
        };
        if (!matches) return false;
      }
      return true;
    };
  }

  /// Whether any condition besides the query is set: day notes never meet
  /// accounts, categories, tags, events, creators, kinds or days, so they
  /// are hidden.
  bool get hidesDayNotes => BookFilterField.values.any(isSet);

  /// Whether a day note meets the filter (Story 11.3): never when a
  /// condition besides the query is set ([hidesDayNotes]); otherwise the
  /// trimmed query, compared with the text without case or diacritics
  /// ([foldForSearch]), is held by it, and an empty query keeps every note.
  ///
  /// The query is folded once, here.
  bool Function(DayNote note) dayNoteMatcher() {
    if (hidesDayNotes) return (_) => false;
    final needle = foldForSearch(query.trim()).text;
    return (note) =>
        needle.isEmpty || foldForSearch(note.text).text.contains(needle);
  }

  @override
  bool operator ==(Object other) =>
      other is BookFilter &&
      other.query == query &&
      _sameSet(other.accountIds, accountIds) &&
      _sameSet(other.accountTypes, accountTypes) &&
      _sameSet(other.categoryIds, categoryIds) &&
      _sameSet(other.creators, creators) &&
      _sameSet(other.tags, tags) &&
      _sameSet(other.eventIds, eventIds) &&
      _sameSet(other.kinds, kinds) &&
      other.days == days;

  @override
  int get hashCode => Object.hash(
    query,
    Object.hashAllUnordered(accountIds),
    Object.hashAllUnordered(accountTypes),
    Object.hashAllUnordered(categoryIds),
    Object.hashAllUnordered(creators),
    Object.hashAllUnordered(tags),
    Object.hashAllUnordered(eventIds),
    Object.hashAllUnordered(kinds),
    days,
  );

  // The query, names and tags stay out of logs: only how many of each.
  @override
  String toString() =>
      'BookFilter(query: $hasQuery, accounts: ${accountIds.length}, '
      'types: ${accountTypes.length}, categories: ${categoryIds.length}, '
      'creators: ${creators.length}, tags: ${tags.length}, '
      'events: ${eventIds.length}, '
      'kinds: ${kinds.length}, days: ${days != null})';
}

bool _sameSet<T>(Set<T> a, Set<T> b) =>
    a.length == b.length && a.containsAll(b);

/// The uids of the members who created a transaction of [snapshot] that
/// shows ([ledgerVisibility]), each once, sorted: what the chip "Người tạo"
/// offers.
List<String> bookCreatorsOf(LedgerSnapshot snapshot) {
  final uids = <String>{
    for (final transaction in snapshot.transactions)
      if (ledgerVisibility(transaction, snapshot).isShown)
        transaction.createdBy,
  };
  return uids.toList()..sort();
}
