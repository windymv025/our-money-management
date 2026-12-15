// Turning a Money Manager backup (`.mmbak`, Story 9.5, FR-30) into rows of
// the import engine. The SQLite file is read on the device by
// `lib/data/import_export/`; here the tables are plain Dart and every mapping
// is a pure function. The format is in `docs/money-manager-backup-format.md`.
// This file is part of `template_import.dart`: it shares the number readers
// and `MoneyManagerRow`, so the preview, the plan and the writer of Stories
// 9.1 and 9.2 serve the backup too.

part of 'template_import.dart';

/// The name of the import source "Money Manager backup" in the ID of a row.
const String moneyManagerBackupSource = 'money_manager_backup';

/// The category id Money Manager gives a balance adjustment.
const String _modifiedBalanceId = '-4';

/// The version of the backup format the import was written for.
const int moneyManagerBackupVersion = 19;

/// What only a backup file has, besides the rows.
@immutable
final class MoneyManagerBackupInfo {
  /// Creates the info.
  const new({
    required this.version,
    required this.deletedRows,
    required this.heldBackRows,
    required this.heldBackAccounts,
    required this.checkRows,
    required this.suggestedTypes,
    required this.unusedTags,
  });

  /// `user_version` of the file.
  final int version;

  /// Rows Money Manager marks as deleted (`IS_DEL = 1`): skipped.
  final int deletedRows;

  /// Rows left out because they use a currency the owner created (gold or
  /// another unit, no ISO code): a transfer counts once.
  final int heldBackRows;

  /// Accounts in such a currency that have rows.
  final int heldBackAccounts;

  /// Rows listed under "Cần kiểm tra" (`DO_TYPE '7'`, or a transfer between
  /// currencies).
  final int checkRows;

  /// The account type each account suggests from its group, by account key.
  final Map<String, AccountType> suggestedTypes;

  /// Tags no live link uses.
  final int unusedTags;

  /// Whether the file is not of the version the import was written for.
  bool get otherVersion => version != moneyManagerBackupVersion;

  @override
  String toString() => 'MoneyManagerBackupInfo(v$version)';
}

/// The account type of an account group of Money Manager of kind [groupType]
/// (`ASSETGROUP.TYPE`); a group the user made (0) and unknown kinds are cash.
AccountType accountTypeOfBackupGroup(int groupType) => switch (groupType) {
  // A card needs its linked account, which the import does not set yet: the
  // owner sees "Cài đặt thẻ" in the list to redo (Story 9.3).
  1 || 2 || 3 => AccountType.bank,
  4 => AccountType.savings,
  5 => AccountType.loan,
  6 => AccountType.eWallet,
  8 => AccountType.investment,
  9 => AccountType.overdraft,
  10 => AccountType.insurance,
  _ => AccountType.cash,
};

String _cell(Map<String, Object?> row, String column) {
  final value = row[column];
  return value == null ? '' : value.toString();
}

int? _intCell(Map<String, Object?> row, String column) {
  final value = row[column];
  if (value is int) return value;
  // no-double-check: a whole number a backup stores as a real, not money.
  if (value is double && value == value.truncateToDouble()) {
    return value.toInt();
  }
  return int.tryParse(_cell(row, column).trim());
}

int _aid(Map<String, Object?> row) => _intCell(row, 'AID') ?? 0;

final class _BackupAccount {
  const new(this.uid, this.name, this.iso, this.groupType);

  final String uid;
  final String name;

  /// The ISO code of the currency; empty for one the user created.
  final String iso;
  final int groupType;
}

final class _BackupCategory {
  const new(this.name, this.parentId, this.deleted);

  final String name;
  final String parentId;
  final bool deleted;
}

/// A category as the engine names it, and whether the file marks each part
/// as deleted.
typedef _NamedCategory = ({
  String category,
  String sub,
  bool hidden,
  bool subHidden,
});

/// The fields every row of the file shares.
typedef _Shared = ({CalendarDay day, int instant, String main, String amount});

/// The note of [row]: `ZCONTENT`, then `ZDATA` on a new line.
String _noteOf(Map<String, Object?> row) {
  final note = _cell(row, 'ZCONTENT').trim();
  final description = _cell(row, 'ZDATA').trim();
  return description.isEmpty
      ? note
      : note.isEmpty
      ? description
      : '$note\n$description';
}

