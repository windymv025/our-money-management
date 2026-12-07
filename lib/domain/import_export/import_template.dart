// The Excel import template (Story 9.1, FR-57): the file the owner downloads,
// fills in and imports. Its columns are the first 14 of the transactions
// table of the Excel export (Story 5.1), so a file exported from OurMoney
// also imports.

import 'package:our_money/domain/import_export/export_table.dart';
import 'package:our_money/domain/import_export/ledger_export.dart';
import 'package:our_money/domain/import_export/xlsx_encoder.dart';

/// The version of the import template, written to its info sheet. Raised
/// when a column changes meaning; a file with a higher version than the app
/// knows is refused.
const int importTemplateVersion = 1;

/// The name of the import source "Excel theo mẫu" in the ID of an imported
/// row (`importRowId`, AD-7).
const String importTemplateSource = 'template';

/// The name of the template file.
const String importTemplateFileName = 'ourmoney-import-template.xlsx';

/// The columns of the template, in order: the transaction columns of the
/// export up to the tags, with no fund column.
const List<ExportColumn> importTemplateColumns = [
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
];

/// The columns an import cannot do without.
const List<ExportColumn> importRequiredColumns = [
  ExportColumn.date,
  ExportColumn.kind,
  ExportColumn.amount,
  ExportColumn.account,
];

/// The sheet of the template, with the column names of [labels] and no
/// rows.
ExportTable importTemplateTable(ExportLabels labels) => ExportTable(
  key: 'transactions',
  title: labels.transactionsTitle,
  headers: [for (final column in importTemplateColumns) labels.column(column)],
  rows: const [],
);

/// The `.xlsx` file of the template: [importTemplateTable] and an info sheet
/// titled [infoTitle] whose first row is [versionLabel] and
/// [importTemplateVersion].
ExportFile importTemplateFile(
  ExportLabels labels, {
  required String infoTitle,
  required String versionLabel,
}) => ExportFile(
  name: importTemplateFileName,
  mimeType: xlsxMimeType,
  bytes: encodeXlsx(
    [importTemplateTable(labels)],
    info: ExportInfo(
      title: infoTitle,
      rows: [(versionLabel, const ExportNumber(importTemplateVersion, 0))],
    ),
  ),
);
