// The guest lookup of S48 (Story 15.4): a name typed finds the guests of
// every event that is not deleted, without case or diacritics, and a result
// opens S49 on the Khách mời tab filtered by the name.

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';

import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/shell_harness.dart';

final AppLocalizations _vi = lookupAppLocalizations(fallbackLocale);

String _money(int minor) => formatMoney(Money(minor, 'VND'), AppLanguage.vi);

MemoryLedgerServer _seeded() {
  final server = MemoryLedgerServer();
  seedEvent(
    server,
    event('wedding', name: 'Cưới Hà', startsOn: CalendarDay(2027, 3, 20)),
  );
  seedEvent(
    server,
    event('party', name: 'Sinh nhật', startsOn: CalendarDay(2026, 5, 1)),
  );
  seedEvent(
    server,
    event(
      'gone',
      name: 'Đã xoá',
      deletedAt: DateTime.utc(2026, 11),
      startsOn: CalendarDay(2026, 1, 1),
    ),
  );
  seedEventGuest(
    server,
    eventGuest(
      'a1',
      eventId: 'wedding',
      name: 'Nguyễn Văn An',
      relation: 'Bạn chú rể',
      gift: vnd(500000),
      giftInKind: '1 bộ chén',
    ),
  );
  seedEventGuest(
    server,
    eventGuest(
      'a2',
      eventId: 'party',
      name: 'Nguyen van an',
      relation: '',
      gift: vnd(200000),
    ),
  );
  seedEventGuest(
    server,
    eventGuest('a3', eventId: 'gone', name: 'Nguyễn Văn An', gift: vnd(1)),
  );
  seedEventGuest(
    server,
    eventGuest(
      'a4',
      eventId: 'wedding',
      name: 'Nguyễn Văn An (xoá)',
      deletedAt: DateTime.utc(2026, 11),
    ),
  );
  seedEventGuest(
    server,
    eventGuest('b1', eventId: 'wedding', name: 'Lê Bình', gift: vnd(100000)),
  );
  return server;
}

Future<GoRouter> _pump(WidgetTester tester, {Size size = compactSize}) =>
    pumpShell(
      tester,
      location: '/household/events',
      size: size,
      households: FakeHouseholdRepository.owner(testHousehold()),
      ledger: MemoryLedgerBackend(_seeded()),
    );

Future<void> _lookup(WidgetTester tester, String text) async {
  await tester.enterText(find.byKey(const ValueKey('events-lookup')), text);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('finds the guests of every live event without case or '
      'diacritics, with what they gave and where', (tester) async {
    await _pump(tester);

    await _lookup(tester, 'nguyen van an');

    expect(
      find.text(
        _vi.eventsLookupHit(
          'Nguyễn Văn An',
          'Bạn chú rể',
          _vi.eventsLookupInKind(_money(500000), '1 bộ chén'),
          'Cưới Hà',
          '20/03/2027',
        ),
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        _vi.eventsLookupHitNoRelation(
          'Nguyen van an',
          _money(200000),
          'Sinh nhật',
          '01/05/2026',
        ),
      ),
      findsOneWidget,
    );
    // The latest event comes first.
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('events-lookup-hit-a1'))).dy,
      lessThan(
        tester
            .getTopLeft(find.byKey(const ValueKey('events-lookup-hit-a2')))
            .dy,
      ),
    );
    // A deleted event's guest and a deleted guest stay out.
    expect(find.byKey(const ValueKey('events-lookup-hit-a3')), findsNothing);
    expect(find.byKey(const ValueKey('events-lookup-hit-a4')), findsNothing);
    expect(find.byKey(const ValueKey('events-lookup-hit-b1')), findsNothing);
  });

  testWidgets('nothing matches says so; clearing the box brings the events '
      'back', (tester) async {
    await _pump(tester);

    expect(find.byKey(const ValueKey('events-group-upcoming')), findsOneWidget);
    await _lookup(tester, 'zzz');
    expect(find.byKey(const ValueKey('events-lookup-empty')), findsOneWidget);
    expect(find.byKey(const ValueKey('events-group-upcoming')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('events-lookup-clear')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('events-lookup-empty')), findsNothing);
    expect(find.byKey(const ValueKey('events-row-wedding')), findsOneWidget);
  });

  testWidgets('a result opens S49 on the Khách mời tab filtered by the '
      'name', (tester) async {
    final router = await _pump(tester);

    await _lookup(tester, 'nguyen');
    await tester.tap(find.byKey(const ValueKey('events-lookup-hit-a1')));
    await tester.pumpAndSettle();

    expect(router.state.uri.path, '/household/events/wedding');
    expect(router.state.uri.queryParameters, {'guest': 'Nguyễn Văn An'});
    expect(find.byKey(const ValueKey('event-guest-a1')), findsOneWidget);
    // Filtered: the other guest of the wedding is hidden.
    expect(find.byKey(const ValueKey('event-guest-b1')), findsNothing);
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('event-guests-search')))
          .controller!
          .text,
      'Nguyễn Văn An',
    );
  });

  testWidgets('works on an expanded window', (tester) async {
    await _pump(tester, size: expandedSize);

    await _lookup(tester, 'binh');
    expect(find.byKey(const ValueKey('events-lookup-hit-b1')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
