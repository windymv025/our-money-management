import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/events/event_excel.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/import_export/xlsx_reader.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/events/event_detail_screen.dart';

import '../../support/fake_file_sharer.dart';
import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/shell_harness.dart';

const String _path = '/household/events/wedding';

/// The platforms whose golden files are kept: Windows (local) and Linux
/// (CI).
const Set<String> goldenPlatforms = {'linux', 'windows'};

final AppLocalizations _vi = lookupAppLocalizations(fallbackLocale);

Finder _tab(String id) => find.byKey(ValueKey('event-tab-$id'));

/// A wedding with a budget of 50.000.000 ₫, two planned costs, a venue, vendor
/// notes and notes; a deleted event.
MemoryLedgerServer _seeded() {
  final server = MemoryLedgerServer();
  seedEvent(
    server,
    event(
      'wedding',
      endsOn: CalendarDay(2026, 12, 21),
      vendorNotes: 'Bếp Việt, 0901 234 567',
      notes: 'Mời họ hàng bên nội',
      budget: const Money(50000000, 'VND'),
      budgetItems: [
        const EventBudgetItem(
          id: 'b1',
          label: 'Tiệc',
          amount: Money(30000000, 'VND'),
        ),
        const EventBudgetItem(
          id: 'b2',
          label: 'Hoa',
          amount: Money(5000000, 'VND'),
        ),
      ],
    ),
  );
  seedEvent(server, event('removed', deletedAt: seededAt));
  return server;
}

Future<GoRouter> _pump(
  WidgetTester tester,
  MemoryLedgerServer server, {
  String location = _path,
  HouseholdRole role = HouseholdRole.owner,
  Size size = compactSize,
  double textScale = 1,
  Locale locale = fallbackLocale,
}) => pumpShell(
  tester,
  location: location,
  size: size,
  textScale: textScale,
  locale: locale,
  households: FakeHouseholdRepository.owner(testHousehold(role: role)),
  ledger: MemoryLedgerBackend(server),
);

