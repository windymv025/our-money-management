import 'package:our_money/domain/import_export/ledger_export.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/account_type_labels.dart';

/// The words of an export in [l10n], with the names of the members in
/// [memberNames] (by uid, `null` for a member without a name), as
/// `BookLabels.memberName` reads them: a uid not in it is "Thành viên cũ",
/// a member without a name "Thành viên chưa đặt tên". While the members
/// load ([memberNames] is `null`), a member is written by uid, so nothing
/// is lost.
ExportLabels exportLabelsOf(
  AppLocalizations l10n,
  Map<String, String?>? memberNames,
) => ExportLabels(
  column: (column) => exportColumnName(l10n, column),
  transactionsTitle: l10n.exportSheetTransactions,
  accountsTitle: l10n.exportSheetAccounts,
  categoriesTitle: l10n.exportSheetCategories,
  income: l10n.bookKindIncome,
  expense: l10n.bookKindExpense,
  transfer: l10n.bookTransferTag,
  incomeCategory: l10n.categoryKindIncome,
  expenseCategory: l10n.categoryKindExpense,
  accountType: (type) => accountTypeLabel(l10n, type),
  privateFund: l10n.exportPrivateFund,
  yes: l10n.exportYes,
  deletedCategorySuffix: l10n.categoryDeletedSuffix,
  deletedEventSuffix: l10n.categoryDeletedSuffix,
  memberName: (uid) {
    if (memberNames == null) return uid;
    if (!memberNames.containsKey(uid)) return l10n.bookFormerMember;
    return memberNames[uid] ?? l10n.membersUnnamed;
  },
);

/// The name of [column] in [l10n].
String exportColumnName(AppLocalizations l10n, ExportColumn column) =>
    switch (column) {
      ExportColumn.date => l10n.exportColumnDate,
      ExportColumn.time => l10n.exportColumnTime,
      ExportColumn.kind => l10n.exportColumnKind,
      ExportColumn.amount => l10n.exportColumnAmount,
      ExportColumn.currency => l10n.exportColumnCurrency,
      ExportColumn.account => l10n.exportColumnAccount,
      ExportColumn.toAccount => l10n.exportColumnToAccount,
      ExportColumn.fxRate => l10n.exportColumnFxRate,
      ExportColumn.toAmount => l10n.exportColumnToAmount,
      ExportColumn.fee => l10n.exportColumnFee,
      ExportColumn.category => l10n.exportColumnCategory,
      ExportColumn.subcategory => l10n.exportColumnSubcategory,
      ExportColumn.note => l10n.exportColumnNote,
      ExportColumn.tags => l10n.exportColumnTags,
      ExportColumn.adjustment => l10n.exportColumnAdjustment,
      ExportColumn.createdBy => l10n.exportColumnCreatedBy,
      ExportColumn.id => l10n.exportColumnId,
      ExportColumn.deleted => l10n.exportColumnDeleted,
      ExportColumn.name => l10n.exportColumnName,
      ExportColumn.group => l10n.exportColumnGroup,
      ExportColumn.initialBalance => l10n.exportColumnInitialBalance,
      ExportColumn.includeInTotal => l10n.exportColumnIncludeInTotal,
      ExportColumn.hidden => l10n.exportColumnHidden,
      ExportColumn.parent => l10n.exportColumnParent,
      ExportColumn.event => l10n.exportColumnEvent,
    };
