import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/amount/amount_input.dart';
import 'package:our_money/presentation/events/event_form_screen.dart';

import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/shell_harness.dart';

/// The platforms whose golden files are kept: Windows (local) and Linux
/// (CI).
const Set<String> goldenPlatforms = {'linux', 'windows'};

final AppLocalizations _vi = lookupAppLocalizations(fallbackLocale);

Finder _key(String key) => find.byKey(ValueKey(key));
Finder get _save => _key('event-form-save');

Iterable<String> _eventPaths(MemoryLedgerServer server) =>
    server.paths.where((path) => path.contains('/events/'));

Map<String, Object?> _doc(MemoryLedgerServer server, String id) =>
    server.document('households/$testHouseholdId/events/$id')!;

/// A wedding with a budget and two planned costs; a done event and a deleted
/// one that keeps a typed type for the suggestions.
MemoryLedgerServer _seeded({int items = 2}) {
  final server = MemoryLedgerServer();
  seedEvent(
    server,
    event(
      'wedding',
      budget: const Money(50000000, 'VND'),
      budgetItems: [
        for (var i = 1; i <= items; i++)
          EventBudgetItem(
            id: 'b$i',
            label: 'Khoản $i',
            amount: Money(1000000 * i, 'VND'),
          ),
      ],
    ),
  );
  seedEvent(
    server,
    event(
      'reunion',
      name: 'Họp lớp',
      eventType: EventType.other,
      eventTypeLabel: 'Họp lớp cấp 3',
      startsOn: CalendarDay(2026, 10, 1),
    ),
  );
  return server;
}