void main() {
  testWidgets('the header, the three tabs and the overview with the budget '
      'and the planned costs', (tester) async {
    await _pump(tester, _seeded());

    expect(find.byType(EventDetailBody), findsOneWidget);
    expect(find.text('Đám cưới An'), findsOneWidget);
    expect(find.byKey(const ValueKey('event-header-kind')), findsOneWidget);
    expect(find.text('Cưới'), findsOneWidget);
    expect(find.text('20/12/2026 – 21/12/2026'), findsOneWidget);
    expect(find.text(_vi.eventsTagUpcoming), findsOneWidget);
    expect(find.text('Nhà hàng Hoa Sen'), findsOneWidget);
    for (final id in ['overview', 'costs', 'guests']) {
      expect(_tab(id), findsOneWidget);
    }
    final semantics = tester.ensureSemantics();
    expect(
      tester.getSemantics(_tab('overview')),
      isSemantics(label: 'Tổng quan, tab 1 trên 3, đã chọn', isSelected: true),
    );
    semantics.dispose();
    expect(find.text('50.000.000 ₫'), findsOneWidget);
    expect(find.text(_vi.eventsBudgetItemsTitle), findsOneWidget);
    expect(find.text('Tiệc'), findsOneWidget);
    expect(find.text('30.000.000 ₫'), findsOneWidget);
    expect(find.text('Hoa'), findsOneWidget);
    expect(find.text('5.000.000 ₫'), findsOneWidget);
  });

  testWidgets('Chi phí shows the planned costs, Khách mời an empty state; '
      'Tổng quan comes back', (tester) async {
    await _pump(tester, _seeded());
    await tester.tap(_tab('costs'));
    await tester.pumpAndSettle();
    // Nothing is linked yet: Thu and Chi at 0, the planned costs waiting.
    expect(find.byKey(const ValueKey('event-costs-empty')), findsNothing);
    expect(find.text(_vi.eventsCostsPlannedHeading), findsOneWidget);
    expect(find.byKey(const ValueKey('event-planned-b1')), findsOneWidget);

    await tester.tap(_tab('guests'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('event-guests-empty')), findsOneWidget);
    expect(find.byKey(const ValueKey('event-costs-empty')), findsNothing);

    await tester.tap(_tab('overview'));
    await tester.pumpAndSettle();
    expect(find.text('Tiệc'), findsOneWidget);
  });

  testWidgets('tapping the venue opens the sheet with the vendor notes and '
      'the notes', (tester) async {
    await _pump(tester, _seeded());
    await tester.tap(find.byKey(const ValueKey('event-header-venue')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('event-info-sheet')), findsOneWidget);
    expect(find.text('Bếp Việt, 0901 234 567'), findsOneWidget);
    expect(find.text('Mời họ hàng bên nội'), findsOneWidget);
  });

  testWidgets('no budget and no planned costs say so', (tester) async {
    final server = MemoryLedgerServer();
    seedEvent(server, event('wedding', venue: ''));
    await _pump(tester, server);
    // No budget: no budget row, no budget-bar.
    expect(find.byKey(const ValueKey('event-summary-budget')), findsNothing);
    expect(find.byKey(const ValueKey('event-budget-bar-bar')), findsNothing);
    expect(find.byKey(const ValueKey('event-summary')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('event-overview-items-none')),
      findsOneWidget,
    );
    // Nothing more to show about the event: no venue row.
    expect(find.byKey(const ValueKey('event-header-venue')), findsNothing);
  });

  testWidgets('the owner has the ⋮ menu with Sửa, which opens the form', (
    tester,
  ) async {
    final router = await _pump(tester, _seeded());
    await tester.tap(find.byKey(const ValueKey('event-detail-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('event-detail-edit')));
    await tester.pumpAndSettle();
    expect(currentPath(router), '/events/edit/wedding');
  });

  testWidgets('the owner has Nhập từ Excel, Xuất Excel and Tải file mẫu in '
      'the menu; Nhập opens the import', (tester) async {
    final router = await _pump(tester, _seeded());
    await tester.tap(find.byKey(const ValueKey('event-detail-more')));
    await tester.pumpAndSettle();
    for (final key in ['edit', 'import', 'export', 'template']) {
      expect(find.byKey(ValueKey('event-detail-$key')), findsOneWidget);
    }
    expect(find.text(_vi.eventsExcelMenuImport), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('event-detail-import')));
    await tester.pumpAndSettle();
    expect(currentPath(router), '/events/import/wedding');
  });

  for (final (name, role, locked) in [
    ('a viewer', HouseholdRole.viewer, false),
    ('a locked editor', HouseholdRole.editor, true),
  ]) {
    testWidgets('$name reads the detail; the menu has only Xuất Excel and '
        'Tải file mẫu', (tester) async {
      final sharer = FakeFileSharer();
      await pumpShell(
        tester,
        location: _path,
        households: FakeHouseholdRepository.owner(
          testHousehold(role: role, writeLocked: locked),
        ),
        ledger: MemoryLedgerBackend(_seeded()),
        fileSharer: sharer,
      );
      expect(find.text('Đám cưới An'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('event-detail-more')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('event-detail-edit')), findsNothing);
      expect(find.byKey(const ValueKey('event-detail-import')), findsNothing);
      expect(find.text(_vi.eventsExcelMenuImport), findsNothing);
      expect(
        find.byKey(const ValueKey('event-detail-template')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('event-detail-export')));
      await tester.pumpAndSettle();
      final file = sharer.lastFiles.single;
      expect(file.name, 'Đám cưới An.xlsx');
      expect(readXlsx(file.bytes).map((sheet) => sheet.name), [
        _vi.eventsExcelSheetSummary,
        _vi.eventsExcelSheetGuests,
        _vi.eventsExcelSheetCosts,
      ]);
    });
  }

  testWidgets('Tải file mẫu from the detail shares the template, and a '
      'failed share says so', (tester) async {
    final sharer = FakeFileSharer()..succeeds = false;
    await pumpShell(
      tester,
      location: _path,
      households: FakeHouseholdRepository.owner(testHousehold()),
      ledger: MemoryLedgerBackend(_seeded()),
      fileSharer: sharer,
    );
    await tester.tap(find.byKey(const ValueKey('event-detail-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('event-detail-template')));
    await tester.pumpAndSettle();

    expect(sharer.lastFiles.single.name, eventTemplateFileName);
    expect(find.text(_vi.eventsExcelTemplateFailed), findsOneWidget);
  });

  for (final id in ['missing', 'removed']) {
    testWidgets('an event that is $id shows "không còn" with a way back', (
      tester,
    ) async {
      final router = await _pump(
        tester,
        _seeded(),
        location: '/household/events/$id',
      );
      expect(find.byKey(const ValueKey('event-gone')), findsOneWidget);
      expect(find.text(_vi.eventsGoneTitle), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('event-gone-back')));
      await tester.pumpAndSettle();
      expect(currentPath(router), '/household/events');
    });
  }

  testWidgets('expanded: the header sits in a column beside the tabs', (
    tester,
  ) async {
    await _pump(tester, _seeded(), size: expandedSize);
    final left = tester.getRect(
      find.byKey(const ValueKey('event-detail-left')),
    );
    final right = tester.getRect(
      find.byKey(const ValueKey('event-detail-right')),
    );
    expect(left.right, lessThanOrEqualTo(right.left));
    expect(find.byKey(const ValueKey('event-header-kind')), findsOneWidget);
    expect(_tab('overview'), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('event-header-kind'))).dx,
      lessThan(tester.getTopLeft(_tab('overview')).dx),
    );
  });

  testWidgets('200% text at 360 px does not overflow, vi and en', (
    tester,
  ) async {
    for (final locale in const [Locale('vi'), Locale('en')]) {
      await _pump(tester, _seeded(), textScale: 2, locale: locale);
      expect(tester.takeException(), isNull);
      await _pump(
        tester,
        _seeded(),
        location: '/household/events/missing',
        textScale: 2,
        locale: locale,
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('S49 compact light golden', (tester) async {
    await _pump(tester, _seeded());
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/event_detail_compact.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));

  testWidgets('S49 expanded light golden', (tester) async {
    await _pump(tester, _seeded(), size: expandedSize);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/event_detail_expanded.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
}
