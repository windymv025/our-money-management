import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/confirm_dialog.dart';
import 'package:our_money/presentation/common/scope_note.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

import '../../support/theme_harness.dart';

Widget _note({bool privateFundsOnly = false, bool adjustments = false}) =>
    Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ScopeNote(
          privateFundsOnly: privateFundsOnly,
          adjustmentsExcluded: adjustments,
        ),
      ),
    );

final Finder _info = find.byKey(const ValueKey('scope-note-info'));

/// The scope note of Story 4.13: one line, the full sentence for screen
/// readers, the sheet "Con số này gồm gì".
void main() {
  late AppLocalizations vi;
  late AppLocalizations en;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
    en = await AppLocalizations.delegate.load(const Locale('en'));
  });

  testWidgets('the line, in body-sm on-surface-variant, and the info button '
      'of 48 with a 20 icon', (tester) async {
    setUpTestView(tester);
    await tester.pumpWidget(themedApp(home: _note()));

    final line = tester.widget<Text>(
      find.byKey(const ValueKey('scope-note-line')),
    );
    expect(line.data, 'Không gồm Chuyển khoản, Tài khoản riêng người khác');
    expect(line.style!.fontSize, AppTypography.bodySm.fontSize);
    expect(line.style!.color, AppColors.defaultLight.onSurfaceVariant);
    expect(find.byIcon(Symbols.info_rounded), findsOneWidget);
    expect(
      tester.widget<Icon>(find.byIcon(Symbols.info_rounded)).size,
      ScopeNoteTokens.infoIconSize,
    );
    expect(tester.getSize(_info).width, greaterThanOrEqualTo(48));
    expect(tester.getSize(_info).height, greaterThanOrEqualTo(48));
  });

  testWidgets('the budgets leave out only the private funds; English too', (
    tester,
  ) async {
    setUpTestView(tester);
    await tester.pumpWidget(themedApp(home: _note(privateFundsOnly: true)));
    expect(find.text('Không gồm Tài khoản riêng người khác'), findsOneWidget);

    await tester.pumpWidget(
      themedApp(home: _note(), locale: const Locale('en')),
    );
    expect(find.text("Excludes transfers, others' private accounts"), findsOne);
    await tester.pumpWidget(
      themedApp(
        home: _note(privateFundsOnly: true),
        locale: const Locale('en'),
      ),
    );
    expect(find.text("Excludes others' private accounts"), findsOneWidget);
  });

  testWidgets('screen readers read the full sentence and the button as '
      '"Giải thích con số"', (tester) async {
    setUpTestView(tester);
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(themedApp(home: _note()));

    expect(
      find.bySemanticsLabel(
        'Không gồm Chuyển khoản nội bộ, trừ Chuyển khoản tính như Chi. '
        'Không gồm Tài khoản riêng của người khác.',
      ),
      findsOneWidget,
    );
    expect(find.byTooltip(vi.scopeNoteInfoLabel), findsOneWidget);
    expect(
      tester.getSemantics(find.byTooltip(vi.scopeNoteInfoLabel)),
      isSemantics(
        isButton: true,
        hasTapAction: true,
        tooltip: vi.scopeNoteInfoLabel,
      ),
    );
    semantics.dispose();
  });

  testWidgets('the button opens "Con số này gồm gì" with the full sentences '
      'and the fee rule; closing gives the focus back to it', (tester) async {
    setUpTestView(tester);
    await tester.pumpWidget(themedApp(home: _note()));

    await tester.tap(_info);
    await tester.pumpAndSettle();
    expect(find.text(vi.scopeNoteSheetTitle), findsOneWidget);
    expect(find.text('Con số này gồm gì'), findsOneWidget);
    expect(
      find.text(
        'Không gồm Chuyển khoản nội bộ, trừ Chuyển khoản tính như Chi. '
        'Không gồm Tài khoản riêng của người khác.',
      ),
      findsOneWidget,
    );
    expect(find.text('Phí chuyển khoản tính là Chi.'), findsOneWidget);
    expect(find.text(vi.scopeNoteAdjustmentsExcluded), findsNothing);
    expect(find.byType(ConfirmDialog), findsNothing);

    await tester.tap(find.text(vi.commonClose));
    await tester.pumpAndSettle();
    expect(find.text(vi.scopeNoteSheetTitle), findsNothing);
    final button = tester.widget<IconButton>(_info);
    expect(button.focusNode!.hasFocus, isTrue);
  });

  testWidgets('with the adjustments left out: a second line and a sheet '
      'line', (tester) async {
    setUpTestView(tester);
    await tester.pumpWidget(themedApp(home: _note(adjustments: true)));

    expect(find.byKey(const ValueKey('period-card-note')), findsOneWidget);
    await tester.tap(_info);
    await tester.pumpAndSettle();
    expect(find.text(vi.scopeNoteAdjustmentsExcluded), findsOneWidget);
    expect(find.text('Đã loại Giao dịch điều chỉnh.'), findsOneWidget);
  });

  testWidgets('a budgets note explains only the private funds', (tester) async {
    setUpTestView(tester);
    await tester.pumpWidget(themedApp(home: _note(privateFundsOnly: true)));

    await tester.tap(_info);
    await tester.pumpAndSettle();
    expect(
      find.text('Không gồm Tài khoản riêng của người khác.'),
      findsOneWidget,
    );
    expect(find.text(vi.scopeNoteFees), findsNothing);
  });

  testWidgets('expanded: a dialog with one "Đóng"; the focus comes back', (
    tester,
  ) async {
    setUpTestView(tester, size: const Size(1280, 800));
    await tester.pumpWidget(themedApp(home: _note()));

    await tester.tap(_info);
    await tester.pumpAndSettle();
    expect(find.byType(ConfirmDialog), findsOneWidget);
    expect(find.text(vi.scopeNoteSheetTitle), findsOneWidget);
    expect(find.text(vi.commonClose), findsOneWidget);

    await tester.tap(find.text(vi.commonClose));
    await tester.pumpAndSettle();
    expect(find.byType(ConfirmDialog), findsNothing);
    expect(tester.widget<IconButton>(_info).focusNode!.hasFocus, isTrue);
  });

  testWidgets('English sheet', (tester) async {
    setUpTestView(tester);
    await tester.pumpWidget(
      themedApp(home: _note(), locale: const Locale('en')),
    );

    await tester.tap(_info);
    await tester.pumpAndSettle();
    expect(find.text(en.scopeNoteSheetTitle), findsOneWidget);
    expect(find.text(en.scopeNoteFees), findsOneWidget);
  });

  for (final width in [320.0, 360.0]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets('${width.toInt()} wide at ${(scale * 100).round()}% text: '
          'the line wraps, never cut, and the button stays inside', (
        tester,
      ) async {
        setUpTestView(tester, size: Size(width, 640), textScale: scale);
        await tester.pumpWidget(themedApp(home: _note(adjustments: true)));

        expect(tester.takeException(), isNull);
        final button = tester.getRect(_info);
        expect(button.right, lessThanOrEqualTo(width));
        final line = tester.getRect(
          find.byKey(const ValueKey('scope-note-line')),
        );
        expect(line.right, lessThanOrEqualTo(button.left + 0.5));
      });
    }
  }
}
