import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_period_selector.dart';
import 'package:our_money/presentation/book/book_screen.dart';
import 'package:our_money/presentation/book/book_skeleton.dart';
import 'package:our_money/presentation/book/book_view_switcher.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/shell/app_sidebar_nav.dart';
import 'package:our_money/presentation/shell/app_top_bar.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

import '../../support/fake_household_repository.dart';
import '../../support/shell_harness.dart';

final Finder _topBar = find.byType(AppTopBar);
final Finder _sidebar = find.byType(AppSidebarNav);

/// Pumps the book of [household] (by default [testHousehold], as its owner).
Future<void> _pump(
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
  group('household switcher and role chip', () {
    testWidgets('compact: in the top bar, with the name and the role', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester);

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
        await _pump(tester, household: testHousehold(role: role));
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
      await _pump(tester);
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
      await _pump(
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
      await _pump(tester, size: const Size(800, 900));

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
      await _pump(tester);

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
      await _pump(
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
        matching: find.text(vi.navBook),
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

    testWidgets('while it loads: the app name and the shape of the book', (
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
          of: find.byType(BookBody),
          matching: find.byType(BookSkeleton),
        ),
        findsOneWidget,
      );
      expect(find.byType(BookViewSwitcher), findsNothing);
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
      testWidgets("$name: the app name and the book's empty state", (
        tester,
      ) async {
        await pumpShell(tester, households: withAnswer(answer));

        expectAppNameInTopBar();
        expect(find.byType(EmptyState), findsOneWidget);
        expect(find.text(vi.emptyBookTitle), findsOneWidget);
        expect(find.byType(BookViewSwitcher), findsNothing);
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
        expect(find.text(vi.emptyBookTitle), findsOneWidget);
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
        expect(find.byType(BookPeriodSelector), findsOneWidget);

        answers.addError(StateError('permission-denied'));
        await tester.pumpAndSettle();

        expect(find.byType(HouseholdSwitcher), findsNothing);
        expect(find.byType(RoleChip), findsNothing);
        expect(find.byType(BookViewSwitcher), findsNothing);
        expect(find.text(vi.emptyBookTitle), findsOneWidget);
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
}
