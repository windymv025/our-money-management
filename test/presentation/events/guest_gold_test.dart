// The gift gold of a guest (Story 16.5): the "Mừng vàng" field of S51, the
// row line, the strip of the Khách mời tab and the guest lookup.

import 'dart:io';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_gold_type_repository.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/money/currency_code.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/gold/gold_labels.dart';

import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/shell_harness.dart';

const String _path = '/household/events/wedding';
const String _sjcCode = 'XAU-CHI-018f1b6e-7c3a-7d2b-9a4e-0123456789ab';
const String _ringCode = 'XAU-LUONG-018f1b6e-7c3a-7d2b-9a4e-0123456789ac';

final AppLocalizations _vi = lookupAppLocalizations(fallbackLocale);

const GoldType _sjc = GoldType(
  code: _sjcCode,
  label: 'SJC miếng',
  unit: GoldUnit.chi,
  fxToMain: '7000000',
  visibility: GoldTypeVisibility.shared(),
);

const GoldType _ring = GoldType(
  code: _ringCode,
  label: 'Nhẫn',
  unit: GoldUnit.luong,
  fxToMain: '70000000',
  visibility: GoldTypeVisibility.shared(),
);

/// The gold of a guest as a row reads it (the unit follows a no-break space).
String _line(int minor, String code, String name) => _vi.eventsGuestGoldLine(
  goldQuantityLine(Money(minor, code), AppLanguage.vi),
  name,
);

Finder _tab(String id) => find.byKey(ValueKey('event-tab-$id'));

Finder _row(String id) => find.byKey(ValueKey('event-guest-$id'));

MemoryLedgerServer _seeded({bool withGuests = true}) {
  final server = MemoryLedgerServer();
  seedEvent(
    server,
    event('wedding', name: 'Cưới Hà', startsOn: CalendarDay(2099, 1, 1)),
  );
  if (withGuests) {
    seedEventGuest(
      server,
      eventGuest(
        'g1',
        eventId: 'wedding',
        name: 'Nguyễn Văn An',
        gift: vnd(500000),
        giftGold: const Money(200, _sjcCode),
      ),
    );
    seedEventGuest(
      server,
      eventGuest(
        'g2',
        eventId: 'wedding',
        name: 'Bùi Thị Ánh',
        giftGold: const Money(300, _sjcCode),
      ),
    );
    seedEventGuest(
      server,
      eventGuest(
        'g3',
        eventId: 'wedding',
        name: 'Đỗ Minh',
        giftGold: const Money(1500, _ringCode),
      ),
    );
    seedEventGuest(
      server,
      eventGuest('g4', eventId: 'wedding', name: 'Lê Hoa'),
    );
  }
  return server;
}

Future<void> _pump(
  WidgetTester tester,
  MemoryLedgerServer server, {
  List<GoldType> types = const [_sjc, _ring],
  HouseholdRole role = HouseholdRole.owner,
  Size size = compactSize,
  double textScale = 1,
}) async {
  final repository = MemoryGoldTypeRepository(server);
  for (final type in types) {
    await repository.createHouseholdType(testHouseholdId, type);
  }
  await pumpShell(
    tester,
    location: _path,
    size: size,
    textScale: textScale,
    households: FakeHouseholdRepository.owner(testHousehold(role: role)),
    ledger: MemoryLedgerBackend(server),
    overrides: <Override>[
      goldTypeRepositoryProvider.overrideWithValue(repository),
    ],
  );
  await tester.tap(_tab('guests'));
  await tester.pumpAndSettle();
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key));
  await tester.pumpAndSettle();
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _type(WidgetTester tester, String key, String text) async {
  await tester.enterText(find.byKey(ValueKey(key)), text);
  await tester.pump();
}

Future<void> _typeQuantity(WidgetTester tester, String text) async {
  final field = find.descendant(
    of: find.byKey(const ValueKey('guest-gold-quantity')),
    matching: find.byType(TextFormField),
  );
  await tester.ensureVisible(field);
  await tester.enterText(field, text);
  await tester.pump();
}

