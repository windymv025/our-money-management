// Reading a filled-in event file and planning its import (Story 15.6, FR-65,
// AD-7, AD-25): the guests of the sheet Khách mời become guests of the event
// and the rows of Chi phí become expenses linked to it, all with fixed IDs
// (UUID v5 over the household, the source `event:<id>:guests|costs` and a row
// fingerprint), so the same file imported again, or continued after a stop,
// creates nothing twice. Nothing here writes: `LedgerWriter` does, through
// `ImportRunner`. Money is read as decimal text, never a `double`.

import 'dart:typed_data';

import 'package:meta/meta.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_use_cases.dart'
    show accountNameMaxLength;
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/categories/category_use_cases.dart'
    show categoryNameMaxLength;
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/events/event_excel.dart';
import 'package:our_money/domain/events/event_guest.dart';
import 'package:our_money/domain/import_export/import_undo.dart';
import 'package:our_money/domain/import_export/template_import.dart';
import 'package:our_money/domain/import_export/xlsx_reader.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/currency_rates.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/note_suggestions.dart'
    show foldForSearch;
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/trash.dart';

/// Why a file is not an event file.
enum EventFileProblem {
  /// Not a readable `.xlsx` file.
  unreadable,

  /// A workbook, but not the event template: no sheet Khách mời or Chi phí
  /// with the columns the import needs.
  wrongFormat,

  /// A template of a newer version than the app knows.
  newerVersion,
}

/// The sheet of an event file a row is on.
enum EventSheet {
  /// Khách mời.
  guests,

  /// Chi phí.
  costs,
}

/// Why a row cannot be imported.
enum EventImportProblem {
  /// The name of a guest or the content of a cost is missing.
  missingName,

  /// The amount is not a number the currency can hold (or, for a cost, not
  /// above zero).
  badAmount,

  /// The number of companions is not a whole number from 0 to 99.
  badCompanions,

  /// The day of a cost is missing or not a day.
  badDate,

  /// The account of a cost is missing.
  missingAccount,

  /// The account is not in the household, or the member may not use it.
  unknownAccount,

  /// The category of a cost is missing.
  missingCategory,

  /// The category is not in the household and cannot be created.
  unknownCategory,

  /// "Có đến" is not Có, Không or Chưa rõ.
  badAttendance,

  /// "Hình thức nhận" is not Tiền mặt or Chuyển khoản.
  badGiftVia,

  /// A text is longer than the limit.
  badNote,

  /// "Vàng (số lượng)" is not a number above zero, or has more digits after
  /// the decimal mark than the unit of its gold type.
  badGoldQuantity,

  /// Only one of "Vàng (số lượng)" and "Loại vàng" is filled.
  missingGold,

  /// "Loại vàng" is not a gold type of the household.
  unknownGoldType,

  /// The account is not in the main currency and the household has no rate.
  missingRate,

  /// The row, as a guest or an expense, is not valid.
  invalid,
}

/// One row that cannot be imported: its sheet, its 1-based row number (row 1
/// is the headers) and why.
@immutable
final class EventRowError {
  /// Creates the error.
  const new(this.sheet, this.row, this.problem);

  /// The sheet of the row.
  final EventSheet sheet;

  /// The 1-based row number in the sheet.
  final int row;

  /// Why.
  final EventImportProblem problem;

  @override
  bool operator ==(Object other) =>
      other is EventRowError &&
      other.sheet == sheet &&
      other.row == row &&
      other.problem == problem;

  @override
  int get hashCode => Object.hash(sheet, row, problem);

  @override
  String toString() => 'EventRowError(${sheet.name}, $row, ${problem.name})';
}

/// One guest row as typed, before the money is matched with the currency.
@immutable
final class EventGuestRow {
  /// Creates a row.
  const new({
    required this.row,
    required this.name,
    required this.relation,
    required this.gift,
    required this.companions,
    required this.attendance,
    required this.giftVia,
    required this.giftInKind,
    required this.note,
    this.goldQuantity = '',
    this.goldType = '',
  });

  /// The 1-based row number in the sheet.
  final int row;

  /// The name, trimmed.
  final String name;

  /// The relation, trimmed.
  final String relation;

  /// The gift money as plain decimal text; empty for none (0).
  final String gift;

  /// The people who come with the guest.
  final int companions;

  /// Whether the guest comes.
  final GuestAttendance attendance;

  /// How the gift came, or `null`.
  final GiftVia? giftVia;

