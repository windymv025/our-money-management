// Reading a Money Manager (Realbyte, Android 4.13.3) Excel export and turning
// it into rows of the import engine (Story 9.2, FR-30): the file is read on
// the device by column position, every row is checked, and the rows become
// `TemplateRow`s that `planTemplateImport` plans like any other import. The
// format is in `docs/money-manager-export-format.md`. This file is part of
// `template_import.dart`: it shares the cell and number readers.

part of 'template_import.dart';

/// The name of the import source "Money Manager" in the ID of a row.
const String moneyManagerSource = 'money_manager';

/// The category Money Manager gives a balance adjustment.
const String _modifiedBalance = 'modified bal.';

/// One data row of the export, as read.
@immutable
final class MoneyManagerRow {
  /// Creates a row.
  const new({
    required this.row,
    required this.day,
    required this.minutes,
    required this.account,
    required this.category,
    required this.subcategory,
    required this.note,
    required this.mainAmount,
    required this.kind,
    required this.tags,
    required this.accountAmount,
    required this.currency,
    required this.rawKey,
    this.toAmount = '',
    this.fee = '',
    this.feeCategory = '',
    this.feeSubcategory = '',
    this.instantMs,
    this.flagged = false,
    this.categoryHidden = false,
    this.subcategoryHidden = false,
  });

  /// The 1-based row number in the sheet (the row ID in a backup).
  final int row;

  /// The local day written in the file.
  final CalendarDay day;

  /// The local minutes since midnight.
  final int minutes;

  /// Column B: the account.
  final String account;

  /// Column C: the category; for a transfer, the target account.
  final String category;

  /// Column D: the subcategory.
  final String subcategory;

  /// Column E joined with column I: the note.
  final String note;

  /// Column F: the amount in the main currency, plain decimal text.
  final String mainAmount;

  /// Income, expense or (for `Transfer-Out`) transfer.
  final TransactionKind kind;

  /// Column H: the tags.
  final List<String> tags;

  /// Column J (L when J is not readable): the amount in the currency of the
  /// account, plain decimal text.
  final String accountAmount;

  /// Column K: the currency of the account.
  final String currency;

  /// Every cell of the row, as stored.
  final String rawKey;

  /// A backup transfer between two currencies: the received amount, plain
  /// decimal text in the currency of the target account; else empty.
  final String toAmount;

  /// A backup transfer's fee, in the currency of the source account.
  final String fee;

  /// The category and subcategory of that fee.
  final String feeCategory;

  /// See [feeCategory].
  final String feeSubcategory;

  /// The instant of the row in epoch milliseconds (a backup), or `null`.
  final int? instantMs;

  /// Whether the preview lists the row under "Cần kiểm tra".
  final bool flagged;

  /// Whether the category is one the file marks as deleted.
  final bool categoryHidden;

  /// Whether the subcategory is one the file marks as deleted.
  final bool subcategoryHidden;

  /// Whether the row is a balance adjustment ("Modified Bal.").
  bool get isAdjustment =>
      kind != TransactionKind.transfer && _norm(category) == _modifiedBalance;

  // Amounts, names and notes: kept out of logs.
  @override
  String toString() => 'MoneyManagerRow($row)';
}

/// What a Money Manager file holds.
@immutable
final class ParsedMoneyManager {
  /// Creates the result.
  new({
    required this.mainCurrency,
    required List<MoneyManagerRow> rows,
    required List<ImportRowError> errors,
    this.source = moneyManagerSource,
    this.backup,
  }) : rows = List.unmodifiable(rows),
       errors = List.unmodifiable(errors);

  /// The import source in the ID of a row: the Excel export or the backup.
  final String source;

  /// What only a backup file has (Story 9.5); `null` for the Excel export.
  final MoneyManagerBackupInfo? backup;

  /// The main currency named in the header of column F.
  final String mainCurrency;

  /// The rows that read well, in file order.
  final List<MoneyManagerRow> rows;

  /// The rows that do not.
  final List<ImportRowError> errors;

  @override
  String toString() => 'ParsedMoneyManager(${rows.length}, ${errors.length})';
}

/// The header of a Money Manager export, with column F named after the
/// main currency.
const List<String> _moneyManagerHeader = [
  'date',
  'account',
  'category',
  'subcategory',
  'note',
  '',
  'income/expense',
  'tag',
  'description',
  'amount',
  'currency',
  'account',
];

