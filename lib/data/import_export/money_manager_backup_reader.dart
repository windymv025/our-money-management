// Reading a Money Manager backup (`.mmbak`, Story 9.5, FR-30, AD-15, AD-25):
// the bytes the owner picked are opened as a read-only SQLite database held
// in memory, so the file is never copied to disk and never leaves the
// device. Only this folder imports `sqlite3`; what comes out is the plain
// Dart `MoneyManagerBackupDump` that `parseMoneyManagerBackup` maps.

import 'dart:typed_data';

import 'package:our_money/data/import_export/sqlite_loader_io.dart'
    if (dart.library.js_interop) 'package:our_money/data/import_export/sqlite_loader_web.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/import_export/money_manager_backup_dump.dart';
import 'package:our_money/domain/import_export/template_import.dart'
    show ImportFileProblem;
import 'package:sqlite3/common.dart';
import 'package:typed_data/typed_buffers.dart';

/// The 16 bytes every SQLite 3 database starts with.
final Uint8List _sqliteMagic = Uint8List.fromList([
  ...'SQLite format 3'.codeUnits,
  0,
]);

var _opened = 0;

/// Reads [bytes] as a Money Manager backup into a dump of its tables.
///
/// A file that is not SQLite 3, or that SQLite cannot open, is
/// [ImportFileProblem.unreadable]; whether it is Money Manager's is decided
/// from the dump by `parseMoneyManagerBackup`. Never throws.
Future<Result<MoneyManagerBackupDump, ImportFileProblem>>
readMoneyManagerBackup(Uint8List bytes) async {
  if (bytes.length < _sqliteMagic.length ||
      !_sqliteMagic.indexed.every((entry) => bytes[entry.$1] == entry.$2)) {
    return const Err(ImportFileProblem.unreadable);
  }
  try {
    final sqlite = await loadSqlite();
    final vfs = InMemoryFileSystem(name: 'money-manager-backup-${_opened++}');
    const path = '/backup.mmbak';
    vfs.fileData[path] = Uint8Buffer()..addAll(bytes);
    sqlite.registerVirtualFileSystem(vfs);
    CommonDatabase? database;
    try {
      database = sqlite.open(path, vfs: vfs.name, mode: OpenMode.readOnly);
      return Ok(_dump(database));
    } finally {
      database?.close();
      sqlite.unregisterVirtualFileSystem(vfs);
      vfs.fileData.clear();
    }
  } on Object {
    // A truncated or crafted file, or SQLite failing to load.
    return const Err(ImportFileProblem.unreadable);
  }
}

MoneyManagerBackupDump _dump(CommonDatabase database) {
  final tables = {
    for (final row in database.select(
      "SELECT name FROM sqlite_master WHERE type = 'table'",
    ))
      row['name'] as String,
  };
  final columns = <String, List<String>>{};
  for (final table in tables) {
    // The table name comes from the file: quote it.
    final quoted = '"${table.replaceAll('"', '""')}"';
    columns[table] = [
      for (final row in database.select('PRAGMA table_info($quoted)'))
        row['name'] as String,
    ];
  }
  final rows = <String, List<Map<String, Object?>>>{};
  final wanted = {
    ...moneyManagerBackupRequired.keys,
    ...moneyManagerBackupOptional.keys,
  };
  for (final table in wanted) {
    final names = columns[table];
    if (names == null) continue;
    final needed = [
      ...?moneyManagerBackupRequired[table],
      ...?moneyManagerBackupOptional[table],
    ];
    // A table missing a needed column is left unread: the domain rejects it.
    if (!needed.every(names.contains)) continue;
    final select = needed.map((name) => '"$name"').join(', ');
    rows[table] = [
      for (final row in database.select('SELECT $select FROM "$table"'))
        {for (final name in needed) name: row[name]},
    ];
  }
  final version = database.select('PRAGMA user_version').first.values.first;
  return MoneyManagerBackupDump(
    userVersion: version is int ? version : 0,
    columns: columns,
    rows: rows,
  );
}
