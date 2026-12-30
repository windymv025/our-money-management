// Reading a filled-in import template and planning its import (Story 9.1,
// FR-57, AD-15, AD-25): the file is read on the device, every row is checked,
// and the rows that pass become ledger operations with fixed IDs, so the
// same file imported again, or continued after a stop, creates nothing
// twice. Nothing here writes: `LedgerWriter` does, see `import_runner.dart`.

import 'dart:typed_data';

import 'package:meta/meta.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_group.dart';
import 'package:our_money/domain/accounts/account_layout.dart'
    show defaultGroupFor;
import 'package:our_money/domain/accounts/account_use_cases.dart'
    show accountNameMaxLength;
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/categories/category_resolution.dart'
    show adjustmentCategoryId;
import 'package:our_money/domain/categories/category_use_cases.dart'
    show categoryNameMaxLength;
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/import_export/import_template.dart';
import 'package:our_money/domain/import_export/import_undo.dart';
import 'package:our_money/domain/import_export/ledger_export.dart';
import 'package:our_money/domain/import_export/money_manager_backup_dump.dart';
import 'package:our_money/domain/import_export/xlsx_reader.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/money/cross_currency.dart';
import 'package:our_money/domain/money/currency_rates.dart';
import 'package:our_money/domain/money/fx.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/transactions/account_ref.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/domain/transactions/transfer_use_cases.dart';
import 'package:our_money/domain/transactions/trash.dart';

part 'money_manager_backup.dart';
part 'money_manager_import.dart';

/// Why a file is not an import template.
enum ImportFileProblem {
  /// Not a readable `.xlsx` file.
  unreadable,

  /// A workbook, but not the template: a column the import needs is
  /// missing.
  wrongFormat,

  /// A template of a newer version than the app knows.
  newerVersion,

  /// A Money Manager file whose main currency is not the household's.
  otherMainCurrency,
}

/// Why a row cannot be imported.
enum ImportRowProblem {
  /// The day is missing or not a day.
  badDate,

  /// The time is not a time.
  badTime,

  /// The kind is not Thu, Chi or Chuyển khoản.
  badKind,

  /// The amount is missing, not above zero, or not a number the currency
  /// can hold.
  badAmount,

  /// The currency is not a 3-letter code.
  badCurrency,

  /// The currency names a gold type (`label (unit)`) that neither the
  /// household nor the importer has (Story 16.1).
  unknownGoldType,

  /// The account is missing.
  missingAccount,

  /// A transfer has no destination account.
  missingToAccount,

  /// A transfer from an account to itself.
  sameAccount,

  /// An income or expense has no category.
  missingCategory,

  /// The row's currency is not the currency of its account.
  currencyMismatch,

  /// The account is in another currency than the main one and the row has
  /// no usable rate, and the household has none.
  missingRate,

  /// A transfer between two currencies has no received amount, or the
  /// rates cannot be worked out.
  badToAmount,

  /// The fee is not a number above zero.
  badFee,

  /// The note is too long, or there are too many tags.
  badNote,

  /// A new account or category would get a name that is too long.
  badName,

  /// The row, as a transaction, is not valid.
  invalid,
}

/// One row that cannot be imported: its row number in the sheet and why.
@immutable
final class ImportRowError {
  /// Creates the error.
  const new(this.row, this.problem);

  /// The 1-based row number in the sheet (row 1 is the headers).
  final int row;

  /// Why.
  final ImportRowProblem problem;

  @override
  bool operator ==(Object other) =>
      other is ImportRowError && other.row == row && other.problem == problem;

  @override
  int get hashCode => Object.hash(row, problem);

  @override
  String toString() => 'ImportRowError($row, ${problem.name})';
}

/// One data row of the template as typed, before it is matched with the
/// household's accounts and categories.
@immutable
final class TemplateRow {
  /// Creates a row.
  const new({
    required this.row,
    required this.day,
    required this.hour,
    required this.minute,
    required this.kind,
    required this.amount,
    required this.currency,
    required this.account,
    required this.toAccount,
    required this.fxRate,
    required this.toAmount,
    required this.fee,
    required this.category,
    required this.subcategory,
    required this.note,
    required this.tags,
    this.adjustment = false,
    this.rawKey,
    this.instantMs,
    this.feeCategory = '',
    this.feeSubcategory = '',
    this.categoryHidden = false,
    this.subcategoryHidden = false,
  });

  /// The 1-based row number in the sheet.
  final int row;

  /// The day.
  final CalendarDay day;

  /// The hour of the day on the device's clock.
  final int hour;

  /// The minute.
  final int minute;

  /// The kind.
  final TransactionKind kind;

  /// The amount as plain decimal text, `14000` or `12.5`, above zero.
  final String amount;

  /// The currency, upper case, or empty.
  final String currency;

  /// The account name, trimmed.
  final String account;

  /// The destination account name, trimmed; empty unless a transfer.
  final String toAccount;

  /// The rate as typed, or empty.
  final String fxRate;

  /// The received amount as plain decimal text, or empty.
  final String toAmount;

  /// The fee as plain decimal text, or empty.
  final String fee;

  /// The category name, trimmed; empty for a transfer.
  final String category;

  /// The subcategory name, trimmed.
  final String subcategory;

  /// The note.
  final String note;

  /// The tags.
  final List<String> tags;

  /// Whether an income or expense row is a balance adjustment (Money
  /// Manager's "Modified Bal."): it has no [category].
  final bool adjustment;

  /// The text of the file's own cells when the file has more columns than
  /// the row keeps (Money Manager): it stands for the row in [fingerprint],
  /// so what the owner chooses in the preview never changes an ID.
  final String? rawKey;

  /// The instant of the row in epoch milliseconds (UTC), when the file has
  /// it; the transaction then keeps it as `occurred_at` (Story 9.5).
  final int? instantMs;

  /// The category of the fee of a transfer, when the file names one.
  final String feeCategory;

  /// The subcategory of the fee of a transfer.
  final String feeSubcategory;

  /// Whether a category this row makes is made hidden (a category the file
  /// marks as deleted but a row still uses).
  final bool categoryHidden;

  /// Whether a subcategory this row makes is made hidden.
  final bool subcategoryHidden;

