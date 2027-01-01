import 'package:flutter/foundation.dart' show mapEquals;
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/categories/category_layout.dart';
import 'package:our_money/domain/events/event_link.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/reports/book_days.dart';
import 'package:our_money/domain/reports/income_expense_totals.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/money_speech.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/events/event_chip.dart';
import 'package:our_money/presentation/record/record_fields.dart';

/// How the parts of the screen reader sentence of a row are joined.
const String bookSpokenSeparator = ', ';

/// How the parts of the meta line of a row are joined (DESIGN
/// `transaction-row`: "Danh mục cha · Tài khoản tiền").
const String bookMetaSeparator = ' · ';

/// What the cell of a missing value shows in the book table.
const String bookTableNoValue = '—';

/// What [BookLabels] looks up, built once for a whole list (the provider
/// `bookLabelSourceProvider`): the ledger [snapshot] and the member names.
///
/// Two sources are `==` when the accounts, categories and events of their
/// snapshots, and both name maps, are equal, which is all a label reads. So
/// editing a transaction, or a members stream that sends the same names
/// again, does not change the source and rebuilds no row.
@immutable
final class BookLabelSource {
  /// Creates the source of [snapshot] and the names.
  const new({
    required this.snapshot,
    required this.memberNames,
    required this.fundOwnerNames,
  });

  /// The ledger names are looked up in.
  final LedgerSnapshot snapshot;

  /// See [BookLabels.memberNames].
  final Map<String, String?>? memberNames;

  /// See [BookLabels.fundOwnerNames].
  final Map<String, String?>? fundOwnerNames;

  /// The labels of this source in [l10n] and [language].
  BookLabels labels(AppLocalizations l10n, AppLanguage language) => BookLabels(
    l10n: l10n,
    language: language,
    snapshot: snapshot,
    memberNames: memberNames,
    fundOwnerNames: fundOwnerNames,
  );

  @override
  bool operator ==(Object other) =>
      other is BookLabelSource &&
      mapEquals(other.memberNames, memberNames) &&
      mapEquals(other.fundOwnerNames, fundOwnerNames) &&
      _sameItems(other.snapshot.accounts, snapshot.accounts) &&
      _sameItems(other.snapshot.categories, snapshot.categories) &&
      _sameItems(other.snapshot.events, snapshot.events);

  @override
  int get hashCode => Object.hash(
    Object.hashAll(snapshot.accounts),
    Object.hashAll(snapshot.categories),
    Object.hashAll(snapshot.events),
    memberNames?.length,
    fundOwnerNames?.length,
  );
}

bool _sameItems(Iterable<Object> a, Iterable<Object> b) {
  final left = a.iterator;
  final right = b.iterator;
  while (true) {
    final hasLeft = left.moveNext();
    if (hasLeft != right.moveNext()) return false;
    if (!hasLeft) return true;
    if (left.current != right.current) return false;
  }
}

/// The names and labels of the transactions of the book, as the rows
/// (S13, Home), the book table (S14) and the details (S12) show and read
/// them, from [snapshot] and the household's member names.
///
/// - An account goes by its name, deleted or hidden ones included; one the
///   snapshot does not have is "Tài khoản tiền không còn"; the private
///   fund of another member is "Tài khoản riêng của `tên`" by [fundOwnerNames]
///   (Story 6.3), or "Tài khoản riêng của Thành viên khác" without a name,
///   never the fund's name. The name stays after the membership ends: a member
///   who left or was removed keeps their name, one who deleted their
///   account reads "Thành viên cũ" (the server renames them, AD-23), and
///   one who joined again keeps it on the `pf:` of their past memberships
///   (Story 6.6).
/// - A category goes by its label ("Cha › Con", [categoryLabel]), or
///   "Danh mục không còn". A balance adjustment whose category the
///   snapshot does not have is "Điều chỉnh số dư": an editor's adjustment
///   of their own private fund carries the fixed adjustment category ID
///   without writing the category (Story 6.2, D-1).
/// - A member goes by the name of their member document, whatever its
///   status (FR-6 keeps the name of a member who left); a document without
///   a name is "Thành viên chưa đặt tên", a uid without a document "Thành
///   viên cũ". While the members load ([memberNames] is `null`), there is
///   no name.
final class BookLabels {
  /// Creates the labels in [l10n] and [language].
  const new({
    required this.l10n,
    required this.language,
    required this.snapshot,
    required this.memberNames,
    this.fundOwnerNames,
  });