/// Reads [dump] as a Money Manager backup and makes the rows the import
/// engine plans: income, expense and adjustment rows, one row for each
/// transfer (the two `INOUTCOME` rows joined by `txUidTrans`) with its fee,
/// and the tags of the live links.
///
/// The file is told by its content: the tables and columns the import needs
/// must be there, else [ImportFileProblem.wrongFormat]. A different
/// `user_version` is read all the same ([MoneyManagerBackupInfo.version]).
/// Amounts are the decimal text of `IN_ZMONEY` and `ZMONEY`, never the REAL
/// column; the day is `WDATE` and the instant `ZDATE`. A row that cannot be
/// read is an [ImportRowError] whose row is its `AID`.
Result<ParsedMoneyManager, ImportFileProblem> parseMoneyManagerBackup(
  MoneyManagerBackupDump dump,
) {
  for (final MapEntry(:key, :value) in moneyManagerBackupRequired.entries) {
    final columns = dump.columns[key];
    if (columns == null || !value.every(columns.contains)) {
      return const Err(ImportFileProblem.wrongFormat);
    }
  }
  List<Map<String, Object?>> table(String name) => dump.rows[name] ?? const [];

  // Currencies.
  final isoOf = <String, String>{};
  var main = '';
  for (final row in table('CURRENCY')) {
    final iso = _cell(row, 'ISO').trim().toUpperCase();
    isoOf[_cell(row, 'uid')] = iso;
    if (_intCell(row, 'IS_MAIN_CURRENCY') == 1 && iso.isNotEmpty) main = iso;
  }
  if (main.isEmpty) {
    main = table('CURRENCY').isEmpty
        ? ''
        : _cell(table('CURRENCY').first, 'MAIN_ISO').trim().toUpperCase();
  }
  final isoFormat = RegExp(r'^[A-Z]{3}$');
  if (!isoFormat.hasMatch(main) ||
      isoOf.values.any((iso) => iso.isNotEmpty && !isoFormat.hasMatch(iso))) {
    return const Err(ImportFileProblem.wrongFormat);
  }

  // Accounts, with the kind of their group.
  final groupType = {
    for (final row in table('ASSETGROUP'))
      _cell(row, 'uid'): _intCell(row, 'TYPE') ?? 0,
  };
  final accounts = {
    for (final row in table('ASSETS'))
      _cell(row, 'uid'): _BackupAccount(
        _cell(row, 'uid'),
        _cell(row, 'NIC_NAME').trim(),
        isoOf[_cell(row, 'currencyUid')] ?? '',
        groupType[_cell(row, 'groupUid')] ?? 0,
      ),
  };

  // Categories.
  final categories = {
    for (final row in table('ZCATEGORY'))
      _cell(row, 'uid'): _BackupCategory(
        _cell(row, 'NAME').trim(),
        _cell(row, 'pUid'),
        _intCell(row, 'C_IS_DEL') == 1,
      ),
  };
  _NamedCategory? categoryOf(String id) {
    final found = categories[id];
    if (found == null || found.name.isEmpty) return null;
    final parent = categories[found.parentId];
    if (parent != null && parent.name.isNotEmpty) {
      return (
        category: parent.name,
        sub: found.name,
        hidden: parent.deleted,
        subHidden: found.deleted,
      );
    }
    return (
      category: found.name,
      sub: '',
      hidden: found.deleted,
      subHidden: false,
    );
  }

  // Tags: the live links to live tags, by transaction.
  final tagNames = {
    for (final row in table('TAG'))
      if (_intCell(row, 'isDel') != 1)
        _cell(row, 'uid'): _cell(row, 'name').trim(),
  };
  final tagsOf = <String, List<String>>{};
  final usedTags = <String>{};
  for (final row in table('TX_TAG')) {
    if (_intCell(row, 'isDel') == 1) continue;
    final name = tagNames[_cell(row, 'tagUid')];
    if (name == null || name.isEmpty) continue;
    usedTags.add(_cell(row, 'tagUid'));
    final tags = tagsOf.putIfAbsent(_cell(row, 'txUid'), () => []);
    if (!tags.contains(name)) tags.add(name);
  }
  List<String> tagsFor(Iterable<String> uids) =>
      {for (final uid in uids) ...?tagsOf[uid]}.toList();

  // Transactions, by AID.
  final all = [...table('INOUTCOME')]
    ..sort((a, b) => _aid(a).compareTo(_aid(b)));
  var deleted = 0;
  final live = <Map<String, Object?>>[];
  for (final row in all) {
    if (_intCell(row, 'IS_DEL') == 1) {
      deleted++;
    } else {
      live.add(row);
    }
  }
  final transferFeeIds = {
    for (final row in live)
      if (_cell(row, 'DO_TYPE') == '3' && _cell(row, 'txUidFee').isNotEmpty)
        _cell(row, 'txUidFee'),
  };
  final outs = <String, List<Map<String, Object?>>>{};
  final ins = <String, List<Map<String, Object?>>>{};
  final fees = <String, List<Map<String, Object?>>>{};
  final plain = <Map<String, Object?>>[];
  final errors = <ImportRowError>[];
  for (final row in live) {
    final type = _cell(row, 'DO_TYPE');
    switch (type) {
      case '3' || '4':
        final id = _cell(row, 'txUidTrans');
        if (id.isEmpty) {
          errors.add(ImportRowError(_aid(row), ImportRowProblem.invalid));
        } else {
          (type == '3' ? outs : ins).putIfAbsent(id, () => []).add(row);
        }
      case '1' when transferFeeIds.contains(_cell(row, 'txUidFee')):
        fees.putIfAbsent(_cell(row, 'txUidFee'), () => []).add(row);
      case '0' || '1' || '7':
        plain.add(row);
      default:
        errors.add(ImportRowError(_aid(row), ImportRowProblem.badKind));
    }
  }

  var heldBack = 0;
  final heldBackAccounts = <String>{};
  final used = <String, _BackupAccount>{};
  final rows = <MoneyManagerRow>[];
  final flagged = <int>{};

  _Shared? shared(Map<String, Object?> row, int id) {
    final day = CalendarDay.tryParse(_cell(row, 'WDATE').trim());
    final instant = _intCell(row, 'ZDATE');
    // `DateTime` holds 8.64e15 ms either side of the epoch.
    if (day == null || instant == null || instant.abs() > 8640000000000000) {
      errors.add(ImportRowError(id, ImportRowProblem.badDate));
      return null;
    }
    final mainAmount = _plainDecimal(_cell(row, 'ZMONEY').trim());
    final amount = _plainDecimal(_cell(row, 'IN_ZMONEY').trim());
    if (mainAmount == null ||
        amount == null ||
        !_isAboveZero(mainAmount) ||
        !_isAboveZero(amount)) {
      errors.add(ImportRowError(id, ImportRowProblem.badAmount));
      return null;
    }
    return (day: day, instant: instant, main: mainAmount, amount: amount);
  }

  for (final row in plain) {
    final id = _aid(row);
    final uid = _cell(row, 'uid');
    final account = accounts[_cell(row, 'assetUid')];
    if (uid.isEmpty || account == null || account.name.isEmpty) {
      errors.add(ImportRowError(id, ImportRowProblem.missingAccount));
      continue;
    }
    if (account.iso.isEmpty) {
      heldBack++;
      heldBackAccounts.add(account.uid);
      continue;
    }
    final common = shared(row, id);
    if (common == null) continue;
    final type = _cell(row, 'DO_TYPE');
    final categoryId = _cell(row, 'ctgUid');
    final adjustment = type == '7' || categoryId == _modifiedBalanceId;
    final named = adjustment ? null : categoryOf(categoryId);
    if (!adjustment && named == null) {
      errors.add(ImportRowError(id, ImportRowProblem.missingCategory));
      continue;
    }
    final note = _noteOf(row);
    final tags = tagsFor([uid]);
    if (note.length > maxNoteLength || tags.length > maxTagCount) {
      errors.add(ImportRowError(id, ImportRowProblem.badNote));
      continue;
    }
    used[account.uid] = account;
    if (type == '7') flagged.add(id);
    rows.add(
      MoneyManagerRow(
        row: id,
        day: common.day,
        minutes: 0,
        account: account.name,
        category: named?.category ?? 'Modified Bal.',
        subcategory: named?.sub ?? '',
        note: note,
        mainAmount: common.main,
        kind: type == '1' ? TransactionKind.expense : TransactionKind.income,
        tags: tags,
        accountAmount: common.amount,
        currency: account.iso,
        rawKey: 'row\u001f$uid',
        instantMs: common.instant,
        flagged: type == '7',
        categoryHidden: named?.hidden ?? false,
        subcategoryHidden: named?.subHidden ?? false,
      ),
    );
  }

  for (final MapEntry(key: transferId, value: out) in outs.entries) {
    final inRows = ins[transferId] ?? const [];
    final first = out.first;
    final id = _aid(first);
    if (out.length != 1 || inRows.length != 1) {
      for (final bad in [...out, ...inRows]) {
        errors.add(ImportRowError(_aid(bad), ImportRowProblem.invalid));
      }
      continue;
    }
    final inRow = inRows.single;
    final from = accounts[_cell(first, 'assetUid')];
    final to = accounts[_cell(inRow, 'assetUid')];
    if (from == null ||
        to == null ||
        from.name.isEmpty ||
        to.name.isEmpty ||
        _cell(first, 'assetUid') != _cell(inRow, 'toAssetUid') ||
        _cell(first, 'toAssetUid') != _cell(inRow, 'assetUid')) {
      errors
        ..add(ImportRowError(id, ImportRowProblem.invalid))
        ..add(ImportRowError(_aid(inRow), ImportRowProblem.invalid));
      continue;
    }
    if (from.iso.isEmpty || to.iso.isEmpty) {
      heldBack++;
      if (from.iso.isEmpty) heldBackAccounts.add(from.uid);
      if (to.iso.isEmpty) heldBackAccounts.add(to.uid);
      continue;
    }
    final common = shared(first, id);
    final received = shared(inRow, _aid(inRow));
    if (common == null || received == null) continue;
    final note = _noteOf(first);
    final tags = tagsFor([_cell(first, 'uid'), _cell(inRow, 'uid')]);
    if (note.length > maxNoteLength || tags.length > maxTagCount) {
      errors.add(ImportRowError(id, ImportRowProblem.badNote));
      continue;
    }
    // The fee: an expense row on the source account that shares `txUidFee`.
    var fee = '';
    var feeCategory = '';
    var feeSub = '';
    final feeRows = fees[_cell(first, 'txUidFee')] ?? const [];
    for (final (index, feeRow) in feeRows.indexed) {
      final amount = _plainDecimal(_cell(feeRow, 'IN_ZMONEY').trim());
      if (index > 0 || _cell(feeRow, 'assetUid') != _cell(first, 'assetUid')) {
        errors.add(ImportRowError(_aid(feeRow), ImportRowProblem.invalid));
      } else if (amount == null || !_isAboveZero(amount)) {
        errors.add(ImportRowError(_aid(feeRow), ImportRowProblem.badFee));
      } else {
        fee = amount;
        final named = categoryOf(_cell(feeRow, 'ctgUid'));
        feeCategory = named?.category ?? '';
        feeSub = named?.sub ?? '';
      }
    }
    used[from.uid] = from;
    used[to.uid] = to;
    final crossCurrency = from.iso != to.iso;
    if (crossCurrency) flagged.add(id);
    rows.add(
      MoneyManagerRow(
        row: id,
        day: common.day,
        minutes: 0,
        account: from.name,
        category: to.name,
        subcategory: '',
        note: note,
        mainAmount: common.main,
        kind: TransactionKind.transfer,
        tags: tags,
        accountAmount: common.amount,
        currency: from.iso,
        rawKey: 'transfer\u001f$transferId',
        toAmount: crossCurrency ? received.amount : '',
        fee: fee,
        feeCategory: feeCategory,
        feeSubcategory: feeSub,
        instantMs: common.instant,
        flagged: crossCurrency,
      ),
    );
  }
  // An in row whose out row is not in the file.
  for (final MapEntry(key: transferId, value: inRows) in ins.entries) {
    if (outs.containsKey(transferId)) continue;
    for (final bad in inRows) {
      errors.add(ImportRowError(_aid(bad), ImportRowProblem.invalid));
    }
  }
  rows.sort((a, b) => a.row.compareTo(b.row));
  errors.sort((a, b) => a.row.compareTo(b.row));

  return Ok(
    ParsedMoneyManager(
      mainCurrency: main,
      rows: rows,
      errors: errors,
      source: moneyManagerBackupSource,
      backup: MoneyManagerBackupInfo(
        version: dump.userVersion,
        deletedRows: deleted,
        heldBackRows: heldBack,
        heldBackAccounts: heldBackAccounts.length,
        checkRows: flagged.length,
        suggestedTypes: {
          for (final account in used.values)
            importAccountKey(account.name): accountTypeOfBackupGroup(
              account.groupType,
            ),
        },
        unusedTags: tagNames.keys
            .where((tag) => !usedTags.contains(tag))
            .length,
      ),
    ),
  );
}