Future<GoRouter> _pump(
  WidgetTester tester,
  MemoryLedgerServer server, {
  String location = '/events/new',
  HouseholdRole role = HouseholdRole.owner,
  bool writeLocked = false,
  Size size = compactSize,
  double textScale = 1,
  Locale locale = fallbackLocale,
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

Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await _scrollTo(tester, finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _type(WidgetTester tester, String key, String text) async {
  await _scrollTo(tester, _key(key));
  await tester.enterText(_key(key), text);
  await tester.pump();
}

void main() {
  testWidgets('the owner creates an event offline in the shared book: one '
      'document, then back to the list', (tester) async {
    final server = MemoryLedgerServer();
    final router = await _pump(tester, server);
    expect(find.byType(EventFormScreen), findsOneWidget);
    expect(find.text(_vi.eventsFormNewTitle), findsOneWidget);
    // No danger zone, no status button on a new event.
    expect(_key('event-form-delete'), findsNothing);
    expect(_key('event-form-status'), findsNothing);

    await _tap(tester, _key('event-form-type-birthday'));
    await _type(tester, 'event-form-name', '  Sinh nhật bé Na ');
    await _type(tester, 'event-form-venue', 'Nhà ngoại');
    await _tap(tester, _key('event-form-add-item'));
    final itemId = _eventItemIds(tester).single;
    await _type(tester, 'event-form-item-label-$itemId', 'Bánh kem');
    await _type(tester, 'event-form-item-amount-$itemId', '1.200.000');
    await _tap(tester, _save);

    expect(_eventPaths(server), hasLength(1));
    final doc = server.document(_eventPaths(server).single)!;
    expect(doc['name'], 'Sinh nhật bé Na');
    expect(doc['event_type'], 'birthday');
    expect(doc['venue'], 'Nhà ngoại');
    expect(doc['status'], 'planned');
    expect(doc['write_op'], 'create');
    final items = doc['budget_items']! as List;
    expect(items, hasLength(1));
    final item = items.single as Map;
    expect(item['label'], 'Bánh kem');
    expect(item['amount'], 1200000);
    expect(item['category_id'], isNull);
    expect(currentPath(router), '/household/events');
  });

  testWidgets('the budget is typed in the main currency, and the kind '
      '"Loại khác" takes a name, with the kinds used before as suggestions', (
    tester,
  ) async {
    final server = _seeded();
    await _pump(tester, server);
    await _tap(tester, _key('event-form-type-other'));
    expect(_key('event-form-type-label'), findsOneWidget);
    await _tap(tester, _key('event-form-type-suggestion-0'));
    expect(
      tester.widget<TextField>(_key('event-form-type-label')).controller!.text,
      'Họp lớp cấp 3',
    );
    await _type(tester, 'event-form-name', 'Họp lớp 2026');
    await _scrollTo(tester, _key('event-form-budget'));
    tester
        .widget<AmountInput>(_key('event-form-budget'))
        .controller
        .replaceText('50000000', AppLanguage.vi);
    await tester.pump();
    await _tap(tester, _save);

    final fresh = _eventPaths(server).where((p) => !p.endsWith('/wedding'));
    final created = fresh
        .map((path) => server.document(path)!)
        .singleWhere((doc) => doc['name'] == 'Họp lớp 2026');
    expect(created['event_type'], 'other');
    expect(created['event_type_label'], 'Họp lớp cấp 3');
    expect(created['budget_amount'], 50000000);
    expect(created['currency'], 'VND');
  });

  testWidgets('an empty name shows a field error and writes nothing', (
    tester,
  ) async {
    final server = MemoryLedgerServer();
    await _pump(tester, server);
    expect(_key('event-form-name-error'), findsNothing);
    await _tap(tester, _save);
    expect(_key('event-form-name-error'), findsOneWidget);
    expect(find.text(_vi.eventsErrorNameEmpty), findsOneWidget);
    expect(_eventPaths(server), isEmpty);
  });

  testWidgets('an end date before the start shows a field error and writes '
      'nothing', (tester) async {
    final server = MemoryLedgerServer();
    await _pump(tester, server);
    await _type(tester, 'event-form-name', 'Tiệc');
    // Today is 2026-11-24: choose the 10th as the end.
    await _tap(tester, _key('event-form-ends'));
    await tester.tap(find.text('10'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(_key('event-form-ends-error'), findsOneWidget);
    await _tap(tester, _save);
    expect(_eventPaths(server), isEmpty);
    // The end date can be taken off, and the event is saved.
    await _tap(tester, _key('event-form-ends-clear'));
    expect(_key('event-form-ends-error'), findsNothing);
    await _tap(tester, _save);
    expect(_eventPaths(server), hasLength(1));
  });

  testWidgets('a 51st planned cost says why it cannot be added', (
    tester,
  ) async {
    final server = _seeded(items: eventBudgetItemsMax);
    await _pump(tester, server, location: '/events/edit/wedding');
    expect(_eventItemIds(tester), hasLength(eventBudgetItemsMax));
    expect(_key('event-form-items-error'), findsNothing);
    await _tap(tester, _key('event-form-add-item'));
    expect(_key('event-form-items-error'), findsOneWidget);
    expect(find.text(_vi.eventsErrorTooManyItems), findsOneWidget);
    expect(_eventItemIds(tester), hasLength(eventBudgetItemsMax));
    // Removing one clears the message.
    await _tap(tester, _key('event-form-item-remove-b1'));
    expect(_key('event-form-items-error'), findsNothing);
  });

  testWidgets('a wrong item amount is reported and blocks saving', (
    tester,
  ) async {
    final server = _seeded();
    await _pump(tester, server, location: '/events/edit/wedding');
    await _type(tester, 'event-form-item-amount-b1', '12a');
    // The formatter drops the letter; "1,2,3" is a valid whole number for VND,
    // but a lone mark is not.
    await _type(tester, 'event-form-item-amount-b1', '..');
    expect(_key('event-form-item-error-b1'), findsOneWidget);
    final before = _doc(server, 'wedding')['write_id'];
    await _tap(tester, _save);
    expect(_doc(server, 'wedding')['write_id'], before);
  });

  testWidgets('editing fills the form and saves the same document; mark '
      'done and reopen', (tester) async {
    final server = _seeded();
    final router = await _pump(
      tester,
      server,
      location: '/events/edit/wedding',
    );
    expect(find.text(_vi.eventsFormEditTitle), findsOneWidget);
    expect(
      tester.widget<TextField>(_key('event-form-name')).controller!.text,
      'Đám cưới An',
    );
    expect(_eventItemIds(tester), ['b1', 'b2']);
    expect(find.text(_vi.eventsStatusPlanned), findsOneWidget);
    await _type(tester, 'event-form-name', 'Đám cưới Bình');
    await _tap(tester, _key('event-form-status'));
    expect(find.text(_vi.eventsStatusDone), findsOneWidget);
    expect(find.text(_vi.eventsReopen), findsOneWidget);
    await _tap(tester, _save);

    expect(_eventPaths(server), hasLength(2));
    final doc = _doc(server, 'wedding');
    expect(doc['name'], 'Đám cưới Bình');
    expect(doc['status'], 'done');
    expect(doc['write_op'], 'update');
    expect(doc['budget_amount'], 50000000);
    expect(doc['budget_items']! as List, hasLength(2));
    expect(currentPath(router), '/household/events');

    await _pump(tester, server, location: '/events/edit/wedding');
    await _tap(tester, _key('event-form-status'));
    await _tap(tester, _save);
    expect(_doc(server, 'wedding')['status'], 'planned');
  });

  testWidgets('saving without a change writes nothing', (tester) async {
    final server = _seeded();
    await _pump(tester, server, location: '/events/edit/wedding');
    final before = _doc(server, 'wedding')['write_id'];
    await _tap(tester, _save);
    expect(_doc(server, 'wedding')['write_id'], before);
  });

  testWidgets('delete asks first and says how many transactions stay; it '
      'soft-deletes one document and goes back to the list', (tester) async {
    final server = _seeded();
    seedTransaction(
      server,
      expense('t1', amount: const Money(1000, 'VND'), eventId: 'wedding'),
    );
    seedTransaction(
      server,
      income('t2', amount: const Money(2000, 'VND'), eventId: 'wedding'),
    );
    seedTransaction(
      server,
      expense('t3', amount: const Money(3000, 'VND'), eventId: 'reunion'),
    );
    final router = await _pump(
      tester,
      server,
      location: '/events/edit/wedding',
    );
    await _tap(tester, _key('event-form-delete'));
    expect(
      find.text(_vi.eventsDeleteBody(2)),
      findsOneWidget,
      reason: _vi.eventsDeleteBody(2),
    );
    // Cancel keeps it.
    await tester.tap(_key('event-delete-cancel'));
    await tester.pumpAndSettle();
    expect(_doc(server, 'wedding')['deleted_at'], isNull);

    await _tap(tester, _key('event-form-delete'));
    await tester.tap(_key('event-delete-confirm'));
    await tester.pumpAndSettle();
    final doc = _doc(server, 'wedding');
    expect(doc['deleted_at'], isNotNull);
    expect(doc['write_op'], 'delete');
    expect(_eventPaths(server), hasLength(2));
    // The transactions stay as they are.
    expect(
      server.document(
        'households/$testHouseholdId/transactions/t1',
      )!['event_id'],
      'wedding',
    );
    expect(currentPath(router), '/household/events');
    expect(find.text(_vi.eventsDeleted), findsOneWidget);
  });

  testWidgets('closing with unsaved changes asks first', (tester) async {
    final server = MemoryLedgerServer();
    final router = await _pump(tester, server);
    await tester.tap(find.byTooltip('Đóng'));
    await tester.pumpAndSettle();
    // Nothing typed: closes without asking.
    expect(currentPath(router), '/household/events');

    await _pump(tester, server);
    await _type(tester, 'event-form-name', 'Tiệc');
    await tester.tap(find.byTooltip('Đóng'));
    await tester.pumpAndSettle();
    expect(find.text(_vi.discardChangesTitle), findsOneWidget);
    await tester.tap(find.text(_vi.discardChangesKeepEditing));
    await tester.pumpAndSettle();
    expect(find.byType(EventFormScreen), findsOneWidget);
    await tester.tap(find.byTooltip('Đóng'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_vi.discardChangesDiscard));
    await tester.pumpAndSettle();
    expect(currentPath(router), '/household/events');
    expect(_eventPaths(server), isEmpty);
  });

  for (final (name, role, locked) in [
    ('a viewer', HouseholdRole.viewer, false),
    ('a locked editor', HouseholdRole.editor, true),
  ]) {
    testWidgets('$name cannot save or delete', (tester) async {
      final server = _seeded();
      await _pump(
        tester,
        server,
        location: '/events/edit/wedding',
        role: role,
        writeLocked: locked,
      );
      final button = tester.widget<FilledButton>(_save);
      expect(button.onPressed, isNull);
      expect(_key('event-form-delete'), findsNothing);
    });
  }

  testWidgets('an event that is gone shows "không còn"', (tester) async {
    await _pump(tester, _seeded(), location: '/events/edit/missing');
    expect(_key('event-form-gone'), findsOneWidget);
    expect(find.text(_vi.eventsGoneTitle), findsOneWidget);
  });

  testWidgets('200% text at 360 px does not overflow, vi and en', (
    tester,
  ) async {
    for (final locale in const [Locale('vi'), Locale('en')]) {
      await _pump(
        tester,
        _seeded(),
        location: '/events/edit/wedding',
        textScale: 2,
        locale: locale,
      );
      expect(tester.takeException(), isNull);
      await _pump(tester, MemoryLedgerServer(), textScale: 2, locale: locale);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('S50 compact light golden', (tester) async {
    await _pump(tester, _seeded(), location: '/events/edit/wedding');
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/event_form_compact.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));

  testWidgets('S50 expanded light golden', (tester) async {
    await _pump(
      tester,
      _seeded(),
      location: '/events/edit/wedding',
      size: expandedSize,
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'goldens/${Platform.operatingSystem}/event_form_expanded.png',
      ),
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
}

/// The IDs of the planned cost rows on the form, in order.
List<String> _eventItemIds(WidgetTester tester) {
  const prefix = 'event-form-item-label-';
  return [
    for (final element
        in find
            .byWidgetPredicate(
              (widget) =>
                  widget.key is ValueKey<String> &&
                  (widget.key! as ValueKey<String>).value.startsWith(prefix),
            )
            .evaluate())
      (element.widget.key! as ValueKey<String>).value.substring(prefix.length),
  ];
}
