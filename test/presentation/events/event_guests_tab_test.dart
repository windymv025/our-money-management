// The Khách mời tab of S49 and the guest sheet S51 (Story 15.4): the strip,
// search, filters and sort, quick add, change, delete with undo, what a
// viewer sees, the gift in kind and a long list.

import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/events/event_guest.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/segmented_control.dart';
import 'package:our_money/presentation/events/event_guests_tab.dart';

import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/shell_harness.dart';

const String _path = '/household/events/wedding';

final AppLocalizations _vi = lookupAppLocalizations(fallbackLocale);

String _money(int minor) => formatMoney(Money(minor, 'VND'), AppLanguage.vi);

Finder _tab(String id) => find.byKey(ValueKey('event-tab-$id'));

Finder _row(String id) => find.byKey(ValueKey('event-guest-$id'));

MemoryLedgerServer _seeded({int extra = 0, bool withGuests = true}) {
  final server = MemoryLedgerServer();
  // Far in the future, so a new guest starts as "Chưa rõ".
  seedEvent(
    server,
    event('wedding', name: 'Cưới Hà', startsOn: CalendarDay(2099, 1, 1)),
  );
  seedEvent(
    server,
    event('old', name: 'Cưới Lan', startsOn: CalendarDay(2020, 1, 1)),
  );
  seedEventGuest(
    server,
    eventGuest(
      'old-an',
      eventId: 'old',
      name: 'Trần Thị Bích',
      relation: 'Đồng nghiệp',
      gift: vnd(300000),
    ),
  );
  if (withGuests) {
    seedEventGuest(
      server,
      eventGuest(
        'g1',
        eventId: 'wedding',
        name: 'Nguyễn Văn An',
        gift: vnd(500000),
        attendance: GuestAttendance.yes,
        companions: 2,
        giftVia: GiftVia.cash,
        giftInKind: '1 bộ chén',
      ),
    );
    seedEventGuest(
      server,
      eventGuest(
        'g2',
        eventId: 'wedding',
        name: 'Bùi Thị Ánh',
        relation: 'Bạn bè',
        gift: vnd(1000000),
        attendance: GuestAttendance.no,
      ),
    );
    seedEventGuest(
      server,
      eventGuest(
        'g3',
        eventId: 'wedding',
        name: 'Đỗ Minh',
        relation: 'Bạn bè',
        gift: vnd(200000),
      ),
    );
  }
  for (var i = 0; i < extra; i++) {
    seedEventGuest(
      server,
      eventGuest(
        'x${i.toString().padLeft(4, '0')}',
        eventId: 'wedding',
        name: 'Khách $i',
        gift: vnd(i * 1000),
      ),
    );
  }
  return server;
}

Future<GoRouter> _pump(
  WidgetTester tester,
  MemoryLedgerServer server, {
  HouseholdRole role = HouseholdRole.owner,
  Size size = compactSize,
  double textScale = 1,
  String path = _path,
}) async {
  final router = await pumpShell(
    tester,
    location: path,
    size: size,
    textScale: textScale,
    households: FakeHouseholdRepository.owner(testHousehold(role: role)),
    ledger: MemoryLedgerBackend(server),
  );
  await tester.tap(_tab('guests'));
  await tester.pumpAndSettle();
  return router;
}

Future<void> _type(WidgetTester tester, String key, String text) async {
  await tester.enterText(find.byKey(ValueKey(key)), text);
  await tester.pump();
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key));
  await tester.pumpAndSettle();
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// The IDs of the guest rows on screen, top to bottom.
List<String> _order(WidgetTester tester) {
  final rows = tester.widgetList<GuestRow>(find.byType(GuestRow)).toList()
    ..sort(
      (a, b) => tester
          .getTopLeft(_row(a.guest.id))
          .dy
          .compareTo(tester.getTopLeft(_row(b.guest.id)).dy),
    );
  return [for (final row in rows) row.guest.id];
}

