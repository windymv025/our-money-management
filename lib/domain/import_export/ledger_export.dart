// The tables of an Excel or CSV export of the shared book (Story 5.1,
// FR-31, FR-57): pure functions of a ledger snapshot. Their columns are the
// standard set the import template of Epic 9 reads back.

import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_layout.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/categories/category_layout.dart';
import 'package:our_money/domain/import_export/export_table.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/period/day_range.dart';
import 'package:our_money/domain/reports/book_days.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';

/// A column of an exported table.
enum ExportColumn {
  /// Ngày: `occurred_on`.
  date,

  /// Giờ: `occurred_at` on the device clock, `HH:mm`.
  time,

  /// Loại: the kind of a transaction, the type of an account, the kind of
  /// a category.
  kind,

  /// Số tiền.
  amount,

  /// Tiền tệ: an ISO 4217 code.
  currency,

  /// Tài khoản tiền: the account, or the source of a transfer.
  account,

  /// Tài khoản tiền đích: the destination of a transfer.
  toAccount,

  /// Tỷ giá: `fx_to_main` as stored.
  fxRate,

  /// Số tiền đích: what the destination of a transfer receives in its own
  /// currency.
  toAmount,

  /// Phí: the fee of a transfer.
  fee,

  /// Danh mục: the category, or the parent of a subcategory.
  category,

  /// Danh mục con: the subcategory.
  subcategory,

  /// Ghi chú.
  note,

  /// Tag.
  tags,

  /// Điều chỉnh số dư: whether it is a balance adjustment.
  adjustment,

  /// Người ghi: the member who recorded it.
  createdBy,

  /// ID.
  id,

  /// Đã xoá: whether it is deleted (only in the export of unsynced
  /// changes).
  deleted,

  /// Tên.
  name,

  /// Nhóm: the account group.
  group,

  /// Số dư ban đầu.
  initialBalance,

  /// Tính vào tổng.
  includeInTotal,

  /// Ẩn.
  hidden,

  /// Danh mục cha.
  parent,

  /// Đám tiệc: the event a transaction is linked to (Story 15.3).
  event,
}

/// The columns of the transactions table, in order: the 13 of FR-57 (date
/// to note), then tags, balance adjustment, creator and ID, and last the
/// event (Story 15.3). The import template reads the first 14 and ignores
/// the rest.
const List<ExportColumn> transactionColumns = [
  ExportColumn.date,
  ExportColumn.time,
  ExportColumn.kind,
  ExportColumn.amount,
  ExportColumn.currency,
  ExportColumn.account,
  ExportColumn.toAccount,
  ExportColumn.fxRate,
  ExportColumn.toAmount,
  ExportColumn.fee,
  ExportColumn.category,
  ExportColumn.subcategory,
  ExportColumn.note,
  ExportColumn.tags,
  ExportColumn.adjustment,
  ExportColumn.createdBy,
  ExportColumn.id,
  ExportColumn.event,
];

/// The columns of the accounts table, in order.
const List<ExportColumn> accountColumns = [
  ExportColumn.name,
  ExportColumn.kind,
  ExportColumn.group,
  ExportColumn.currency,
  ExportColumn.initialBalance,
  ExportColumn.includeInTotal,
  ExportColumn.hidden,
  ExportColumn.id,
];

/// The columns of the categories table, in order.
const List<ExportColumn> categoryColumns = [
  ExportColumn.name,
  ExportColumn.kind,
  ExportColumn.parent,
  ExportColumn.hidden,
  ExportColumn.id,
];

/// The [ExportTable.key] of the transactions table.
const String transactionsTableKey = 'transactions';

/// The [ExportTable.key] of the accounts table.
const String accountsTableKey = 'accounts';

/// The [ExportTable.key] of the categories table.
const String categoriesTableKey = 'categories';

/// How tags are joined in their cell.
const String exportTagSeparator = ', ';

/// The words of an export in the language of the app: plain strings, so
/// the tables stay pure Dart.
final class ExportLabels {
  /// Creates the labels.
  const new({
    required this.column,
    required this.transactionsTitle,
    required this.accountsTitle,
    required this.categoriesTitle,
    required this.income,
    required this.expense,
    required this.transfer,
    required this.incomeCategory,
    required this.expenseCategory,
    required this.accountType,
    required this.privateFund,
    required this.yes,
    required this.memberName,
    this.deletedCategorySuffix = '',
    this.deletedEventSuffix = '',
  });

  /// The name of each column.
  final String Function(ExportColumn column) column;

  /// The name of the transactions sheet.
  final String transactionsTitle;

  /// The name of the accounts sheet.
  final String accountsTitle;

  /// The name of the categories sheet.
  final String categoriesTitle;

  /// "Thu".
  final String income;

  /// "Chi".
  final String expense;

  /// "Chuyển khoản nội bộ".
  final String transfer;

  /// The kind of an income category, "Thu".
  final String incomeCategory;

  /// The kind of an expense category, "Chi".
  final String expenseCategory;

  /// The name of an account type ("Quỹ chung" for a fund).
  final String Function(AccountType type) accountType;

