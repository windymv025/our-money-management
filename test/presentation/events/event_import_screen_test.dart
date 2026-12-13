import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/events/event_excel.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/import_export/export_table.dart';
import 'package:our_money/domain/import_export/template_import.dart';
import 'package:our_money/domain/import_export/xlsx_encoder.dart';
import 'package:our_money/domain/import_export/xlsx_reader.dart';
import 'package:our_money/domain/ledger/ledger_store.dart'
    show OptimisticLedgerWriter;
import 'package:our_money/domain/ledger/ledger_writer.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/events/event_excel_labels.dart';
import 'package:our_money/presentation/events/event_import_screen.dart';

import '../../support/book_harness.dart';
import '../../support/fake_connectivity_service.dart';
import '../../support/fake_file_sharer.dart';
import '../../support/fake_household_repository.dart';
import '../../support/fake_import_file_picker.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/shell_harness.dart';

const String _path = '/events/import/wedding';

const Set<String> goldenPlatforms = {'linux', 'windows'};

Finder _key(String key) => find.byKey(ValueKey(key));

late AppLocalizations _vi;

ExportCell _t(String text) => ExportText(text);

const ExportCell _e = ExportEmpty();

/// A filled template in Vietnamese: [guests] and [costs] rows.
Uint8List _file({
  List<List<ExportCell>> guests = const [],
  List<List<ExportCell>> costs = const [],
}) {
  final l = eventExcelLabelsOf(_vi);
  return encodeXlsx([
    ExportTable(
      key: 'guests',
      title: l.guestsSheet,
      headers: [for (final c in EventGuestColumn.values) l.guestColumn(c)],
      rows: guests,
    ),
    ExportTable(
      key: 'costs',
      title: l.costsSheet,
      headers: [for (final c in EventCostColumn.values) l.costColumn(c)],
      rows: costs,
    ),
  ]);
}

List<ExportCell> _guest(
  String name, {
  int gift = 0,
  String relation = 'Họ hàng',
  ExportCell companions = _e,
  ExportCell attendance = _e,
}) => [
  _t(name),
  _t(relation),
  ExportNumber(gift, 0),
  companions,
  attendance,
  _e,
  _e,
  _e,
];

List<ExportCell> _cost(
  int day,
  String content, {
  String category = 'Ăn uống',
  int amount = 1500000,
  String account = 'Ví',
}) => [
  ExportDate(CalendarDay(2026, 12, day)),
  _t(content),
  _t(category),
  _e,
  ExportNumber(amount, 0),
  _t(account),
  _e,
];

MemoryLedgerServer _server() {
  final server = bookServer(const []);
  seedEvent(server, event('wedding'));
  return server;
}

Future<FakeImportFilePicker> _open(
  WidgetTester tester, {
  MemoryLedgerServer? server,
  HouseholdRole role = HouseholdRole.owner,
  bool writeLocked = false,
  FakeFileSharer? sharer,
  FakeConnectivityService? connectivity,
  Size size = compactSize,
  double textScale = 1,
}) async {
  final picker = FakeImportFilePicker();
  await pumpShell(
    tester,
    location: _path,
    size: size,
    textScale: textScale,
    households: FakeHouseholdRepository.owner(
      testHousehold(role: role, writeLocked: writeLocked),
    ),
    ledger: MemoryLedgerBackend(server ?? _server()),
    fileSharer: sharer ?? FakeFileSharer(),
    connectivity: connectivity,
    overrides: [importFilePickerProvider.overrideWithValue(picker)],
  );
  return picker;
}

Iterable<Map<String, Object?>> _docs(MemoryLedgerServer server, String name) =>
    [
      for (final path in server.paths)
        if (path.startsWith('households/$testHouseholdId/$name/'))
          server.document(path)!,
    ];

Future<void> _pick(WidgetTester tester) async {
  await tester.tap(_key('event-import-pick'));
  await tester.pumpAndSettle();
}

