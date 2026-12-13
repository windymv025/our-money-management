// The shape of an exported file (Story 5.1): tables of typed cells that the
// CSV and `.xlsx` encoders write, and the files they make. Shared with the
// JSON export (Story 5.2) and the import template (Epic 9).

import 'dart:typed_data';

import 'package:meta/meta.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';

/// The version of the layout of the exported files, written to the "Thông
/// tin" sheet of an `.xlsx` file. Raised when a column changes meaning.
const int exportFormatVersion = 1;

/// One cell of an [ExportTable].
@immutable
sealed class ExportCell {
  const new();
}

/// A text cell, written as it is (never as a formula).
final class ExportText extends ExportCell {
  /// Creates a cell of [text].
  const new(this.text);

  /// The text.
  final String text;

  @override
  bool operator ==(Object other) => other is ExportText && other.text == text;

  @override
  int get hashCode => text.hashCode;

  // The text may be a note or a name: kept out of logs.
  @override
  String toString() => 'ExportText(${text.length})';
}

/// A number cell: [minor] units with [digits] digits after the decimal
/// mark, so `ExportNumber(1250, 2)` is 12.50.
final class ExportNumber extends ExportCell {
  /// Creates the number [minor] / 10^[digits].
  const new(this.minor, this.digits);

  /// [amount] in its major unit, with the digits of its currency
  /// ([minorDigitsOf]): 0 for VND, 2 for the others.
  factory money(Money amount) =>
      ExportNumber(amount.minor, minorDigitsOf(amount.currency));

  /// The whole number of the smallest unit.
  final int minor;

  /// How many digits come after the decimal mark.
  final int digits;

  /// The number as plain decimal text: `-392000`, `12.50`; a dot as the
  /// decimal mark, no thousands separator.
  String get decimal {
    if (digits <= 0) return '$minor';
    final negative = minor < 0;
    final digitsText = (negative ? -minor : minor).toString().padLeft(
      digits + 1,
      '0',
    );
    final split = digitsText.length - digits;
    return '${negative ? '-' : ''}${digitsText.substring(0, split)}.'
        '${digitsText.substring(split)}';
  }

  @override
  bool operator ==(Object other) =>
      other is ExportNumber && other.minor == minor && other.digits == digits;

  @override
  int get hashCode => Object.hash(minor, digits);

  // An amount: kept out of logs.
  @override
  String toString() => 'ExportNumber';
}

/// A calendar day cell.
final class ExportDate extends ExportCell {
  /// Creates a cell of [day].
  const new(this.day);

  /// The day.
  final CalendarDay day;

  @override
  bool operator ==(Object other) => other is ExportDate && other.day == day;

  @override
  int get hashCode => day.hashCode;

  @override
  String toString() => 'ExportDate';
}

/// An empty cell.
final class ExportEmpty extends ExportCell {
  /// Creates an empty cell.
  const new();

  @override
  bool operator ==(Object other) => other is ExportEmpty;

  @override
  int get hashCode => 0;

  @override
  String toString() => 'ExportEmpty';
}

/// A drop-down list on the cells of one column of a table (Story 15.6): the
/// choices are the filled cells of a column of another table, usually a
/// hidden one. Only an `.xlsx` file carries it; CSV ignores it.
@immutable
final class ExportListValidation {
  /// Cells of [column] (0-based) from row 2 down offer the [count] choices
  /// found in [listColumn] (0-based) of the table [listKey], from its row 2.
  const new({
    required this.column,
    required this.listKey,
    required this.listColumn,
    required this.count,
  });

  /// The 0-based column of the table that gets the list.
  final int column;

  /// The [ExportTable.key] of the table that holds the choices.
  final String listKey;

  /// The 0-based column of that table that holds the choices.
  final int listColumn;

  /// How many choices there are; with none, no list is written.
  final int count;

  @override
  bool operator ==(Object other) =>
      other is ExportListValidation &&
      other.column == column &&
      other.listKey == listKey &&
      other.listColumn == listColumn &&
      other.count == count;

  @override
  int get hashCode => Object.hash(column, listKey, listColumn, count);

  @override
  String toString() => 'ExportListValidation($listKey, $count)';
}

/// One table of an export: a sheet of an `.xlsx` file, or one CSV file.
@immutable
final class ExportTable {
  /// Creates the table [key] titled [title], with [headers] and [rows]. A
  /// [hidden] table is a hidden sheet of an `.xlsx` file; [validations] put
  /// drop-down lists on its columns.
  new({
    required this.key,
    required this.title,
    required List<String> headers,
    required List<List<ExportCell>> rows,
    this.hidden = false,
    List<ExportListValidation> validations = const [],
  }) : headers = List.unmodifiable(headers),
       validations = List.unmodifiable(validations),
       rows = List.unmodifiable([
         for (final row in rows) List<ExportCell>.unmodifiable(row),
       ]);

  /// A technical name, ASCII, the same in every language: the end of the
  /// name of its CSV file (`transactions`, `accounts`, `categories`).
  final String key;

  /// The name of its sheet, in the language of the app.
  final String title;

  /// The column names, in the language of the app.
  final List<String> headers;

  /// The rows under the headers.
  final List<List<ExportCell>> rows;

  /// Whether the sheet is hidden in an `.xlsx` file.
  final bool hidden;

  /// The drop-down lists of the columns, in an `.xlsx` file.
  final List<ExportListValidation> validations;

  // The rows hold amounts, notes and names: kept out of logs.
  @override
  String toString() => 'ExportTable($key, ${rows.length} rows)';
}

/// The "Thông tin" sheet of an `.xlsx` file: one row per item, its name
/// and its value.
@immutable
final class ExportInfo {
  /// Creates the sheet titled [title] with [rows].
  new({required this.title, required List<(String, ExportCell)> rows})
    : rows = List.unmodifiable(rows);

  /// The name of the sheet, in the language of the app.
  final String title;

  /// Each item: its name and its value.
  final List<(String, ExportCell)> rows;

  @override
  String toString() => 'ExportInfo(${rows.length} rows)';
}

/// A file made by an export, ready to share or download.
@immutable
final class ExportFile {
  /// Creates the file [name] of type [mimeType] with [bytes].
  const new({required this.name, required this.mimeType, required this.bytes});

  /// The file name, ASCII, with its extension.
  final String name;

  /// The MIME type.
  final String mimeType;

  /// The content.
  final Uint8List bytes;

  // The content holds the ledger: never in logs.
  @override
  String toString() => 'ExportFile($name, ${bytes.length} bytes)';
}