/// Reads [bytes] as a Money Manager export. The file is told by its header
/// row (column F is a 3-letter currency code, columns B and L are both
/// `Account`), never by the sheet dimension, which a real export gets wrong.
///
/// Not a workbook is [ImportFileProblem.unreadable]; another header is
/// [ImportFileProblem.wrongFormat]. A blank row is skipped; a row that
/// cannot be read is an [ImportRowError].
Result<ParsedMoneyManager, ImportFileProblem> parseMoneyManager(
  Uint8List bytes,
) {
  final List<XlsxSheet> sheets;
  try {
    sheets = readXlsx(bytes);
  } on FormatException {
    return const Err(ImportFileProblem.unreadable);
  }
  if (sheets.isEmpty || sheets.first.rows.isEmpty) {
    return const Err(ImportFileProblem.wrongFormat);
  }
  final rows = sheets.first.rows;
  final header = rows.first;
  if (header.length < _moneyManagerHeader.length) {
    return const Err(ImportFileProblem.wrongFormat);
  }
  for (final (index, name) in _moneyManagerHeader.indexed) {
    if (index == 5) continue;
    if (_norm(header[index].value) != name) {
      return const Err(ImportFileProblem.wrongFormat);
    }
  }
  final mainCurrency = header[5].value.trim().toUpperCase();
  if (!RegExp(r'^[A-Z]{3}$').hasMatch(mainCurrency)) {
    return const Err(ImportFileProblem.wrongFormat);
  }
  final read = <MoneyManagerRow>[];
  final errors = <ImportRowError>[];
  for (var index = 1; index < rows.length; index++) {
    final cells = rows[index];
    if (cells.every((cell) => cell.isBlank)) continue;
    switch (_parseMoneyManagerRow(index + 1, cells)) {
      case Ok(:final value):
        read.add(value);
      case Err(:final error):
        errors.add(ImportRowError(index + 1, error));
    }
  }
  return Ok(
    ParsedMoneyManager(mainCurrency: mainCurrency, rows: read, errors: errors),
  );
}

Result<MoneyManagerRow, ImportRowProblem> _parseMoneyManagerRow(
  int row,
  List<XlsxCell> cells,
) {
  if (cells.length < _moneyManagerHeader.length) {
    return const Err(ImportRowProblem.invalid);
  }
  final when = _readDay(cells[0]);
  if (when == null) return const Err(ImportRowProblem.badDate);
  final kind = switch (_norm(cells[6].value)) {
    'income' => TransactionKind.income,
    'expense' => TransactionKind.expense,
    'transfer-out' => TransactionKind.transfer,
    _ => null,
  };
  if (kind == null) return const Err(ImportRowProblem.badKind);
  final account = cells[1].value.trim();
  if (account.isEmpty) return const Err(ImportRowProblem.missingAccount);
  final category = cells[2].value.trim();
  if (category.isEmpty) {
    return Err(
      kind == TransactionKind.transfer
          ? ImportRowProblem.missingToAccount
          : ImportRowProblem.missingCategory,
    );
  }
  final mainAmount = _plainDecimal(cells[5].value.trim());
  if (mainAmount == null || !_isAboveZero(mainAmount)) {
    return const Err(ImportRowProblem.badAmount);
  }
  // Column J is Java's `Double.toString`: never grouped, so `14.000` is not
  // fourteen thousand here. Column L holds the same number.
  final accountAmount =
      _plainDecimal(cells[9].value.trim()) ??
      _plainDecimal(cells[11].value.trim());
  if (accountAmount == null || !_isAboveZero(accountAmount)) {
    return const Err(ImportRowProblem.badAmount);
  }
  final currency = cells[10].value.trim().toUpperCase();
  if (!RegExp(r'^[A-Z]{3}$').hasMatch(currency)) {
    return const Err(ImportRowProblem.badCurrency);
  }
  final note = cells[4].value.trim();
  final description = cells[8].value.trim();
  final fullNote = description.isEmpty
      ? note
      : note.isEmpty
      ? description
      : '$note\n$description';
  final tags = [
    for (final tag in cells[7].value.split(RegExp('[,;]')))
      if (tag.trim().isNotEmpty) tag.trim(),
  ];
  if (fullNote.length > maxNoteLength || tags.length > maxTagCount) {
    return const Err(ImportRowProblem.badNote);
  }
  return Ok(
    MoneyManagerRow(
      row: row,
      day: when.day,
      minutes: when.minutes,
      account: account,
      category: category,
      subcategory: kind == TransactionKind.transfer
          ? ''
          : cells[3].value.trim(),
      note: fullNote,
      mainAmount: mainAmount,
      kind: kind,
      tags: tags,
      accountAmount: accountAmount,
      currency: currency,
      rawKey: [
        for (var i = 0; i < _moneyManagerHeader.length; i++) cells[i].value,
      ].join('\u001f'),
    ),
  );
}