  /// The strings.
  final AppLocalizations l10n;

  /// The language of amounts and dates.
  final AppLanguage language;

  /// The ledger names are looked up in.
  final LedgerSnapshot snapshot;

  /// The name of every member document by uid (`null` for one without a
  /// name), or `null` while the members load.
  final Map<String, String?>? memberNames;

  /// The name of the member of every membership of the household by
  /// `membership_id`, past memberships included (Story 6.6), whatever its
  /// status (`null` for a member without a name), or `null` while the
  /// members load or when not given.
  final Map<String, String?>? fundOwnerNames;

  /// The name of the member holding membership [membershipId], or `null`
  /// when not known.
  String? fundOwnerName(String membershipId) => fundOwnerNames?[membershipId];

  /// The name of the side [side].
  String accountName(AccountRef side) => switch (side) {
    Owned(:final accountId) =>
      snapshot.account(accountId)?.name ?? l10n.bookMissingAccount,
    PrivateFundOf(:final membershipId) => switch (fundOwnerName(membershipId)) {
      final name? => l10n.bookPrivateFundOf(name),
      null => l10n.bookOthersPrivateFund,
    },
  };

  /// What a screen reader says for the side [side]: as [accountName], and
  /// for another member's private fund that its name and balance are
  /// hidden.
  String spokenAccountName(AccountRef side) => switch (side) {
    Owned() => accountName(side),
    PrivateFundOf(:final membershipId) => switch (fundOwnerName(membershipId)) {
      final name? => l10n.bookPrivateFundOfSpoken(name),
      null => l10n.bookOthersPrivateFund,
    },
  };

  /// The label of category [id]; a deleted category nobody took over reads
  /// "… (đã xoá)" (Story 3.18).
  String categoryName(String id) =>
      categoryLabel(snapshot, id, deletedSuffix: l10n.categoryDeletedSuffix) ??
      l10n.bookMissingCategory;

  /// The label of the category of [transaction] as an edit history version
  /// shows it: the category as stored, so a deleted one reads "… (đã xoá)"
  /// even when another took over its transactions; `null` for a transfer.
  String? storedCategoryOf(Transaction transaction) => switch (transaction) {
    Income(:final categoryId) || Expense(:final categoryId) =>
      snapshot.category(categoryId)?.deletedAt != null
          ? '${categoryLabel(snapshot, categoryId)}'
                '${l10n.categoryDeletedSuffix}'
          : categoryOf(transaction),
    Transfer() => null,
  };

  /// The name of the category of [transaction], or `null` for a transfer;
  /// "Điều chỉnh số dư" for a balance adjustment whose category is missing.
  String? categoryOf(Transaction transaction) => switch (transaction) {
    Income(:final categoryId) || Expense(:final categoryId)
        when transaction.origin == TransactionOrigin.adjustment =>
      categoryLabel(
            snapshot,
            categoryId,
            deletedSuffix: l10n.categoryDeletedSuffix,
          ) ??
          l10n.balanceAdjustmentCategoryName,
    Income(:final categoryId) ||
    Expense(:final categoryId) => categoryName(categoryId),
    Transfer() => null,
  };