  /// "Tài khoản riêng": the private fund of another member, never with a name,
  /// and the type of the exporter's own private fund.
  final String privateFund;

  /// " (đã xoá)": after the name of a deleted category that no other
  /// category took over (Story 3.18).
  final String deletedCategorySuffix;

  /// " (đã xoá)": after the name of a deleted event in the column "Đám
  /// tiệc" (Story 15.3).
  final String deletedEventSuffix;

  /// "Có": a yes in a column such as "Ẩn".
  final String yes;

  /// The name of the member with uid `uid`.
  final String Function(String uid) memberName;

  @override
  String toString() => 'ExportLabels';
}

/// The tables of an export of [snapshot]: the transactions, the accounts
/// and the categories, in that order.
///
/// - Transactions: those that show ([ledgerVisibility]) with `occurredOn`
///   in [range] (every day when `null`), oldest first
///   ([compareByOccurrence]). The fee of a transfer that is in the table
///   is in its "Phí" column, not a row of its own; a fee whose transfer is
///   not in the table is a plain expense row.
/// - Accounts and categories: every one not deleted, hidden ones included,
///   whatever the range, in display order.
///
/// [toLocal] turns `occurredAt` into device time for the "Giờ" column (by
/// default [DateTime.toLocal]); the day always comes from `occurredOn`.
List<ExportTable> ledgerExportTables(
  LedgerSnapshot snapshot, {
  required ExportLabels labels,
  DayRange? range,
  DateTime Function(DateTime moment)? toLocal,
  Map<String, GoldType> goldTypes = const {},
}) {
  final fees = shownFeesOf(snapshot);
  final shown = [
    for (final transaction in snapshot.transactions)
      if (ledgerVisibility(transaction, snapshot).isShown &&
          (range == null || range.contains(transaction.occurredOn)))
        transaction,
  ]..sort(compareByOccurrence);
  final transferIds = {
    for (final transaction in shown)
      if (transaction is Transfer) transaction.id,
  };
  final rows = <List<ExportCell>>[];
  final cells = _TransactionCells(
    snapshot,
    labels,
    toLocal ?? _deviceTime,
    goldTypes,
  );
  for (final transaction in shown) {
    if (transaction case Expense(:final feeOf?)) {
      // The fee on its transfer's row.
      if (transferIds.contains(feeOf) && fees[feeOf]?.id == transaction.id) {
        continue;
      }
    }
    final fee = transaction is Transfer ? fees[transaction.id] : null;
    rows.add(cells.of(transaction, fee: fee));
  }
  return [
    ExportTable(
      key: transactionsTableKey,
      title: labels.transactionsTitle,
      headers: [for (final column in transactionColumns) labels.column(column)],
      rows: rows,
    ),
    _accountsTable(snapshot, labels, goldTypes),
    _categoriesTable(snapshot, labels),
  ];
}

/// The transactions table of [transactions] as this device wrote them,
/// changes that are not on the server yet ("Xuất ra file", Story 5.1): one
/// row each, in the order given, whether they show or not, with the
/// column "Đã xoá" last. Names are looked up in [snapshot]; an account or
/// category it does not have is written by its ID.
ExportTable unsyncedTransactionsTable(
  List<Transaction> transactions,
  LedgerSnapshot snapshot, {
  required ExportLabels labels,
  DateTime Function(DateTime moment)? toLocal,
}) {
  final cells = _TransactionCells(snapshot, labels, toLocal ?? _deviceTime);
  return ExportTable(
    key: transactionsTableKey,
    title: labels.transactionsTitle,
    headers: [
      for (final column in transactionColumns) labels.column(column),
      labels.column(ExportColumn.deleted),
    ],
    rows: [
      for (final transaction in transactions)
        [
          ...cells.of(transaction),
          _yesOrEmpty(transaction.deletedAt != null, labels),
        ],
    ],
  );
}

DateTime _deviceTime(DateTime moment) => moment.toLocal();

const ExportCell _empty = ExportEmpty();

/// A text cell, or an empty one for empty text.
ExportCell _text(String text) => text.isEmpty ? _empty : ExportText(text);

ExportCell _yesOrEmpty(bool yes, ExportLabels labels) =>
    yes ? ExportText(labels.yes) : _empty;

/// Builds the cells of a transaction row, in [transactionColumns] order.
final class _TransactionCells {
  const new(
    this.snapshot,
    this.labels,
    this.toLocal, [
    this.goldTypes = const {},
  ]);

  final LedgerSnapshot snapshot;
  final ExportLabels labels;
  final DateTime Function(DateTime moment) toLocal;
  final Map<String, GoldType> goldTypes;