/// The [MoneyManagerChoice.groupId] of an account in no group.
const String noImportGroup = '_no_group';

/// What the owner says about one account of the file that the household
/// does not have; the file has none of it.
@immutable
final class MoneyManagerChoice {
  /// Creates a choice.
  const new({
    this.type = AccountType.cash,
    this.currency,
    this.includeInTotal = true,
    this.seenBalance = '',
    this.groupId = '',
  });

  /// The account type.
  final AccountType type;

  /// The currency, or `null` for the one the file suggests.
  final String? currency;

  /// Whether the balance counts in the total assets.
  final bool includeInTotal;

  /// The balance the owner sees in Money Manager, as typed; empty when not
  /// given (the opening balance is then 0).
  final String seenBalance;

  /// The account group; empty for the default group of [type], or
  /// [noImportGroup] for none.
  final String groupId;

  /// A copy with the given fields replaced.
  MoneyManagerChoice copyWith({
    AccountType? type,
    String? currency,
    bool? includeInTotal,
    String? seenBalance,
    String? groupId,
  }) => MoneyManagerChoice(
    type: type ?? this.type,
    currency: currency ?? this.currency,
    includeInTotal: includeInTotal ?? this.includeInTotal,
    seenBalance: seenBalance ?? this.seenBalance,
    groupId: groupId ?? this.groupId,
  );

  @override
  String toString() => 'MoneyManagerChoice(${type.name})';
}

/// An account named in the file, as the preview shows it.
@immutable
final class MoneyManagerAccount {
  /// Creates the entry.
  const new({
    required this.key,
    required this.name,
    required this.currencies,
    required this.currency,
    required this.needsCurrencyChoice,
    required this.calculatedMinor,
    this.seenBalanceInvalid = false,
    this.suggestedType = AccountType.cash,
  });

  /// The key in [ImportMapping.accounts] and the choices.
  final String key;

  /// The name as written in the file.
  final String name;

  /// The currencies the account can have: the main currency and the ones
  /// the file names for it.
  final List<String> currencies;

  /// The currency used now.
  final String currency;

  /// Whether the file does not say for sure which currency the account
  /// uses (a main-currency account whose amounts differ from the main
  /// amounts: gold or stock counted in units), so the owner is asked.
  final bool needsCurrencyChoice;

  /// The balance the imported rows add up to, in the minor unit of
  /// [currency].
  final int calculatedMinor;

  /// Whether the balance the owner typed cannot be used: not a number, or
  /// too large. The opening balance is then 0.
  final bool seenBalanceInvalid;

  /// The account type the file suggests (a backup: from the account's
  /// group); the owner can change it.
  final AccountType suggestedType;

  @override
  String toString() => 'MoneyManagerAccount';
}

/// The rows of a Money Manager file as import-engine rows, with the
/// account setups the plan needs.
@immutable
final class MoneyManagerConversion {
  /// Creates the conversion.
  new({
    required this.parsed,
    required List<MoneyManagerAccount> accounts,
    required Map<String, ImportAccountSetup> setups,
    required Set<int> checkRows,
  }) : accounts = List.unmodifiable(accounts),
       setups = Map.unmodifiable(setups),
       checkRows = Set.unmodifiable(checkRows);

  /// The rows ready for `planTemplateImport`, and the rows that could not
  /// be converted.
  final ParsedTemplate parsed;

  /// Every account named in the file, in file order.
  final List<MoneyManagerAccount> accounts;

  /// How each account is made when it is new, by account key.
  final Map<String, ImportAccountSetup> setups;

  /// Transfers between two currencies: the file has only the amount of the
  /// source, so the received amount is a guess to check.
  final Set<int> checkRows;

  @override
  String toString() => 'MoneyManagerConversion(${parsed.rows.length} rows)';
}

final class _Acc {
  new(this.name);

  final String name;
  final List<String> currencies = [];
  bool unitRows = false;
  int calculated = 0;
}