  /// The text that tells this row from every other row of the file, made of
  /// what is typed: the same typed row gives the same text in any run. It
  /// is the "row fingerprint" of the ID of the row (AD-7).
  String get fingerprint =>
      rawKey ??
      [
        day.iso,
        '$hour:$minute',
        kind.wireName,
        amount,
        currency,
        account.toLowerCase(),
        toAccount.toLowerCase(),
        fxRate,
        toAmount,
        fee,
        category.toLowerCase(),
        subcategory.toLowerCase(),
        note,
        tags.join('\u001e'),
      ].join('\u001f');

  // Amounts, names and notes: kept out of logs.
  @override
  String toString() => 'TemplateRow($row)';
}

/// What the file holds: the rows that read well and those that do not.
@immutable
final class ParsedTemplate {
  /// Creates the result.
  new({required List<TemplateRow> rows, required List<ImportRowError> errors})
    : rows = List.unmodifiable(rows),
      errors = List.unmodifiable(errors);

  /// The rows that read well, in file order.
  final List<TemplateRow> rows;

  /// The rows that do not, in file order.
  final List<ImportRowError> errors;

  @override
  String toString() => 'ParsedTemplate(${rows.length}, ${errors.length})';
}

/// Reads [bytes] as an import template, with the column and kind names of
/// every one of [labels] (the languages of the app). The columns are found
/// by name, so extra columns and any order are fine.
///
/// A file that is not a workbook, lacks a column the import needs
/// ([importRequiredColumns]) or has a newer template version is an
/// [ImportFileProblem]. A blank row is skipped; a row that cannot be read
/// is an [ImportRowError].
Result<ParsedTemplate, ImportFileProblem> parseTemplate(
  Uint8List bytes, {
  required List<ExportLabels> labels,
}) {
  final List<XlsxSheet> sheets;
  try {
    sheets = readXlsx(bytes);
  } on FormatException {
    return const Err(ImportFileProblem.unreadable);
  }
  final first = sheets.first;
  if (first.rows.isEmpty) return const Err(ImportFileProblem.wrongFormat);
  final columns = _columnIndexes(first.rows.first, labels);
  if (columns == null) return const Err(ImportFileProblem.wrongFormat);
  final version = _templateVersion(sheets.skip(1));
  if (version != null && version > importTemplateVersion) {
    return const Err(ImportFileProblem.newerVersion);
  }
  final kinds = _kindNames(labels);
  final rows = <TemplateRow>[];
  final errors = <ImportRowError>[];
  for (var index = 1; index < first.rows.length; index++) {
    final cells = first.rows[index];
    if (cells.every((cell) => cell.isBlank)) continue;
    final result = _parseRow(index + 1, cells, columns, kinds);
    switch (result) {
      case Ok(:final value):
        rows.add(value);
      case Err(:final error):
        errors.add(error);
    }
  }
  return Ok(ParsedTemplate(rows: rows, errors: errors));
}

/// The index of each column by its name in any of [labels], or `null` when
/// a required column is missing.
Map<ExportColumn, int>? _columnIndexes(
  List<XlsxCell> header,
  List<ExportLabels> labels,
) {
  final names = <String, ExportColumn>{};
  for (final language in labels) {
    for (final column in importTemplateColumns) {
      names[_norm(language.column(column))] = column;
    }
  }
  final found = <ExportColumn, int>{};
  for (final (index, cell) in header.indexed) {
    final column = names[_norm(cell.value)];
    if (column != null) found.putIfAbsent(column, () => index);
  }
  if (importRequiredColumns.any((column) => !found.containsKey(column))) {
    return null;
  }
  return found;
}

/// The template version on an info sheet: the number next to a name that
/// holds "version" or "phiên bản"; `null` when there is none.
int? _templateVersion(Iterable<XlsxSheet> sheets) {
  for (final sheet in sheets) {
    for (final row in sheet.rows) {
      if (row.length < 2) continue;
      final name = _norm(row[0].value);
      if (!name.contains('version') && !name.contains('phiên bản')) continue;
      if (row[1].kind == XlsxCellKind.number) {
        final plain = _plainDecimal(row[1].value.trim());
        if (plain != null) return int.tryParse(plain.split('.').first);
      }
    }
  }
  return null;
}

/// A currency cell naming a gold type: `label (chi|luong|gram)`.
final RegExp _goldText = RegExp(
  r'^.+\s*\((CHI|LUONG|GRAM)\)$',
  caseSensitive: false,
);

Map<String, TransactionKind> _kindNames(List<ExportLabels> labels) => {
  for (final kind in TransactionKind.values) kind.wireName: kind,
  for (final language in labels) ...{
    _norm(language.income): TransactionKind.income,
    _norm(language.expense): TransactionKind.expense,
    _norm(language.transfer): TransactionKind.transfer,
  },
  'thu': TransactionKind.income,
  'chi': TransactionKind.expense,
  'chuyển khoản': TransactionKind.transfer,
};

String _norm(String text) => text.trim().toLowerCase();