Future<void> _run(WidgetTester tester) async {
  await tester.ensureVisible(_key('event-import-run'));
  await tester.pumpAndSettle();
  await tester.tap(_key('event-import-run'));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    _vi = await AppLocalizations.delegate.load(fallbackLocale);
  });

  testWidgets('downloads the template with the household as drop-downs, '
      'also while offline', (tester) async {
    final sharer = FakeFileSharer();
    await _open(
      tester,
      sharer: sharer,
      connectivity: FakeConnectivityService.offline(),
    );

    expect(find.byType(EventImportScreen), findsOneWidget);
    await tester.tap(_key('event-import-download-template'));
    await tester.pumpAndSettle();

    final file = sharer.lastFiles.single;
    expect(file.name, eventTemplateFileName);
    final sheets = readXlsx(file.bytes);
    expect(sheets.map((sheet) => sheet.name), [
      _vi.eventsExcelSheetGuide,
      _vi.eventsExcelSheetGuests,
      _vi.eventsExcelSheetCosts,
      _vi.eventsExcelSheetLists,
    ]);
    final lists = [
      for (final row in sheets.last.rows.skip(1))
        for (final cell in row) cell.value,
    ];
    expect(lists, containsAll(['Ví', 'Techcombank', 'Ăn uống', 'Họ hàng']));
  });

  testWidgets('preview first, nothing written; the rows with a problem say '
      'why; then import, and the same file again adds nothing', (tester) async {
    final server = _server();
    final picker = await _open(tester, server: server);
    picker.pick(
      _file(
        guests: [
          _guest('Nguyễn Văn An', gift: 500000),
          _guest('Trần Bình', companions: const ExportNumber(100, 0)),
          _guest('Lê Cúc', attendance: _t('có thể')),
        ],
        costs: [
          _cost(18, 'Đặt cọc'),
          _cost(19, 'Hoa', category: 'Hoa tươi'),
        ],
      ),
    );

    await _pick(tester);

    final sheetGuests = _vi.eventsExcelSheetGuests;
    expect(find.text(sheetGuests), findsOneWidget);
    expect(find.text(_vi.eventsExcelPreviewRows('1')), findsOneWidget);
    expect(find.text(_vi.eventsExcelPreviewRows('2')), findsOneWidget);
    expect(find.text(_vi.eventsExcelPreviewErrors('2')), findsOneWidget);
    expect(
      find.text(_vi.eventsExcelNewRelations('Họ hàng')),
      findsNothing,
      reason: 'a fixed relation is not new',
    );
    expect(find.text(_vi.eventsExcelCategoriesHeading), findsOneWidget);
    expect(_docs(server, 'event_guests'), isEmpty);
    expect(_docs(server, 'transactions'), isEmpty);
    expect(find.text(_vi.eventsExcelRun('3')), findsOneWidget);
    final problem = _vi.eventsExcelProblemBadCompanions;
    await tester.scrollUntilVisible(
      _key('event-import-error-guests-3'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.text('$sheetGuests · ${_vi.eventsExcelErrorRow('3', problem)}'),
      findsOneWidget,
    );

    await _run(tester);

    expect(find.text(_vi.eventsExcelDone('1', '2')), findsOneWidget);
    final guests = _docs(server, 'event_guests').toList();
    expect(guests.single['name'], 'Nguyễn Văn An');
    expect(guests.single['event_id'], 'wedding');
    expect(guests.single['import_batch_id'], isNotNull);
    final costs = _docs(server, 'transactions').toList();
    expect(costs, hasLength(2));
    for (final cost in costs) {
      expect(cost['event_id'], 'wedding');
      expect(cost['import_batch_id'], guests.single['import_batch_id']);
      expect(cost['account_id'], bookWalletId);
    }

    await tester.tap(_key('event-import-finish'));
    await tester.pumpAndSettle();
    await _pick(tester);

    expect(find.text(_vi.eventsExcelPreviewDuplicates('1')), findsOneWidget);
    expect(find.text(_vi.eventsExcelPreviewDuplicates('2')), findsOneWidget);
    expect(find.text(_vi.eventsExcelPreviewRows('0')), findsNWidgets(2));
    expect(find.text(_vi.eventsExcelNothing), findsOneWidget);
    expect(
      tester.widget<FilledButton>(_key('event-import-run')).onPressed,
      isNull,
    );
    expect(_docs(server, 'event_guests'), hasLength(1));
    expect(_docs(server, 'transactions'), hasLength(2));
  });

  testWidgets('undo: names the guests and costs, deletes them, and the same '
      'file imports them back', (tester) async {
    final server = _server();
    final picker = await _open(tester, server: server);
    final file = _file(
      guests: [_guest('An', gift: 100000), _guest('Bình'), _guest('Cúc')],
      costs: [_cost(18, 'Đặt cọc'), _cost(19, 'Hoa')],
    );
    picker.pick(file);
    await _pick(tester);
    await _run(tester);

    // The end of the import has the button.
    expect(_key('event-import-undo-current'), findsOneWidget);
    await tester.tap(_key('event-import-finish'));
    await tester.pumpAndSettle();
    expect(find.text(_vi.eventsExcelHistoryHeading), findsOneWidget);
    expect(find.text(_vi.eventsExcelHistoryRow('3', '2')), findsOneWidget);

    final undo = find.byWidgetPredicate(
      (widget) =>
          widget.key is ValueKey<String> &&
          (widget.key! as ValueKey<String>).value.startsWith(
            'event-import-undo-',
          ) &&
          widget is TextButton,
    );
    await tester.tap(undo);
    await tester.pumpAndSettle();
    expect(find.text(_vi.eventsExcelUndoConfirmBody('3', '2')), findsOneWidget);
    await tester.tap(_key('event-import-undo-confirm'));
    await tester.pumpAndSettle();

    expect(
      _docs(server, 'event_guests').every((doc) => doc['deleted_at'] != null),
      isTrue,
    );
    expect(_docs(server, 'event_guests'), hasLength(3));
    final deleted = _docs(server, 'transactions');
    expect(deleted, hasLength(2));
    expect(deleted.every((doc) => doc['deleted_at'] != null), isTrue);
    expect(find.text(_vi.eventsExcelHistoryHeading), findsNothing);

    picker.pick(file);
    await _pick(tester);
    expect(find.text(_vi.eventsExcelPreviewRows('3')), findsOneWidget);
    expect(find.text(_vi.eventsExcelPreviewRows('2')), findsOneWidget);
    await _run(tester);

    expect(find.text(_vi.eventsExcelDone('3', '2')), findsOneWidget);
    expect(
      _docs(server, 'event_guests').every((doc) => doc['deleted_at'] == null),
      isTrue,
    );
    expect(
      _docs(server, 'transactions').every((doc) => doc['deleted_at'] == null),
      isTrue,
    );
    expect(_docs(server, 'event_guests'), hasLength(3));
  });

  testWidgets('a name the household lacks can be mapped to an existing '
      'account and category; the owner may create instead', (tester) async {
    final server = _server();
    final picker = await _open(tester, server: server);
    picker.pick(
      _file(
        costs: [_cost(18, 'Hoa', category: 'Hoa tươi', account: 'Két')],
      ),
    );
    await _pick(tester);

    expect(find.text(_vi.eventsExcelAccountsHeading), findsOneWidget);
    expect(find.text(_vi.eventsExcelMapCreate), findsNWidgets(2));
    await tester.tap(
      find.descendant(
        of: _key('event-import-map-account-${importAccountKey('Két')}'),
        matching: find.byType(DropdownButton<String?>),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ví').last);
    await tester.pumpAndSettle();
    await _run(tester);

    expect(find.text(_vi.eventsExcelDone('0', '1')), findsOneWidget);
    final accounts = _docs(server, 'accounts');
    expect(accounts, hasLength(bookAccounts.length));
    final cost = _docs(server, 'transactions').single;
    expect(cost['account_id'], bookWalletId);
    // The owner's new category was made.
    expect(
      _docs(server, 'categories').where((doc) => doc['name'] == 'Hoa tươi'),
      hasLength(1),
    );
  });

  testWidgets('a recorder cannot create: the rows with a new name are '
      'skipped until it is mapped', (tester) async {
    final picker = await _open(tester, role: HouseholdRole.editor);
    picker.pick(
      _file(
        costs: [
          _cost(18, 'Hoa', account: 'Két'),
          _cost(19, 'Cọc'),
        ],
      ),
    );
    await _pick(tester);

    expect(find.text(_vi.eventsExcelCannotCreate), findsOneWidget);
    expect(find.text(_vi.eventsExcelMapChoose), findsOneWidget);
    expect(find.text(_vi.eventsExcelMapCreate), findsNothing);
    expect(find.text(_vi.eventsExcelPreviewRows('1')), findsWidgets);
    expect(find.text(_vi.eventsExcelPreviewErrors('1')), findsOneWidget);
  });

  testWidgets('interrupted after the first chunk: Thử lại continues with the '
      'full counts and no duplicates', (tester) async {
    final server = _server();
    final backend = MemoryLedgerBackend(server);
    final picker = FakeImportFilePicker();
    late _FlakyWriter flaky;
    await pumpShell(
      tester,
      location: _path,
      households: FakeHouseholdRepository.owner(testHousehold()),
      ledger: backend,
      fileSharer: FakeFileSharer(),
      overrides: [
        importFilePickerProvider.overrideWithValue(picker),
        ledgerWriterProvider.overrideWith((ref) {
          final store = ref.watch(ledgerStoreProvider);
          final scope = ref.watch(ledgerScopeProvider);
          if (store == null || scope == null) return null;
          return flaky = _FlakyWriter(
            OptimisticLedgerWriter(
              backend.writer(scope, (id) => store.current.snapshot.account(id)),
              store,
            ),
          );
        }),
      ],
    );
    // A new account (the first chunk), then the guest and the cost.
    picker.pick(
      _file(
        guests: [_guest('An', gift: 100000)],
        costs: [_cost(18, 'Hoa', account: 'Két')],
      ),
    );
    await _pick(tester);
    await _run(tester);

    expect(_key('event-import-stopped'), findsOneWidget);
    expect(_docs(server, 'event_guests'), isEmpty);
    expect(_docs(server, 'transactions'), isEmpty);

    flaky.failing = false;
    await tester.ensureVisible(_key('event-import-retry'));
    await tester.tap(_key('event-import-retry'));
    await tester.pumpAndSettle();

    expect(find.text(_vi.eventsExcelDone('1', '1')), findsOneWidget);
    expect(_docs(server, 'event_guests'), hasLength(1));
    expect(_docs(server, 'transactions'), hasLength(1));
    expect(
      _docs(server, 'accounts').where((doc) => doc['name'] == 'Két'),
      hasLength(1),
    );
    expect(server.paths.toSet(), hasLength(server.paths.length));
  });

  testWidgets('a file that is not an event file says so and offers the '
      'template again', (tester) async {
    final picker = await _open(tester);
    picker.pick(
      encodeXlsx([
        ExportTable(
          key: 'x',
          title: 'Giao dịch',
          headers: const ['A', 'B'],
          rows: const [],
        ),
      ]),
    );

    await _pick(tester);

    expect(find.text(_vi.eventsExcelWrongFormat), findsOneWidget);
    expect(_key('event-import-download-template'), findsOneWidget);
    expect(_key('event-import-pick'), findsOneWidget);
  });

  testWidgets('a cancelled pick changes nothing', (tester) async {
    final picker = await _open(tester);

    await _pick(tester);

    expect(picker.opened, 1);
    expect(_key('event-import-pick'), findsOneWidget);
    expect(_key('event-import-reading'), findsNothing);
  });

  testWidgets('offline: Nhập is off with its reason', (tester) async {
    final picker = await _open(
      tester,
      connectivity: FakeConnectivityService.offline(),
    );
    picker.pick(_file(guests: [_guest('An')]));

    await _pick(tester);

    expect(
      tester.widget<FilledButton>(_key('event-import-run')).onPressed,
      isNull,
    );
    expect(find.text(_vi.eventsExcelOfflineReason), findsOneWidget);
  });

  testWidgets('a viewer cannot pick a file or import', (tester) async {
    await _open(tester, role: HouseholdRole.viewer);

    expect(
      tester.widget<TonalButton>(_key('event-import-pick')).onPressed,
      isNull,
    );
  });

  testWidgets('an event that is gone says so', (tester) async {
    final server = bookServer(const []);
    await _open(tester, server: server);

    expect(_key('event-import-gone'), findsOneWidget);
  });

  testWidgets('✕ goes back', (tester) async {
    final router = await _openRouter(tester);
    await tester.tap(
      find.byTooltip(
        MaterialLocalizations.of(tester.element(find.byType(EventImportScreen)))
            .closeButtonTooltip,
      ),
    );
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/household/events/wedding');
  });

  testWidgets('the preview fits at 200% text on a narrow window', (
    tester,
  ) async {
    final picker = await _open(tester, textScale: 2);
    picker.pick(
      _file(
        guests: [_guest('An', relation: 'Bạn thân')],
        costs: [_cost(18, 'Hoa', category: 'Hoa tươi')],
      ),
    );
    await _pick(tester);
    expect(tester.takeException(), isNull);
    expect(_key('event-import-guests-rows'), findsOneWidget);
  });

  testWidgets('golden: the preview', (tester) async {
    final picker = await _open(tester, size: const Size(400, 900));
    picker.pick(
      _file(
        guests: [
          _guest('Nguyễn Văn An', gift: 500000),
          _guest('Trần Bình', companions: const ExportNumber(100, 0)),
        ],
        costs: [
          _cost(18, 'Đặt cọc'),
          _cost(19, 'Hoa', category: 'Hoa tươi'),
        ],
      ),
    );
    await _pick(tester);

    if (!goldenPlatforms.contains(Platform.operatingSystem)) return;
    await expectLater(
      find.byType(EventImportScreen),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/event_import_preview.png',
      ),
    );
  });
}

Future<GoRouter> _openRouter(WidgetTester tester) => pumpShell(
  tester,
  location: _path,
  households: FakeHouseholdRepository.owner(testHousehold()),
  ledger: MemoryLedgerBackend(_server()),
  fileSharer: FakeFileSharer(),
);

/// A writer that refuses its second write with "needs the network" until
/// [failing] is set to false.
class _FlakyWriter implements LedgerWriter {
  new(this.inner);

  final LedgerWriter inner;
  bool failing = true;
  int calls = 0;

  @override
  Future<Result<List<LedgerBatch>, Failure>> write(
    List<LedgerOperation> operations,
  ) {
    calls++;
    if (failing && calls == 2) {
      return Future.value(const Err(NetworkRequiredFailure()));
    }
    return inner.write(operations);
  }
}