  /// The in-kind gift text, trimmed, or empty.
  final String giftInKind;

  /// The note, trimmed.
  final String note;

  /// The quantity of gold as plain decimal text in the unit of its type;
  /// empty for none.
  final String goldQuantity;

  /// The name of the gold type, trimmed; empty for none.
  final String goldType;

  /// The text that tells this row from every other row of the file: name,
  /// relation, gift money and companions, without case or diacritics (the
  /// "row fingerprint" of the ID, AD-7). The gold is part of it only when
  /// there is some, so the IDs of files without gold stay as they were.
  String get fingerprint => [
    _fold(name),
    _fold(relation),
    if (gift.isEmpty) '0' else gift,
    '$companions',
    if (goldType.isNotEmpty) ...[_fold(goldType), goldQuantity],
  ].join('\u001f');

  // Names, relations and amounts: kept out of logs.
  @override
  String toString() => 'EventGuestRow($row)';
}

/// One cost row as typed, before it is matched with the household.
@immutable
final class EventCostRow {
  /// Creates a row.
  const new({
    required this.row,
    required this.day,
    required this.content,
    required this.category,
    required this.subcategory,
    required this.amount,
    required this.account,
    required this.note,
  });

  /// The 1-based row number in the sheet.
  final int row;

  /// The day.
  final CalendarDay day;

  /// What was paid for, trimmed.
  final String content;

  /// The category name, trimmed; may be empty (an error at planning).
  final String category;

  /// The subcategory name, trimmed.
  final String subcategory;

  /// The amount as plain decimal text, above zero.
  final String amount;

  /// The account name, trimmed.
  final String account;

  /// The note, trimmed.
  final String note;

  /// The text that tells this row from every other row of the file: day,
  /// content, amount and account (the "row fingerprint" of the ID, AD-7).
  String get fingerprint => [
    day.iso,
    _fold(content),
    amount,
    account.trim().toLowerCase(),
  ].join('\u001f');

  // Names and amounts: kept out of logs.
  @override
  String toString() => 'EventCostRow($row)';
}

String _fold(String text) =>
    foldForSearch(text.trim().replaceAll(RegExp(r'\s+'), ' ')).text;

/// What an event file holds: the rows that read well and those that do not.
@immutable
final class ParsedEventWorkbook {
  /// Creates the result.
  new({
    required List<EventGuestRow> guests,
    required List<EventCostRow> costs,
    required List<EventRowError> errors,
  }) : guests = List.unmodifiable(guests),
       costs = List.unmodifiable(costs),
       errors = List.unmodifiable(errors);

  /// The guest rows that read well, in file order.
  final List<EventGuestRow> guests;

  /// The cost rows that read well, in file order.
  final List<EventCostRow> costs;

  /// The rows that do not, in file order (guests first).
  final List<EventRowError> errors;

  @override
  String toString() =>
      'ParsedEventWorkbook(${guests.length}, ${costs.length}, '
      '${errors.length})';
}

String _norm(String text) => text.trim().toLowerCase();

Map<String, T> _byName<T>(
  Iterable<EventExcelLabels> labels,
  Iterable<T> values,
  String Function(EventExcelLabels, T) nameOf,
) => {
  for (final language in labels)
    for (final value in values) _fold(nameOf(language, value)): value,
};