Result<TemplateRow, ImportRowError> _parseRow(
  int row,
  List<XlsxCell> cells,
  Map<ExportColumn, int> columns,
  Map<String, TransactionKind> kinds,
) {
  XlsxCell cell(ExportColumn column) {
    final index = columns[column];
    if (index == null || index >= cells.length) return XlsxCell.empty;
    return cells[index];
  }

  Result<TemplateRow, ImportRowError> fail(ImportRowProblem problem) =>
      Err(ImportRowError(row, problem));

  final when = _readDay(cell(ExportColumn.date));
  if (when == null) return fail(ImportRowProblem.badDate);
  var minutes = when.minutes;
  final timeCell = cell(ExportColumn.time);
  if (!timeCell.isBlank) {
    final time = _readTime(timeCell);
    if (time == null) return fail(ImportRowProblem.badTime);
    minutes = time;
  }
  final kind = kinds[_norm(cell(ExportColumn.kind).value)];
  if (kind == null) return fail(ImportRowProblem.badKind);
  final amount = _readDecimal(cell(ExportColumn.amount));
  if (amount == null || !_isAboveZero(amount)) {
    return fail(ImportRowProblem.badAmount);
  }
  final currency = cell(ExportColumn.currency).value.trim().toUpperCase();
  if (currency.isNotEmpty &&
      !RegExp(r'^[A-Z]{3}$').hasMatch(currency) &&
      !_goldText.hasMatch(currency)) {
    return fail(ImportRowProblem.badCurrency);
  }
  final account = cell(ExportColumn.account).value.trim();
  if (account.isEmpty) return fail(ImportRowProblem.missingAccount);
  final isTransfer = kind == TransactionKind.transfer;
  final toAccount = isTransfer ? cell(ExportColumn.toAccount).value.trim() : '';
  if (isTransfer && toAccount.isEmpty) {
    return fail(ImportRowProblem.missingToAccount);
  }
  final category = isTransfer ? '' : cell(ExportColumn.category).value.trim();
  if (!isTransfer && category.isEmpty) {
    return fail(ImportRowProblem.missingCategory);
  }
  final toAmountCell = cell(ExportColumn.toAmount);
  final toAmount = isTransfer && !toAmountCell.isBlank
      ? _readDecimal(toAmountCell)
      : '';
  if (toAmount == null || (toAmount.isNotEmpty && !_isAboveZero(toAmount))) {
    return fail(ImportRowProblem.badToAmount);
  }
  final feeCell = cell(ExportColumn.fee);
  final fee = isTransfer && !feeCell.isBlank ? _readDecimal(feeCell) : '';
  if (fee == null || (fee.isNotEmpty && !_isAboveZero(fee))) {
    return fail(ImportRowProblem.badFee);
  }
  final note = cell(ExportColumn.note).value.trim();
  final tags = [
    for (final tag in cell(ExportColumn.tags).value.split(RegExp('[,;]')))
      if (tag.trim().isNotEmpty) tag.trim(),
  ];
  if (note.length > maxNoteLength || tags.length > maxTagCount) {
    return fail(ImportRowProblem.badNote);
  }
  final rate = cell(ExportColumn.fxRate);
  if (!rate.isBlank && normalizeRateInput(_plainNumber(rate.value)) == null) {
    return fail(ImportRowProblem.missingRate);
  }
  return Ok(
    TemplateRow(
      row: row,
      day: when.day,
      hour: minutes ~/ 60,
      minute: minutes % 60,
      kind: kind,
      amount: amount,
      currency: currency,
      account: account,
      toAccount: toAccount,
      fxRate: rate.isBlank ? '' : _plainNumber(rate.value),
      toAmount: toAmount,
      fee: fee,
      category: category,
      subcategory: isTransfer
          ? ''
          : cell(ExportColumn.subcategory).value.trim(),
      note: note,
      tags: tags,
    ),
  );
}

bool _isAboveZero(String decimal) => RegExp('[1-9]').hasMatch(decimal);

/// A day, and the minutes since midnight when the cell also holds a time.
typedef _When = ({CalendarDay day, int minutes});

/// A spreadsheet serial (days, with the time as a day fraction) as whole
/// days and the minutes of the fraction, rounded half up; `null` when it is
/// not a plain non-negative number. Works on the stored text, never a `double`.
({int days, int minutes})? _serialParts(String text) {
  final plain = _plainDecimal(text.trim());
  if (plain == null) return null;
  final parts = plain.split('.');
  final days = int.tryParse(parts.first);
  if (days == null) return null;
  final digits = parts.length > 1 ? parts[1] : '';
  if (digits.isEmpty) return (days: days, minutes: 0);
  final kept = digits.length > 12 ? digits.substring(0, 12) : digits;
  final scale = int.parse('1${'0' * kept.length}');
  final minutes = (int.parse(kept) * 1440 * 2 + scale) ~/ (2 * scale);
  return (days: days, minutes: minutes);
}

final DateTime _serialEpoch = DateTime.utc(1899, 12, 30);

_When? _readDay(XlsxCell cell) {
  if (cell.isBlank) return null;
  if (cell.kind == XlsxCellKind.number) {
    final serial = _serialParts(cell.value);
    if (serial == null) return null;
    // A date-styled cell is any day; a plain number must fall in the years
    // 2000 to 2100, so an amount typed in this column is not read as a day.
    final (lowest, highest) = cell.isDate ? (1, 2958465) : (36526, 73415);
    final days = serial.days;
    if (days < lowest || days > highest) return null;
    if (days == highest && serial.minutes > 0) return null;
    final minutes = serial.minutes;
    // 23:59:30 and later round to the next midnight: stay on the day.
    final moment = _serialEpoch.add(Duration(days: days));
    return (
      day: CalendarDay(moment.year, moment.month, moment.day),
      minutes: minutes >= 1440 ? 1439 : minutes,
    );
  }
  final text = cell.value.trim();
  final match = RegExp(
    r'^(\d{1,4})[/\-.](\d{1,2})[/\-.](\d{1,4})(?:[ T]+(\d{1,2}):(\d{2})(?::\d{2})?)?$',
  ).firstMatch(text);
  if (match == null) return null;
  final first = int.parse(match.group(1)!);
  final second = int.parse(match.group(2)!);
  final third = int.parse(match.group(3)!);
  // `yyyy-MM-dd` when the first part has 4 digits, else `dd/MM/yyyy`.
  final yearFirst = match.group(1)!.length == 4;
  final year = yearFirst ? first : third;
  final day = yearFirst ? third : first;
  final probe = CalendarDay.tryParse(
    '${year.toString().padLeft(4, '0')}-'
    '${second.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}',
  );
  if (probe == null || (!yearFirst && match.group(3)!.length != 4)) {
    return null;
  }
  final hour = int.tryParse(match.group(4) ?? '0') ?? 0;
  final minute = int.tryParse(match.group(5) ?? '0') ?? 0;
  if (hour > 23 || minute > 59) return null;
  return (day: probe, minutes: hour * 60 + minute);
}

/// The minutes since midnight of a time cell: `HH:mm` text or a day
/// fraction.
int? _readTime(XlsxCell cell) {
  if (cell.kind == XlsxCellKind.number) {
    final serial = _serialParts(cell.value);
    if (serial == null) return null;
    final minutes = serial.minutes;
    return minutes >= 1440 ? 1439 : minutes;
  }
  final match = RegExp(r'^(\d{1,2}):(\d{2})(?::\d{2})?$')
      .firstMatch(cell.value.trim());
  if (match == null) return null;
  final hour = int.parse(match.group(1)!);
  final minute = int.parse(match.group(2)!);
  if (hour > 23 || minute > 59) return null;
  return hour * 60 + minute;
}

