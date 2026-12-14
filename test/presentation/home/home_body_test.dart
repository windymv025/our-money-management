import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_collapsed_groups_repository.dart';
import 'package:our_money/data/memory/memory_ledger_source.dart';
import 'package:our_money/data/memory/memory_ledger_writer.dart';
import 'package:our_money/data/memory/memory_pending_changes_repository.dart';
import 'package:our_money/data/memory/memory_sync_issues_repository.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/ledger/ledger_store.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/period.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/sync/sync_issues.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/account_detail_screen.dart';
import 'package:our_money/presentation/accounts/private_fund_badge.dart';
import 'package:our_money/presentation/book/book_skeleton.dart';
import 'package:our_money/presentation/book/day_group.dart';
import 'package:our_money/presentation/book/day_group_header.dart';
import 'package:our_money/presentation/book/transaction_row.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/hero_card.dart';
import 'package:our_money/presentation/common/record_button.dart';
import 'package:our_money/presentation/home/home_balances.dart';
import 'package:our_money/presentation/home/home_body.dart';
import 'package:our_money/presentation/home/period_card.dart';
import 'package:our_money/presentation/home/quick_record.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/shell/app_sidebar_nav.dart';
import 'package:our_money/presentation/shell/app_top_bar.dart';
import 'package:our_money/presentation/sync/pending_sync_pill.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

import '../../support/book_harness.dart';
import '../../support/fake_home_screen_hint_service.dart';
import '../../support/fake_household_repository.dart';
import '../../support/ledger_fixtures.dart';
import '../../support/ledger_seed.dart';
import '../../support/record_harness.dart';
import '../../support/shell_harness.dart';
import '../../support/sync_issues_fixtures.dart';
import '../../support/theme_harness.dart';

final Finder _topBar = find.byType(AppTopBar);
final Finder _sidebar = find.byType(AppSidebarNav);

/// 0 of [currency] as Home shows it in [language].
String _zero(String currency, AppLanguage language) =>
    formatMoney(Money(0, currency), language);

Finder _inPeriodCard(Finder matching) =>
    find.descendant(of: find.byType(PeriodCard), matching: matching);

/// Pumps Home of [household] (by default [testHousehold], as its owner).
Future<void> _pumpHome(
  WidgetTester tester, {
  CurrentHousehold? household,
  Size size = compactSize,
  Locale locale = const Locale('vi'),
  double textScale = 1,
}) => pumpShell(
  tester,
  size: size,
  locale: locale,
  textScale: textScale,
  households: FakeHouseholdRepository.owner(household),
);