/// Reads [bytes] as an event file, with the sheet, column and choice names of
/// every one of [labels] (the languages of the app). Sheets and columns are
/// found by name, so extra columns and any order are fine.
///
/// A file that is not a workbook, has neither sheet with its required
/// columns, or has a newer template version is an [EventFileProblem]. A blank
/// row is skipped; a row that cannot be read is an [EventRowError].
Result<ParsedEventWorkbook, EventFileProblem> parseEventWorkbook(
  Uint8List bytes, {
  required List<EventExcelLabels> labels,
}) {
  final List<XlsxSheet> sheets;
  try {
    sheets = readXlsx(bytes);
  } on FormatException {
    return const Err(EventFileProblem.unreadable);
  }
  XlsxSheet? sheetNamed(String Function(EventExcelLabels) nameOf) {
    final names = {for (final language in labels) _fold(nameOf(language))};
    return sheets
        .where((sheet) => names.contains(_fold(sheet.name)))
        .firstOrNull;
  }

  final guestSheet = sheetNamed((l) => l.guestsSheet);
  final costSheet = sheetNamed((l) => l.costsSheet);
  if (guestSheet == null && costSheet == null) {
    return const Err(EventFileProblem.wrongFormat);
  }
  final version = _templateVersion(sheetNamed((l) => l.guideSheet));
  if (version != null && version > eventTemplateVersion) {
    return const Err(EventFileProblem.newerVersion);
  }
  final guestNames = _byName(
    labels,
    EventGuestColumn.values,
    (l, c) => l.guestColumn(c),
  );
  final costNames = _byName(
    labels,
    EventCostColumn.values,
    (l, c) => l.costColumn(c),
  );
  Map<EventGuestColumn, int>? guestColumns;
  Map<EventCostColumn, int>? costColumns;
  if (guestSheet != null) {
    guestColumns = _columns(guestSheet, guestNames);
    if (guestColumns == null ||
        !guestColumns.containsKey(EventGuestColumn.name)) {
      return const Err(EventFileProblem.wrongFormat);
    }
  }
  if (costSheet != null) {
    costColumns = _columns(costSheet, costNames);
    const required = [
      EventCostColumn.date,
      EventCostColumn.content,
      EventCostColumn.amount,
      EventCostColumn.account,
    ];
    if (costColumns == null ||
        required.any((column) => !costColumns!.containsKey(column))) {
      return const Err(EventFileProblem.wrongFormat);
    }
  }
  final errors = <EventRowError>[];
  final guests = <EventGuestRow>[];
  final costs = <EventCostRow>[];
  if (guestSheet != null && guestColumns != null) {
    final attendances = <String, GuestAttendance>{
      for (final language in labels) ...{
        _fold(language.attendanceYes): GuestAttendance.yes,
        _fold(language.attendanceNo): GuestAttendance.no,
        _fold(language.attendanceUnknown): GuestAttendance.unknown,
      },
    };
    final vias = <String, GiftVia>{
      for (final language in labels) ...{
        _fold(language.viaCash): GiftVia.cash,
        _fold(language.viaTransfer): GiftVia.transfer,
      },
    };
    for (var index = 1; index < guestSheet.rows.length; index++) {
      final cells = guestSheet.rows[index];
      if (cells.every((cell) => cell.isBlank)) continue;
      switch (_guestRow(index + 1, cells, guestColumns, attendances, vias)) {
        case Ok(:final value):
          guests.add(value);
        case Err(:final error):
          errors.add(EventRowError(EventSheet.guests, index + 1, error));
      }
    }
  }
  if (costSheet != null && costColumns != null) {
    for (var index = 1; index < costSheet.rows.length; index++) {
      final cells = costSheet.rows[index];
      if (cells.every((cell) => cell.isBlank)) continue;
      switch (_costRow(index + 1, cells, costColumns)) {
        case Ok(:final value):
          costs.add(value);
        case Err(:final error):
          errors.add(EventRowError(EventSheet.costs, index + 1, error));
      }
    }
  }
  return Ok(ParsedEventWorkbook(guests: guests, costs: costs, errors: errors));
}

/// The template version on the guide sheet [sheet] (a guest or a cost never
/// counts): the number next to a name that holds "version" or "phiên bản";
/// `null` when there is none.
int? _templateVersion(XlsxSheet? sheet) {
  if (sheet == null) return null;
  for (final row in sheet.rows) {
    if (row.length < 2) continue;
    final name = _norm(row[0].value);
    if (!name.contains('version') && !name.contains('phiên bản')) continue;
    if (row[1].kind != XlsxCellKind.number) continue;
    final plain = readImportDecimal(row[1]);
    if (plain != null) return int.tryParse(plain.split('.').first);
  }
  return null;
}

Map<T, int>? _columns<T>(XlsxSheet sheet, Map<String, T> names) {
  if (sheet.rows.isEmpty) return null;
  final found = <T, int>{};
  for (final (index, cell) in sheet.rows.first.indexed) {
    final column = names[_fold(cell.value)];
    if (column != null) found.putIfAbsent(column, () => index);
  }
  return found;
}

XlsxCell _cellOf<T>(List<XlsxCell> cells, Map<T, int> columns, T column) {
  final index = columns[column];
  if (index == null || index >= cells.length) return XlsxCell.empty;
  return cells[index];
}

