import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/import_export/csv_encoder.dart';
import 'package:our_money/domain/import_export/export_table.dart';
import 'package:our_money/domain/import_export/xlsx_encoder.dart';
import 'package:our_money/services/impl/file_sharer/file_sharer_stub.dart';

/// The share_plus channel, as its Android side answers it.
const MethodChannel _share = MethodChannel('dev.fluttercommunity.plus/share');

/// The path_provider channel, which gives share_plus its temporary folder.
const MethodChannel _paths = MethodChannel('plugins.flutter.io/path_provider');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Directory temp;
  late List<MethodCall> calls;
  Object? answer;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('file_sharer_test');
    calls = [];
    answer = 'dev.fluttercommunity.plus/share/success';
    messenger
      ..setMockMethodCallHandler(_paths, (call) async => temp.path)
      ..setMockMethodCallHandler(_share, (call) async {
        calls.add(call);
        if (answer case final PlatformException error) throw error;
        return answer;
      });
  });

  tearDown(() {
    messenger
      ..setMockMethodCallHandler(_paths, null)
      ..setMockMethodCallHandler(_share, null);
    temp.deleteSync(recursive: true);
  });

  final xlsx = ExportFile(
    name: 'ourmoney-2026-11-01_2026-11-30.xlsx',
    mimeType: xlsxMimeType,
    bytes: Uint8List.fromList([0x50, 0x4B, 1, 2]),
  );
  final csv = ExportFile(
    name: 'ourmoney-2026-11-01_2026-11-30-transactions.csv',
    mimeType: csvMimeType,
    bytes: Uint8List.fromList([...utf8Bom, 0x41]),
  );

  test('opens the share sheet with every file, by its name and type', () async {
    expect(await const SystemFileSharer().share([xlsx, csv]), isTrue);

    final arguments = calls.single.arguments as Map<Object?, Object?>;
    final paths = (arguments['paths']! as List<Object?>).cast<String>();
    expect(
      [for (final path in paths) path.split('/').last],
      [xlsx.name, csv.name],
    );
    expect(arguments['mimeTypes'], [xlsxMimeType, csvMimeType]);
    expect(File(paths.first).readAsBytesSync(), xlsx.bytes);
    expect(File(paths.last).readAsBytesSync(), csv.bytes);
  });

  test('a share sheet closed without sharing still counts as done', () async {
    answer = 'dev.fluttercommunity.plus/share/dismissed';

    expect(await const SystemFileSharer().share([xlsx]), isTrue);
  });

  test('a share that throws is a failure, never an exception', () async {
    answer = PlatformException(code: 'error');

    expect(await const SystemFileSharer().share([xlsx]), isFalse);
  });

  test('nothing to share is a failure, and opens nothing', () async {
    expect(await const SystemFileSharer().share(const []), isFalse);
    expect(calls, isEmpty);
  });
}