void main() {
  late AppLocalizations vi;
  late AppLocalizations en;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });

  group('the sync status at the top of Home (UX-DR384)', () {
    testWidgets('0 changes waiting: no line, and never "all up to date"', (
      tester,
    ) async {
      await pumpShell(tester, pendingChanges: MemoryPendingChangesRepository());

      expect(find.byType(PendingSyncPill), findsNothing);
      expect(find.byIcon(Symbols.sync_rounded), findsNothing);
      expect(find.textContaining('đồng bộ'), findsNothing);
    });

    testWidgets('2 changes waiting: "2 Giao dịch chờ đồng bộ" first, as one '
        'labelled node; gone again at 0', (tester) async {
      final semantics = tester.ensureSemantics();
      final pending = MemoryPendingChangesRepository(
        count: 2,
        householdId: testHouseholdId,
      );
      await pumpShell(tester, pendingChanges: pending);

      final line = find.text(vi.homePendingSyncCount(2));
      expect(line, findsOneWidget);
      expect(vi.homePendingSyncCount(2), '2 Giao dịch chờ đồng bộ');
      expect(
        find.ancestor(of: line, matching: find.byType(PendingSyncPill)),
        findsOneWidget,
      );
      // Above the first section, the Period card.
      expect(
        tester.getBottomLeft(find.byType(PendingSyncPill)).dy,
        lessThan(tester.getTopLeft(find.byType(PeriodCard)).dy),
      );
      expect(find.bySemanticsLabel(vi.homePendingSyncCount(2)), findsOneWidget);

      pending.count = 0;
      await tester.pumpAndSettle();
      expect(find.byType(PendingSyncPill), findsNothing);
      semantics.dispose();
    });

    testWidgets('expanded: Home and the sidebar each have their line', (
      tester,
    ) async {
      await pumpShell(
        tester,
        size: expandedSize,
        pendingChanges: MemoryPendingChangesRepository(
          count: 2,
          householdId: testHouseholdId,
        ),
      );

      expect(find.text(vi.homePendingSyncCount(2)), findsOneWidget);
      expect(
        find.descendant(
          of: _sidebar,
          matching: find.text(vi.pendingSyncCount(2)),
        ),
        findsOneWidget,
      );
      expect(vi.pendingSyncCount(2), '2 thay đổi chờ đồng bộ');
    });

    testWidgets('in English, with 200% text at 360: nothing overflows', (
      tester,
    ) async {
      await pumpShell(
        tester,
        locale: const Locale('en'),
        textScale: 2,
        pendingChanges: MemoryPendingChangesRepository(
          count: 2,
          householdId: testHouseholdId,
        ),
      );

      expect(find.text(en.homePendingSyncCount(2)), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Home counts only the household shown; the sidebar counts '
        'every household', (tester) async {
      final pending = MemoryPendingChangesRepository()
        ..setCount('019b0000-0000-7000-8000-000000000009', 3);
      await pumpShell(tester, size: expandedSize, pendingChanges: pending);

      expect(find.byType(HomeBody), findsOneWidget);
      expect(find.text(vi.homePendingSyncCount(3)), findsNothing);
      expect(
        find.descendant(
          of: _sidebar,
          matching: find.text(vi.pendingSyncCount(3)),
        ),
        findsOneWidget,
      );

      pending.setCount(testHouseholdId, 2);
      await tester.pumpAndSettle();
      expect(find.text(vi.homePendingSyncCount(2)), findsOneWidget);
      expect(
        find.descendant(
          of: _sidebar,
          matching: find.text(vi.pendingSyncCount(5)),
        ),
        findsOneWidget,
      );
    });

    testWidgets('in Safari on an iPhone, a change waiting for over a day: '
        'the warning band says it, and Home has no line', (tester) async {
      await pumpShell(
        tester,
        pendingChanges: MemoryPendingChangesRepository(
          count: 2,
          householdId: testHouseholdId,
          oldestPendingAt: testNow.subtract(const Duration(hours: 25)),
        ),
        homeScreenHint: FakeHomeScreenHintService(wasShown: true),
      );

      expect(find.text(vi.homePendingSyncCount(2)), findsNothing);
      expect(find.byType(PendingSyncPill), findsNothing);
      expect(find.textContaining(vi.staleSyncWarning(2)), findsOneWidget);
    });
  });

  group('Home of a new household', () {
    testWidgets('the Period card: this period, its day, and 0 everywhere', (
      tester,
    ) async {
      await _pumpHome(tester);

      expect(find.byType(HomeBody), findsOneWidget);
      // Periods from day 1; today is 24 Nov 2026 (testNow). The first line
      // of the card is the heading "Kỳ này".
      expect(
        _inPeriodCard(
          find.text('Kỳ này · 01/11/2026 – 30/11/2026 · Ngày 24/30'),
        ),
        findsOneWidget,
      );
      expect(_inPeriodCard(find.text(vi.homePeriodRemaining)), findsOneWidget);
      expect(_inPeriodCard(find.text(vi.homePeriodIncome)), findsOneWidget);
      expect(_inPeriodCard(find.text(vi.homePeriodExpense)), findsOneWidget);
      expect(
        _inPeriodCard(find.text(_zero('VND', AppLanguage.vi))),
        findsNWidgets(3),
      );
      expect(_inPeriodCard(find.text(vi.scopeNoteLine)), findsOneWidget);
      expect(
        _inPeriodCard(find.byKey(const ValueKey('scope-note-info'))),
        findsOneWidget,
      );
    });

    testWidgets('the period follows the start day and the main currency', (
      tester,
    ) async {
      await _pumpHome(
        tester,
        household: testHousehold(periodStartDay: 5, mainCurrency: 'USD'),
      );

      expect(
        _inPeriodCard(
          find.text('Kỳ này · 05/11/2026 – 04/12/2026 · Ngày 20/30'),
        ),
        findsOneWidget,
      );
      expect(
        _inPeriodCard(find.text(_zero('USD', AppLanguage.vi))),
        findsNWidgets(3),
      );
    });

    testWidgets('a new period start day of the household moves the period '
        'at once (Story 4.1)', (tester) async {
      final households = FakeHouseholdRepository.owner(
        testHousehold(periodStartDay: 5),
      );
      await pumpShell(tester, households: households);
      expect(
        _inPeriodCard(
          find.text('Kỳ này · 05/11/2026 – 04/12/2026 · Ngày 20/30'),
        ),
        findsOneWidget,
      );

      households.emit([testHousehold(periodStartDay: 25)]);
      await tester.pumpAndSettle();

      expect(
        _inPeriodCard(
          find.text('Kỳ này · 25/10/2026 – 24/11/2026 · Ngày 31/31'),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('05/11/2026'), findsNothing);
    });

    testWidgets('in English', (tester) async {
      await _pumpHome(
        tester,
        household: testHousehold(periodStartDay: 5),
        locale: const Locale('en'),
      );

      expect(
        _inPeriodCard(
          find.text('This Period · Nov 5, 2026 – Dec 4, 2026 · Day 20 of 30'),
        ),
        findsOneWidget,
      );
      expect(
        _inPeriodCard(find.text(_zero('VND', AppLanguage.en))),
        findsNWidgets(3),
      );
      expect(find.text(en.emptyMoneyAccountsTitle), findsOneWidget);
      expect(find.text(en.homeCreateMoneyAccount), findsOneWidget);
    });

    testWidgets('the lean card: about 180 tall at 360 × 800, its first line '
        'the heading "Kỳ này", the tiles without an icon (Story 4.13)', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _pumpHome(tester);

      expect(
        tester.getSize(find.byType(PeriodCard)).height,
        lessThanOrEqualTo(270),
      );
      final eyebrow = find.byKey(const ValueKey('period-card-eyebrow'));
      expect(
        tester.getSemantics(eyebrow),
        isSemantics(
          isHeader: true,
          label: 'Kỳ này · 01/11/2026 – 30/11/2026 · Ngày 24/30',
        ),
      );
      // No separate title above the card, no round icon in the tiles.
      expect(
        tester.getTopLeft(find.byType(PeriodCard)).dy,
        lessThan(tester.getTopLeft(eyebrow).dy),
      );
      expect(
        _inPeriodCard(find.byIcon(Symbols.arrow_downward_rounded)),
        findsNothing,
      );
      expect(
        _inPeriodCard(find.byIcon(Symbols.arrow_upward_rounded)),
        findsNothing,
      );
      expect(
        _inPeriodCard(find.byIcon(Symbols.calendar_today_rounded)),
        findsNothing,
      );
      semantics.dispose();
    });

    testWidgets('the info button of the card opens "Con số này gồm gì" and '
        'the focus returns to it', (tester) async {
      await _pumpHome(tester);

      final info = _inPeriodCard(find.byKey(const ValueKey('scope-note-info')));
      await tester.tap(info);
      await tester.pumpAndSettle();
      expect(find.text(vi.scopeNoteSheetTitle), findsOneWidget);
      expect(find.text(vi.scopeNoteFees), findsOneWidget);
      await tester.tap(find.text(vi.commonClose));
      await tester.pumpAndSettle();
      expect(find.text(vi.scopeNoteSheetTitle), findsNothing);
      expect(tester.widget<IconButton>(info).focusNode!.hasFocus, isTrue);
    });

    testWidgets('the lean card holds at 200% text and 320 wide, vi and en', (
      tester,
    ) async {
      for (final locale in AppLocalizations.supportedLocales) {
        await _pumpHome(
          tester,
          size: const Size(320, 800),
          locale: locale,
          textScale: 2,
        );
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets(
      'the Period card is a hero card with chips, a progress bar and a white '
      'scope note (Story 19.4)',
      (tester) async {
        await _pumpHome(tester);

        expect(
          find.descendant(
            of: find.byType(PeriodCard),
            matching: find.byType(HeroCard),
          ),
          findsOneWidget,
        );
        expect(_inPeriodCard(find.byType(HeroChip)), findsNWidgets(2));
        expect(_inPeriodCard(find.byType(HeroProgress)), findsOneWidget);
        final note = tester.widget<Text>(
          _inPeriodCard(find.byKey(const ValueKey('scope-note-line'))),
        );
        expect(
          note.style!.color,
          heroForeground.withValues(alpha: HeroCardTokens.eyebrowOpacity),
        );
      },
    );

    testWidgets(
      'the remaining figure is white on the hero card, in currency-display',
      (tester) async {
        await _pumpHome(tester);

        final figure = tester.widget<Text>(
          _inPeriodCard(find.text(_zero('VND', AppLanguage.vi))).first,
        );
        expect(figure.style!.fontSize, AppTypography.currencyDisplay.fontSize);
        expect(figure.style!.color, heroForeground);
      },
    );

    testWidgets('the income and expense chips: an unsigned 0 in white, '
        'read after the tile label once', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpHome(tester);

      final zeros = tester
          .widgetList<Text>(
            _inPeriodCard(find.text(_zero('VND', AppLanguage.vi))),
          )
          .toList();
      expect(zeros, hasLength(3));
      // The remaining figure first, then the two tiles.
      for (final tile in zeros.skip(1)) {
        expect(tile.style!.color, heroForeground);
      }
      expect(find.semantics.byLabel(RegExp(r'^Thu\s+0 đồng$')), findsOneWidget);
      expect(find.semantics.byLabel(RegExp(r'^Chi\s+0 đồng$')), findsOneWidget);
      expect(find.semantics.byLabel(RegExp('₫')), findsNothing);
      handle.dispose();
    });

    testWidgets(
      'income +, expense −, the remainder signed, all white on the hero',
      (tester) async {
        setUpTestView(tester);
        await tester.pumpWidget(
          themedApp(
            home: Scaffold(
              body: PeriodCard(
                period: currentPeriod(
                  startDay: 1,
                  today: DateTime.utc(2026, 11, 24),
                ),
                currency: 'VND',
                language: AppLanguage.vi,
                income: 5000000,
                expense: 392000,
              ),
            ),
          ),
        );
        Color colorOf(String text) =>
            tester.widget<Text>(_inPeriodCard(find.text(text))).style!.color!;
        // On the hero card every figure is white; the sign carries the
        // meaning.
        expect(colorOf('+5.000.000 ₫'), heroForeground);
        expect(colorOf('−392.000 ₫'), heroForeground);
        expect(colorOf('+4.608.000 ₫'), heroForeground);
      },
    );

    testWidgets('the owner sees "Chưa có Tài khoản tiền" with "Tạo Tài khoản '
        'tiền", which opens the money accounts', (tester) async {
      final router = await pumpShell(
        tester,
        households: FakeHouseholdRepository.owner(),
      );

      expect(find.text(vi.homeBalancesHeading), findsOneWidget);
      final empty = tester.widget<EmptyState>(find.byType(EmptyState));
      expect(empty.title, vi.emptyMoneyAccountsTitle);
      expect(empty.body, vi.homeNoMoneyAccountsOwnerBody);
      expect(find.text(vi.homeNoMoneyAccountsOthersBody), findsNothing);

      await tester.ensureVisible(find.text(vi.homeCreateMoneyAccount));
      await tester.tap(find.text(vi.homeCreateMoneyAccount));
      await tester.pumpAndSettle();

      expect(currentPath(router), '/accounts');
    });

    for (final (name, household) in [
      ('an editor', testHousehold(role: HouseholdRole.editor)),
      (
        'a locked editor',
        testHousehold(role: HouseholdRole.editor, writeLocked: true),
      ),
      ('a viewer', testHousehold(role: HouseholdRole.viewer)),
    ]) {
      testWidgets('$name sees "Chủ hộ chưa tạo Tài khoản tiền", '
          'without the button', (tester) async {
        await _pumpHome(tester, household: household);

        final empty = tester.widget<EmptyState>(find.byType(EmptyState));
        expect(empty.title, vi.emptyMoneyAccountsTitle);
        expect(empty.body, vi.homeNoMoneyAccountsOthersBody);
        expect(empty.action, isNull);
        expect(find.text(vi.homeCreateMoneyAccount), findsNothing);
        expect(find.byType(FilledButton), findsNothing);
        expect(find.byType(PeriodCard), findsOneWidget);
      });
    }

    testWidgets('200% text at 360: nothing overflows', (tester) async {
      await _pumpHome(tester, textScale: 2);
      expect(tester.takeException(), isNull);
      await _pumpHome(tester, textScale: 2, locale: const Locale('en'));
      expect(tester.takeException(), isNull);
    });
  });

  group('"Ghi nhanh" (Story 3.8)', () {
    for (final (name, household) in [
      ('the owner', testHousehold()),
      ('an editor', testHousehold(role: HouseholdRole.editor)),
    ]) {
      testWidgets('$name: "Ghi nhanh" with three buttons, between "Kỳ này" '
          'and "Giao dịch gần đây"', (tester) async {
        await _pumpHome(tester, household: household);

        double top(Finder finder) => tester.getTopLeft(finder).dy;
        final heading = find.text(vi.homeQuickRecordHeading);
        expect(heading, findsOneWidget);
        expect(top(heading), greaterThan(top(find.byType(PeriodCard))));
        expect(
          top(find.text(vi.homeBalancesHeading)),
          greaterThan(top(find.byType(QuickRecordPanel))),
        );
        final expense = find.byKey(const ValueKey('quick-record-expense'));
        final income = find.byKey(const ValueKey('quick-record-income'));
        final transfer = find.byKey(const ValueKey('quick-record-transfer'));
        for (final (tile, text) in [
          (expense, vi.quickEntryExpenseShort),
          (income, vi.quickRecordIncome),
          (transfer, vi.quickEntryTransferShort),
        ]) {
          expect(
            find.descendant(of: tile, matching: find.text(text)),
            findsOneWidget,
          );
          expect(
            tester.getSize(tile).height,
            greaterThanOrEqualTo(QuickEntryTileTokens.minHeight),
          );
        }
        // One row of three equal tiles, `space-sm` apart, one height.
        final rects = [
          for (final tile in [expense, income, transfer]) tester.getRect(tile),
        ];
        expect(rects[0].top, rects[1].top);
        expect(rects[1].top, rects[2].top);
        expect(rects[0].width, closeTo(rects[1].width, 0.01));
        expect(rects[1].width, closeTo(rects[2].width, 0.01));
        expect(rects[0].height, rects[1].height);
        expect(rects[1].height, rects[2].height);
        expect(rects[1].left - rects[0].right, AppSpacing.spaceSm);
        expect(rects[2].left - rects[1].right, AppSpacing.spaceSm);
        // Glyphs: remove, add, sync_alt, 24, weight 400, in the DESIGN
        // colours.
        final icons = [
          for (final tile in [expense, income, transfer])
            tester.widget<Icon>(
              find.descendant(of: tile, matching: find.byType(Icon)),
            ),
        ];
        expect(icons.map((icon) => icon.icon), [
          Symbols.remove_rounded,
          Symbols.add_rounded,
          Symbols.sync_alt_rounded,
        ]);
        final colors = AppColors.defaultLight;
        for (final icon in icons) {
          expect(icon.size, QuickEntryTileTokens.iconGlyphSize);
          expect(icon.weight, QuickEntryTileTokens.iconGlyphWeight);
        }
        expect(icons[0].color, colors.surfaceContainerLowest);
        expect(icons[1].color, colors.incomeText);
        expect(icons[2].color, colors.primary);
        // The old buttons are gone.
        expect(find.byType(RecordButton), findsNothing);
        for (final arrow in [
          Symbols.arrow_upward_rounded,
          Symbols.arrow_downward_rounded,
        ]) {
          expect(
            find.descendant(
              of: find.byType(QuickRecordPanel),
              matching: find.byIcon(arrow),
            ),
            findsNothing,
          );
        }
        // Chi: a tinted tile with a 40% border; Thu and Chuyển: no fill and
        // an `outline-variant` border.
        Material materialOf(Finder tile) => tester.widget<Material>(
          find.descendant(of: tile, matching: find.byType(Material)).first,
        );
        BorderSide sideOf(Finder tile) =>
            (materialOf(tile).shape! as RoundedRectangleBorder).side;
        expect(
          materialOf(expense).color,
          Color.alphaBlend(
            colors.expense.withValues(
              alpha: QuickEntryTileTokens.expenseTileBackgroundOpacity,
            ),
            colors.surfaceContainerLowest,
          ),
        );
        expect(
          sideOf(expense).color,
          colors.expense.withValues(
            alpha: QuickEntryTileTokens.expenseTileBorderOpacity,
          ),
        );
        for (final tile in [income, transfer]) {
          expect(materialOf(tile).color, colors.surfaceContainerLowest);
          expect(sideOf(tile).color, colors.outlineVariant);
        }
        for (final tile in [expense, income, transfer]) {
          expect(sideOf(tile).width, QuickEntryTileTokens.borderWidth);
        }
        final label = tester.widget<Text>(
          find.descendant(
            of: expense,
            matching: find.text(vi.quickEntryExpenseShort),
          ),
        );
        expect(label.style?.fontSize, AppTypography.labelLg.fontSize);
        expect(label.style?.color, colors.expenseText);
      });

      testWidgets('$name: the buttons read "Ghi khoản chi", "Ghi khoản thu" '
          'and "Ghi Chuyển khoản" as buttons', (tester) async {
        final semantics = tester.ensureSemantics();
        await _pumpHome(tester, household: household);
        for (final (key, label) in [
          ('quick-record-expense', vi.quickRecordExpenseSemantics),
          ('quick-record-income', vi.quickRecordIncomeSemantics),
          ('quick-record-transfer', vi.quickRecordTransferSemantics),
        ]) {
          final data = tester.getSemantics(find.byKey(ValueKey(key)));
          expect(data.label, label);
          expect(data.flagsCollection.isButton, isTrue);
          expect(data.flagsCollection.isSelected, ui.Tristate.none);
        }
        semantics.dispose();
      });
    }

    for (final (name, household) in [
      (
        'a locked editor',
        testHousehold(role: HouseholdRole.editor, writeLocked: true),
      ),
      ('a viewer', testHousehold(role: HouseholdRole.viewer)),
    ]) {
      testWidgets('$name: no "Ghi nhanh"', (tester) async {
        await _pumpHome(tester, household: household);
        expect(find.text(vi.homeQuickRecordHeading), findsNothing);
        expect(find.byType(QuickRecordPanel), findsNothing);
        expect(
          find.byKey(const ValueKey('quick-record-transfer')),
          findsNothing,
        );
      });
    }
  });

  testWidgets('dark: the tiles use the dark tint opacities', (tester) async {
    await pumpShell(
      tester,
      brightness: Brightness.dark,
      households: FakeHouseholdRepository.owner(testHousehold()),
    );
    final colors = AppColors.defaultDark;
    Material materialOf(String key) => tester.widget<Material>(
      find
          .descendant(
            of: find.byKey(ValueKey('quick-record-$key')),
            matching: find.byType(Material),
          )
          .first,
    );
    expect(
      materialOf('expense').color,
      Color.alphaBlend(
        colors.expense.withValues(
          alpha: QuickEntryTileTokens.expenseTileBackgroundOpacityDark,
        ),
        colors.surfaceContainerLowest,
      ),
    );
    expect(materialOf('income').color, colors.surfaceContainerLowest);
    final circle = tester.widget<DecoratedBox>(
      find
          .descendant(
            of: find.byKey(const ValueKey('quick-record-income')),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is DecoratedBox &&
                  (widget.decoration as BoxDecoration).shape == BoxShape.circle,
            ),
          )
          .first,
    );
    expect(
      (circle.decoration as BoxDecoration).color,
      colors.income.withValues(alpha: QuickEntryTileTokens.tintOpacityDark),
    );
  });

  group('"Ghi nhanh" goldens (Story 4.20)', () {
    for (final (name, brightness, scale) in [
      ('home_quick_entry_compact_light', Brightness.light, 1.0),
      ('home_quick_entry_compact_dark', Brightness.dark, 1.0),
      ('home_quick_entry_compact_200', Brightness.light, 2.0),
    ]) {
      testWidgets('$name golden', (tester) async {
        await pumpShell(
          tester,
          brightness: brightness,
          textScale: scale,
          households: FakeHouseholdRepository.owner(testHousehold()),
        );
        expect(tester.takeException(), isNull);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/${Platform.operatingSystem}/$name.png'),
        );
      }, skip: !{'linux', 'windows'}.contains(Platform.operatingSystem));
    }
  });

  group('"Chuyển khoản" in "Ghi nhanh" (Story 3.9)', () {
    for (final (name, household) in [
      ('the owner', testHousehold()),
      ('an editor', testHousehold(role: HouseholdRole.editor)),
    ]) {
      testWidgets('$name: the third tile, after Thu, with the swap icon', (
        tester,
      ) async {
        await _pumpHome(tester, household: household);
        final income = find.byKey(const ValueKey('quick-record-income'));
        final transfer = find.byKey(const ValueKey('quick-record-transfer'));
        expect(
          find.descendant(
            of: transfer,
            matching: find.text(vi.quickEntryTransferShort),
          ),
          findsOneWidget,
        );
        expect(tester.getTopLeft(transfer).dy, tester.getTopLeft(income).dy);
        expect(
          tester.getTopLeft(transfer).dx,
          greaterThan(tester.getTopLeft(income).dx),
        );
        final icon = tester.widget<Icon>(
          find.descendant(of: transfer, matching: find.byType(Icon)),
        );
        expect(icon.icon, Symbols.sync_alt_rounded);
        expect(icon.color, AppColors.defaultLight.primary);
        // Opening S11 on the transfer tab: record_transfer_test.dart.
      });
    }

    testWidgets('expanded: three equal tiles in one row, at most 640 wide, '
        'start-aligned, the icon left of the full label', (tester) async {
      await _pumpHome(tester, size: expandedSize);
      final expense = find.byKey(const ValueKey('quick-record-expense'));
      final income = find.byKey(const ValueKey('quick-record-income'));
      final transfer = find.byKey(const ValueKey('quick-record-transfer'));
      final rects = [
        for (final tile in [expense, income, transfer]) tester.getRect(tile),
      ];
      expect(rects[0].top, rects[1].top);
      expect(rects[1].top, rects[2].top);
      expect(rects[0].left, lessThan(rects[1].left));
      expect(rects[1].left, lessThan(rects[2].left));
      expect(rects[0].width, closeTo(rects[1].width, 0.01));
      expect(rects[1].width, closeTo(rects[2].width, 0.01));
      expect(
        rects[2].right - rects[0].left,
        lessThanOrEqualTo(QuickEntryTileTokens.expandedMaxWidth),
      );
      for (final (tile, text) in [
        (expense, vi.quickRecordExpense),
        (income, vi.quickRecordIncome),
        (transfer, vi.recordKindTransfer),
      ]) {
        final label = find.descendant(of: tile, matching: find.text(text));
        expect(label, findsOneWidget);
        expect(
          tester.getSize(tile).height,
          greaterThanOrEqualTo(QuickEntryTileTokens.expandedMinHeight),
        );
        // The icon circle is left of the label.
        final icon = find.descendant(of: tile, matching: find.byType(Icon));
        expect(
          tester.getTopLeft(icon).dx,
          lessThan(tester.getTopLeft(label).dx),
        );
      }
    });

    testWidgets('200% text at 360, in both languages: the three buttons do '
        'not overflow', (tester) async {
      for (final locale in AppLocalizations.supportedLocales) {
        await _pumpHome(tester, locale: locale, textScale: 2);
        expect(tester.takeException(), isNull, reason: '$locale');
        expect(
          find.byKey(const ValueKey('quick-record-transfer')),
          findsOneWidget,
        );
      }
    });
  });

  group('the Period card totals (Story 3.9)', () {
    testWidgets('income and expense of the period without transfers; the '
        'fee is an expense; deleted ones and those of a deleted account are '
        'out', (tester) async {
      final server = MemoryLedgerServer();
      seedAccount(server, account('A', name: 'Techcombank'));
      seedAccount(server, account('B', name: 'MoMo'));
      seedAccount(
        server,
        account('gone', name: 'Cũ', deletedAt: DateTime.utc(2026, 11, 20)),
      );
      final day = CalendarDay(2026, 11, 15);
      for (final transaction in [
        income('salary', amount: vnd(10000000), occurredOn: day),
        expense('food', amount: vnd(392000), occurredOn: day),
        expense('refund', amount: vnd(-25000), occurredOn: day),
        transfer('t', amount: vnd(2000000), occurredOn: day),
        fee('t-fee', transferId: 't', amount: vnd(3300)),
        expense(
          'deleted',
          amount: vnd(50000),
          occurredOn: day,
          deletedAt: DateTime.utc(2026, 11, 16),
        ),
        expense(
          'on-gone',
          amount: vnd(70000),
          occurredOn: day,
          account: owned('gone'),
        ),
        expense(
          'last-period',
          amount: vnd(90000),
          occurredOn: CalendarDay(2026, 10, 31),
        ),
      ]) {
        seedTransaction(server, transaction);
      }
      await pumpShell(
        tester,
        households: FakeHouseholdRepository.owner(),
        ledger: MemoryLedgerBackend(server),
      );

      final card = tester.widget<PeriodCard>(find.byType(PeriodCard));
      expect(card.income, 10000000);
      expect(card.expense, 370300);
      expect(
        _inPeriodCard(
          find.text('+${formatMoney(vnd(9629700), AppLanguage.vi)}'),
        ),
        findsOneWidget,
      );
      expect(_inPeriodCard(find.text(vi.scopeNoteLine)), findsOneWidget);
    });

    testWidgets('a transfer alone leaves both at 0', (tester) async {
      final server = MemoryLedgerServer();
      seedAccount(server, account('A', name: 'Techcombank'));
      seedAccount(server, account('B', name: 'MoMo'));
      seedTransaction(server, transfer('t', amount: vnd(2000000)));
      await pumpShell(
        tester,
        households: FakeHouseholdRepository.owner(),
        ledger: MemoryLedgerBackend(server),
      );
      final card = tester.widget<PeriodCard>(find.byType(PeriodCard));
      expect(card.income, 0);
      expect(card.expense, 0);
    });
  });

  group('Số dư with money accounts (Story 3.4)', () {
    MemoryLedgerServer seeded() {
      final server = MemoryLedgerServer();
      seedGroup(
        server,
        accountGroup('G', name: 'Ngân hàng', defaultForType: AccountType.bank),
      );
      seedGroup(server, accountGroup('E', name: 'Trống', sortOrder: 1));
      seedAccount(
        server,
        account(
          'T',
          name: 'Techcombank',
          groupId: 'G',
          initialBalance: vnd(1000000),
        ),
      );
      seedAccount(
        server,
        account(
          'M',
          name: 'MoMo',
          groupId: 'G',
          hidden: true,
          initialBalance: vnd(300000),
        ),
      );
      return server;
    }

    /// Opens group [name] on Home, one column.
    Future<void> openGroup(WidgetTester tester, String name) async {
      await tester.ensureVisible(find.text(name));
      await tester.tap(find.text(name));
      await tester.pumpAndSettle();
    }

    testWidgets('one row per group, collapsed, with its total; then the total '
        'and "Xem Tài khoản tiền"; no hidden section, no empty group', (
      tester,
    ) async {
      final router = await pumpShell(
        tester,
        households: FakeHouseholdRepository.owner(),
        ledger: MemoryLedgerBackend(seeded()),
      );
      expect(find.byType(HomeBalances), findsOneWidget);
      expect(find.byType(EmptyState), findsNothing);
      expect(find.text(vi.moneyAccountsTotal), findsOneWidget);
      // The hidden MoMo still counts in the total.
      expect(
        find.text(formatMoney(vnd(1300000), AppLanguage.vi)),
        findsWidgets,
      );
      final header = find.byKey(const ValueKey('account-group-header-G'));
      expect(header, findsOneWidget);
      expect(find.text('Ngân hàng'), findsOneWidget);
      // Collapsed by default: no card.
      expect(find.text('Techcombank'), findsNothing);
      expect(
        tester.getSemantics(find.text('Ngân hàng')).value,
        vi.accountSectionCollapsed,
      );
      expect(find.text('MoMo'), findsNothing);
      expect(find.text(vi.accountSectionHidden(1)), findsNothing);
      expect(find.text('Trống'), findsNothing);
      expect(find.text(vi.homeCreateMoneyAccount), findsNothing);
      // After the recent rows, the total and the link come last.
      final total = tester.getTopLeft(find.text(vi.moneyAccountsTotal)).dy;
      expect(total, greaterThan(tester.getTopLeft(header).dy));
      final link = find.byKey(const ValueKey('home-see-accounts'));
      expect(find.text(vi.homeSeeMoneyAccounts), findsOneWidget);
      expect(tester.getTopLeft(link).dy, greaterThan(total));
      await tester.ensureVisible(link);
      await tester.tap(link);
      await tester.pumpAndSettle();
      expect(currentPath(router), '/accounts');
    });

    testWidgets('a tap on a group opens it in place, reads "đã mở", and a '
        'second tap collapses it again', (tester) async {
      final collapsed = MemoryCollapsedGroupsRepository();
      await pumpShell(
        tester,
        households: FakeHouseholdRepository.owner(),
        ledger: MemoryLedgerBackend(seeded()),
        collapsedGroups: collapsed,
      );
      await openGroup(tester, 'Ngân hàng');
      expect(find.text('Techcombank'), findsOneWidget);
      expect(find.text('MoMo'), findsNothing);
      expect(
        tester.getSemantics(find.text('Ngân hàng')).value,
        vi.accountSectionExpanded,
      );
      // Kept for the user, under Home's own key.
      expect(collapsed.stored['test-uid/$testHouseholdId'], {'home:G'});
      await openGroup(tester, 'Ngân hàng');
      expect(find.text('Techcombank'), findsNothing);
      expect(collapsed.stored['test-uid/$testHouseholdId'], isEmpty);
    });

    testWidgets("the user's own private fund: its card with the badge, in "
        "the total; another member's never shows (Story 6.1)", (tester) async {
      final server = seeded();
      seedPrivateAccount(
        server,
        account(
          'P',
          name: 'Tiết kiệm',
          type: AccountType.fund,
          groupId: 'G',
          sortOrder: 5,
          initialBalance: vnd(200000),
          visibility: const AccountVisibility.private(testMembershipId),
        ),
      );
      seedPrivateAccount(
        server,
        account(
          'X',
          name: 'Quỹ của Lan',
          type: AccountType.fund,
          groupId: 'G',
          initialBalance: vnd(900000),
          visibility: const AccountVisibility.private('m-lan'),
        ),
        membershipId: 'm-lan',
      );
      await pumpShell(
        tester,
        households: FakeHouseholdRepository.owner(),
        ledger: MemoryLedgerBackend(server),
      );
      await openGroup(tester, 'Ngân hàng');
      final card = find.byKey(const ValueKey('account-card-P'));
      expect(card, findsOneWidget);
      expect(
        find.descendant(of: card, matching: find.byType(PrivateFundBadge)),
        findsOneWidget,
      );
      expect(find.text('Quỹ của Lan'), findsNothing);
      // 1.000.000 + 300.000 (hidden MoMo) + 200.000; Lan's 900.000 is out.
      expect(
        find.text(formatMoney(vnd(1500000), AppLanguage.vi)),
        findsWidgets,
      );
    });

    for (final role in HouseholdRole.values) {
      testWidgets('${role.name}: a card opens S26 below Home (Story 3.13)', (
        tester,
      ) async {
        final router = await pumpShell(
          tester,
          households: FakeHouseholdRepository.owner(testHousehold(role: role)),
          ledger: MemoryLedgerBackend(seeded()),
        );
        await openGroup(tester, 'Ngân hàng');
        await tester.ensureVisible(find.text('Techcombank'));
        await tester.tap(find.text('Techcombank'));
        await tester.pumpAndSettle();
        expect(currentPath(router), '/home/account/T');
        expect(find.byType(AccountDetailScreen), findsOneWidget);
        expect(
          find.byKey(const ValueKey('account-detail-menu')),
          role == HouseholdRole.owner ? findsOneWidget : findsNothing,
        );

        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        expect(currentPath(router), '/home');
      });
    }

    testWidgets("keeps its own collapsed groups, apart from S24's", (
      tester,
    ) async {
      // S24 has the group collapsed; Home's own key is not stored.
      final collapsed = MemoryCollapsedGroupsRepository()
        ..stored['test-uid/$testHouseholdId'] = {'G'};
      await pumpShell(
        tester,
        households: FakeHouseholdRepository.owner(),
        ledger: MemoryLedgerBackend(seeded()),
        collapsedGroups: collapsed,
      );
      expect(find.text('Ngân hàng'), findsOneWidget);
      expect(find.text('Techcombank'), findsNothing);
      await openGroup(tester, 'Ngân hàng');
      expect(find.text('Techcombank'), findsOneWidget);
      expect(collapsed.stored['test-uid/$testHouseholdId'], {'G', 'home:G'});
    });

    testWidgets('only hidden accounts: the empty state', (tester) async {
      final server = MemoryLedgerServer();
      seedAccount(server, account('M', name: 'MoMo', hidden: true));
      await pumpShell(
        tester,
        households: FakeHouseholdRepository.owner(),
        ledger: MemoryLedgerBackend(server),
      );
      expect(find.byType(HomeBalances), findsNothing);
      expect(find.text(vi.emptyMoneyAccountsTitle), findsOneWidget);
    });

    testWidgets('before the ledger state emits at all: neither the groups '
        'nor the empty state', (tester) async {
      final never = StreamController<LedgerState?>();
      addTearDown(never.close);
      await pumpShell(
        tester,
        households: FakeHouseholdRepository.owner(),
        overrides: [ledgerStateProvider.overrideWith((ref) => never.stream)],
      );
      expect(find.byType(PeriodCard), findsOneWidget);
      expect(find.byType(HomeBalances), findsNothing);
      expect(find.text(vi.emptyMoneyAccountsTitle), findsNothing);
      expect(find.text(vi.homeCreateMoneyAccount), findsNothing);
    });

    testWidgets('while the ledger loads: neither the groups nor the empty '
        'state', (tester) async {
      final server = seeded()..reachable = false;
      await pumpShell(
        tester,
        households: FakeHouseholdRepository.owner(),
        ledger: MemoryLedgerBackend(server),
      );
      expect(find.byType(HomeBalances), findsNothing);
      expect(find.text(vi.emptyMoneyAccountsTitle), findsNothing);
      server.reachable = true;
      await tester.pumpAndSettle();
      expect(find.byType(HomeBalances), findsOneWidget);
    });

    testWidgets('200% text at 360: nothing overflows', (tester) async {
      for (final locale in AppLocalizations.supportedLocales) {
        await pumpShell(
          tester,
          households: FakeHouseholdRepository.owner(),
          ledger: MemoryLedgerBackend(seeded()),
          textScale: 2,
          locale: locale,
        );
        expect(tester.takeException(), isNull);
      }
    });
  });

  group('household switcher and role chip', () {
    testWidgets('compact: in the top bar, with the name and the role', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _pumpHome(tester);

      final switcher = find.descendant(
        of: _topBar,
        matching: find.byType(HouseholdSwitcher),
      );
      expect(switcher, findsOneWidget);
      expect(tester.getSize(switcher).height, greaterThanOrEqualTo(48));
      expect(find.bySemanticsLabel('Hộ: $testHouseholdName'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Vai trò của bạn: ${vi.roleOwner}'),
        findsOneWidget,
      );
      // A button that opens S9 (Story 2.5), with a chevron.
      final node = tester.getSemantics(switcher);
      expect(node.flagsCollection.isButton, isTrue);
      expect(node.hint, vi.householdSwitcherHint);
      expect(
        find.descendant(
          of: switcher,
          matching: find.byIcon(Symbols.expand_more_rounded),
        ),
        findsOneWidget,
      );
      semantics.dispose();
    });

    testWidgets('the chip names each role', (tester) async {
      for (final (role, label) in [
        (HouseholdRole.owner, vi.roleOwner),
        (HouseholdRole.editor, vi.roleEditor),
        (HouseholdRole.viewer, vi.roleViewer),
      ]) {
        await _pumpHome(tester, household: testHousehold(role: role));
        expect(
          find.descendant(
            of: find.byType(RoleChip),
            matching: find.text(label),
          ),
          findsOneWidget,
          reason: role.wireName,
        );
      }
      expect(vi.roleOwner, 'Chủ hộ');
      expect(vi.roleEditor, 'Người ghi');
      expect(vi.roleViewer, 'Người xem');
      expect(en.roleOwner, 'Owner');
      expect(en.roleEditor, 'Recorder');
      expect(en.roleViewer, 'Viewer');
    });

    testWidgets('styles follow DESIGN.md', (tester) async {
      await _pumpHome(tester);
      final colors = AppColors.defaultLight;

      final name = tester.widget<Text>(
        find.descendant(
          of: find.byType(HouseholdSwitcher),
          matching: find.text(testHouseholdName),
        ),
      );
      expect(name.style!.fontSize, AppTypography.labelLg.fontSize);
      expect(name.style!.color, colors.onSurface);
      final icon = tester.widget<Icon>(
        find.descendant(
          of: find.byType(HouseholdSwitcher),
          matching: find.byIcon(Symbols.house_rounded),
        ),
      );
      expect(icon.color, colors.primary);
      final capsule = tester.widget<Material>(
        find
            .descendant(
              of: find.byType(HouseholdSwitcher),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(capsule.color, colors.surfaceContainerLow);
      expect(
        capsule.borderRadius,
        const BorderRadius.all(Radius.circular(AppRadius.full)),
      );

      final chipText = tester.widget<Text>(
        find.descendant(of: find.byType(RoleChip), matching: find.byType(Text)),
      );
      expect(chipText.style!.fontSize, AppTypography.labelMd.fontSize);
      expect(chipText.style!.color, colors.onSurfaceVariant);
      final chip = tester.widget<DecoratedBox>(
        find
            .descendant(
              of: find.byType(RoleChip),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      expect(
        (chip.decoration as BoxDecoration).color,
        colors.surfaceContainerHigh,
      );
    });

    testWidgets('with large text, the chip moves under the switcher', (
      tester,
    ) async {
      await _pumpHome(
        tester,
        household: testHousehold(name: 'Nhà ông bà nội Minh'),
        textScale: 2,
      );
      expect(tester.takeException(), isNull);

      final switcher = tester.getRect(
        find.descendant(of: _topBar, matching: find.byType(HouseholdSwitcher)),
      );
      final chip = tester.getRect(
        find.descendant(of: _topBar, matching: find.byType(RoleChip)),
      );
      expect(chip.top, greaterThanOrEqualTo(switcher.bottom));
    });

    testWidgets('medium: in the top bar too', (tester) async {
      await _pumpHome(tester, size: const Size(800, 900));

      expect(_sidebar, findsNothing);
      expect(
        find.descendant(of: _topBar, matching: find.byType(HouseholdSwitcher)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _topBar, matching: find.text(testHouseholdName)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _topBar, matching: find.text(vi.roleOwner)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _topBar, matching: find.text('OurMoney')),
        findsNothing,
      );
    });

    testWidgets('the switcher and chip stay the page heading', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pumpHome(tester);

      final heading = tester.getSemantics(
        find.descendant(of: _topBar, matching: find.byType(HouseholdIdentity)),
      );
      expect(heading.flagsCollection.isHeader, isTrue);
      final labels = <String>[];
      heading.visitChildren((child) {
        labels.add(child.label);
        return true;
      });
      expect(labels, [
        'Hộ: $testHouseholdName',
        'Vai trò của bạn: ${vi.roleOwner}',
      ]);
      semantics.dispose();
    });

    testWidgets('a child screen has the back button and its title instead', (
      tester,
    ) async {
      await pumpShell(tester, location: '/household/categories');

      expect(
        find.descendant(of: _topBar, matching: find.byType(HouseholdSwitcher)),
        findsNothing,
      );
      expect(find.byType(BackButton), findsOneWidget);
    });

    testWidgets('expanded: at the head of the sidebar, under the app name; '
        'the footer shows the role', (tester) async {
      await _pumpHome(
        tester,
        size: expandedSize,
        household: testHousehold(role: HouseholdRole.editor),
      );

      expect(_topBar, findsNothing);
      final switcher = find.descendant(
        of: _sidebar,
        matching: find.byType(HouseholdSwitcher),
      );
      expect(switcher, findsOneWidget);
      final appName = find.descendant(
        of: _sidebar,
        matching: find.text('OurMoney'),
      );
      expect(
        tester.getTopLeft(switcher).dy,
        greaterThan(tester.getBottomLeft(appName).dy),
      );
      final firstItem = find.descendant(
        of: _sidebar,
        matching: find.text(vi.navHome),
      );
      expect(
        tester.getBottomLeft(switcher).dy,
        lessThan(tester.getTopLeft(firstItem).dy),
      );
      expect(
        find.descendant(of: _sidebar, matching: find.byType(RoleChip)),
        findsOneWidget,
      );
      final footer = tester.widget<SidebarFooter>(find.byType(SidebarFooter));
      expect(footer.account?.role, vi.roleEditor);
    });
  });

  group('the membership is active but the household is not shown', () {
    /// A repository whose user has an active membership, with
    /// [watchHousehold] answered by [answer].
    FakeHouseholdRepository withAnswer(
      Stream<CurrentHousehold?> Function() answer,
    ) => FakeHouseholdRepository.owner()..householdAnswer = answer;

    void expectAppNameInTopBar() {
      expect(
        find.descendant(of: _topBar, matching: find.text('OurMoney')),
        findsOneWidget,
      );
      expect(find.byType(HouseholdSwitcher), findsNothing);
      expect(find.byType(RoleChip), findsNothing);
    }

    testWidgets('while it loads: the app name and a progress ring', (
      tester,
    ) async {
      // Never answers.
      final pending = StreamController<CurrentHousehold?>();
      addTearDown(pending.close);
      await pumpShell(
        tester,
        households: withAnswer(() => pending.stream),
        settle: false,
      );

      expectAppNameInTopBar();
      expect(
        find.descendant(
          of: find.byType(HomeBody),
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );
      expect(find.byType(PeriodCard), findsNothing);
      expect(find.byType(EmptyState), findsNothing);
    });

    for (final (name, answer) in [
      (
        'when it is missing (null)',
        () => Stream<CurrentHousehold?>.value(null),
      ),
      (
        'when it cannot be read',
        () => Stream<CurrentHousehold?>.error(StateError('permission-denied')),
      ),
    ]) {
      testWidgets("$name: the app name and Home's empty state", (tester) async {
        await pumpShell(tester, households: withAnswer(answer));

        expectAppNameInTopBar();
        expect(find.byType(EmptyState), findsOneWidget);
        expect(find.text(vi.emptyHomeTitle), findsOneWidget);
        expect(find.byType(PeriodCard), findsNothing);
        expect(find.byType(CircularProgressIndicator), findsNothing);
      });

      testWidgets('$name, expanded: no switcher, chip or role in the sidebar', (
        tester,
      ) async {
        await pumpShell(
          tester,
          size: expandedSize,
          households: withAnswer(answer),
        );

        expect(
          find.descendant(of: _sidebar, matching: find.text('OurMoney')),
          findsOneWidget,
        );
        expect(find.byType(HouseholdSwitcher), findsNothing);
        expect(find.byType(RoleChip), findsNothing);
        final footer = tester.widget<SidebarFooter>(find.byType(SidebarFooter));
        expect(footer.account?.role, isNull);
        expect(find.text(vi.emptyHomeTitle), findsOneWidget);
      });
    }

    testWidgets('while it loads, expanded: no switcher, chip or role', (
      tester,
    ) async {
      final pending = StreamController<CurrentHousehold?>();
      addTearDown(pending.close);
      await pumpShell(
        tester,
        size: expandedSize,
        households: withAnswer(() => pending.stream),
        settle: false,
      );

      expect(find.byType(HouseholdSwitcher), findsNothing);
      expect(find.byType(RoleChip), findsNothing);
      final footer = tester.widget<SidebarFooter>(find.byType(SidebarFooter));
      expect(footer.account?.role, isNull);
    });

    for (final size in [compactSize, expandedSize]) {
      testWidgets('an error after the household was shown removes it '
          '(${size.width})', (tester) async {
        final answers = StreamController<CurrentHousehold?>();
        addTearDown(answers.close);
        await pumpShell(
          tester,
          size: size,
          households: withAnswer(() => answers.stream),
          settle: false,
        );
        answers.add(testHousehold());
        await tester.pumpAndSettle();
        expect(find.byType(HouseholdSwitcher), findsOneWidget);
        expect(find.byType(PeriodCard), findsOneWidget);

        answers.addError(StateError('permission-denied'));
        await tester.pumpAndSettle();

        expect(find.byType(HouseholdSwitcher), findsNothing);
        expect(find.byType(RoleChip), findsNothing);
        expect(find.byType(PeriodCard), findsNothing);
        expect(find.text(vi.emptyHomeTitle), findsOneWidget);
        if (size == expandedSize) {
          final footer = tester.widget<SidebarFooter>(
            find.byType(SidebarFooter),
          );
          expect(footer.account?.role, isNull);
        } else {
          expect(
            find.descendant(of: _topBar, matching: find.text('OurMoney')),
            findsOneWidget,
          );
        }
      });
    }
  });

  group('the order of Home and its two columns (Story 4.15)', () {
    List<Finder> sections() => [
      find.byType(PeriodCard),
      find.text(vi.homeQuickRecordHeading),
      find.text(vi.navTemplates),
      find.text(vi.homeRecentHeading),
      find.text(vi.homeBalancesHeading),
    ];

    MemoryLedgerServer withTemplateAndAccount() {
      final server = MemoryLedgerServer();
      seedGroup(
        server,
        accountGroup('G', name: 'Ngân hàng', defaultForType: AccountType.bank),
      );
      seedAccount(
        server,
        account(
          'T',
          name: 'Techcombank',
          groupId: 'G',
          initialBalance: vnd(1000000),
        ),
      );
      return server;
    }

    testWidgets('compact: Period card, Ghi nhanh, Mẫu, recent rows, Số dư; '
        'headings in group-title; sections 16 apart', (tester) async {
      await pumpBook(tester, location: '/home');
      final order = sections();
      final tops = [for (final finder in order) tester.getTopLeft(finder).dy];
      expect(tops, orderedEquals([...tops]..sort()));
      expect(tops.toSet(), hasLength(order.length));
      for (final heading in [
        vi.homeQuickRecordHeading,
        vi.homeRecentHeading,
        vi.homeBalancesHeading,
      ]) {
        final style = tester.widget<Text>(find.text(heading)).style!;
        expect(
          style.fontSize,
          AppTypography.groupTitle.fontSize,
          reason: heading,
        );
        expect(style.color, AppColors.defaultLight.groupTitle, reason: heading);
      }
      expect(find.byKey(const ValueKey('home-right-column')), findsNothing);
    });

    testWidgets('360 × 800: 1 recent row whole and a 2nd started on the first '
        'screen, before any scroll (the hero card is taller)', (tester) async {
      await pumpBook(
        tester,
        location: '/home',
        ledger: TestLedger(
          bookLedger([
            for (var day = 1; day <= 5; day++)
              expense(
                'e$day',
                amount: vnd(1000 * day),
                categoryId: bookFoodId,
                account: owned(bookWalletId),
                occurredOn: CalendarDay(2026, 11, day),
                occurredAt: localAt(CalendarDay(2026, 11, day), 12),
              ),
          ]),
        ),
      );
      expect(find.byType(TransactionRow), findsNWidgets(5));
      // The bottom navigation covers the last 64 of the 800: the first row
      // shows whole and the second starts above it (the hero card of the
      // period is about 75 taller than the old card).
      final rows = find.byType(TransactionRow);
      expect(tester.getBottomLeft(rows.at(0)).dy, lessThanOrEqualTo(736));
      expect(tester.getTopLeft(rows.at(1)).dy, lessThan(736));
    });

    testWidgets('a viewer has no "Ghi nhanh"; the rest keeps its order', (
      tester,
    ) async {
      await pumpBook(tester, location: '/home', role: HouseholdRole.viewer);
      expect(find.text(vi.homeQuickRecordHeading), findsNothing);
      final order = sections();
      final tops = [
        for (final finder in [order[0], order[3], order[4]])
          tester.getTopLeft(finder).dy,
      ];
      expect(tops, orderedEquals([...tops]..sort()));
    });

    testWidgets('expanded 1280: two columns 7 : 5, the balances on the right '
        'with the groups open', (tester) async {
      await pumpShell(
        tester,
        size: expandedSize,
        households: FakeHouseholdRepository.owner(),
        ledger: MemoryLedgerBackend(withTemplateAndAccount()),
      );
      final left = find.byKey(const ValueKey('home-left-column'));
      final right = find.byKey(const ValueKey('home-right-column'));
      expect(left, findsOneWidget);
      expect(right, findsOneWidget);
      final leftBox = tester.getRect(left);
      final rightBox = tester.getRect(right);
      expect(rightBox.left - leftBox.right, AppSpacing.spaceLg);
      expect(leftBox.width / rightBox.width, closeTo(7 / 5, 0.01));
      expect(rightBox.width, greaterThanOrEqualTo(320));
      for (final left in [
        find.byType(PeriodCard),
        find.text(vi.homeRecentHeading),
      ]) {
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('home-left-column')),
            matching: left,
          ),
          findsOneWidget,
        );
      }
      for (final inRight in [
        find.text(vi.homeBalancesHeading),
        find.byType(HomeBalances),
      ]) {
        expect(find.descendant(of: right, matching: inRight), findsOneWidget);
      }
      expect(
        find.descendant(of: right, matching: find.text('Techcombank')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('expanded 1100 (below 960 of content): one column, at most '
        '680 wide... as the medium frame', (tester) async {
      await pumpShell(
        tester,
        size: const Size(1100, 800),
        households: FakeHouseholdRepository.owner(),
        ledger: MemoryLedgerBackend(withTemplateAndAccount()),
      );
      // 1100 - 288 = 812 of content: one column.
      expect(find.byKey(const ValueKey('home-right-column')), findsNothing);
      expect(find.text('Techcombank'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('200% text at 1280: no overflow in two columns, vi and en', (
      tester,
    ) async {
      for (final locale in AppLocalizations.supportedLocales) {
        await pumpShell(
          tester,
          size: expandedSize,
          textScale: 2,
          locale: locale,
          households: FakeHouseholdRepository.owner(),
          ledger: MemoryLedgerBackend(withTemplateAndAccount()),
        );
        expect(tester.takeException(), isNull, reason: '$locale');
      }
    });
  });

  group('"Giao dịch gần đây" (UX-DR124)', () {
    Finder recentRows() => find.byWidgetPredicate(
      (widget) =>
          widget.key is ValueKey<String> &&
          (widget.key! as ValueKey<String>).value.startsWith('home-recent-') &&
          widget is TransactionRow,
    );

    List<String> recentIds(WidgetTester tester) => [
      for (final row in tester.widgetList<TransactionRow>(recentRows()))
        row.entry.transaction.id,
    ];

    Future<void> scrollToRecent(WidgetTester tester) async {
      await tester.ensureVisible(find.text(vi.homeRecentHeading));
      await tester.pumpAndSettle();
    }

    testWidgets('before "Số dư": the 5 newest rows (a fee is not a row), the '
        'time as "Hôm nay, 10:15", and "Xem tất cả trong Sổ" to the book', (
      tester,
    ) async {
      final router = await pumpBook(
        tester,
        location: '/home',
        ledger: TestLedger(
          bookLedger([
            bookExpense,
            bookIncome,
            bookTransfer,
            bookFee,
            expense(
              'now',
              amount: vnd(15000),
              categoryId: bookFoodId,
              account: owned(bookWalletId),
              occurredOn: bookToday,
              occurredAt: localAt(bookToday, 10, 15),
              createdBy: 'test-uid',
            ),
            expense(
              'yesterday',
              amount: vnd(1000),
              categoryId: bookFoodId,
              account: owned(bookWalletId),
              occurredOn: bookYesterday,
              occurredAt: localAt(bookYesterday, 12),
            ),
            expense(
              'older',
              amount: vnd(1000),
              categoryId: bookFoodId,
              account: owned(bookWalletId),
              occurredOn: CalendarDay(2026, 11, 2),
              occurredAt: localAt(CalendarDay(2026, 11, 2), 12),
            ),
            expense(
              'oldest',
              amount: vnd(1000),
              categoryId: bookFoodId,
              account: owned(bookWalletId),
              occurredOn: CalendarDay(2026, 10, 2),
              occurredAt: localAt(CalendarDay(2026, 10, 2), 12),
            ),
          ]),
        ),
      );
      await scrollToRecent(tester);

      expect(find.byType(PeriodCard), findsOneWidget);
      expect(
        tester.getTopLeft(find.text(vi.homeBalancesHeading)).dy,
        greaterThan(tester.getTopLeft(find.text(vi.homeRecentHeading)).dy),
      );
      expect(recentIds(tester), [
        'tx-chi',
        'tx-ck',
        'now',
        'tx-thu',
        'yesterday',
      ]);
      // One block without a day heading, the rows apart by hairlines.
      expect(find.byType(DayGroup), findsOneWidget);
      expect(find.byType(DayGroupHeader), findsNothing);
      expect(
        find.descendant(
          of: find.byType(DayGroup),
          matching: find.byKey(const ValueKey('day-group-divider')),
        ),
        findsNWidgets(4),
      );
      expect(homeRecentRow('tx-ck-fee'), findsNothing);
      expect(
        find.descendant(
          of: homeRecentRow('now'),
          matching: find.text('Ví • Minh • 10:15'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: homeRecentRow('yesterday'),
          matching: find.textContaining('23/11'),
        ),
        findsOneWidget,
      );

      final seeAll = find.byKey(const ValueKey('home-recent-see-all'));
      expect(seeAll, findsOneWidget);
      expect(find.text(vi.homeRecentSeeAll), findsOneWidget);
      expect(
        find.descendant(
          of: seeAll,
          matching: find.byIcon(Symbols.arrow_forward_rounded),
        ),
        findsOneWidget,
      );
      await tester.ensureVisible(seeAll);
      await tester.tap(seeAll);
      await tester.pumpAndSettle();
      expect(currentPath(router), '/book');
    });

    testWidgets('a household without transactions: "Chưa có Giao dịch nào." '
        'and no "Xem tất cả"', (tester) async {
      await pumpBook(
        tester,
        location: '/home',
        ledger: TestLedger(bookLedger(const [])),
      );
      await scrollToRecent(tester);

      expect(find.text(vi.homeRecentEmpty), findsOneWidget);
      expect(find.byKey(const ValueKey('home-recent-see-all')), findsNothing);
      expect(recentRows(), findsNothing);
    });

    testWidgets('while the ledger loads: three skeleton rows, no progress '
        'ring', (tester) async {
      await pumpBook(
        tester,
        location: '/home',
        ledger: TestLedger(bookLedger(), loaded: false),
        settle: false,
      );
      await tester.pump(const Duration(seconds: 6));

      final skeleton = tester.widget<BookSkeleton>(find.byType(BookSkeleton));
      expect(skeleton.rowCount, 3);
      expect(skeleton.withHeader, isFalse);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byKey(const ValueKey('home-recent-see-all')), findsNothing);
    });

    testWidgets('a waiting row has the pending pill; a row read as one '
        'sentence', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpBook(
        tester,
        location: '/home',
        pending: MemoryPendingChangesRepository()
          ..setPendingIds(testHouseholdId, {'tx-chi'}),
      );
      await scrollToRecent(tester);

      expect(
        find.descendant(
          of: homeRecentRow('tx-chi'),
          matching: find.byType(PendingSyncPill),
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          'Chi 392.000 đồng, Ăn uống › Đi chợ, Ví, Lan, Hôm nay, 20:05, '
          'chờ đồng bộ',
        ),
        findsOneWidget,
      );
      semantics.dispose();
    });
  });

  testWidgets('a recent row deleted from S12 gives the focus to the next '
      'row, the one before for the last, then "Chưa có Giao dịch nào."', (
    tester,
  ) async {
    final server = bookServer([
      bookExpenseAt('a', bookToday, 9),
      bookExpenseAt('b', bookToday, 8),
      bookExpenseAt('c', bookYesterday, 7),
    ]);
    await pumpRecord(tester, server);

    Future<void> deleteRow(String id) async {
      final row = homeRecentRow(id);
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();
      await deleteFromDetail(tester);
      expect(homeRecentRow(id), findsNothing);
    }

    await deleteRow('b');
    expect(hasFocusIn(homeRecentRow('c')), isTrue);
    await deleteRow('c');
    expect(hasFocusIn(homeRecentRow('a')), isTrue);
    await deleteRow('a');
    expect(find.byKey(const ValueKey('home-recent-empty')), findsOneWidget);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'RowFocus empty');
  });

  group('"N thay đổi cần xem lại" (Story 3.12)', () {
    MemorySyncIssuesRepository twoToReview() => MemorySyncIssuesRepository(
      issues: SyncIssues(
        rejected: [
          refusedChange(
            'w1',
            reason: RejectReason.olderEdit,
            transactions: [bookExpense],
            announced: true,
          ),
          refusedChange(
            'w2',
            reason: RejectReason.unknown,
            transactions: [bookIncome],
            announced: true,
          ),
        ],
      ),
    );

    testWidgets('a row of at least 48dp with the error icon and the count; '
        'a tap opens the review', (tester) async {
      final router = await pumpBook(
        tester,
        location: '/home',
        overrides: [syncIssuesOverride(twoToReview())],
      );
      final row = find.byKey(const ValueKey('home-sync-review'));
      expect(row, findsOneWidget);
      expect(
        find.descendant(of: row, matching: find.text(vi.syncReviewCount(2))),
        findsOneWidget,
      );
      expect(vi.syncReviewCount(2), '2 thay đổi cần xem lại');
      expect(
        find.descendant(of: row, matching: find.byIcon(Symbols.error_rounded)),
        findsOneWidget,
      );
      expect(tester.getSize(row).height, greaterThanOrEqualTo(48));
      // One button for screen readers, as the other tappable rows.
      final semantics = tester.ensureSemantics();
      await tester.pump();
      expect(
        tester.getSemantics(row),
        isSemantics(
          label: vi.syncReviewCount(2),
          isButton: true,
          hasTapAction: true,
        ),
      );
      semantics.dispose();
      // Above the first section.
      expect(
        tester.getBottomLeft(row).dy,
        lessThan(tester.getTopLeft(find.byType(PeriodCard)).dy),
      );

      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(currentPath(router), '/sync-review');
    });

    testWidgets('nothing to review: no row', (tester) async {
      await pumpBook(
        tester,
        location: '/home',
        overrides: [syncIssuesOverride(MemorySyncIssuesRepository())],
      );
      expect(find.byKey(const ValueKey('home-sync-review')), findsNothing);
    });

    testWidgets('the row shows with the Safari warning too', (tester) async {
      await pumpBook(
        tester,
        location: '/home',
        pending: MemoryPendingChangesRepository(
          count: 2,
          householdId: testHouseholdId,
          oldestPendingAt: testNow.subtract(const Duration(hours: 25)),
        ),
        overrides: [
          syncIssuesOverride(twoToReview()),
          homeScreenHintServiceProvider.overrideWithValue(
            FakeHomeScreenHintService(wasShown: true),
          ),
        ],
      );
      expect(find.byType(PendingSyncPill), findsNothing);
      expect(find.byKey(const ValueKey('home-sync-review')), findsOneWidget);
    });
  });
}
