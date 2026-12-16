// What the reader of a Money Manager backup (`.mmbak`, Story 9.5) hands to
// the domain: plain Dart tables, nothing of SQLite. The reader lives in
// `lib/data/import_export/`; the mapping is in `money_manager_backup.dart`.

import 'package:meta/meta.dart';

/// The tables and columns of a Money Manager backup, as read.
@immutable
final class MoneyManagerBackupDump {
  /// Creates the dump.
  const new({
    required this.userVersion,
    required this.columns,
    required this.rows,
  });

  /// `PRAGMA user_version` of the file (19 for Money Manager 4.13.3).
  final int userVersion;

  /// The column names of every table of the file, by table name.
  final Map<String, List<String>> columns;

  /// The rows of the tables the import uses, by table name; a row maps
  /// column name to value (`int`, `double`, `String` or `null`).
  final Map<String, List<Map<String, Object?>>> rows;

  // The rows are the family's data: kept out of logs.
  @override
  String toString() => 'MoneyManagerBackupDump(v$userVersion)';
}

/// The tables the import reads, with the columns it needs.
const Map<String, List<String>> moneyManagerBackupRequired = {
  'INOUTCOME': [
    'AID',
    'uid',
    'DO_TYPE',
    'assetUid',
    'toAssetUid',
    'ctgUid',
    'ZCONTENT',
    'ZDATA',
    'ZDATE',
    'WDATE',
    'IN_ZMONEY',
    'ZMONEY',
    'txUidTrans',
    'txUidFee',
    'IS_DEL',
  ],
  'ASSETS': ['uid', 'NIC_NAME', 'groupUid', 'currencyUid'],
  'ZCATEGORY': ['uid', 'NAME', 'TYPE', 'STATUS', 'pUid', 'C_IS_DEL'],
  'CURRENCY': ['uid', 'ISO', 'MAIN_ISO', 'IS_MAIN_CURRENCY', 'RATE'],
  'ASSETGROUP': ['uid', 'TYPE'],
};

/// The tables the import reads when the file has them.
const Map<String, List<String>> moneyManagerBackupOptional = {
  'TAG': ['uid', 'name', 'isDel'],
  'TX_TAG': ['txUid', 'tagUid', 'isDel'],
};