/// The number in [cell] as plain decimal text with no exponent, sign or
/// separators (`14000`, `12.5`), or `null` when it is not one. A text cell
/// may use `,` as the decimal mark when it has no `.`.
String? _readDecimal(XlsxCell cell) {
  if (cell.isBlank) return null;
  final text = cell.value.trim().replaceAll(RegExp(r'[\s ]'), '');
  if (cell.kind != XlsxCellKind.text) return _plainDecimal(text);
  // Typed text: groups of three digits are thousands (`1.500.000,5` or
  // `1,500,000.5`), and a single `,` is the decimal mark. No currency has
  // three decimals, so `14.000` is fourteen thousand, never fourteen. A
  // leading zero is no group: `0.500` is a half.
  if (RegExp(r'^[1-9]\d{0,2}(?:\.\d{3})+(?:,\d+)?$').hasMatch(text)) {
    return _plainDecimal(text.replaceAll('.', '').replaceAll(',', '.'));
  }
  if (RegExp(r'^[1-9]\d{0,2}(?:,\d{3})+(?:\.\d+)?$').hasMatch(text)) {
    return _plainDecimal(text.replaceAll(',', ''));
  }
  return _plainDecimal(text.contains('.') ? text : text.replaceAll(',', '.'));
}

/// [text] of a number cell as plain decimal text, or [text] itself when it
/// is not a number (a rate cell is checked later).
String _plainNumber(String text) => _plainDecimal(text) ?? text.trim();

final RegExp _decimalFormat = RegExp(r'^(\d+)(?:\.(\d*))?(?:[eE]([+-]?\d+))?$');

String? _plainDecimal(String text) {
  final match = _decimalFormat.firstMatch(text);
  if (match == null) return null;
  var whole = match.group(1)!;
  var fraction = match.group(2) ?? '';
  final exponent = int.tryParse(match.group(3) ?? '0') ?? 0;
  if (exponent.abs() > 30) return null;
  if (exponent > 0) {
    final moved = fraction.length >= exponent
        ? fraction.substring(0, exponent)
        : fraction.padRight(exponent, '0');
    whole = '$whole$moved';
    fraction = fraction.length > exponent ? fraction.substring(exponent) : '';
  } else if (exponent < 0) {
    final padded = whole.padLeft(-exponent + 1, '0');
    fraction = '${padded.substring(padded.length + exponent)}$fraction';
    whole = padded.substring(0, padded.length + exponent);
  }
  whole = whole.replaceFirst(RegExp('^0+(?=.)'), '');
  fraction = fraction.replaceFirst(RegExp(r'0+$'), '');
  return fraction.isEmpty ? whole : '$whole.$fraction';
}

/// [decimal] (from [_plainDecimal]) in the minor unit of [currency], or
/// `null` when it has more decimals than the currency or is too large.
int? _minorOf(String decimal, String currency) {
  final digits = minorDigitsOf(currency);
  final parts = decimal.split('.');
  final fraction = parts.length == 2 ? parts[1] : '';
  if (fraction.length > digits) return null;
  final minor = BigInt.tryParse('${parts[0]}${fraction.padRight(digits, '0')}');
  if (minor == null || minor > BigInt.from(maxMinorAmount)) return null;
  return minor.toInt();
}

/// What the owner decided for names the household does not have yet: a
/// name mapped to an existing item. Every other new name is created.
@immutable
final class ImportMapping {
  /// Creates a mapping.
  const new({this.accounts = const {}, this.categories = const {}});

  /// No mapping: every new name is created.
  static const ImportMapping none = ImportMapping();

  /// Account IDs by [importAccountKey].
  final Map<String, String> accounts;

  /// Category IDs by [importCategoryKey].
  final Map<String, String> categories;

  /// This mapping with [accountKey] mapped to [accountId], or created when
  /// `null`.
  ImportMapping withAccount(String accountKey, String? accountId) =>
      ImportMapping(
        accounts: _with(accounts, accountKey, accountId),
        categories: categories,
      );

  /// This mapping with [categoryKey] mapped to [categoryId], or created
  /// when `null`.
  ImportMapping withCategory(String categoryKey, String? categoryId) =>
      ImportMapping(
        accounts: accounts,
        categories: _with(categories, categoryKey, categoryId),
      );

  static Map<String, String> _with(
    Map<String, String> map,
    String key,
    String? value,
  ) => {
    for (final entry in map.entries)
      if (entry.key != key) entry.key: entry.value,
    key: ?value,
  };
}

/// The key of an account name in [ImportMapping.accounts].
String importAccountKey(String name) => _norm(name);

/// The key of a category in [ImportMapping.categories]: its kind, its top
/// category name and its subcategory name (empty for a top category).
String importCategoryKey(
  CategoryKind kind,
  String category, [
  String subcategory = '',
]) => '${kind.wireName}\u001f${_norm(category)}\u001f${_norm(subcategory)}';

/// The number in [cell] as plain decimal text (`14000`, `12.5`), or `null`
/// when it is not one: the reading of the amount columns, for the other
/// imports of the same kind of file (Story 15.6).
String? readImportDecimal(XlsxCell cell) => _readDecimal(cell);

/// The day in [cell] (a date cell, or text as `yyyy-MM-dd` or `dd/MM/yyyy`),
/// or `null` when it is not one.
CalendarDay? readImportDay(XlsxCell cell) => _readDay(cell)?.day;

/// [decimal] (from [readImportDecimal]) in the minor unit of [currency], or
/// `null` when it has more decimals than the currency or is too large.
int? importMinorOf(String decimal, String currency) =>
    _minorOf(decimal, currency);

/// [text] as the import compares names: trimmed and lower case.
String importNameKey(String text) => _norm(text);

/// How a new account is made when the file does not say (Money Manager).
@immutable
final class ImportAccountSetup {
  /// Creates the setup.
  const new({
    required this.type,
    required this.currency,
    required this.includeInTotal,
    required this.openingMinor,
    this.fxToMain,
    this.groupId,
    this.ungrouped = false,
  });

