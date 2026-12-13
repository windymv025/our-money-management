// The Excel file of one event (Story 15.6, FR-65): the template to fill in
// (sheets Hướng dẫn, Khách mời, Chi phí and a hidden sheet of lists) and the
// export of an event (Tổng kết, Khách mời, Chi phí with the same columns, so
// the file imports back). Built on the device with the `.xlsx` writer of
// Story 5.1; nothing is uploaded. Pure: the words come in as
// [EventExcelLabels].

import 'package:meta/meta.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_layout.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/categories/category_layout.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/events/event_guest.dart';
import 'package:our_money/domain/events/event_totals.dart';
import 'package:our_money/domain/events/guest_list.dart';
import 'package:our_money/domain/import_export/export_table.dart';
import 'package:our_money/domain/import_export/xlsx_encoder.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';

/// The version of the event template, on its "Hướng dẫn" sheet. Raised when a
/// column changes meaning; a file with a higher version than the app knows is
/// refused. Version 2 adds the guest columns Vàng (số lượng) and Loại vàng
/// (Story 16.5); a version 1 file, without them, still imports.
const int eventTemplateVersion = 2;

/// The name of the template file.
const String eventTemplateFileName = 'ourmoney-event-template.xlsx';

/// The name of the import source of the guest rows of event [eventId] in
/// their IDs (`importRowId`, AD-7).
String eventGuestsSource(String eventId) => 'event:$eventId:guests';

/// The name of the import source of the cost rows of event [eventId] in their
/// IDs (`importRowId`, AD-7).
String eventCostsSource(String eventId) => 'event:$eventId:costs';

/// A column of the sheet Khách mời, in order.
enum EventGuestColumn {
  /// Họ tên (required).
  name,

  /// Quan hệ.
  relation,

  /// Tiền mừng.
  gift,

  /// Số người đi cùng.
  companions,

  /// Có đến.
  attendance,

  /// Hình thức nhận.
  giftVia,

  /// Quà hiện vật.
  giftInKind,

  /// Ghi chú.
  note,

  /// Vàng (số lượng): the quantity of gold, in the unit of its type.
  goldQuantity,

  /// Loại vàng: the name of a Household gold type.
  goldType,
}

/// A column of the sheet Chi phí, in order.
enum EventCostColumn {
  /// Ngày (required).
  date,

  /// Nội dung (required).
  content,

  /// Danh mục.
  category,

  /// Danh mục con.
  subcategory,

  /// Số tiền (required).
  amount,

  /// Tài khoản tiền (required).
  account,

  /// Ghi chú.
  note,
}

/// A line of the sheet Tổng kết.
enum EventSummaryItem {
  /// The name of the event.
  name,

  /// Its kind.
  kind,

  /// The first day.
  startsOn,

  /// The last day.
  endsOn,

  /// The venue.
  venue,

  /// Its status.
  status,

  /// The planned budget.
  budget,

  /// Thu.
  income,

  /// Chi.
  spent,

  /// Tổng.
  net,

  /// What is left of the budget.
  budgetRemaining,

  /// What is above the budget.
  budgetOver,

  /// The gift money of the guest list.
  guestGiftTotal,

  /// The guest-list gift money minus the income recorded.
  giftDifference,

  /// How many guests.
  guestCount,

  /// The guests who come and their companions.
  attendeeCount,
}

/// The words of an event file in one language of the app: plain strings, so
/// this library stays pure Dart.
@immutable
final class EventExcelLabels {
  /// Creates the labels.
  const new({
    required this.guestColumn,
    required this.costColumn,
    required this.summaryItem,
    required this.guideSheet,
    required this.guestsSheet,
    required this.costsSheet,
    required this.summarySheet,
    required this.listsSheet,
    required this.summaryItemHeader,
    required this.summaryValueHeader,
    required this.versionLabel,
    required this.guideLines,
    required this.attendanceYes,
    required this.attendanceNo,
    required this.attendanceUnknown,
    required this.viaCash,
    required this.viaTransfer,
    required this.statusPlanned,
    required this.statusDone,
    required this.kindOf,
  });

