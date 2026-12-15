import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_screen.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/record/open_record_form.dart';
import 'package:our_money/presentation/shell/app_sidebar_nav.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

import '../../support/book_harness.dart';
import '../../support/fake_household_repository.dart';
import '../../support/shell_harness.dart';

const ValueKey<String> _sidebarRecord = ValueKey('sidebar-record');
const ValueKey<String> _bookTransfer = ValueKey('book-transfer');
const ValueKey<String> _bookNew = ValueKey('book-new-transaction');
const ValueKey<String> _panelClose = ValueKey('record-form-panel-close');

/// The tab the open `record-form-panel` is on.
TransactionKind _panelKind(WidgetTester tester) =>
    tester.widget<RecordFormPanel>(find.byType(RecordFormPanel)).kind;

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
  });

  Material materialOf(WidgetTester tester, Finder button) =>
      tester.widget<Material>(
        find.descendant(of: button, matching: find.byType(Material)).first,
      );

  group('"+ Ghi giao dịch" in the sidebar (Story 4.11)', () {
    testWidgets('expanded: primary button of 56, as wide as its label, '
        'under the household', (tester) async {
      await pumpShell(tester, size: expandedSize);
      final button = find.byKey(_sidebarRecord);
      expect(button, findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AppSidebarNav),
          matching: find.text(vi.sidebarRecordTransaction),
        ),
        findsOneWidget,
      );
      expect(tester.getSize(button).height, RecordButtonTokens.sidebarHeight);
      expect(tester.getSize(button).width, lessThan(sidebarNavWidth - 32));
      final colors = AppColors.defaultLight;
      final icon = tester.widget<Icon>(
        find.descendant(of: button, matching: find.byType(Icon)),
      );
      expect(icon.icon, Symbols.add_rounded);
      expect(icon.size, RecordButtonTokens.sidebarIconSize);
      expect(icon.color, colors.onPrimary);
      expect(materialOf(tester, button).color, colors.primary);
      expect(
        tester.getTopLeft(button).dy,
        greaterThan(tester.getBottomLeft(find.byType(HouseholdSwitcher)).dy),
      );
      expect(
        tester.getBottomLeft(button).dy,
        lessThan(
          tester
              .getTopLeft(
                find.descendant(
                  of: find.byType(AppSidebarNav),
                  matching: find.text('Trang chủ'),
                ),
              )
              .dy,
        ),
      );
    });

    testWidgets('a tap opens the record-form-panel on the expense tab, and '
        'closing gives the focus back to the button', (tester) async {
      await pumpBook(tester, size: expandedSize);
      await tester.tap(find.byKey(_sidebarRecord));
      await tester.pumpAndSettle();
      expect(find.byType(RecordFormPanel), findsOneWidget);
      expect(_panelKind(tester), TransactionKind.expense);
      await tester.tap(find.byKey(_panelClose));
      await tester.pumpAndSettle();
      expect(find.byType(RecordFormPanel), findsNothing);
      final focus = tester
          .widget<InkWell>(
            find.descendant(
              of: find.byKey(_sidebarRecord),
              matching: find.byType(InkWell),
            ),
          )
          .focusNode!;
      expect(focus.hasFocus, isTrue);
    });

    for (final (name, household) in [
      ('a viewer', testHousehold(role: HouseholdRole.viewer)),
      (
        'a locked editor',
        testHousehold(role: HouseholdRole.editor, writeLocked: true),
      ),
    ]) {
      testWidgets('$name: no button', (tester) async {
        await pumpShell(
          tester,
          size: expandedSize,
          households: FakeHouseholdRepository.owner(household),
        );
        expect(find.byKey(_sidebarRecord), findsNothing);
      });
    }

    testWidgets('compact: no sidebar, so no button', (tester) async {
      await pumpShell(tester);
      expect(find.byKey(_sidebarRecord), findsNothing);
    });
  });

  group('Book header actions (Story 4.11)', () {
    testWidgets('expanded: Xuất, Chuyển khoản, Giao dịch mới in this order', (
      tester,
    ) async {
      await pumpBook(tester, size: expandedSize);
      final more = tester.getTopLeft(find.byKey(const ValueKey('book-more')));
      final transfer = find.byKey(_bookTransfer);
      final created = find.byKey(_bookNew);
      expect(transfer, findsOneWidget);
      expect(created, findsOneWidget);
      expect(more.dx, lessThan(tester.getTopLeft(transfer).dx));
      expect(
        tester.getTopLeft(transfer).dx,
        lessThan(tester.getTopLeft(created).dx),
      );
      expect(tester.getTopLeft(transfer).dy, tester.getTopLeft(created).dy);
      final colors = AppColors.defaultLight;
      expect(materialOf(tester, created).color, colors.primary);
      // `button-tonal`: `primary` at 10% over the card, no border.
      expect(
        materialOf(tester, transfer).color,
        Color.alphaBlend(
          colors.primary.withValues(alpha: ButtonTonalTokens.backgroundOpacity),
          colors.surfaceContainerLowest,
        ),
      );
      final side =
          (materialOf(tester, transfer).shape! as RoundedRectangleBorder).side;
      expect(side, BorderSide.none);
      final transferIcon = tester.widget<Icon>(
        find.descendant(of: transfer, matching: find.byType(Icon)),
      );
      expect(transferIcon.icon, Symbols.swap_horiz_rounded);
      expect(transferIcon.color, colors.primary);
    });

    testWidgets('"Chuyển khoản" opens the transfer tab, "Giao dịch mới" the '
        'expense tab', (tester) async {
      await pumpBook(tester, size: expandedSize);
      for (final (key, kind) in [
        (_bookTransfer, TransactionKind.transfer),
        (_bookNew, TransactionKind.expense),
      ]) {
        await tester.tap(find.byKey(key));
        await tester.pumpAndSettle();
        expect(_panelKind(tester), kind);
        await tester.tap(find.byKey(_panelClose));
        await tester.pumpAndSettle();
      }
    });

    for (final size in [compactSize, const Size(700, 900)]) {
      testWidgets('${size.width.toInt()} wide: no new buttons', (tester) async {
        await pumpBook(tester, size: size);
        expect(find.byType(BookHeaderActions), findsOneWidget);
        expect(find.byKey(_bookTransfer), findsNothing);
        expect(find.byKey(_bookNew), findsNothing);
      });
    }

    for (final (name, household) in [
      ('a viewer', testHousehold(role: HouseholdRole.viewer)),
      (
        'a locked editor',
        testHousehold(role: HouseholdRole.editor, writeLocked: true),
      ),
    ]) {
      testWidgets('$name: no buttons, Xuất stays', (tester) async {
        await pumpBook(
          tester,
          size: expandedSize,
          households: FakeHouseholdRepository.owner(household),
        );
        expect(find.byKey(_bookTransfer), findsNothing);
        expect(find.byKey(_bookNew), findsNothing);
        expect(find.byKey(const ValueKey('book-more')), findsOneWidget);
      });
    }
  });
}