  /// The account type.
  final AccountType type;

  /// The currency of the account.
  final String currency;

  /// Whether the balance counts in the total assets.
  final bool includeInTotal;

  /// The balance before the imported rows, in the minor unit of [currency].
  final int openingMinor;

  /// For an account in another currency than the main one: the rate when it
  /// was made.
  final String? fxToMain;

  /// The account group, or `null` for the default group of [type].
  final String? groupId;

  /// Whether the owner wants the account in no group.
  final bool ungrouped;

  @override
  String toString() => 'ImportAccountSetup(${type.name})';
}

/// An account or category name of the file that the household does not
/// have, and the choice it has now.
@immutable
final class ImportNewName {
  /// Creates the entry.
  const new({
    required this.key,
    required this.name,
    this.parentName,
    this.categoryKind,
  });

  /// The key in [ImportMapping].
  final String key;

  /// The name as typed in the file.
  final String name;

  /// For a subcategory, the name of its category.
  final String? parentName;

  /// For a category, whether it is an income or an expense one; `null` for
  /// an account.
  final CategoryKind? categoryKind;

  @override
  bool operator ==(Object other) =>
      other is ImportNewName &&
      other.key == key &&
      other.name == name &&
      other.parentName == parentName &&
      other.categoryKind == categoryKind;

  @override
  int get hashCode => Object.hash(key, name, parentName, categoryKind);

  @override
  String toString() => 'ImportNewName';
}

/// What the household and the importer know when a file is planned.
@immutable
final class ImportContext {
  /// Creates the context.
  const new({
    required this.householdId,
    required this.snapshot,
    required this.mainCurrency,
    required this.batchId,
    required this.feeCategoryName,
    this.adjustmentCategoryName = 'Balance adjustment',
    this.accountSetups = const {},
    this.groupNames = const {},
    this.rates = const {},
    this.goldTypes = const [],
    this.privateGoldTypes = const [],
    this.subcategoriesEnabled = true,
    this.mapping = ImportMapping.none,
    this.source = importTemplateSource,
    this.now,
  });

  /// The household the rows go to.
  final String householdId;

  /// The accounts, categories and transactions the importer can see. An
  /// account it cannot see is never matched.
  final LedgerSnapshot snapshot;

  /// The household's main currency.
  final String mainCurrency;

  /// The household's current rates by currency (`fx_to_main`).
  final Map<String, String> rates;

  /// The Household gold types, which a `label (unit)` currency matches
  /// first (Story 16.1).
  final List<GoldType> goldTypes;

  /// The importer's own private gold types, matched after [goldTypes].
  final List<GoldType> privateGoldTypes;

  /// Whether the household uses subcategories; when not, the subcategory
  /// column is ignored.
  final bool subcategoriesEnabled;

  /// The `import_batch_id` of every transaction this import makes.
  final String batchId;

  /// The name of the expense category made for transfer fees when the
  /// household has none for them ("Phí").
  final String feeCategoryName;

  /// The name of the hidden category of balance adjustments, when the
  /// household has none yet.
  final String adjustmentCategoryName;

  /// How the new accounts are made, by [importAccountKey]; an account with
  /// no entry is a cash account in the main currency with no balance.
  final Map<String, ImportAccountSetup> accountSetups;

  /// The names of the default groups by account type. A new account goes to
  /// the default group of its type, which is made with this name when the
  /// household has none; with no name here it stays without a group.
  final Map<AccountType, String> groupNames;

  /// The owner's choices for names the household does not have.
  final ImportMapping mapping;

  /// The import source in the ID of a row.
  final String source;

  /// The current time. With it, a row whose earlier import was undone
  /// (Story 9.4) and whose tombstone may still be restored comes back; with
  /// none, such a row counts as a duplicate.
  final DateTime? now;
}

/// The plan of an import: what the preview shows and what the import
/// writes.
@immutable
final class ImportPlan {
  /// Creates the plan.
  new({
    required List<LedgerOperation> operations,
    required this.rowCount,
    required this.duplicateCount,
    required List<ImportRowError> errors,
    required List<ImportNewName> newAccounts,
    required List<ImportNewName> newCategories,
  }) : operations = List.unmodifiable(operations),
       errors = List.unmodifiable(errors),
       newAccounts = List.unmodifiable(newAccounts),
       newCategories = List.unmodifiable(newCategories);

  /// The operations to write, in order: the new accounts and categories
  /// first, then the transactions in file order.
  final List<LedgerOperation> operations;

  /// How many rows will be written as transactions (a transfer with a fee
  /// is one row).
  final int rowCount;

  /// How many rows are skipped because the household has them already.
  final int duplicateCount;

  /// The rows that cannot be imported.
  final List<ImportRowError> errors;

  /// The account names the household does not have, in file order.
  final List<ImportNewName> newAccounts;

  /// The categories the household does not have, in file order.
  final List<ImportNewName> newCategories;

  /// Whether there is something to write.
  bool get hasRows => rowCount > 0;

  @override
  String toString() =>
      'ImportPlan($rowCount rows, $duplicateCount duplicates, '
      '${errors.length} errors)';
}

/// Plans the import of [parsed] in [context]: matches each row's names with
/// the household's live accounts and categories (by name, without regard to
/// case), proposes to create the ones it does not have (or the owner's
/// [ImportMapping]), gives every row its fixed ID (`importRowId`), skips the
/// rows whose ID the household has, and turns the others into
/// transactions. Rows that cannot become a valid transaction are errors.
ImportPlan planTemplateImport(ParsedTemplate parsed, ImportContext context) =>
    _Planner(context).plan(parsed);

final class _Planner {
  new(this.context) {
    for (final account in context.snapshot.accounts) {
      if (account.deletedAt != null) continue;
      _accounts.putIfAbsent(_norm(account.name), () => account);
    }
    for (final category in context.snapshot.categories) {
      if (category.deletedAt != null) continue;
      (category.parentId == null ? _tops : _children).add(category);
    }
  }

  final ImportContext context;
  final Map<String, Account> _accounts = {};
  final List<Category> _tops = [];
  final List<Category> _children = [];