void main() {
  testWidgets('the strip counts guests, people who come and the gift money', (
    tester,
  ) async {
    await _pump(tester, _seeded());

    // g1 yes with 2 companions = 3 people; 1.700.000 in all.
    expect(
      find.text(_vi.eventsGuestsSummary(3, 3, _money(1700000))),
      findsOneWidget,
    );
    expect(_order(tester), ['g2', 'g3', 'g1']);
    // Another event's guest never shows.
    expect(_row('old-an'), findsNothing);
  });

  testWidgets('a row shows relation, attendance, the gift in kind with the '
      'redeem icon and the caption rule', (tester) async {
    await _pump(tester, _seeded());

    expect(find.text('1 bộ chén'), findsOneWidget);
    final row = find.descendant(
      of: _row('g1'),
      matching: find.textContaining('Họ hàng'),
    );
    expect(row, findsOneWidget);
    // The in-kind gift is not in the strip: 1.700.000 is gift money only.
    expect(find.textContaining('1.700.000'), findsOneWidget);
    expect(find.textContaining(_vi.eventsGuestCompanions(2)), findsOneWidget);
  });

  testWidgets('search ignores case and diacritics; a filter that keeps '
      'nothing shows "no match" and clears', (tester) async {
    await _pump(tester, _seeded());

    await _type(tester, 'event-guests-search', 'nguyen');
    expect(_order(tester), ['g1']);
    await _type(tester, 'event-guests-search', 'BAN BE');
    expect(_order(tester), ['g2', 'g3']);
    await _type(tester, 'event-guests-search', 'zzz');
    expect(find.byKey(const ValueKey('event-guests-no-match')), findsOneWidget);
    await _tapKey(tester, 'event-guests-clear');
    expect(find.byKey(const ValueKey('event-guests-no-match')), findsNothing);
    expect(_order(tester), ['g2', 'g3', 'g1']);
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('event-guests-search')))
          .controller!
          .text,
      '',
    );
  });

  testWidgets('the relation and attendance chips narrow the list', (
    tester,
  ) async {
    await _pump(tester, _seeded());

    await _tapKey(tester, 'event-guests-filter-relation');
    await tester.tap(find.text('Bạn bè').last);
    await tester.pumpAndSettle();
    expect(_order(tester), ['g2', 'g3']);

    await _tapKey(tester, 'event-guests-filter-attendance');
    await tester.tap(find.text(_vi.eventsGuestAttendanceNo).last);
    await tester.pumpAndSettle();
    expect(_order(tester), ['g2']);
  });

  testWidgets('sort by gift money', (tester) async {
    await _pump(tester, _seeded());

    await _tapKey(tester, 'event-guests-sort');
    await tester.tap(find.text(_vi.eventsGuestsSortGift).last);
    await tester.pumpAndSettle();
    expect(_order(tester), ['g2', 'g1', 'g3']);
  });

  testWidgets('quick add: three guests without leaving the sheet, the '
      'relation kept, the other fields cleared, focus on the name', (
    tester,
  ) async {
    final server = _seeded(withGuests: false);
    await _pump(tester, server);

    expect(find.byKey(const ValueKey('event-guests-empty')), findsOneWidget);
    await _tapKey(tester, 'event-guests-add');
    expect(find.byKey(const ValueKey('guest-sheet')), findsOneWidget);
    // A relation chip for a wedding.
    expect(find.text(_vi.eventsRelationBrideFriend), findsOneWidget);
    await _tapKey(tester, 'guest-relation-${_vi.eventsRelationFriend}');

    for (final (name, gift) in [
      ('Lê Hoa', '500000'),
      ('Phạm Nam', '200000'),
      ('Võ Lan', '1000'),
    ]) {
      await _type(tester, 'guest-name', name);
      await _type(tester, 'guest-gift', gift);
      await _tapKey(tester, 'guest-save-next');
      // Cleared, the relation chip kept, focus back on the name.
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('guest-name')))
            .controller!
            .text,
        '',
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('guest-gift')))
            .controller!
            .text,
        '',
      );
      expect(
        tester
            .widget<ChoiceChip>(
              find.byKey(
                ValueKey('guest-relation-${_vi.eventsRelationFriend}'),
              ),
            )
            .selected,
        isTrue,
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('guest-name')))
            .focusNode!
            .hasFocus,
        isTrue,
      );
    }
    expect(
      server.paths.where((path) => path.contains('/event_guests/')),
      hasLength(3 + 1),
    );
    await _tapKey(tester, 'guest-save');
    // "Lưu" with nothing typed is refused with a field error, no sheet closed.
    expect(find.text(_vi.eventsGuestErrorNameEmpty), findsOneWidget);
    await _type(tester, 'guest-name', 'Hà Mi');
    await _tapKey(tester, 'guest-save');
    expect(find.byKey(const ValueKey('guest-sheet')), findsNothing);
    expect(find.text('Hà Mi'), findsOneWidget);
    expect(
      find.text(_vi.eventsGuestsSummary(4, 0, _money(701000))),
      findsOneWidget,
    );
  });

  testWidgets('the sheet refuses a blank or too long name '
      'with a field error', (tester) async {
    final server = _seeded(withGuests: false);
    await _pump(tester, server);
    await _tapKey(tester, 'event-guests-add');

    await _tapKey(tester, 'guest-save');
    expect(find.text(_vi.eventsGuestErrorNameEmpty), findsOneWidget);
    await _type(tester, 'guest-name', 'x' * 101);
    await _tapKey(tester, 'guest-save');
    expect(find.text(_vi.eventsGuestErrorNameLong), findsOneWidget);
    expect(find.byKey(const ValueKey('guest-sheet')), findsOneWidget);
    await _type(tester, 'guest-name', 'Lê Hoa');
    // 0 is fine.
    await _type(tester, 'guest-gift', '0');
    await _tapKey(tester, 'guest-save');
    expect(find.byKey(const ValueKey('guest-sheet')), findsNothing);
  });

  testWidgets('"000" adds three zeros, the typed relation is offered '
      'next time, the companions stepper stays within 0 to 99', (tester) async {
    final server = _seeded(withGuests: false);
    await _pump(tester, server);
    await _tapKey(tester, 'event-guests-add');

    await _type(tester, 'guest-name', 'Lê Hoa');
    await _type(tester, 'guest-gift', '5');
    await _tapKey(tester, 'guest-gift-thousand');
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('guest-gift')))
          .controller!
          .text,
      '5000',
    );
    await _tapKey(tester, 'guest-companions-less');
    expect(find.text('0'), findsWidgets);
    await _tapKey(tester, 'guest-companions-more');
    await _tapKey(tester, 'guest-companions-more');
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('guest-companions'))).data,
      '2',
    );
    await _tapKey(tester, 'guest-relation-other');
    await _type(tester, 'guest-relation-text', 'Thầy cô');
    await _tapKey(tester, 'guest-save');

    await _tapKey(tester, 'event-guests-add');
    expect(
      find.byKey(const ValueKey('guest-relation-Thầy cô')),
      findsOneWidget,
    );
  });

  testWidgets('a name of another event is suggested with what they gave; '
      'the same name in this event only warns and still saves', (tester) async {
    final server = _seeded();
    await _pump(tester, server);
    await _tapKey(tester, 'event-guests-add');

    await _type(tester, 'guest-name', 'tran thi');
    expect(
      find.text(
        _vi.eventsGuestSuggestion('Trần Thị Bích', _money(300000), 'Cưới Lan'),
      ),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const ValueKey('guest-suggestion-Trần Thị Bích')),
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('guest-name')))
          .controller!
          .text,
      'Trần Thị Bích',
    );
    expect(
      tester
          .widget<ChoiceChip>(
            find.byKey(const ValueKey('guest-relation-Đồng nghiệp')),
          )
          .selected,
      isTrue,
    );

    await _type(tester, 'guest-name', 'nguyen van an');
    expect(find.byKey(const ValueKey('guest-duplicate')), findsOneWidget);
    await _tapKey(tester, 'guest-save');
    expect(find.byKey(const ValueKey('guest-sheet')), findsNothing);
    expect(find.textContaining('nguyen van an'), findsOneWidget);
  });

  testWidgets('a tap opens the sheet to change the guest; the change is '
      'saved', (tester) async {
    await _pump(tester, _seeded());

    await tester.tap(_row('g3'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text(_vi.eventsGuestSheetEdit), findsOneWidget);
    expect(find.byKey(const ValueKey('guest-save-next')), findsNothing);
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('guest-name')))
          .controller!
          .text,
      'Đỗ Minh',
    );
    await _tapKey(tester, 'guest-attendance-yes');
    await _tapKey(tester, 'guest-via-transfer');
    // Tap the chosen way again: cleared.
    await _tapKey(tester, 'guest-via-transfer');
    await _tapKey(tester, 'guest-save');

    await _tapKey(tester, 'event-guests-filter-attendance');
    await tester.tap(find.text(_vi.eventsGuestAttendanceYes).last);
    await tester.pumpAndSettle();
    expect(_order(tester), ['g3', 'g1']);
  });

  testWidgets('a long press then "Xoá" deletes the guest; Hoàn tác brings '
      'it back', (tester) async {
    await _pump(tester, _seeded());

    await tester.longPress(_row('g3'), warnIfMissed: false);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('event-guest-menu-delete')));
    await tester.pumpAndSettle();
    expect(_row('g3'), findsNothing);
    expect(find.text(_vi.eventsGuestDeleted('Đỗ Minh')), findsOneWidget);
    expect(
      find.text(_vi.eventsGuestsSummary(2, 3, _money(1500000))),
      findsOneWidget,
    );

    await tester.tap(find.text(_vi.eventsGuestUndo));
    await tester.pumpAndSettle();
    expect(_row('g3'), findsOneWidget);
    expect(
      find.text(_vi.eventsGuestsSummary(3, 3, _money(1700000))),
      findsOneWidget,
    );
  });

  testWidgets('the delete snackbar lasts 5 seconds', (tester) async {
    await _pump(tester, _seeded());

    await tester.longPress(_row('g3'), warnIfMissed: false);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('event-guest-menu-delete')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final bar = tester.widget<SnackBar>(
      find.byKey(const ValueKey('event-guest-deleted')),
    );
    expect(bar.duration, const Duration(seconds: 5));
    // It goes by itself, though it has an action.
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('event-guest-deleted')), findsNothing);
  });

  testWidgets('a new guest starts as Có from the event day on, also after '
      '"Lưu và thêm tiếp"; before it, as Chưa rõ', (tester) async {
    await _pump(tester, _seeded(), path: '/household/events/old');
    await _tapKey(tester, 'event-guests-add');
    SegmentedControl<GuestAttendance> attendance() =>
        tester.widget<SegmentedControl<GuestAttendance>>(
          find.byType(SegmentedControl<GuestAttendance>),
        );
    expect(attendance().selected, GuestAttendance.yes);

    await _type(tester, 'guest-name', 'Lê Hoa');
    await _tapKey(tester, 'guest-attendance-no');
    await _tapKey(tester, 'guest-save-next');
    expect(attendance().selected, GuestAttendance.yes);
    await _type(tester, 'guest-name', 'Võ Lan');
    await _tapKey(tester, 'guest-save');
    // Both counted: the two new guests come, the older one is unknown.
    expect(
      find.text(_vi.eventsGuestsSummary(3, 1, _money(300000))),
      findsOneWidget,
    );
  });

  testWidgets('a name suggestion fills the relation even after "Khác…"', (
    tester,
  ) async {
    await _pump(tester, _seeded());
    await _tapKey(tester, 'event-guests-add');
    await _tapKey(tester, 'guest-relation-other');
    await _type(tester, 'guest-name', 'tran thi');
    await _tapKey(tester, 'guest-suggestion-Trần Thị Bích');
    expect(find.byKey(const ValueKey('guest-relation-text')), findsNothing);
    await _tapKey(tester, 'guest-save');
    expect(find.text('Đồng nghiệp · Chưa rõ'), findsOneWidget);
  });

  testWidgets('the search and the sort survive a switch of tab', (
    tester,
  ) async {
    await _pump(tester, _seeded());
    await _type(tester, 'event-guests-search', 'ban be');
    await _tapKey(tester, 'event-guests-sort');
    await tester.tap(find.text(_vi.eventsGuestsSortGift).last);
    await tester.pumpAndSettle();
    expect(_order(tester), ['g2', 'g3']);

    await _tapKey(tester, 'event-tab-overview');
    await tester.drag(
      find.byKey(const ValueKey('event-detail-scroll')),
      const Offset(0, 3000),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('event-tab-guests')));
    await tester.pumpAndSettle();

    expect(_order(tester), ['g2', 'g3']);
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('event-guests-search')))
          .controller!
          .text,
      'ban be',
    );
  });

  testWidgets('a failed delete says so', (tester) async {
    final server = _seeded();
    await _pump(tester, server);
    // The event is deleted on another device while the list is open.
    await tester.longPress(_row('g3'), warnIfMissed: false);
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(GuestRow).first),
    );
    final snapshot = container.read(ledgerStoreProvider)!.current.snapshot;
    await container
        .read(eventUseCasesProvider)!
        .delete(snapshot: snapshot, id: 'wedding');
    await tester.tap(find.byKey(const ValueKey('event-guest-menu-delete')));
    await tester.pumpAndSettle();
    expect(find.text(_vi.failureNotFound), findsOneWidget);
  });

  testWidgets('a viewer reads, searches and filters, with no add, edit or '
      'delete', (tester) async {
    await _pump(tester, _seeded(), role: HouseholdRole.viewer);

    expect(find.byKey(const ValueKey('event-guests-add')), findsNothing);
    await _type(tester, 'event-guests-search', 'minh');
    expect(_order(tester), ['g3']);
    await tester.tap(_row('g3'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('guest-sheet')), findsNothing);
    await tester.longPress(_row('g3'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('event-guest-menu-delete')), findsNothing);
  });

  testWidgets('an empty list for a viewer has no add button', (tester) async {
    await _pump(tester, _seeded(withGuests: false), role: HouseholdRole.viewer);

    expect(find.byKey(const ValueKey('event-guests-empty')), findsOneWidget);
    expect(find.byKey(const ValueKey('event-guests-add')), findsNothing);
  });

  testWidgets('1,000 guests build only the rows on screen and search '
      'at once', (tester) async {
    await _pump(tester, _seeded(extra: 1000, withGuests: false));

    expect(
      find.text(_vi.eventsGuestsSummary(1000, 0, _money(499500000))),
      findsOneWidget,
    );
    expect(find.byType(GuestRow).evaluate().length, lessThan(40));
    await _type(tester, 'event-guests-search', 'khach 999');
    expect(_order(tester), ['x0999']);
    await _type(tester, 'event-guests-search', '');
    expect(tester.takeException(), isNull);
  });

  testWidgets('an expanded window shows a table whose titles sort it', (
    tester,
  ) async {
    await _pump(tester, _seeded(), size: expandedSize);

    expect(_order(tester), ['g2', 'g3', 'g1']);
    await _tapKey(tester, 'event-guests-column-gift');
    expect(_order(tester), ['g2', 'g1', 'g3']);
    await _tapKey(tester, 'event-guest-more-g3');
    await tester.tap(find.byKey(const ValueKey('event-guest-menu-delete')));
    await tester.pumpAndSettle();
    expect(_row('g3'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('works at 200% text', (tester) async {
    await _pump(tester, _seeded(), textScale: 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the sheet works at 200% text', (tester) async {
    await _pump(tester, _seeded(withGuests: false), textScale: 2);
    await _tapKey(tester, 'event-guests-add');
    expect(find.byKey(const ValueKey('guest-sheet')), findsOneWidget);
    await _tapKey(tester, 'guest-save');
    expect(tester.takeException(), isNull);
  });

  testWidgets('S49 Khách mời compact light golden', (tester) async {
    await _pump(tester, _seeded());
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/event_guests_compact.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));

  testWidgets('S49 Khách mời expanded light golden', (tester) async {
    await _pump(tester, _seeded(), size: expandedSize);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/event_guests_expanded.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));

  testWidgets('S51 guest sheet compact light golden', (tester) async {
    await _pump(tester, _seeded());
    await _tapKey(tester, 'event-guests-add');
    await _type(tester, 'guest-name', 'Trần Văn Bình');
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/guest_sheet_compact.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
}

/// The platforms whose golden files are kept: Windows (local) and Linux
/// (CI).
const Set<String> goldenPlatforms = {'linux', 'windows'};