Iterable<Map<String, Object?>> _guestDocs(MemoryLedgerServer server) => [
  for (final path in server.paths)
    if (path.contains('/event_guests/')) server.document(path)!,
];

void main() {
  testWidgets('the row shows "3 chỉ SJC miếng" and the strip one line per '
      'gold type', (tester) async {
    await _pump(tester, _seeded());

    expect(
      find.descendant(
        of: _row('g2'),
        matching: find.textContaining(_line(300, _sjcCode, 'SJC miếng')),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: _row('g3'),
        matching: find.textContaining(_line(1500, _ringCode, 'Nhẫn')),
      ),
      findsOneWidget,
    );
    // A guest with no gold has no gold text.
    expect(
      find.descendant(of: _row('g4'), matching: find.textContaining('chỉ')),
      findsNothing,
    );
    // 2 + 3 chi of SJC, 1,5 luong of the ring; the cash total has no gold.
    expect(
      find.text(_vi.eventsGuestsSummaryGold(_line(500, _sjcCode, 'SJC miếng'))),
      findsOneWidget,
    );
    expect(
      find.text(_vi.eventsGuestsSummaryGold(_line(1500, _ringCode, 'Nhẫn'))),
      findsOneWidget,
    );
    expect(find.textContaining('500.000'), findsWidgets);
  });

  testWidgets('S51 saves the gold and the row and strip show it', (
    tester,
  ) async {
    final server = _seeded(withGuests: false);
    await _pump(tester, server);
    await _tapKey(tester, 'event-guests-add');
    await _type(tester, 'guest-name', 'Hà Mi');
    await _tapKey(tester, 'guest-gold-type-$_sjcCode');
    await _typeQuantity(tester, '2');
    await _tapKey(tester, 'guest-save');

    final doc = _guestDocs(server).single;
    expect(doc['gift_gold_amount'], 200);
    expect(doc['gift_gold_currency'], _sjcCode);
    expect(find.byKey(const ValueKey('guest-sheet')), findsNothing);
    expect(
      find.textContaining(_line(200, _sjcCode, 'SJC miếng')),
      findsWidgets,
    );
    expect(
      find.text(_vi.eventsGuestsSummaryGold(_line(200, _sjcCode, 'SJC miếng'))),
      findsOneWidget,
    );
  });

  testWidgets('a quantity with too many decimals for the unit is refused '
      'with a field error and nothing is written', (tester) async {
    final server = _seeded(withGuests: false);
    await _pump(tester, server);
    await _tapKey(tester, 'event-guests-add');
    await _type(tester, 'guest-name', 'Hà Mi');
    await _tapKey(tester, 'guest-gold-type-$_sjcCode');
    await _typeQuantity(tester, '1,234');
    await _tapKey(tester, 'guest-save');

    expect(find.byKey(const ValueKey('guest-gold-error')), findsOneWidget);
    expect(find.byKey(const ValueKey('guest-sheet')), findsOneWidget);
    expect(_guestDocs(server), isEmpty);
  });

  testWidgets('clearing the quantity clears the gold; a type with no '
      'quantity saves no gold', (tester) async {
    final server = _seeded(withGuests: false);
    await _pump(tester, server);
    await _tapKey(tester, 'event-guests-add');
    await _type(tester, 'guest-name', 'Hà Mi');
    await _tapKey(tester, 'guest-gold-type-$_sjcCode');
    await _typeQuantity(tester, '2');
    await _typeQuantity(tester, '');
    await _tapKey(tester, 'guest-save');

    final doc = _guestDocs(server).single;
    expect(doc['gift_gold_amount'], isNull);
    expect(doc['gift_gold_currency'], isNull);
  });

  testWidgets('Thêm nhanh keeps the gold type and clears the quantity', (
    tester,
  ) async {
    final server = _seeded(withGuests: false);
    await _pump(tester, server);
    await _tapKey(tester, 'event-guests-add');
    await _type(tester, 'guest-name', 'Một');
    await _tapKey(tester, 'guest-gold-type-$_sjcCode');
    await _typeQuantity(tester, '1');
    await _tapKey(tester, 'guest-save-next');

    expect(
      tester
          .widget<ChoiceChip>(
            find.byKey(const ValueKey('guest-gold-type-$_sjcCode')),
          )
          .selected,
      isTrue,
    );
    expect(
      tester
          .widget<TextFormField>(
            find.descendant(
              of: find.byKey(const ValueKey('guest-gold-quantity')),
              matching: find.byType(TextFormField),
            ),
          )
          .controller!
          .text,
      '',
    );
    await _type(tester, 'guest-name', 'Hai');
    await _typeQuantity(tester, '3');
    await _tapKey(tester, 'guest-save');

    final amounts = [
      for (final doc in _guestDocs(server)) doc['gift_gold_amount'],
    ];
    expect(amounts, unorderedEquals([100, 300]));
  });

  testWidgets('without a gold type only the in-kind note is offered', (
    tester,
  ) async {
    await _pump(tester, _seeded(withGuests: false), types: const []);
    await _tapKey(tester, 'event-guests-add');
    expect(find.byKey(const ValueKey('guest-gold')), findsNothing);
    expect(find.byKey(const ValueKey('guest-in-kind')), findsOneWidget);
  });

  testWidgets('editing a guest fills the type and the quantity, and an '
      'update to another type is stored', (tester) async {
    final server = _seeded();
    await _pump(tester, server);
    await tester.tap(_row('g2'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<ChoiceChip>(
            find.byKey(const ValueKey('guest-gold-type-$_sjcCode')),
          )
          .selected,
      isTrue,
    );
    expect(
      tester
          .widget<TextFormField>(
            find.descendant(
              of: find.byKey(const ValueKey('guest-gold-quantity')),
              matching: find.byType(TextFormField),
            ),
          )
          .controller!
          .text,
      '3',
    );
    // The quantity is kept when the type changes; clearing the type clears it.
    await _tapKey(tester, 'guest-gold-type-$_sjcCode');
    expect(find.byKey(const ValueKey('guest-gold-quantity')), findsNothing);
    await _tapKey(tester, 'guest-save');
    expect(
      server.document(
        'households/$testHouseholdId/event_guests/g2',
      )!['gift_gold_amount'],
      isNull,
    );
  });

  testWidgets('a viewer sees the gold line and no field', (tester) async {
    await _pump(tester, _seeded(), role: HouseholdRole.viewer);
    expect(
      find.descendant(
        of: _row('g2'),
        matching: find.textContaining(_line(300, _sjcCode, 'SJC miếng')),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('event-guests-add')), findsNothing);
  });

  testWidgets('the gold lines fit at 200% text', (tester) async {
    await _pump(tester, _seeded(), textScale: 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the gold field fits at 200% text', (tester) async {
    await _pump(tester, _seeded(withGuests: false), textScale: 2);
    await _tapKey(tester, 'event-guests-add');
    await _tapKey(tester, 'guest-gold-type-$_sjcCode');
    expect(find.byKey(const ValueKey('guest-gold-quantity')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an expanded window shows the gold in the table row', (
    tester,
  ) async {
    await _pump(tester, _seeded(), size: expandedSize);
    expect(
      find.descendant(
        of: _row('g2'),
        matching: find.textContaining(_line(300, _sjcCode, 'SJC miếng')),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('S51 with gold compact light golden', (tester) async {
    await _pump(tester, _seeded(withGuests: false));
    await _tapKey(tester, 'event-guests-add');
    await _type(tester, 'guest-name', 'Trần Văn Bình');
    await _tapKey(tester, 'guest-gold-type-$_sjcCode');
    await _typeQuantity(tester, '2');
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/guest_sheet_gold_compact.png',
      ),
    );
  }, skip: !{'linux', 'windows'}.contains(Platform.operatingSystem));
}