Result<EventGuestRow, EventImportProblem> _guestRow(
  int row,
  List<XlsxCell> cells,
  Map<EventGuestColumn, int> columns,
  Map<String, GuestAttendance> attendances,
  Map<String, GiftVia> vias,
) {
  XlsxCell cell(EventGuestColumn column) => _cellOf(cells, columns, column);
  Result<EventGuestRow, EventImportProblem> fail(EventImportProblem problem) =>
      Err(problem);

  final name = cell(EventGuestColumn.name).value.trim();
  if (name.isEmpty) return fail(EventImportProblem.missingName);
  final relation = cell(EventGuestColumn.relation).value.trim();
  final inKind = cell(EventGuestColumn.giftInKind).value.trim();
  final note = cell(EventGuestColumn.note).value.trim();
  if (name.length > eventGuestNameMaxLength ||
      relation.length > eventGuestRelationMaxLength ||
      inKind.length > eventGuestGiftInKindMaxLength ||
      note.length > eventGuestNoteMaxLength) {
    return fail(EventImportProblem.badNote);
  }
  final giftCell = cell(EventGuestColumn.gift);
  var gift = '';
  if (!giftCell.isBlank) {
    final read = readImportDecimal(giftCell);
    if (read == null) return fail(EventImportProblem.badAmount);
    gift = read;
  }
  final companionsCell = cell(EventGuestColumn.companions);
  var companions = 0;
  if (!companionsCell.isBlank) {
    final read = readImportDecimal(companionsCell);
    final value = read == null || read.contains('.')
        ? null
        : int.tryParse(read);
    if (value == null || value < 0 || value > eventGuestCompanionsMax) {
      return fail(EventImportProblem.badCompanions);
    }
    companions = value;
  }
  final attendanceCell = cell(EventGuestColumn.attendance);
  var attendance = GuestAttendance.unknown;
  if (!attendanceCell.isBlank) {
    final read = attendances[_fold(attendanceCell.value)];
    if (read == null) return fail(EventImportProblem.badAttendance);
    attendance = read;
  }
  final viaCell = cell(EventGuestColumn.giftVia);
  GiftVia? via;
  if (!viaCell.isBlank) {
    via = vias[_fold(viaCell.value)];
    if (via == null) return fail(EventImportProblem.badGiftVia);
  }
  final goldQuantityCell = cell(EventGuestColumn.goldQuantity);
  final goldType = cell(EventGuestColumn.goldType).value.trim();
  var goldQuantity = '';
  if (goldQuantityCell.isBlank != goldType.isEmpty) {
    return fail(EventImportProblem.missingGold);
  }
  if (!goldQuantityCell.isBlank) {
    final read = readImportDecimal(goldQuantityCell);
    if (read == null ||
        !RegExp('[1-9]').hasMatch(read) ||
        read.startsWith('-')) {
      return fail(EventImportProblem.badGoldQuantity);
    }
    goldQuantity = read;
  }
  if (goldType.length > maxGoldLabelLength) {
    return fail(EventImportProblem.unknownGoldType);
  }
  return Ok(
    EventGuestRow(
      row: row,
      name: name,
      relation: relation,
      gift: gift,
      companions: companions,
      attendance: attendance,
      giftVia: via,
      giftInKind: inKind,
      note: note,
      goldQuantity: goldQuantity,
      goldType: goldType,
    ),
  );
}

Result<EventCostRow, EventImportProblem> _costRow(
  int row,
  List<XlsxCell> cells,
  Map<EventCostColumn, int> columns,
) {
  XlsxCell cell(EventCostColumn column) => _cellOf(cells, columns, column);
  Result<EventCostRow, EventImportProblem> fail(EventImportProblem problem) =>
      Err(problem);

  final day = readImportDay(cell(EventCostColumn.date));
  if (day == null) return fail(EventImportProblem.badDate);
  final content = cell(EventCostColumn.content).value.trim();
  if (content.isEmpty) return fail(EventImportProblem.missingName);
  final amountCell = cell(EventCostColumn.amount);
  final amount = amountCell.isBlank ? null : readImportDecimal(amountCell);
  if (amount == null || !RegExp('[1-9]').hasMatch(amount)) {
    return fail(EventImportProblem.badAmount);
  }
  final account = cell(EventCostColumn.account).value.trim();
  if (account.isEmpty) return fail(EventImportProblem.missingAccount);
  final note = cell(EventCostColumn.note).value.trim();
  if (costNoteOf(content, note).length > maxNoteLength) {
    return fail(EventImportProblem.badNote);
  }
  return Ok(
    EventCostRow(
      row: row,
      day: day,
      content: content,
      category: cell(EventCostColumn.category).value.trim(),
      subcategory: cell(EventCostColumn.subcategory).value.trim(),
      amount: amount,
      account: account,
      note: note,
    ),
  );
}

