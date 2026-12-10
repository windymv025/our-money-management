import 'dart:ui' show Size;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/presentation/book/book_calendar.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/book/book_screen.dart';
import 'package:our_money/presentation/book/book_view_switcher.dart';
import 'package:our_money/presentation/book/day_group_header.dart';

import '../../support/book_harness.dart';
import '../../support/fake_household_repository.dart';
import '../../support/fake_user_settings_repository.dart';
import '../../support/shell_harness.dart';

Future<ProviderContainer> _pump(
  WidgetTester tester, {
  required Object? stored,
  Size size = compactSize,
}) async {
  final settings = FakeUserSettingsRepository(
    UserSettings(bookOpeningView: BookOpeningView.fromWire(stored)),
  );
  await pumpShell(
    tester,
    location: '/book',
    size: size,
    settings: settings,
    households: FakeHouseholdRepository.owner(testHousehold()),
    overrides: [TestLedger(bookLedger()).override],
  );
  return ProviderScope.containerOf(tester.element(find.byType(BookBody)));
}

BookViewMode _mode(ProviderContainer container) =>
    container.read(bookSelectionProvider).mode;

void main() {
  group('BookSelection.applyOpeningView', () {
    testWidgets('calendar: the first open of the Sổ shows Lịch', (
      tester,
    ) async {
      final container = await _pump(tester, stored: 'calendar');

      expect(_mode(container), BookViewMode.calendar);
      expect(find.byType(BookCalendar), findsOneWidget);
      expect(find.byType(BookViewSwitcher), findsOneWidget);
    });

    testWidgets('day, unknown or missing values: the Sổ opens on Ngày', (
      tester,
    ) async {
      for (final stored in <Object?>['day', 'zzz', null]) {
        final container = await _pump(tester, stored: stored);
        expect(_mode(container), BookViewMode.day, reason: '$stored');
        expect(find.byType(DayGroupHeader), findsWidgets);
      }
    });

    testWidgets('a later switch of the user is never overridden', (
      tester,
    ) async {
      final container = await _pump(tester, stored: 'calendar');
      container
          .read(bookSelectionProvider.notifier)
          .selectMode(BookViewMode.week);
      await tester.pumpAndSettle();
      expect(_mode(container), BookViewMode.week);

      // Rebuilding the body (away and back) keeps the user's view.
      container
          .read(bookSelectionProvider.notifier)
          .applyOpeningView(BookOpeningView.calendar);
      await tester.pumpAndSettle();
      expect(_mode(container), BookViewMode.week);
    });

    testWidgets('only the untouched default choice is replaced', (
      tester,
    ) async {
      final container = await _pump(tester, stored: 'day');
      final selection = container.read(bookSelectionProvider.notifier);
      expect(selection.openingViewApplied, isTrue);
      selection
        ..selectMode(BookViewMode.week)
        ..applyOpeningView(BookOpeningView.calendar);

      expect(_mode(container), BookViewMode.week);
    });

    testWidgets('expanded: no change, S14 shows its table', (tester) async {
      final container = await _pump(
        tester,
        stored: 'calendar',
        size: expandedSize,
      );

      expect(_mode(container), BookViewMode.day);
      expect(find.byType(BookViewSwitcher), findsNothing);
      expect(
        container.read(bookSelectionProvider.notifier).openingViewApplied,
        isFalse,
      );
    });
  });
}