  final Map<String, Account> _newAccounts = {};
  final Map<AccountType, AccountGroup> _newGroups = {};
  final List<ImportNewName> _newAccountNames = [];
  final Map<String, Category> _newCategories = {};
  final List<ImportNewName> _newCategoryNames = [];
  final List<LedgerOperation> _creates = [];
  final Set<String> _restored = {};
  late final Set<String> _undone = undoneBatchesOf(context.snapshot);
  String? _feeCategoryId;

  /// Whether [stored], a row of this import found in the ledger, is deleted
  /// by an undo (Story 9.4) and may still be restored.
  bool _comesBack(Transaction stored) {
    final now = context.now;
    final batchId = stored.importBatchId;
    return now != null &&
        batchId != null &&
        _undone.contains(batchId) &&
        canRestore(stored, now);
  }

  /// The two writes that bring the undone row [stored] back as [made]: a
  /// restore (a deleted document takes nothing else, AD-12), then an update
  /// to what this import makes of the row, with its new batch ID. `null`
  /// when the fee of [made] has no tombstone to bring back.
  ({LedgerOperation restore, LedgerOperation update})? _restoreOf(
    Transaction stored,
    LedgerOperation made,
  ) {
    final primary = made.primary;
    if (primary is! TransactionChange) return null;
    final storedFees = <Transaction>[];
    final madeFees = <Transaction>[];
    for (final companion in made.companions) {
      if (companion is! TransactionChange) return null;
      final fee = context.snapshot.transaction(companion.after.id);
      if (fee == null || fee.deletedAt == null) return null;
      storedFees.add(fee);
      madeFees.add(companion.after);
    }
    Transaction alive(Transaction transaction) =>
        transaction.copyWith(deletedAt: null);
    return (
      restore: LedgerOperation(
        TransactionChange.restore(stored),
        companions: [
          for (final fee in storedFees) TransactionChange.restore(fee),
        ],
      ),
      update: LedgerOperation(
        TransactionChange.update(before: alive(stored), after: primary.after),
        companions: [
          for (var i = 0; i < madeFees.length; i++)
            TransactionChange.update(
              before: alive(storedFees[i]),
              after: madeFees[i],
            ),
        ],
      ),
    );
  }

  ImportPlan plan(ParsedTemplate parsed) {
    final errors = [...parsed.errors];
    final transactions = <LedgerOperation>[];
    final updates = <LedgerOperation>[];
    final seen = <String, int>{};
    var duplicates = 0;
    for (final row in parsed.rows) {
      final fingerprint = row.fingerprint;
      final occurrence = seen.update(
        fingerprint,
        (count) => count + 1,
        ifAbsent: () => 0,
      );
      final id = importRowId(
        context.householdId,
        context.source,
        '$fingerprint\u001f$occurrence',
      );
      final stored = context.snapshot.transaction(id);
      if (stored != null && !_comesBack(stored)) {
        duplicates++;
        continue;
      }
      final result = _build(row, id);
      switch (result) {
        case Ok(:final value) when stored != null:
          final pair = _restoreOf(stored, value);
          if (pair == null) {
            duplicates++;
          } else {
            transactions.add(pair.restore);
            updates.add(pair.update);
          }
        case Ok(:final value):
          transactions.add(value);
        case Err(:final error):
          errors.add(ImportRowError(row.row, error));
      }
    }
    errors.sort((a, b) => a.row.compareTo(b.row));
    return ImportPlan(
      operations: [..._creates, ...transactions, ...updates],
      rowCount: transactions.length,
      duplicateCount: duplicates,
      errors: errors,
      newAccounts: _newAccountNames,
      newCategories: _newCategoryNames,
    );
  }

  Result<LedgerOperation, ImportRowProblem> _build(TemplateRow row, String id) {
    // Everything a row creates waits here until the row passes.
    final pending = _Pending();
    var rowCurrency = row.currency;
    if (_goldText.hasMatch(rowCurrency)) {
      final type = goldTypeFromText(
        rowCurrency,
        context.goldTypes,
        context.privateGoldTypes,
      );
      if (type == null) return const Err(ImportRowProblem.unknownGoldType);
      rowCurrency = type.code;
    }
    final first = _account(row.account, rowCurrency, pending);
    final currency = first.initialBalance.currency;
    if (rowCurrency.isNotEmpty && rowCurrency != currency) {
      return const Err(ImportRowProblem.currencyMismatch);
    }
    final minor = _minorOf(row.amount, currency);
    if (minor == null) return const Err(ImportRowProblem.badAmount);
    final amount = Money(minor, currency);
    final rate = _rateOf(currency, row.fxRate);
    if (currency != context.mainCurrency && rate == null) {
      // A transfer into the main currency works its own rates out.
      if (row.kind != TransactionKind.transfer) {
        return const Err(ImportRowProblem.missingRate);
      }
    }
    final instant = row.instantMs;
    final occurredAt = instant != null
        ? DateTime.fromMillisecondsSinceEpoch(instant, isUtc: true)
        : DateTime(
            row.day.year,
            row.day.month,
            row.day.day,
            row.hour,
            row.minute,
          ).toUtc();
    LedgerOperation operation;
    switch (row.kind) {
      case TransactionKind.transfer:
        final result = _transfer(row, id, first, amount, occurredAt, pending);
        switch (result) {
          case Err(:final error):
            return Err(error);
          case Ok(:final value):
            operation = value;
        }
      case TransactionKind.income || TransactionKind.expense:
        final category = row.adjustment
            ? _adjustmentCategory(row.kind, pending)
            : _category(row, pending);
        final origin = row.adjustment
            ? TransactionOrigin.adjustment
            : TransactionOrigin.import;
        final transaction = row.kind == TransactionKind.income
            ? Transaction.income(
                id: id,
                amount: amount,
                occurredOn: row.day,
                occurredAt: occurredAt,
                account: AccountRef.owned(first.id),
                categoryId: category,
                createdBy: '',
                createdAt: occurredAt,
                updatedBy: '',
                editedAt: occurredAt,
                note: row.note,
                tags: row.tags,
                origin: origin,
                fxToMain: currency == context.mainCurrency ? null : rate,
                importBatchId: context.batchId,
              )
            : Transaction.expense(
                id: id,
                amount: amount,
                occurredOn: row.day,
                occurredAt: occurredAt,
                account: AccountRef.owned(first.id),
                categoryId: category,
                createdBy: '',
                createdAt: occurredAt,
                updatedBy: '',
                editedAt: occurredAt,
                note: row.note,
                tags: row.tags,
                origin: origin,
                fxToMain: currency == context.mainCurrency ? null : rate,
                importBatchId: context.batchId,
              );
        if (validateTransaction(transaction) case Err()) {
          return const Err(ImportRowProblem.invalid);
        }
        operation = LedgerOperation(TransactionChange.create(transaction));
    }
    if (pending.badName) return const Err(ImportRowProblem.badName);
    _commit(pending);
    return Ok(operation);
  }