/// What the household and the importer know when an event file is planned.
@immutable
final class EventImportContext {
  /// Creates the context.
  const new({
    required this.householdId,
    required this.event,
    required this.snapshot,
    required this.mainCurrency,
    required this.batchId,
    this.canCreate = false,
    this.subcategoriesEnabled = true,
    this.rates = const {},
    this.goldTypes = const [],
    this.mapping = ImportMapping.none,
    this.knownRelations = const [],
    this.now,
  });

  /// The household the rows go to.
  final String householdId;

  /// The event the rows go to.
  final Event event;

  /// The accounts, categories, guests and transactions the member can see.
  final LedgerSnapshot snapshot;

  /// The household's main currency, the currency of every gift.
  final String mainCurrency;

  /// The `import_batch_id` of every record this import makes.
  final String batchId;

  /// Whether the member may create the accounts and categories the file names
  /// and the household lacks (the owner); others may only map them.
  final bool canCreate;

  /// Whether the household uses subcategories; when not, the subcategory
  /// column is ignored.
  final bool subcategoriesEnabled;

  /// The household's current rates by currency (`fx_to_main`).
  final Map<String, String> rates;

  /// The Household gold types (never the private ones) a guest's gold may
  /// name.
  final List<GoldType> goldTypes;

  /// The member's choices for names the household does not have.
  final ImportMapping mapping;

  /// The relations the guest sheet already offers (fixed and used), to tell
  /// the new ones.
  final List<String> knownRelations;

  /// The current time. With it, a cost whose earlier import was undone and
  /// whose tombstone may still be restored comes back; with none, it counts
  /// as a duplicate.
  final DateTime? now;
}

/// The plan of an event import: what the preview shows and what the import
/// writes.
@immutable
final class EventImportPlan {
  /// Creates the plan.
  new({
    required this.plan,
    required this.guestCount,
    required this.costCount,
    required this.guestDuplicates,
    required this.costDuplicates,
    required List<EventRowError> errors,
    required List<String> newRelations,
    required List<ImportNewName> unmatchedAccounts,
    required List<ImportNewName> unmatchedCategories,
  }) : errors = List.unmodifiable(errors),
       newRelations = List.unmodifiable(newRelations),
       unmatchedAccounts = List.unmodifiable(unmatchedAccounts),
       unmatchedCategories = List.unmodifiable(unmatchedCategories);

  /// The plan for `ImportRunner`: the operations to write (new accounts and
  /// categories first, then guests, then costs, then the updates of rows that
  /// come back) and the number of rows.
  final ImportPlan plan;

  /// How many guests will be written.
  final int guestCount;

  /// How many costs will be written.
  final int costCount;

  /// How many guest rows are skipped because the event has them already.
  final int guestDuplicates;

  /// How many cost rows are skipped because the household has them already.
  final int costDuplicates;

  /// The rows that cannot be imported.
  final List<EventRowError> errors;

  /// The relations of the file that the guest sheet does not offer yet: they
  /// are only text, nothing is created for them.
  final List<String> newRelations;

  /// The account names of the file the household does not have, in file
  /// order, whether or not the member mapped them.
  final List<ImportNewName> unmatchedAccounts;

  /// The category names of the file the household does not have, in file
  /// order, whether or not the member mapped them.
  final List<ImportNewName> unmatchedCategories;

  /// Whether there is something to write.
  bool get hasRows => plan.hasRows;

  /// The errors of [sheet].
  List<EventRowError> errorsOf(EventSheet sheet) => [
    for (final error in errors)
      if (error.sheet == sheet) error,
  ];

  @override
  String toString() =>
      'EventImportPlan($guestCount guests, $costCount costs, '
      '${errors.length} errors)';
}

/// Plans the import of [parsed] into the event of [context]: gives every row
/// its fixed ID, skips the rows the event or household has, matches account
/// and category names with the household's (without regard to case, or the
/// member's mapping), makes new ones for the owner, and turns the rows into
/// guests and expenses linked to the event. Rows that cannot become a valid
/// record are errors.
EventImportPlan planEventImport(
  ParsedEventWorkbook parsed,
  EventImportContext context,
) => _EventPlanner(context).plan(parsed);

