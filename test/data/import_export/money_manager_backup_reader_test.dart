import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/import_export/money_manager_backup_reader.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/import_export/money_manager_backup_dump.dart';
import 'package:our_money/domain/import_export/template_import.dart';

void main() {
  final sample = File(
    'test/fixtures/money_manager/money_manager_backup_sample.mmbak',
  ).readAsBytesSync();

  Future<MoneyManagerBackupDump> read(Uint8List bytes) async {
    final result = await readMoneyManagerBackup(bytes);
    return (result as Ok<MoneyManagerBackupDump, ImportFileProblem>).value;
  }

  test('reads every table of the sample, read-only, in memory', () async {
    final dump = await read(sample);
    expect(dump.userVersion, 19);
    expect(dump.rows['INOUTCOME'], hasLength(247));
    expect(dump.rows['ASSETS'], hasLength(12));
    expect(dump.rows['ASSETGROUP'], hasLength(12));
    expect(dump.rows['ZCATEGORY'], hasLength(42));
    expect(dump.rows['CURRENCY'], hasLength(3));
    expect(dump.rows['TAG'], hasLength(2));
    expect(dump.rows['TX_TAG'], hasLength(5));
    for (final entry in moneyManagerBackupRequired.entries) {
      expect(dump.columns[entry.key], containsAll(entry.value));
    }
  });

  test('reading twice gives the same dump', () async {
    final first = await read(sample);
    final second = await read(sample);
    expect(second.rows['INOUTCOME']!.first, first.rows['INOUTCOME']!.first);
  });

  test('a file that is not SQLite is unreadable', () async {
    final xlsxLike = Uint8List.fromList([
      0x50,
      0x4b,
      3,
      4,
      ...List.filled(64, 0),
    ]);
    for (final bytes in [xlsxLike, Uint8List(0), Uint8List(8)]) {
      final result = await readMoneyManagerBackup(bytes);
      expect(result, isA<Err<MoneyManagerBackupDump, ImportFileProblem>>());
    }
  });

  test('a truncated SQLite file is unreadable or has no tables', () async {
    final cut = Uint8List.sublistView(sample, 0, 5000);
    final result = await readMoneyManagerBackup(cut);
    if (result case Ok(:final value)) {
      expect(value.rows['INOUTCOME'] ?? const [], isEmpty);
    }
  });
}