  /// The name of each column of Khách mời.
  final String Function(EventGuestColumn column) guestColumn;

  /// The name of each column of Chi phí.
  final String Function(EventCostColumn column) costColumn;

  /// The name of each line of Tổng kết.
  final String Function(EventSummaryItem item) summaryItem;

  /// "Hướng dẫn".
  final String guideSheet;

  /// "Khách mời".
  final String guestsSheet;

  /// "Chi phí".
  final String costsSheet;

  /// "Tổng kết".
  final String summarySheet;

  /// The hidden sheet of the lists the drop-downs read.
  final String listsSheet;

  /// The header of the first column of Tổng kết.
  final String summaryItemHeader;

  /// The header of the second column of Tổng kết.
  final String summaryValueHeader;

  /// "Phiên bản mẫu".
  final String versionLabel;

  /// The lines of the guide under the version.
  final List<String> guideLines;

  /// "Có".
  final String attendanceYes;

  /// "Không".
  final String attendanceNo;

  /// "Chưa rõ".
  final String attendanceUnknown;

  /// "Tiền mặt".
  final String viaCash;

  /// "Chuyển khoản".
  final String viaTransfer;

  /// "Dự kiến".
  final String statusPlanned;

  /// "Đã xong".
  final String statusDone;

  /// The kind of [Event] as the user reads it.
  final String Function(Event event) kindOf;

  /// The name of [attendance].
  String attendanceName(GuestAttendance attendance) => switch (attendance) {
    GuestAttendance.yes => attendanceYes,
    GuestAttendance.no => attendanceNo,
    GuestAttendance.unknown => attendanceUnknown,
  };

  /// The name of [via].
  String viaName(GiftVia via) => switch (via) {
    GiftVia.cash => viaCash,
    GiftVia.transfer => viaTransfer,
  };

  @override
  String toString() => 'EventExcelLabels';
}

/// The choices of the drop-downs of the template.
@immutable
final class EventTemplateLists {
  /// Creates the lists.
  const new({
    this.relations = const [],
    this.categories = const [],
    this.accounts = const [],
    this.goldTypes = const [],
  });

  /// The relations: the fixed ones and those the household used.
  final List<String> relations;

  /// The expense categories that are not hidden.
  final List<String> categories;

  /// The accounts the member may use.
  final List<String> accounts;

  /// The names of the Household gold types (never a private one).
  final List<String> goldTypes;

  @override
  String toString() => 'EventTemplateLists';
}

/// The drop-down lists for [snapshot]: the names of the expense categories
/// that are not hidden (top level) and of the accounts the member may use. The
/// snapshot holds the member's own private funds and no other member's, so
/// none of those leaks. [relations] are passed through; [goldTypes] are the
/// Household gold types, by name.
EventTemplateLists eventTemplateListsOf(
  LedgerSnapshot snapshot, {
  List<String> relations = const [],
  Iterable<GoldType> goldTypes = const [],
}) => EventTemplateLists(
  goldTypes: [
    for (final type in goldTypes)
      if (type.visibility is SharedGoldType) type.label,
  ],
  relations: relations,
  categories: [
    for (final category in liveCategoriesInOrder(
      snapshot,
      CategoryKind.expense,
    ))
      if (category.parentId == null && !category.hidden) category.name,
  ],
  accounts: [for (final account in usableAccountsOf(snapshot)) account.name],
);

/// The accounts a cost row may use: live, not hidden, in an ISO currency.
List<Account> usableAccountsOf(LedgerSnapshot snapshot) => [
  for (final account in liveAccountsInOrder(snapshot))
    if (!account.hidden && isPlainAccountCurrency(account)) account,
];