  Result<LedgerOperation, ImportRowProblem> _transfer(
    TemplateRow row,
    String id,
    Account from,
    Money amount,
    DateTime occurredAt,
    _Pending pending,
  ) {
    final to = _account(row.toAccount, '', pending);
    if (to.id == from.id) return const Err(ImportRowProblem.sameAccount);
    final toCurrency = to.initialBalance.currency;
    Money? toAmount;
    String? fxToMain;
    String? toFxToMain;
    if (toCurrency != amount.currency) {
      final minor = row.toAmount.isEmpty
          ? null
          : _minorOf(row.toAmount, toCurrency);
      if (minor == null) return const Err(ImportRowProblem.badToAmount);
      toAmount = Money(minor, toCurrency);
      final rates = transferRatesOf(
        amount: amount,
        toAmount: toAmount,
        main: context.mainCurrency,
        rates: context.rates,
        keepFxToMain: _rateOf(amount.currency, row.fxRate),
      );
      if (rates == null) return const Err(ImportRowProblem.badToAmount);
      fxToMain = rates.fxToMain;
      toFxToMain = rates.toFxToMain;
    } else if (amount.currency != context.mainCurrency) {
      fxToMain = _rateOf(amount.currency, row.fxRate);
      if (fxToMain == null) return const Err(ImportRowProblem.missingRate);
    }
    final transfer = Transaction.transfer(
      id: id,
      amount: amount,
      occurredOn: row.day,
      occurredAt: occurredAt,
      from: AccountRef.owned(from.id),
      to: AccountRef.owned(to.id),
      createdBy: '',
      createdAt: occurredAt,
      updatedBy: '',
      editedAt: occurredAt,
      note: row.note,
      tags: row.tags,
      origin: TransactionOrigin.import,
      fxToMain: fxToMain,
      toAmount: toAmount,
      toFxToMain: toFxToMain,
      importBatchId: context.batchId,
    );
    if (validateTransaction(transfer) case Err()) {
      return const Err(ImportRowProblem.invalid);
    }
    if (row.fee.isEmpty) {
      return Ok(LedgerOperation(TransactionChange.create(transfer)));
    }
    final feeMinor = _minorOf(row.fee, amount.currency);
    if (feeMinor == null) return const Err(ImportRowProblem.badFee);
    final feeCategory = row.feeCategory.isEmpty
        ? _feeCategory(pending)
        : _category(
            TemplateRow(
              row: row.row,
              day: row.day,
              hour: row.hour,
              minute: row.minute,
              kind: TransactionKind.expense,
              amount: row.fee,
              currency: row.currency,
              account: row.account,
              toAccount: '',
              fxRate: '',
              toAmount: '',
              fee: '',
              category: row.feeCategory,
              subcategory: row.feeSubcategory,
              note: '',
              tags: const [],
            ),
            pending,
          );
    final fee = Transaction.expense(
      id: transferFeeId(id),
      amount: Money(feeMinor, amount.currency),
      occurredOn: row.day,
      occurredAt: occurredAt,
      account: AccountRef.owned(from.id),
      categoryId: feeCategory,
      createdBy: '',
      createdAt: occurredAt,
      updatedBy: '',
      editedAt: occurredAt,
      origin: TransactionOrigin.fee,
      fxToMain: fxToMain,
      feeOf: id,
      importBatchId: context.batchId,
    );
    if (validateTransaction(fee) case Err()) {
      return const Err(ImportRowProblem.badFee);
    }
    return Ok(
      LedgerOperation(
        TransactionChange.create(transfer),
        companions: [TransactionChange.create(fee)],
      ),
    );
  }

  /// The rate to store for an amount in [currency]: the typed [rate], or
  /// the household's current one; `null` when there is none.
  String? _rateOf(String currency, String rate) {
    if (currency == context.mainCurrency) return null;
    final type = lookupGoldType(
      currency,
      context.goldTypes,
      context.privateGoldTypes,
    );
    return normalizeRateInput(rate) ??
        normalizeRateInput(type?.fxToMain ?? context.rates[currency] ?? '');
  }

  /// The account for [name]: an existing one, the one the owner mapped it
  /// to, or a new one (kept in [pending]) in [currency] (the main currency
  /// when empty).
  Account _account(String name, String currency, _Pending pending) {
    final key = importAccountKey(name);
    final mapped = context.mapping.accounts[key];
    if (mapped != null) {
      final account = context.snapshot.account(mapped);
      if (account != null && account.deletedAt == null) return account;
    }
    final existing =
        _accounts[key] ?? _newAccounts[key] ?? pending.accounts[key];
    if (existing != null) return existing;
    final setup = context.accountSetups[key];
    final account = Account(
      id: newId(),
      name: name,
      type: setup?.type ?? AccountType.cash,
      initialBalance: Money(
        setup?.openingMinor ?? 0,
        currency.isEmpty ? setup?.currency ?? context.mainCurrency : currency,
      ),
      visibility: const AccountVisibility.shared(),
      includeInTotal: setup?.includeInTotal ?? true,
      initialFxToMain: setup?.fxToMain,
      groupId: setup?.groupId,
    );
    pending.ungrouped[key] = setup?.ungrouped ?? false;
    if (name.length > accountNameMaxLength) pending.badName = true;
    pending.accounts[key] = account;
    pending.accountNames[key] = ImportNewName(key: key, name: name);
    return account;
  }