  /// The own name of the category of [transaction] (without its parent),
  /// for its round icon; empty when the snapshot does not have it ("Điều
  /// chỉnh số dư" for a balance adjustment, as [categoryOf]), `null` for a
  /// transfer.
  String? categoryIconNameOf(Transaction transaction) => switch (transaction) {
    Income(:final categoryId) || Expense(:final categoryId) =>
      snapshot.category(categoryId)?.name ??
          (transaction.origin == TransactionOrigin.adjustment
              ? l10n.balanceAdjustmentCategoryName
              : ''),
    Transfer() => null,
  };

  /// The icon key of the category of [transaction], or `null` when it has
  /// none, the snapshot does not have the category, or it is a transfer.
  String? categoryIconKeyOf(Transaction transaction) => switch (transaction) {
    Income(:final categoryId) ||
    Expense(:final categoryId) => snapshot.category(categoryId)?.icon,
    Transfer() => null,
  };

  /// The account of an income or an expense, or `null` for a transfer.
  String? accountOf(Transaction transaction) => switch (transaction) {
    Income(:final account) || Expense(:final account) => accountName(account),
    Transfer() => null,
  };

  /// "Nguồn → Đích" of a transfer.
  String sidesOf(Transfer transfer) => l10n.bookTransferSides(
    accountName(transfer.from),
    accountName(transfer.to),
  );

  /// The first line of a row: the category, or "Nguồn → Đích".
  String rowTitleOf(Transaction transaction) => switch (transaction) {
    final Transfer transfer => sidesOf(transfer),
    Income(:final categoryId) || Expense(:final categoryId) =>
      categoryOwnName(
            snapshot,
            categoryId,
            deletedSuffix: l10n.categoryDeletedSuffix,
          ) ??
          categoryOf(transaction)!,
  };

  /// What the second line of a row starts with: the parent category, or
  /// "Chuyển khoản" for a transfer; `null` for a category without a parent.
  String? rowParentOf(Transaction transaction) {
    switch (transaction) {
      case Transfer():
        return l10n.recordKindTransfer;
      case Income(:final categoryId) || Expense(:final categoryId):
        final category = snapshot.category(categoryId);
        return category == null ? null : parentOf(snapshot, category)?.name;
    }
  }

  /// The title of [transaction] with its category in full ("Cha › Con"), or
  /// "Nguồn → Đích" of a transfer.
  String titleOf(Transaction transaction) => switch (transaction) {
    final Transfer transfer => sidesOf(transfer),
    _ => categoryOf(transaction)!,
  };

  /// The name of member [uid], or `null` while the members load.
  String? memberName(String uid) {
    final names = memberNames;
    if (names == null) return null;
    if (!names.containsKey(uid)) return l10n.bookFormerMember;
    return names[uid] ?? l10n.membersUnnamed;
  }

  /// "Chi", "Thu" or "Chuyển khoản nội bộ".
  String kindOf(Transaction transaction) => switch (transaction) {
    Expense() => l10n.bookKindExpense,
    Income() => l10n.bookKindIncome,
    Transfer() => l10n.bookTransferTag,
  };

  /// The `row-tag`s of [transaction] besides the transfer tag: "Tính như Chi"
  /// for a transfer counted as an expense (Story 7.7), "Hoàn" for
  /// a negative expense, "Giảm thu" for a negative income, "Điều chỉnh" for
  /// a balance adjustment.
  List<String> rowTagsOf(Transaction transaction) => [
    if (transaction is Transfer &&
        transferCountsAsExpense(transaction, snapshot))
      l10n.bookTransferAsExpenseTag,
    if (transaction is Expense && transaction.amount.minor < 0)
      l10n.bookRefundTag,
    if (transaction is Income && transaction.amount.minor < 0)
      l10n.bookIncomeReversalTag,
    if (transaction.origin == TransactionOrigin.adjustment)
      l10n.bookAdjustmentTag,
  ];

  /// The event [transaction] is linked to as its `event-chip` names it
  /// (Story 15.3), or `null` when it has none. The name comes from the
  /// snapshot, a deleted event included.
  EventLabel? eventOf(Transaction transaction) =>
      eventLabelOf(snapshot, transaction);

