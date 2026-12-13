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
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/events/events_screen.dart';
import 'package:our_money/presentation/household/household_hub.dart';
import 'package:our_money/presentation/shell/app_destination.dart';

import '../../support/fake_connectivity_service.dart';
import '../../support/fake_file_sharer.dart';
import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/shell_harness.dart';

const String _path = '/household/events';

/// The platforms whose golden files are kept: Windows (local) and Linux
/// (CI).
const Set<String> goldenPlatforms = {'linux', 'windows'};

final AppLocalizations _vi = lookupAppLocalizations(fallbackLocale);

Finder _row(String id) => find.byKey(ValueKey('events-row-$id'));

/// The title of a group: the header text (the same words are row tags too).
Finder _title(String text) => find.ancestor(
  of: find.text(text),
  matching: find.byWidgetPredicate(
    (widget) => widget is Semantics && widget.properties.header == true,
  ),
);

Finder get _create => find.byKey(const ValueKey('events-create'));

/// Today is 2026-11-24. Two upcoming events (one happening now), a planned
/// event that is over, one marked done (its day not come), and a deleted one.
MemoryLedgerServer _seeded() {
  final server = MemoryLedgerServer();
  for (final e in [
    event('soon'),
    event(
      'now',
      name: 'Sinh nhật Bé',
      eventType: EventType.birthday,
      startsOn: CalendarDay(2026, 11, 24),
      venue: '',
    ),
    event(
      'old',
      name: 'Tân gia Bình',
      eventType: EventType.housewarming,
      startsOn: CalendarDay(2026, 10, 5),
      endsOn: CalendarDay(2026, 10, 6),
    ),
    event(
      'finished',
      name: 'Họp lớp',
      eventType: EventType.other,
      eventTypeLabel: 'Họp lớp',
      startsOn: CalendarDay(2026, 12, 30),
      status: EventStatus.done,
    ),
    event('removed', name: 'Đã xoá', deletedAt: seededAt),
  ]) {
    seedEvent(server, e);
  }
  return server;
}

Future<GoRouter> _pump(
  WidgetTester tester,
  MemoryLedgerServer server, {
  HouseholdRole role = HouseholdRole.owner,
  bool writeLocked = false,
  Size size = compactSize,
  double textScale = 1,
  Locale locale = fallbackLocale,
  String location = _path,
}) => pumpShell(
  tester,
  location: location,
  size: size,
  textScale: textScale,
  locale: locale,
  households: FakeHouseholdRepository.owner(
    testHousehold(role: role, writeLocked: writeLocked),
  ),
  ledger: MemoryLedgerBackend(server),
);