final class _EventPlanner {
  new(this.context) {
    for (final account in context.snapshot.accounts) {
      if (account.deletedAt != null) continue;
      _accounts.putIfAbsent(importNameKey(account.name), () => account);
    }
    for (final account in usableAccountsOf(context.snapshot)) {
      _usable.add(account.id);
    }
    for (final category in context.snapshot.categories) {
      if (category.deletedAt != null || category.kind != CategoryKind.expense) {
        continue;
      }
      (category.parentId == null ? _tops : _children).add(category);
    }
    for (final guest in context.snapshot.eventGuests) {
      _guests[guest.id] = guest;
    }
  }

  final EventImportContext context;
  final Map<String, Account> _accounts = {};
  final Set<String> _usable = {};
  final List<Category> _tops = [];
  final List<Category> _children = [];
  final Map<String, EventGuest> _guests = {};
  late final Set<String> _undone = undoneBatchesOf(context.snapshot);

  final Map<String, Account> _newAccounts = {};
  final Map<String, Category> _newCategories = {};
  final List<LedgerOperation> _creates = [];
  final Map<String, ImportNewName> _unmatchedAccounts = {};
  final Map<String, ImportNewName> _unmatchedCategories = {};

  ImportMapping get _mapping => context.mapping;

  EventImportPlan plan(ParsedEventWorkbook parsed) {
    final errors = [...parsed.errors];
    final guestOps = <LedgerOperation>[];
    final costOps = <LedgerOperation>[];
    final updates = <LedgerOperation>[];
    var guestDuplicates = 0;
    var costDuplicates = 0;

    final seenGuests = <String, int>{};
    for (final row in parsed.guests) {
      final id = _rowId(
        eventGuestsSource(context.event.id),
        row.fingerprint,
        seenGuests,
      );
      final stored = _guests[id];
      if (stored != null && !_guestComesBack(stored)) {
        guestDuplicates++;
        continue;
      }
      switch (_guest(row, id)) {
        case Err(:final error):
          errors.add(EventRowError(EventSheet.guests, row.row, error));
        case Ok(:final value) when stored != null:
          guestOps.add(LedgerOperation(EventGuestChange.restore(stored)));
          updates.add(
            LedgerOperation(
              EventGuestChange.update(
                before: stored.copyWith(deletedAt: null),
                after: value,
              ),
            ),
          );
        case Ok(:final value):
          guestOps.add(LedgerOperation(EventGuestChange.create(value)));
      }
    }

    final seenCosts = <String, int>{};
    for (final row in parsed.costs) {
      final id = _rowId(
        eventCostsSource(context.event.id),
        row.fingerprint,
        seenCosts,
      );
      final stored = context.snapshot.transaction(id);
      if (stored != null && !_costComesBack(stored)) {
        costDuplicates++;
        continue;
      }
      switch (_cost(row, id)) {
        case Err(:final error):
          errors.add(EventRowError(EventSheet.costs, row.row, error));
        case Ok(:final value) when stored != null:
          costOps.add(LedgerOperation(TransactionChange.restore(stored)));
          updates.add(
            LedgerOperation(
              TransactionChange.update(
                before: stored.copyWith(deletedAt: null),
                after: (value.primary as TransactionChange).after,
              ),
            ),
          );
        case Ok(:final value):
          costOps.add(value);
      }
    }
    errors.sort((a, b) {
      final bySheet = a.sheet.index.compareTo(b.sheet.index);
      return bySheet != 0 ? bySheet : a.row.compareTo(b.row);
    });

    final known = {
      for (final relation in context.knownRelations) _fold(relation),
    };
    final newRelations = <String>[];
    for (final row in parsed.guests) {
      if (row.relation.isNotEmpty && known.add(_fold(row.relation))) {
        newRelations.add(row.relation);
      }
    }
    return EventImportPlan(
      plan: ImportPlan(
        operations: [..._creates, ...guestOps, ...costOps, ...updates],
        rowCount: guestOps.length + costOps.length,
        duplicateCount: guestDuplicates + costDuplicates,
        errors: const [],
        newAccounts: _unmatchedAccounts.values.toList(),
        newCategories: _unmatchedCategories.values.toList(),
      ),
      guestCount: guestOps.length,
      costCount: costOps.length,
      guestDuplicates: guestDuplicates,
      costDuplicates: costDuplicates,
      errors: errors,
      newRelations: newRelations,
      unmatchedAccounts: _unmatchedAccounts.values.toList(),
      unmatchedCategories: _unmatchedCategories.values.toList(),
    );
  }