  /// What a screen reader says for the tags of [rowTagsOf].
  List<String> spokenTagsOf(Transaction transaction) => [
    if (transaction is Transfer &&
        transferCountsAsExpense(transaction, snapshot))
      l10n.bookTransferAsExpenseSpoken,
    if (transaction is Expense && transaction.amount.minor < 0)
      l10n.bookRefundSpoken,
    if (transaction is Income && transaction.amount.minor < 0)
      l10n.bookIncomeReversalSpoken,
    if (transaction.origin == TransactionOrigin.adjustment)
      l10n.bookAdjustmentSpoken,
  ];

  /// The sentence a screen reader says for the row of [entry] (UX-DR306):
  /// the kind and amount, the category or "Nguồn sang Đích", the fee of a
  /// transfer, the account of an income or expense, the creator, [moment],
  /// then the extra labels ("hoàn tiền", "giảm thu", "điều chỉnh", "chờ
  /// đồng bộ" when [pending]), then [notice] (what the row says about its
  /// sync, Story 3.12) when given.
  String spokenSentence(
    BookEntry entry, {
    required String moment,
    required bool pending,
    String? notice,
  }) {
    final transaction = entry.transaction;
    final fee = entry.fee;
    return [
      amountSpokenLabel(
        l10n,
        language,
        transaction.amount,
        amountToneOfTransaction(transaction),
      ),
      switch (transaction) {
        final Transfer transfer => l10n.bookTransferSidesSpoken(
          spokenAccountName(transfer.from),
          spokenAccountName(transfer.to),
        ),
        _ => categoryOf(transaction)!,
      },
      if (fee != null)
        l10n.bookFeeSpoken(spokenMoney(l10n, language, fee.amount)),
      ?accountOf(transaction),
      ?memberName(transaction.createdBy),
      moment,
      ...spokenTagsOf(transaction),
      if (eventOf(transaction) case final event?)
        eventChipSpokenText(l10n, event),
      if (pending) l10n.bookPendingSpoken,
      ?notice,
    ].join(bookSpokenSeparator);
  }
}

/// Whether [transaction] shows the `private-fund-badge` in the book: a
/// transfer with a private fund side the signed-in member cannot see
/// (`PrivateFundOf`, Story 6.3).
bool showsMemberFundBadge(Transaction transaction) => switch (transaction) {
  Transfer(:final from, :final to) =>
    from is PrivateFundOf || to is PrivateFundOf,
  _ => false,
};

/// How the amount of [transaction] is signed, coloured and read.
AmountTone amountToneOfTransaction(Transaction transaction) =>
    switch (transaction) {
      Income() => AmountTone.income,
      Expense() => AmountTone.expense,
      Transfer() => AmountTone.transfer,
    };

/// The time of day of [moment] (device time) as the platform writes it.
String timeOfDayText(BuildContext context, DateTime moment) =>
    MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(moment.toLocal()),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );

/// The day [day] and the time of [moment] as the lists write them: "Hôm nay,
/// 10:15", "Hôm qua, …", or the day and the time ([recordDateTimeText]).
/// The day is [day] (`occurredOn`), never derived from [moment].
String dayAndTimeText(
  BuildContext context,
  AppLocalizations l10n,
  AppLanguage language, {
  required CalendarDay day,
  required DateTime moment,
  required DateTime today,
}) => recordDateTimeText(
  l10n,
  language,
  value: DateTime(day.year, day.month, day.day),
  today: today,
  time: timeOfDayText(context, moment),
);

/// Whether the row of [entry] waits to sync: its transaction or the fee of
/// its transfer is in [pendingIds].
bool isEntryPending(BookEntry entry, Set<String> pendingIds) =>
    pendingIds.contains(entry.transaction.id) ||
    (entry.fee != null && pendingIds.contains(entry.fee!.id));