/// Whether [account] is in an ISO currency (a gold account is not).
bool isPlainAccountCurrency(Account account) =>
    RegExp(r'^[A-Z]{3}$').hasMatch(account.currency);

List<ExportTable> _sheets(
  EventExcelLabels labels,
  List<List<ExportCell>> guestRows,
  List<List<ExportCell>> costRows,
) => [
  ExportTable(
    key: 'guests',
    title: labels.guestsSheet,
    headers: [
      for (final column in EventGuestColumn.values) labels.guestColumn(column),
    ],
    rows: guestRows,
  ),
  ExportTable(
    key: 'costs',
    title: labels.costsSheet,
    headers: [
      for (final column in EventCostColumn.values) labels.costColumn(column),
    ],
    rows: costRows,
  ),
];

ExportCell _text(String text) =>
    text.isEmpty ? const ExportEmpty() : ExportText(text);

/// The `.xlsx` file of the template, in the language of [labels]: the guide
/// (with the version), the empty sheets Khách mời and Chi phí, and a hidden
/// sheet of [lists] that the cells Quan hệ, Có đến, Hình thức nhận, Danh mục
/// and Tài khoản tiền offer as a drop-down.
ExportFile eventTemplateFile(
  EventExcelLabels labels, {
  EventTemplateLists lists = const EventTemplateLists(),
}) {
  final attendance = [
    labels.attendanceYes,
    labels.attendanceNo,
    labels.attendanceUnknown,
  ];
  final via = [labels.viaCash, labels.viaTransfer];
  final columns = [
    lists.relations,
    attendance,
    via,
    lists.categories,
    lists.accounts,
    lists.goldTypes,
  ];
  final height = columns.fold<int>(0, (a, b) => a > b.length ? a : b.length);
  final listsTable = ExportTable(
    key: 'lists',
    title: labels.listsSheet,
    headers: [
      labels.guestColumn(EventGuestColumn.relation),
      labels.guestColumn(EventGuestColumn.attendance),
      labels.guestColumn(EventGuestColumn.giftVia),
      labels.costColumn(EventCostColumn.category),
      labels.costColumn(EventCostColumn.account),
      labels.guestColumn(EventGuestColumn.goldType),
    ],
    rows: [
      for (var i = 0; i < height; i++)
        [
          for (final column in columns)
            if (i < column.length)
              ExportText(column[i])
            else
              const ExportEmpty(),
        ],
    ],
    hidden: true,
  );
  final guide = ExportTable(
    key: 'guide',
    title: labels.guideSheet,
    headers: [labels.guideSheet],
    rows: [
      [
        ExportText(labels.versionLabel),
        const ExportNumber(eventTemplateVersion, 0),
      ],
      for (final line in labels.guideLines) [ExportText(line)],
    ],
  );
  final sheets = _sheets(labels, const [], const []);
  final guests = ExportTable(
    key: sheets[0].key,
    title: sheets[0].title,
    headers: sheets[0].headers,
    rows: const [],
    validations: [
      ExportListValidation(
        column: EventGuestColumn.relation.index,
        listKey: 'lists',
        listColumn: 0,
        count: lists.relations.length,
      ),
      ExportListValidation(
        column: EventGuestColumn.attendance.index,
        listKey: 'lists',
        listColumn: 1,
        count: attendance.length,
      ),
      ExportListValidation(
        column: EventGuestColumn.giftVia.index,
        listKey: 'lists',
        listColumn: 2,
        count: via.length,
      ),
      if (lists.goldTypes.isNotEmpty)
        ExportListValidation(
          column: EventGuestColumn.goldType.index,
          listKey: 'lists',
          listColumn: 5,
          count: lists.goldTypes.length,
        ),
    ],
  );
  final costs = ExportTable(
    key: sheets[1].key,
    title: sheets[1].title,
    headers: sheets[1].headers,
    rows: const [],
    validations: [
      ExportListValidation(
        column: EventCostColumn.category.index,
        listKey: 'lists',
        listColumn: 3,
        count: lists.categories.length,
      ),
      ExportListValidation(
        column: EventCostColumn.account.index,
        listKey: 'lists',
        listColumn: 4,
        count: lists.accounts.length,
      ),
    ],
  );
  return ExportFile(
    name: eventTemplateFileName,
    mimeType: xlsxMimeType,
    bytes: encodeXlsx([guide, guests, costs, listsTable]),
  );
}