  String _rowId(String source, String fingerprint, Map<String, int> seen) {
    final occurrence = seen.update(
      fingerprint,
      (count) => count + 1,
      ifAbsent: () => 0,
    );
    return importRowId(
      context.householdId,
      source,
      '$fingerprint\u001f$occurrence',
    );
  }

  /// Whether [stored], a guest of an earlier import of this file, was deleted
  /// by an undo (Story 9.4) and may come back.
  bool _guestComesBack(EventGuest stored) {
    final batchId = stored.importBatchId;
    return stored.deletedAt != null &&
        batchId != null &&
        _undone.contains(batchId);
  }

  bool _costComesBack(Transaction stored) {
    final now = context.now;
    final batchId = stored.importBatchId;
    return now != null &&
        batchId != null &&
        _undone.contains(batchId) &&
        canRestore(stored, now);
  }

  Result<EventGuest, EventImportProblem> _guest(EventGuestRow row, String id) {
    var minor = 0;
    if (row.gift.isNotEmpty) {
      final read = importMinorOf(row.gift, context.mainCurrency);
      if (read == null) return const Err(EventImportProblem.badAmount);
      minor = read;
    }
    Money? gold;
    if (row.goldType.isNotEmpty) {
      final key = _fold(row.goldType);
      final shared = context.goldTypes
          .where((type) => type.visibility is SharedGoldType)
          .toList();
      // Two types may share a label (SJC in chi and in luong): the cell then
      // has to say the unit, as `label (unit)`, or it is not guessed.
      final byLabel = shared.where((type) => _fold(type.label) == key).toList();
      final type = byLabel.length == 1
          ? byLabel.single
          : shared
                .where((type) => _fold(goldCurrencyText(type)) == key)
                .firstOrNull;
      if (type == null) return const Err(EventImportProblem.unknownGoldType);
      final goldMinor = importMinorOf(row.goldQuantity, type.code);
      if (goldMinor == null || goldMinor <= 0) {
        return const Err(EventImportProblem.badGoldQuantity);
      }
      gold = Money(goldMinor, type.code);
    }
    final guest = EventGuest(
      id: id,
      eventId: context.event.id,
      name: row.name,
      gift: Money(minor, context.mainCurrency),
      giftGold: gold,
      editedAt: DateTime.utc(1970),
      relation: row.relation,
      companions: row.companions,
      attendance: row.attendance,
      giftVia: row.giftVia,
      giftInKind: row.giftInKind.isEmpty ? null : row.giftInKind,
      note: row.note,
      importBatchId: context.batchId,
    );
    if (validateEventGuest(guest).isErr) {
      return const Err(EventImportProblem.invalid);
    }
    return Ok(guest);
  }

  Result<LedgerOperation, EventImportProblem> _cost(
    EventCostRow row,
    String id,
  ) {
    final pending = _Pending();
    final account = _account(row.account, pending);
    if (account == null) return const Err(EventImportProblem.unknownAccount);
    final currency = account.initialBalance.currency;
    final minor = importMinorOf(row.amount, currency);
    if (minor == null || minor <= 0) {
      return const Err(EventImportProblem.badAmount);
    }
    String? rate;
    if (currency != context.mainCurrency) {
      rate = normalizeRateInput(context.rates[currency] ?? '');
      if (rate == null) return const Err(EventImportProblem.missingRate);
    }
    if (row.category.isEmpty) {
      return const Err(EventImportProblem.missingCategory);
    }
    final categoryId = _category(row, pending);
    if (categoryId == null) {
      return const Err(EventImportProblem.unknownCategory);
    }
    if (pending.tooLong) return const Err(EventImportProblem.invalid);
    final occurredAt = DateTime(
      row.day.year,
      row.day.month,
      row.day.day,
      12,
    ).toUtc();
    final expense = Transaction.expense(
      id: id,
      amount: Money(minor, currency),
      occurredOn: row.day,
      occurredAt: occurredAt,
      account: AccountRef.owned(account.id),
      categoryId: categoryId,
      createdBy: '',
      createdAt: occurredAt,
      updatedBy: '',
      editedAt: occurredAt,
      note: costNoteOf(row.content, row.note),
      origin: TransactionOrigin.import,
      fxToMain: rate,
      eventId: context.event.id,
      importBatchId: context.batchId,
    );
    if (validateTransaction(expense).isErr) {
      return const Err(EventImportProblem.invalid);
    }
    _commit(pending);
    return Ok(LedgerOperation(TransactionChange.create(expense)));
  }