  /// The category of an income or expense [row]; new ones wait in
  /// [pending].
  String _category(TemplateRow row, _Pending pending) {
    final kind = row.kind == TransactionKind.income
        ? CategoryKind.income
        : CategoryKind.expense;
    final subcategory = context.subcategoriesEnabled ? row.subcategory : '';
    final topKey = importCategoryKey(kind, row.category);
    final top = _topCategory(
      kind,
      row.category,
      topKey,
      pending,
      hidden: row.categoryHidden,
    );
    if (subcategory.isEmpty) return top;
    final childKey = importCategoryKey(kind, row.category, subcategory);
    final mapped = _mappedCategory(childKey, kind);
    if (mapped != null) return mapped;
    for (final child in _children) {
      if (child.kind == kind &&
          child.parentId == top &&
          _norm(child.name) == _norm(subcategory)) {
        return child.id;
      }
    }
    final made = _newCategories[childKey] ?? pending.categories[childKey];
    if (made != null) return made.id;
    final child = Category(
      id: newId(),
      name: subcategory,
      kind: kind,
      parentId: top,
      hidden: row.subcategoryHidden,
    );
    if (subcategory.length > categoryNameMaxLength) pending.badName = true;
    pending.categories[childKey] = child;
    pending.categoryNames[childKey] = ImportNewName(
      key: childKey,
      name: subcategory,
      parentName: row.category,
      categoryKind: kind,
    );
    return child.id;
  }

  String _topCategory(
    CategoryKind kind,
    String name,
    String key,
    _Pending pending, {
    bool hidden = false,
  }) {
    final mapped = _mappedCategory(key, kind);
    if (mapped != null) return mapped;
    for (final top in _tops) {
      if (top.kind == kind && _norm(top.name) == _norm(name)) return top.id;
    }
    final made = _newCategories[key] ?? pending.categories[key];
    if (made != null) return made.id;
    final top = Category(id: newId(), name: name, kind: kind, hidden: hidden);
    if (name.length > categoryNameMaxLength) pending.badName = true;
    pending.categories[key] = top;
    pending.categoryNames[key] = ImportNewName(
      key: key,
      name: name,
      categoryKind: kind,
    );
    return top.id;
  }

  String? _mappedCategory(String key, CategoryKind kind) {
    final mapped = context.mapping.categories[key];
    if (mapped == null) return null;
    final category = context.snapshot.category(mapped);
    return category != null &&
            category.deletedAt == null &&
            category.kind == kind
        ? category.id
        : null;
  }

  /// The hidden category of balance adjustments of [kind]: the household's,
  /// restored when deleted, or one made once for this import.
  String _adjustmentCategory(TransactionKind kind, _Pending pending) {
    final categoryKind = kind == TransactionKind.income
        ? CategoryKind.income
        : CategoryKind.expense;
    final id = adjustmentCategoryId(context.householdId, categoryKind);
    final key = 'adjustment:${categoryKind.wireName}';
    final stored = context.snapshot.category(id);
    if (stored != null) {
      if (stored.deletedAt != null && !_restored.contains(id)) {
        pending.restores.add(stored);
      }
      return id;
    }
    if (_newCategories.containsKey(key) ||
        pending.categories.containsKey(key)) {
      return id;
    }
    pending.categories[key] = Category(
      id: id,
      name: context.adjustmentCategoryName,
      kind: categoryKind,
      hidden: true,
    );
    return id;
  }

  /// The expense category of transfer fees: the household's "Phí", or one
  /// made once for this import.
  String _feeCategory(_Pending pending) {
    final known =
        _feeCategoryId ??
        defaultFeeCategoryId(
          context.snapshot,
          subcategoriesEnabled: context.subcategoriesEnabled,
        );
    if (known != null) return _feeCategoryId = known;
    const key = 'fee-category';
    final mapped = _mappedCategory(key, CategoryKind.expense);
    if (mapped != null) return mapped;
    final made = _newCategories[key] ?? pending.categories[key];
    if (made != null) return made.id;
    final category = Category(
      id: newId(),
      name: context.feeCategoryName,
      kind: CategoryKind.expense,
    );
    pending.categories[key] = category;
    pending.categoryNames[key] = ImportNewName(
      key: key,
      name: context.feeCategoryName,
      categoryKind: CategoryKind.expense,
    );
    return category.id;
  }

  /// The default group of [type]: the household's, or one made once for this
  /// import, before the accounts in it.
  String? _defaultGroup(AccountType type) {
    final known =
        defaultGroupFor(type, context.snapshot)?.id ?? _newGroups[type]?.id;
    final name = context.groupNames[type];
    if (known != null || name == null) return known;
    final group = AccountGroup(
      id: newId(),
      name: name,
      sortOrder:
          context.snapshot.accountGroups.fold(
            0,
            (next, group) =>
                group.sortOrder >= next ? group.sortOrder + 1 : next,
          ) +
          _newGroups.length,
      defaultForType: type,
    );
    _newGroups[type] = group;
    _creates.add(LedgerOperation(AccountGroupChange.create(group)));
    return group.id;
  }

  void _commit(_Pending pending) {
    for (final MapEntry(:key, :value) in pending.accounts.entries) {
      final account = value.groupId == null && !pending.ungrouped[key]!
          ? value.copyWith(groupId: _defaultGroup(value.type))
          : value;
      _newAccounts[key] = account;
      _newAccountNames.add(pending.accountNames[key]!);
      _creates.add(LedgerOperation(AccountChange.create(account)));
    }
    for (final MapEntry(:key, :value) in pending.categories.entries) {
      _newCategories[key] = value;
      final name = pending.categoryNames[key];
      if (name != null) _newCategoryNames.add(name);
      _creates.add(LedgerOperation(CategoryChange.create(value)));
    }
    for (final category in pending.restores) {
      if (_restored.add(category.id)) {
        _creates.add(LedgerOperation(CategoryChange.restore(category)));
      }
    }
  }
}

/// What one row would create, until the row passes.
final class _Pending {
  /// Whether a name this row would create is too long.
  bool badName = false;
  final Map<String, Account> accounts = {};
  final Map<String, ImportNewName> accountNames = {};

  /// Which of [accounts] the owner wants in no group.
  final Map<String, bool> ungrouped = {};
  final Map<String, Category> categories = {};
  final Map<String, ImportNewName> categoryNames = {};
  final List<Category> restores = [];
}