void main() {
  testWidgets('two groups in order, each row with its kind, days, venue and '
      'time tag', (tester) async {
    await _pump(tester, _seeded());

    expect(find.byType(EventsBody), findsOneWidget);
    expect(_title(_vi.eventsGroupUpcoming), findsOneWidget);
    expect(find.text(_vi.eventsGroupPast), findsOneWidget);
    final tops = [
      for (final id in ['now', 'soon', 'finished', 'old'])
        tester.getTopLeft(_row(id)).dy,
    ];
    for (var i = 1; i < tops.length; i++) {
      expect(tops[i - 1], lessThan(tops[i]));
    }
    expect(_row('removed'), findsNothing);

    Finder inRow(String id, String text) =>
        find.descendant(of: _row(id), matching: find.text(text));
    expect(inRow('soon', 'Đám cưới An'), findsOneWidget);
    expect(
      inRow('soon', 'Cưới · 20/12/2026 · Nhà hàng Hoa Sen'),
      findsOneWidget,
    );
    expect(inRow('soon', _vi.eventsTagUpcoming), findsOneWidget);
    expect(inRow('now', _vi.eventsTagOngoing), findsOneWidget);
    expect(inRow('now', 'Sinh nhật · 24/11/2026'), findsOneWidget);
    // A planned event that is over says "Đã qua"; a done one "Đã xong".
    expect(inRow('old', _vi.eventsTagPast), findsOneWidget);
    expect(
      inRow('old', 'Tân gia · 05/10/2026 – 06/10/2026 · Nhà hàng Hoa Sen'),
      findsOneWidget,
    );
    expect(inRow('finished', _vi.eventsTagDone), findsOneWidget);
    expect(
      inRow('finished', 'Họp lớp · 30/12/2026 · Nhà hàng Hoa Sen'),
      findsOneWidget,
    );
    expect(
      tester.getSemantics(_row('soon')),
      matchesSemantics(
        label: 'Đám cưới An, Cưới, 20/12/2026, Sắp tới, chưa có Thu, Chi',
        isButton: true,
        hasTapAction: true,
      ),
    );
  });

  testWidgets('a row opens the detail, for the owner and for a viewer', (
    tester,
  ) async {
    final router = await _pump(tester, _seeded());
    await tester.tap(_row('soon'));
    await tester.pumpAndSettle();
    expect(currentPath(router), '/household/events/soon');

    final viewerRouter = await _pump(
      tester,
      _seeded(),
      role: HouseholdRole.viewer,
    );
    await tester.tap(_row('soon'));
    await tester.pumpAndSettle();
    expect(currentPath(viewerRouter), '/household/events/soon');
  });

  testWidgets('the owner creates; the ⋮ menu opens the deleted events', (
    tester,
  ) async {
    final router = await _pump(tester, _seeded());
    await tester.tap(_create);
    await tester.pumpAndSettle();
    expect(currentPath(router), '/events/new');
    router.pop();
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('events-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('events-menu-deleted')));
    await tester.pumpAndSettle();
    expect(currentPath(router), '/events/deleted');
  });

  testWidgets('every role has Tải file mẫu in the ⋮ menu; it shares the '
      'template and works offline', (tester) async {
    for (final role in [HouseholdRole.owner, HouseholdRole.viewer]) {
      final sharer = FakeFileSharer();
      await pumpShell(
        tester,
        location: _path,
        households: FakeHouseholdRepository.owner(testHousehold(role: role)),
        ledger: MemoryLedgerBackend(_seeded()),
        fileSharer: sharer,
        connectivity: FakeConnectivityService.offline(),
      );
      await tester.tap(find.byKey(const ValueKey('events-more')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('events-menu-template')));
      await tester.pumpAndSettle();
      expect(sharer.lastFiles.single.name, eventTemplateFileName);
    }
  });

  for (final (name, role, locked) in [
    ('a viewer', HouseholdRole.viewer, false),
    ('a locked editor', HouseholdRole.editor, true),
  ]) {
    testWidgets('$name only reads: no create button', (tester) async {
      await _pump(tester, _seeded(), role: role, writeLocked: locked);
      expect(_create, findsNothing);
      expect(_row('soon'), findsOneWidget);
      // Reading the deleted events stays possible.
      expect(find.byKey(const ValueKey('events-more')), findsOneWidget);
    });
  }

  testWidgets('an editor creates too', (tester) async {
    await _pump(tester, _seeded(), role: HouseholdRole.editor);
    expect(_create, findsOneWidget);
  });

  testWidgets('no event: the empty state and the create button for the '
      'owner, the sentence alone for a viewer', (tester) async {
    await _pump(tester, MemoryLedgerServer());
    expect(find.byType(EmptyState), findsOneWidget);
    expect(find.text(_vi.eventsEmptyTitle), findsOneWidget);
    expect(_create, findsOneWidget);

    await _pump(tester, MemoryLedgerServer(), role: HouseholdRole.viewer);
    expect(find.text(_vi.eventsEmptyTitle), findsOneWidget);
    expect(_create, findsNothing);
  });

  testWidgets('only upcoming events: one group, no "past" title', (
    tester,
  ) async {
    final server = MemoryLedgerServer();
    seedEvent(server, event('soon'));
    await _pump(tester, server);
    expect(_title(_vi.eventsGroupUpcoming), findsOneWidget);
    expect(find.text(_vi.eventsGroupPast), findsNothing);
  });

  testWidgets('the hub lists Đám tiệc between Cài đặt Hộ and Danh mục and '
      'opens it', (tester) async {
    expect(
      householdHubItems.indexOf(AppDestination.events),
      householdHubItems.indexOf(AppDestination.householdSettings) + 1,
    );
    expect(
      householdHubItems.indexOf(AppDestination.meals),
      householdHubItems.indexOf(AppDestination.events) + 1,
    );
    expect(
      householdHubItems.indexOf(AppDestination.categories),
      householdHubItems.indexOf(AppDestination.meals) + 1,
    );
    final router = await _pump(
      tester,
      _seeded(),
      location: AppDestination.householdHub.path,
    );
    await tester.tap(find.text(_vi.navEvents));
    await tester.pumpAndSettle();
    expect(currentPath(router), _path);
    expect(find.byType(EventsBody), findsOneWidget);
  });

  testWidgets('200% text at 360 px does not overflow, vi and en', (
    tester,
  ) async {
    for (final locale in const [Locale('vi'), Locale('en')]) {
      await _pump(tester, _seeded(), textScale: 2, locale: locale);
      expect(tester.takeException(), isNull);
      await _pump(tester, MemoryLedgerServer(), textScale: 2, locale: locale);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('English: group titles and tags', (tester) async {
    await _pump(tester, _seeded(), locale: const Locale('en'));
    expect(_title('Upcoming'), findsOneWidget);
    expect(find.text('Past / Done'), findsOneWidget);
    expect(find.text('Happening now'), findsOneWidget);
  });

  testWidgets('S48 compact light golden', (tester) async {
    await _pump(tester, _seeded());
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/events_compact.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));

  testWidgets('S48 expanded light golden', (tester) async {
    await _pump(tester, _seeded(), size: expandedSize);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/events_expanded.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
}