  /// The account for [name]: the one the member mapped it to, the household's
  /// of that name, or (for the owner) a new one kept in [pending]. `null`
  /// when there is none the member may use.
  Account? _account(String name, _Pending pending) {
    final key = importAccountKey(name);
    final mapped = _mapping.accounts[key];
    final existing = _accounts[key];
    if (existing != null && _usable.contains(existing.id)) return existing;
    if (existing != null) return null;
    _unmatchedAccounts.putIfAbsent(
      key,
      () => ImportNewName(key: key, name: name),
    );
    if (mapped != null) {
      final account = context.snapshot.account(mapped);
      if (account != null &&
          account.deletedAt == null &&
          _usable.contains(account.id)) {
        return account;
      }
    }
    final made = _newAccounts[key] ?? pending.accounts[key];
    if (made != null) return made;
    if (!context.canCreate) return null;
    final account = Account(
      id: newId(),
      name: name,
      type: AccountType.cash,
      initialBalance: Money(0, context.mainCurrency),
      visibility: const AccountVisibility.shared(),
    );
    if (name.length > accountNameMaxLength) pending.tooLong = true;
    pending.accounts[key] = account;
    return account;
  }

  /// The expense category of [row]: the subcategory when the household uses
  /// them and the row has one, otherwise the category. `null` when it has
  /// none the member may use.
  String? _category(EventCostRow row, _Pending pending) {
    final topKey = importCategoryKey(CategoryKind.expense, row.category);
    final top = _topCategory(row.category, topKey, pending);
    final subcategory = context.subcategoriesEnabled ? row.subcategory : '';
    if (subcategory.isEmpty || top == null) return top;
    final childKey = importCategoryKey(
      CategoryKind.expense,
      row.category,
      subcategory,
    );
    for (final child in _children) {
      if (child.parentId == top &&
          importNameKey(child.name) == importNameKey(subcategory)) {
        return child.id;
      }
    }
    _unmatchedCategories.putIfAbsent(
      childKey,
      () => ImportNewName(
        key: childKey,
        name: subcategory,
        parentName: row.category,
        categoryKind: CategoryKind.expense,
      ),
    );
    final mapped = _mappedCategory(childKey, child: true);
    if (mapped != null) return mapped;
    final made = _newCategories[childKey] ?? pending.categories[childKey];
    if (made != null) return made.id;
    if (!context.canCreate) return null;
    final child = Category(
      id: newId(),
      name: subcategory,
      kind: CategoryKind.expense,
      parentId: top,
    );
    if (subcategory.length > categoryNameMaxLength) pending.tooLong = true;
    pending.categories[childKey] = child;
    return child.id;
  }

  String? _topCategory(String name, String key, _Pending pending) {
    for (final top in _tops) {
      if (importNameKey(top.name) == importNameKey(name)) return top.id;
    }
    _unmatchedCategories.putIfAbsent(
      key,
      () => ImportNewName(
        key: key,
        name: name,
        categoryKind: CategoryKind.expense,
      ),
    );
    final mapped = _mappedCategory(key, child: false);
    if (mapped != null) return mapped;
    final made = _newCategories[key] ?? pending.categories[key];
    if (made != null) return made.id;
    if (!context.canCreate) return null;
    final top = Category(id: newId(), name: name, kind: CategoryKind.expense);
    if (name.length > categoryNameMaxLength) pending.tooLong = true;
    pending.categories[key] = top;
    return top.id;
  }

  String? _mappedCategory(String key, {required bool child}) {
    final mapped = _mapping.categories[key];
    if (mapped == null) return null;
    final category = context.snapshot.category(mapped);
    return category != null &&
            category.deletedAt == null &&
            category.kind == CategoryKind.expense &&
            (category.parentId != null) == child
        ? category.id
        : null;
  }

  void _commit(_Pending pending) {
    for (final MapEntry(:key, :value) in pending.accounts.entries) {
      _newAccounts[key] = value;
      _creates.add(LedgerOperation(AccountChange.create(value)));
    }
    for (final MapEntry(:key, :value) in pending.categories.entries) {
      _newCategories[key] = value;
      _creates.add(LedgerOperation(CategoryChange.create(value)));
    }
  }
}

/// What one row would create, until the row passes.
final class _Pending {
  /// Whether a name this row would create is too long.
  bool tooLong = false;
  final Map<String, Account> accounts = {};
  final Map<String, Category> categories = {};
}