  List<ExportCell> of(Transaction transaction, {Expense? fee}) {
    final local = toLocal(transaction.occurredAt);
    final (category, subcategory) = switch (transaction) {
      Income(:final categoryId) || Expense(:final categoryId) => _categoryCells(
        categoryId,
        adjustment: transaction.origin == TransactionOrigin.adjustment,
      ),
      Transfer() => (_empty, _empty),
    };
    return [
      ExportDate(transaction.occurredOn),
      _text('${_two(local.hour)}:${_two(local.minute)}'),
      _text(switch (transaction) {
        Income() => labels.income,
        Expense() => labels.expense,
        Transfer() => labels.transfer,
      }),
      ExportNumber.money(transaction.amount),
      _text(currencyText(transaction.amount.currency, goldTypes)),
      switch (transaction) {
        Income(:final account) || Expense(:final account) => _side(account),
        Transfer(:final from) => _side(from),
      },
      switch (transaction) {
        Transfer(:final to) => _side(to),
        _ => _empty,
      },
      switch (transaction.fxToMain) {
        final rate? => _text(rate),
        null => _empty,
      },
      switch (transaction) {
        Transfer(:final toAmount?) => ExportNumber.money(toAmount),
        _ => _empty,
      },
      if (fee == null) _empty else ExportNumber.money(fee.amount),
      category,
      subcategory,
      _text(transaction.note),
      _text(transaction.tags.join(exportTagSeparator)),
      _yesOrEmpty(transaction.origin == TransactionOrigin.adjustment, labels),
      _text(labels.memberName(transaction.createdBy)),
      _text(transaction.id),
      _eventCell(transaction),
    ];
  }

  /// The name of the event of [transaction], "… (đã xoá)" when it is
  /// deleted; the ID of one the snapshot does not have; empty without one.
  ExportCell _eventCell(Transaction transaction) {
    final id = switch (transaction) {
      Income(:final eventId) || Expense(:final eventId) => eventId,
      Transfer() => null,
    };
    if (id == null) return _empty;
    final event = snapshot.event(id);
    if (event == null) return _text(id);
    return _text(
      event.deletedAt == null
          ? event.name
          : '${event.name}${labels.deletedEventSuffix}',
    );
  }

  /// The name of [side]; "Tài khoản riêng" for the private fund of another
  /// member (never its name or ID), the ID of an account the snapshot does
  /// not have.
  ExportCell _side(AccountRef side) => switch (side) {
    Owned(:final accountId) => _text(
      snapshot.account(accountId)?.name ?? accountId,
    ),
    PrivateFundOf() => _text(labels.privateFund),
  };

  /// The "Danh mục" and "Danh mục con" cells of category [id]: the parent
  /// and the subcategory, or the category and nothing; the ID of a
  /// category the snapshot does not have, except for a balance
  /// [adjustment], which is "Điều chỉnh số dư" (the header of its column):
  /// an editor's adjustment of their own private fund writes no category
  /// (Story 6.2).
  (ExportCell, ExportCell) _categoryCells(
    String id, {
    required bool adjustment,
  }) {
    final category = snapshot.category(id);
    if (category == null) {
      return (
        _text(adjustment ? labels.column(ExportColumn.adjustment) : id),
        _empty,
      );
    }
    final parent = parentOf(snapshot, category);
    final deleted = category.deletedAt != null && category.replacedBy == null;
    final name = deleted
        ? '${category.name}${labels.deletedCategorySuffix}'
        : category.name;
    return parent == null
        ? (_text(name), _empty)
        : (_text(parent.name), _text(name));
  }
}

ExportTable _accountsTable(
  LedgerSnapshot snapshot,
  ExportLabels labels,
  Map<String, GoldType> goldTypes,
) {
  String groupName(Account account) {
    final groupId = account.groupId;
    final group = groupId == null ? null : snapshot.accountGroup(groupId);
    return group == null || group.deletedAt != null ? '' : group.name;
  }

  return ExportTable(
    key: accountsTableKey,
    title: labels.accountsTitle,
    headers: [for (final column in accountColumns) labels.column(column)],
    rows: [
      for (final account in liveAccountsInOrder(snapshot))
        [
          _text(account.name),
          // The exporter's own private fund: never called a shared one.
          _text(
            account.visibility is PrivateVisibility
                ? labels.privateFund
                : labels.accountType(account.type),
          ),
          _text(groupName(account)),
          _text(currencyText(account.currency, goldTypes)),
          ExportNumber.money(account.initialBalance),
          _yesOrEmpty(account.includeInTotal, labels),
          _yesOrEmpty(account.hidden, labels),
          _text(account.id),
        ],
    ],
  );
}

ExportTable _categoriesTable(LedgerSnapshot snapshot, ExportLabels labels) =>
    ExportTable(
      key: categoriesTableKey,
      title: labels.categoriesTitle,
      headers: [for (final column in categoryColumns) labels.column(column)],
      rows: [
        for (final kind in const [CategoryKind.expense, CategoryKind.income])
          for (final category in liveCategoriesInOrder(snapshot, kind))
            [
              _text(category.name),
              _text(switch (kind) {
                CategoryKind.income => labels.incomeCategory,
                CategoryKind.expense => labels.expenseCategory,
              }),
              _text(parentOf(snapshot, category)?.name ?? ''),
              _yesOrEmpty(category.hidden, labels),
              _text(category.id),
            ],
      ],
    );

String _two(int value) => value.toString().padLeft(2, '0');