/// Turns [file] into import rows for a household whose main currency is
/// [mainCurrency] (it must be the file's), with [rates] its current rates.
///
/// An account takes, in this order: the currency [forcedCurrency] gives
/// (an existing account of the household), the owner's [choices], the one
/// non-main currency the file names for it, else [mainCurrency]. In the
/// main currency every amount is column F; in another currency it is column
/// J at the rate F ÷ J, and a row in a third currency is a row error. A
/// transfer between two currencies gets the received amount from column F
/// at the household's current rate and is listed in
/// [MoneyManagerConversion.checkRows].
///
/// Nothing here depends on the choices for a row's ID: that is the raw
/// cells of the row ([TemplateRow.rawKey]).
MoneyManagerConversion convertMoneyManager(
  ParsedMoneyManager file, {
  required String mainCurrency,
  Map<String, String> rates = const {},
  Map<String, MoneyManagerChoice> choices = const {},
  String? Function(String key)? forcedCurrency,
}) {
  final accounts = <String, _Acc>{};
  _Acc touch(String name) =>
      accounts.putIfAbsent(importAccountKey(name), () => _Acc(name));
  for (final row in file.rows) {
    final account = touch(row.account);
    if (!account.currencies.contains(row.currency)) {
      account.currencies.add(row.currency);
    }
    if (row.currency == mainCurrency && row.accountAmount != row.mainAmount) {
      account.unitRows = true;
    }
    if (row.kind == TransactionKind.transfer) touch(row.category);
  }
  final currencies = <String, String>{};
  for (final MapEntry(:key, :value) in accounts.entries) {
    final options = {mainCurrency, ...value.currencies};
    final chosen = choices[key]?.currency;
    final suggested =
        value.currencies.where((code) => code != mainCurrency).firstOrNull ??
        mainCurrency;
    currencies[key] =
        forcedCurrency?.call(key) ??
        (chosen != null && options.contains(chosen) ? chosen : suggested);
  }

  final rows = <TemplateRow>[];
  final errors = [...file.errors];
  final checkRows = <int>{};
  final firstRates = <String, String>{};
  for (final row in file.rows) {
    final from = importAccountKey(row.account);
    final currency = currencies[from]!;
    final mainMinor = _minorOf(row.mainAmount, mainCurrency);
    if (mainMinor == null) {
      errors.add(ImportRowError(row.row, ImportRowProblem.badAmount));
      continue;
    }
    final String amount;
    var rate = '';
    if (currency == mainCurrency) {
      amount = row.mainAmount;
    } else {
      if (row.currency != currency) {
        errors.add(ImportRowError(row.row, ImportRowProblem.currencyMismatch));
        continue;
      }
      amount = row.accountAmount;
      final accountMinor = _minorOf(amount, currency);
      final derived = accountMinor == null
          ? null
          : derivedPairRate(
              Money(accountMinor, currency),
              Money(mainMinor, mainCurrency),
            );
      if (derived == null) {
        errors.add(ImportRowError(row.row, ImportRowProblem.missingRate));
        continue;
      }
      rate = derived;
    }
    var toAmount = '';
    final isTransfer = row.kind == TransactionKind.transfer;
    final to = isTransfer ? importAccountKey(row.category) : '';
    if (isTransfer && currencies[to] != currency && row.toAmount.isNotEmpty) {
      // A backup holds the received amount: nothing to guess.
      toAmount = row.toAmount;
    } else if (isTransfer && currencies[to] != currency) {
      final toCurrency = currencies[to]!;
      final String? received;
      if (toCurrency == mainCurrency) {
        received = row.mainAmount;
      } else {
        final toRate = pairRateFromCurrent(
          from: mainCurrency,
          to: toCurrency,
          main: mainCurrency,
          rates: rates,
        );
        final converted = toRate == null
            ? null
            : convertMoney(
                Money(mainMinor, mainCurrency),
                rate: toRate,
                toCurrency: toCurrency,
              );
        received = switch (converted) {
          Ok(:final value) => _decimalOfMinor(value.minor, toCurrency),
          _ => null,
        };
      }
      if (received == null) {
        errors.add(ImportRowError(row.row, ImportRowProblem.badToAmount));
        continue;
      }
      toAmount = received;
      checkRows.add(row.row);
    }
    final amountMinor = _minorOf(amount, currency) ?? 0;
    final received = isTransfer
        ? _minorOf(toAmount.isEmpty ? amount : toAmount, currencies[to]!) ?? 0
        : 0;
    final feeMinor = row.fee.isEmpty ? 0 : _minorOf(row.fee, currency);
    if (feeMinor == null) {
      errors.add(ImportRowError(row.row, ImportRowProblem.badFee));
      continue;
    }
    final source = accounts[from]!..calculated -= feeMinor;
    if (row.flagged) checkRows.add(row.row);
    switch (row.kind) {
      case TransactionKind.income:
        source.calculated += amountMinor;
      case TransactionKind.expense:
        source.calculated -= amountMinor;
      case TransactionKind.transfer:
        source.calculated -= amountMinor;
        accounts[to]!.calculated += received;
    }
    if (currency != mainCurrency) firstRates.putIfAbsent(currency, () => rate);
    rows.add(
      TemplateRow(
        row: row.row,
        day: row.day,
        hour: row.minutes ~/ 60,
        minute: row.minutes % 60,
        kind: row.kind,
        amount: amount,
        currency: currency,
        account: row.account,
        toAccount: isTransfer ? row.category : '',
        fxRate: rate,
        toAmount: toAmount,
        fee: row.fee,
        category: isTransfer || row.isAdjustment ? '' : row.category,
        subcategory: isTransfer || row.isAdjustment ? '' : row.subcategory,
        note: row.note,
        tags: row.tags,
        adjustment: row.isAdjustment,
        rawKey: row.rawKey,
        instantMs: row.instantMs,
        feeCategory: row.fee.isEmpty ? '' : row.feeCategory,
        feeSubcategory: row.fee.isEmpty ? '' : row.feeSubcategory,
        categoryHidden: row.categoryHidden,
        subcategoryHidden: row.subcategoryHidden,
      ),
    );
  }

  final shown = <MoneyManagerAccount>[];
  final setups = <String, ImportAccountSetup>{};
  for (final MapEntry(:key, :value) in accounts.entries) {
    final currency = currencies[key]!;
    final suggestedType = file.backup?.suggestedTypes[key] ?? AccountType.cash;
    final choice = choices[key] ?? MoneyManagerChoice(type: suggestedType);
    final seen = _signedMinor(choice.seenBalance, currency);
    final opening = seen == null ? 0 : seen - value.calculated;
    final tooLarge = opening.abs() > maxMinorAmount;
    shown.add(
      MoneyManagerAccount(
        key: key,
        name: value.name,
        currencies: {mainCurrency, ...value.currencies}.toList(),
        currency: currency,
        needsCurrencyChoice: value.unitRows,
        calculatedMinor: value.calculated,
        suggestedType: suggestedType,
        seenBalanceInvalid:
            choice.seenBalance.trim().isNotEmpty && (seen == null || tooLarge),
      ),
    );
    setups[key] = ImportAccountSetup(
      type: choice.type,
      currency: currency,
      includeInTotal: choice.includeInTotal,
      groupId: choice.groupId.isEmpty || choice.groupId == noImportGroup
          ? null
          : choice.groupId,
      ungrouped: choice.groupId == noImportGroup,
      openingMinor: tooLarge ? 0 : opening,
      fxToMain: currency == mainCurrency
          ? null
          : normalizeRateInput(rates[currency] ?? '') ?? firstRates[currency],
    );
  }
  return MoneyManagerConversion(
    parsed: ParsedTemplate(rows: rows, errors: errors),
    accounts: shown,
    setups: setups,
    checkRows: checkRows,
  );
}

/// [minor] of [currency] as plain decimal text (`12.5`), above zero.
String _decimalOfMinor(int minor, String currency) {
  final digits = minorDigitsOf(currency);
  final text = minor.abs().toString().padLeft(digits + 1, '0');
  if (digits == 0) return text;
  return '${text.substring(0, text.length - digits)}.'
      '${text.substring(text.length - digits)}';
}

/// The balance typed as [text] in the minor unit of [currency] (a leading
/// minus is allowed), or `null` when it is empty or not a number.
int? _signedMinor(String text, String currency) {
  var typed = text.trim();
  if (typed.isEmpty) return null;
  final negative = typed.startsWith('-') || typed.startsWith('−');
  if (negative) typed = typed.substring(1).trim();
  final plain = _readDecimal(XlsxCell(XlsxCellKind.text, typed));
  if (plain == null) return null;
  final minor = _minorOf(plain, currency);
  if (minor == null) return null;
  return negative ? -minor : minor;
}