/// [name] fit for a file name: without the characters Windows and Android
/// refuse (`\ / : * ? " < > |` and control characters), trimmed and cut to
/// 80 characters; `event` when nothing is left.
String eventFileBaseName(String name) {
  final cleaned = name
      .replaceAll(RegExp(r'[\\/:*?"<>|\u0000-\u001f]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  final runes = cleaned.runes.toList();
  final cut = String.fromCharCodes(
    runes.length > 80 ? runes.sublist(0, 80) : runes,
  ).trim();
  return cut.isEmpty || cut.replaceAll('.', '').isEmpty ? 'event' : cut;
}

/// The `.xlsx` file of [event] over [snapshot], named after the event:
/// Tổng kết (the numbers of [eventTotals]; labels Thu, Chi and Tổng only),
/// Khách mời and Chi phí with the columns of the template. The costs are the
/// event's expenses that show ([ledgerVisibility]) and that the member can
/// see: never the private fund of another member. The gold of a guest is
/// written as a quantity in the unit of its type and the name of the type
/// found in [goldTypes] (the Household ones).
ExportFile eventExportFile(
  Event event,
  LedgerSnapshot snapshot, {
  required String mainCurrency,
  required EventExcelLabels labels,
  Iterable<GoldType> goldTypes = const [],
}) {
  final totals = eventTotals(event, snapshot, mainCurrency: mainCurrency);
  return ExportFile(
    name: '${eventFileBaseName(event.name)}.xlsx',
    mimeType: xlsxMimeType,
    bytes: encodeXlsx([
      _summaryTable(event, totals, labels),
      ..._sheets(
        labels,
        _guestRows(event, snapshot, labels, goldTypes),
        _costRows(event, snapshot, labels),
      ),
    ]),
  );
}

/// The note of a cost transaction written from a row of Chi phí: the content,
/// then, when there is one, a new line and the row's note. Line breaks in the
/// content are spaces.
String costNoteOf(String content, String note) {
  final line = content.replaceAll(RegExp(r'\s*[\r\n]+\s*'), ' ').trim();
  final extra = note.trim();
  return extra.isEmpty ? line : '$line\n$extra';
}

/// The content and the note of a cost transaction's [note]: the inverse of
/// [costNoteOf].
(String, String) splitCostNote(String note) {
  final cut = note.indexOf('\n');
  if (cut < 0) return (note.trim(), '');
  return (note.substring(0, cut).trim(), note.substring(cut + 1).trim());
}

ExportTable _summaryTable(
  Event event,
  EventTotals totals,
  EventExcelLabels labels,
) {
  final budget = event.budget;
  final endsOn = event.endsOn;
  final lines = <(EventSummaryItem, ExportCell)>[
    (EventSummaryItem.name, ExportText(event.name)),
    (EventSummaryItem.kind, ExportText(labels.kindOf(event))),
    (EventSummaryItem.startsOn, ExportDate(event.startsOn)),
    if (endsOn != null) (EventSummaryItem.endsOn, ExportDate(endsOn)),
    if (event.venue.isNotEmpty)
      (EventSummaryItem.venue, ExportText(event.venue)),
    (
      EventSummaryItem.status,
      ExportText(
        event.status == EventStatus.done
            ? labels.statusDone
            : labels.statusPlanned,
      ),
    ),
    if (budget != null) (EventSummaryItem.budget, ExportNumber.money(budget)),
    (EventSummaryItem.income, ExportNumber.money(totals.income)),
    (EventSummaryItem.spent, ExportNumber.money(totals.spent)),
    (EventSummaryItem.net, ExportNumber.money(totals.net)),
    if (totals.budgetRemaining case final left?)
      (EventSummaryItem.budgetRemaining, ExportNumber.money(left)),
    if (totals.budgetOver case final over?)
      (EventSummaryItem.budgetOver, ExportNumber.money(over)),
    (
      EventSummaryItem.guestGiftTotal,
      ExportNumber.money(totals.guestGiftTotal),
    ),
    (
      EventSummaryItem.giftDifference,
      ExportNumber.money(totals.giftDifference),
    ),
    (EventSummaryItem.guestCount, ExportNumber(totals.guestCount, 0)),
    (EventSummaryItem.attendeeCount, ExportNumber(totals.attendeeCount, 0)),
  ];
  return ExportTable(
    key: 'summary',
    title: labels.summarySheet,
    headers: [labels.summaryItemHeader, labels.summaryValueHeader],
    rows: [
      for (final (item, cell) in lines)
        [ExportText(labels.summaryItem(item)), cell],
    ],
  );
}

List<List<ExportCell>> _guestRows(
  Event event,
  LedgerSnapshot snapshot,
  EventExcelLabels labels,
  Iterable<GoldType> goldTypes,
) => [
  for (final guest in filterAndSortGuests(liveGuestsOf(snapshot, event.id)))
    [
      ExportText(guest.name),
      _text(guest.relation),
      ExportNumber.money(guest.gift),
      ExportNumber(guest.companions, 0),
      ExportText(labels.attendanceName(guest.attendance)),
      if (guest.giftVia case final via?)
        ExportText(labels.viaName(via))
      else
        const ExportEmpty(),
      _text(guest.giftInKind ?? ''),
      _text(guest.note),
      ..._goldCells(guest, goldTypes),
    ],
];

/// The two cells of the gold of [guest]: the quantity in the unit of the type
/// and the name of the type; empty when there is none, or when the type is
/// not known (the quantity is then left out too, so the row stays readable).
List<ExportCell> _goldCells(EventGuest guest, Iterable<GoldType> goldTypes) {
  final gold = guest.giftGold;
  final name = gold == null
      ? null
      : lookupGoldType(gold.currency, goldTypes, const [])?.label;
  if (gold == null || name == null) {
    return const [ExportEmpty(), ExportEmpty()];
  }
  return [ExportNumber.money(gold), ExportText(name)];
}

List<List<ExportCell>> _costRows(
  Event event,
  LedgerSnapshot snapshot,
  EventExcelLabels labels,
) {
  final costs = [
    for (final transaction in snapshot.transactions)
      if (transaction is Expense &&
          transaction.eventId == event.id &&
          transaction.feeOf == null &&
          transaction.account is Owned &&
          ledgerVisibility(transaction, snapshot).isShown)
        transaction,
  ]..sort(compareByOccurrence);
  return [
    for (final cost in costs)
      () {
        final category = snapshot.category(cost.categoryId);
        final parent = category == null ? null : parentOf(snapshot, category);
        final (rawContent, note) = splitCostNote(cost.note);
        final categoryName = parent?.name ?? category?.name ?? '';
        // A cost with no note still needs a description to import back.
        final content = rawContent.isNotEmpty
            ? rawContent
            : (categoryName.isNotEmpty ? categoryName : '-');
        final accountId = (cost.account as Owned).accountId;
        return <ExportCell>[
          ExportDate(cost.occurredOn),
          _text(content),
          _text(categoryName),
          _text(parent == null ? '' : category!.name),
          ExportNumber.money(cost.amount),
          _text(snapshot.account(accountId)?.name ?? ''),
          _text(note),
        ];
      }(),
  ];
}
