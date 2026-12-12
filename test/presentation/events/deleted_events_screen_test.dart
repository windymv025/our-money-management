import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/events/deleted_events_screen.dart';

import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/shell_harness.dart';

const String _path = '/events/deleted';

/// The platforms whose golden files are kept: Windows (local) and Linux
/// (CI).
const Set<String> goldenPlatforms = {'linux', 'windows'};

final AppLocalizations _vi = lookupAppLocalizations(fallbackLocale);

Finder _row(String id) => find.byKey(ValueKey('deleted-event-$id'));
Finder _restore(String id) => find.byKey(ValueKey('deleted-event-restore-$id'));

/// Today is 2026-11-24 10:16 (local): one event deleted 2 days ago, one 20
/// days ago, one 31 days ago (past the window), and a live one.
MemoryLedgerServer _seeded() {
  final server = MemoryLedgerServer();
  seedEvent(server, event('live', name: 'Còn sống'));
  seedEvent(
    server,
    event(
      'recent',
      deletedAt: testNow.subtract(const Duration(days: 2)).toUtc(),
    ),
  );
  seedEvent(
    server,
    event(
      'older',
      name: 'Sinh nhật Bé',
      deletedAt: testNow.subtract(const Duration(days: 20)).toUtc(),
    ),
  );
  seedEvent(
    server,
    event(
      'expired',
      name: 'Quá hạn',
      deletedAt: testNow.subtract(const Duration(days: 31)).toUtc(),
    ),
  );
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
}) => pumpShell(
  tester,
  location: _path,
  size: size,
  textScale: textScale,
  locale: locale,
  households: FakeHouseholdRepository.owner(
    testHousehold(role: role, writeLocked: writeLocked),
  ),
  ledger: MemoryLedgerBackend(server),
);

void main() {
  testWidgets('lists the events that can still be restored, the latest delete '
      'first, with the days left', (tester) async {
    await _pump(tester, _seeded());
    expect(find.byType(DeletedEventsScreen), findsOneWidget);
    expect(_row('live'), findsNothing);
    expect(_row('expired'), findsNothing);
    expect(
      tester.getTopLeft(_row('recent')).dy,
      lessThan(tester.getTopLeft(_row('older')).dy),
    );
    expect(
      find.byKey(const ValueKey('deleted-event-days-recent')),
      findsOneWidget,
    );
    expect(find.text(_vi.eventsDeletedDaysLeft(28)), findsOneWidget);
    expect(find.text(_vi.eventsDeletedDaysLeft(10)), findsOneWidget);
    expect(_restore('recent'), findsOneWidget);
  });

  testWidgets('Khôi phục restores one event, says so and the row leaves the '
      'list', (tester) async {
    final server = _seeded();
    await _pump(tester, server);
    await tester.tap(_restore('recent'));
    await tester.pumpAndSettle();
    final doc = server.document('households/$testHouseholdId/events/recent')!;
    expect(doc['deleted_at'], isNull);
    expect(doc['write_op'], 'restore');
    expect(find.text(_vi.eventsRestored('Đám cưới An')), findsOneWidget);
    expect(_row('recent'), findsNothing);
    expect(_row('older'), findsOneWidget);
  });

  for (final (name, role, locked) in [
    ('a viewer', HouseholdRole.viewer, false),
    ('a locked editor', HouseholdRole.editor, true),
  ]) {
    testWidgets('$name only reads: the rows have no Khôi phục', (tester) async {
      await _pump(tester, _seeded(), role: role, writeLocked: locked);
      expect(_row('recent'), findsOneWidget);
      expect(_restore('recent'), findsNothing);
    });
  }

  testWidgets('nothing deleted: an empty state', (tester) async {
    await _pump(tester, MemoryLedgerServer());
    expect(find.byKey(const ValueKey('deleted-events-empty')), findsOneWidget);
    expect(find.text(_vi.eventsDeletedEmptyTitle), findsOneWidget);
  });

  testWidgets('200% text at 360 px does not overflow, vi and en', (
    tester,
  ) async {
    for (final locale in const [Locale('vi'), Locale('en')]) {
      await _pump(tester, _seeded(), textScale: 2, locale: locale);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('deleted events compact light golden', (tester) async {
    await _pump(tester, _seeded());
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/deleted_events_compact.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
}
