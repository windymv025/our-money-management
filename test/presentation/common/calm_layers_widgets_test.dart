import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/presentation/common/bottom_action_bar.dart';
import 'package:our_money/presentation/common/danger_zone.dart';
import 'package:our_money/presentation/common/grouped_list.dart';
import 'package:our_money/presentation/common/hero_card.dart';
import 'package:our_money/presentation/common/segmented_control.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

import '../../support/theme_harness.dart';

enum _Mode { day, calendar, week, month, summary, notes }

const Map<_Mode, String> _names = {
  _Mode.day: 'Ngày',
  _Mode.calendar: 'Lịch',
  _Mode.week: 'Tuần',
  _Mode.month: 'Tháng',
  _Mode.summary: 'Tổng kết',
  _Mode.notes: 'Notes',
};

Widget _control({
  List<_Mode> values = const [_Mode.day, _Mode.calendar, _Mode.week],
  _Mode selected = _Mode.day,
  ValueChanged<_Mode>? onSelected,
  double width = 360,
}) => Scaffold(
  body: Align(
    alignment: AlignmentDirectional.topStart,
    child: SizedBox(
      width: width,
      child: SegmentedControl<_Mode>(
        label: 'Cách xem',
        keyPrefix: 'mode',
        values: values,
        selected: selected,
        labelOf: (mode) => _names[mode]!,
        onSelected: onSelected,
      ),
    ),
  ),
);

Widget _page(Widget child) => Scaffold(
  body: SingleChildScrollView(padding: const EdgeInsets.all(16), child: child),
);

/// The decoration of the first [DecoratedBox] under [root].
BoxDecoration _decorationUnder(WidgetTester tester, Finder root) =>
    tester
            .widget<DecoratedBox>(
              find
                  .descendant(of: root, matching: find.byType(DecoratedBox))
                  .first,
            )
            .decoration
        as BoxDecoration;

/// The [Material] a tonal button paints its fill on.
Material _fill(WidgetTester tester, Type button) => tester.widget<Material>(
  find
      .descendant(of: find.byType(button), matching: find.byType(Material))
      .first,
);

/// The colour the label [text] is drawn in.
Color? _labelColor(WidgetTester tester, String text) => tester
    .widget<DefaultTextStyle>(
      find
          .ancestor(
            of: find.text(text),
            matching: find.byType(DefaultTextStyle),
          )
          .first,
    )
    .style
    .color;

/// The shared Calm Layers components of Story 19.2.
void main() {
  group('TonalButton', () {
    testWidgets('is a button with its label, taps and is 48 tall', (
      tester,
    ) async {
      setUpTestView(tester);
      var taps = 0;
      await tester.pumpWidget(
        themedApp(
          home: _page(
            TonalButton(onPressed: () => taps++, child: const Text('Sắp xếp')),
          ),
        ),
      );

      await tester.tap(find.text('Sắp xếp'));
      expect(taps, 1);
      expect(
        tester.getSize(find.byType(TonalButton)).height,
        greaterThanOrEqualTo(ButtonTonalTokens.minHeight),
      );
    });

    testWidgets('reads as an enabled button, or a disabled one', (
      tester,
    ) async {
      setUpTestView(tester);
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        themedApp(
          home: _page(
            Column(
              children: [
                TonalButton(onPressed: () {}, child: const Text('Bật')),
                const TonalButton(onPressed: null, child: Text('Tắt')),
              ],
            ),
          ),
        ),
      );

      expect(
        tester.getSemantics(find.bySemanticsLabel('Bật')),
        isSemantics(isButton: true, hasEnabledState: true, isEnabled: true),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Tắt')),
        isSemantics(isButton: true, hasEnabledState: true, isEnabled: false),
      );
      handle.dispose();
    });

    testWidgets('fills with primary at 10% over the card with no border or '
        'shadow; dark uses primary-container', (tester) async {
      setUpTestView(tester);
      await tester.pumpWidget(
        themedApp(
          home: _page(TonalButton(onPressed: () {}, child: const Text('A'))),
        ),
      );
      final colors = AppColors.defaultLight;
      final material = _fill(tester, TonalButton);
      expect(
        material.color,
        Color.alphaBlend(
          colors.primary.withValues(alpha: 0.10),
          colors.surfaceContainerLowest,
        ),
      );
      expect(material.elevation, 0);
      expect(material.shape, isNull);
      expect(_labelColor(tester, 'A'), colors.primary);
    });

    testWidgets('dark: primary-container fill and on-primary-container label', (
      tester,
    ) async {
      setUpTestView(tester, brightness: Brightness.dark);
      await tester.pumpWidget(
        themedApp(
          home: _page(TonalButton(onPressed: () {}, child: const Text('A'))),
        ),
      );
      expect(
        _fill(tester, TonalButton).color,
        AppColors.defaultDark.primaryContainer,
      );
      expect(
        _labelColor(tester, 'A'),
        AppColors.defaultDark.onPrimaryContainer,
      );
    });

    testWidgets('disabled: the whole button at 40%, no tap', (tester) async {
      setUpTestView(tester);
      await tester.pumpWidget(
        themedApp(
          home: _page(const TonalButton(onPressed: null, child: Text('A'))),
        ),
      );

      final opacity = tester.widget<Opacity>(
        find.descendant(
          of: find.byType(TonalButton),
          matching: find.byType(Opacity),
        ),
      );
      expect(opacity.opacity, ButtonTonalTokens.disabledOpacity);
    });

    testWidgets('Enter activates it from the keyboard', (tester) async {
      setUpTestView(tester);
      var taps = 0;
      await tester.pumpWidget(
        themedApp(
          home: _page(
            TonalButton(
              autofocus: true,
              onPressed: () => taps++,
              child: const Text('A'),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(taps, 1);
    });

    testWidgets('DangerTonalButton uses danger-tonal and on-danger-tonal', (
      tester,
    ) async {
      setUpTestView(tester);
      await tester.pumpWidget(
        themedApp(
          home: _page(
            DangerTonalButton.icon(
              onPressed: () {},
              icon: const SizedBox.square(dimension: 20),
              label: const Text('Xoá Hộ'),
            ),
          ),
        ),
      );

      final colors = AppColors.defaultLight;
      expect(_fill(tester, DangerTonalButton).color, colors.dangerTonal);
      expect(_labelColor(tester, 'Xoá Hộ'), colors.onDangerTonal);
    });

    testWidgets('a long label at 200% wraps without overflow', (tester) async {
      setUpTestView(tester, size: const Size(320, 640), textScale: 2);
      await tester.pumpWidget(
        themedApp(
          home: _page(
            const TonalButton(
              onPressed: null,
              child: Text('Chuyển khoản nội bộ giữa các Tài khoản riêng'),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('GroupedList', () {
    testWidgets('a title outside the card, rows with inset hairlines, an '
        'action inside and a note under', (tester) async {
      setUpTestView(tester);
      await tester.pumpWidget(
        themedApp(
          home: _page(
            GroupedList(
              sections: [
                GroupedListSection(
                  title: 'Tiền tệ',
                  rows: const [Text('VND'), Text('USD')],
                  action: TonalButton(
                    onPressed: () {},
                    child: const Text('+ Thêm Tiền tệ phụ'),
                  ),
                  footer: 'Tỷ giá cập nhật hằng ngày',
                ),
                const GroupedListSection(title: 'Kỳ', rows: [Text('Tháng')]),
              ],
            ),
          ),
        ),
      );

      final colors = AppColors.defaultLight;
      final title = tester.widget<Text>(find.text('Tiền tệ'));
      expect(title.style?.color, colors.groupTitle);
      expect(title.style?.fontWeight, FontWeight.w700);
      // One hairline between two rows, one before the action.
      expect(find.byType(Divider), findsNWidgets(2));
      expect(
        tester.widget<Divider>(find.byType(Divider).first).indent,
        GroupedListTokens.textInset,
      );
      // The title is above the card, outside it.
      expect(
        tester.getTopLeft(find.text('Tiền tệ')).dy,
        lessThan(tester.getTopLeft(find.byType(ClipRRect).first).dy),
      );
      final footer = tester.widget<Text>(
        find.text('Tỷ giá cập nhật hằng ngày'),
      );
      expect(footer.style?.color, colors.onSurfaceMuted);
      expect(
        tester.getTopLeft(find.text('Kỳ')).dy -
            tester.getBottomLeft(find.text('Tỷ giá cập nhật hằng ngày')).dy,
        greaterThanOrEqualTo(GroupedListTokens.groupGap),
      );
    });

    testWidgets('the card is surface-container-lowest with an '
        'outline-variant border and the level-1 shadow', (tester) async {
      setUpTestView(tester);
      await tester.pumpWidget(
        themedApp(
          home: _page(
            const GroupedListSection(title: 'Kỳ', rows: [Text('Tháng')]),
          ),
        ),
      );

      final colors = AppColors.defaultLight;
      final card = _decorationUnder(tester, find.byType(GroupedListSection));
      expect(card.color, colors.surfaceContainerLowest);
      expect((card.border! as Border).top.color, colors.outlineVariant);
      expect(
        card.borderRadius,
        const BorderRadius.all(Radius.circular(AppRadius.lg)),
      );
      expect(card.boxShadow, lightElevationTokens['level-1']);
    });

    testWidgets('the title is a heading for screen readers', (tester) async {
      setUpTestView(tester);
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        themedApp(
          home: _page(
            const GroupedListSection(title: 'Tiền tệ', rows: [Text('VND')]),
          ),
        ),
      );

      expect(
        tester.getSemantics(find.bySemanticsLabel('Tiền tệ')),
        isSemantics(isHeader: true),
      );
      handle.dispose();
    });

    testWidgets('a row inside the card taps', (tester) async {
      setUpTestView(tester);
      var taps = 0;
      await tester.pumpWidget(
        themedApp(
          home: _page(
            GroupedListSection(
              rows: [ListTile(title: const Text('Hàng'), onTap: () => taps++)],
            ),
          ),
        ),
      );

      await tester.tap(find.text('Hàng'));
      expect(taps, 1);
    });

    testWidgets('200% text keeps the diacritics of a long title', (
      tester,
    ) async {
      setUpTestView(tester, size: const Size(320, 640), textScale: 2);
      await tester.pumpWidget(
        themedApp(
          home: _page(
            const GroupedListSection(
              title: 'Tài khoản riêng của Lan · CHUYỂN KHOẢN NỘI BỘ',
              rows: [Text('Ở Ễ Ậ Ỗ Ữ Ỷ')],
              footer: 'Điều chỉnh số dư',
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('DangerZone', () {
    DangerZone zone({VoidCallback? onPressed}) => DangerZone(
      actions: [
        DangerZoneAction(
          title: 'Rời Hộ',
          description: 'Bạn mất quyền xem Sổ chung.',
          buttonLabel: 'Rời Hộ',
          buttonKey: const ValueKey('leave'),
          onPressed: onPressed,
        ),
      ],
    );

    testWidgets('titled "Vùng nguy hiểm", with a danger button at the end '
        'of each row', (tester) async {
      setUpTestView(tester);
      var left = 0;
      await tester.pumpWidget(
        themedApp(home: _page(zone(onPressed: () => left++))),
      );

      expect(find.text('Vùng nguy hiểm'), findsOneWidget);
      expect(find.text('Bạn mất quyền xem Sổ chung.'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('leave')));
      expect(left, 1);
      final button = tester.getRect(find.byKey(const ValueKey('leave')));
      final text = tester.getRect(find.text('Bạn mất quyền xem Sổ chung.'));
      expect(button.left, greaterThan(text.left));
    });

    testWidgets('from 130% the button moves under the text', (tester) async {
      setUpTestView(tester, textScale: 1.3);
      await tester.pumpWidget(themedApp(home: _page(zone(onPressed: () {}))));

      final button = tester.getRect(find.byKey(const ValueKey('leave')));
      final text = tester.getRect(find.text('Bạn mất quyền xem Sổ chung.'));
      expect(button.top, greaterThanOrEqualTo(text.bottom));
      expect(button.left, text.left);
    });
  });

  group('SegmentedControl', () {
    testWidgets('a grey track, a raised thumb and a bold selected label', (
      tester,
    ) async {
      setUpTestView(tester);
      await tester.pumpWidget(themedApp(home: _control(onSelected: (_) {})));

      final colors = AppColors.defaultLight;
      final selected = tester.widget<Text>(find.text('Ngày'));
      final other = tester.widget<Text>(find.text('Lịch'));
      expect(selected.style?.fontWeight, FontWeight.w700);
      expect(selected.style?.color, colors.onSurface);
      expect(other.style?.fontWeight, FontWeight.w600);
      expect(other.style?.color, colors.onSurfaceVariant);
      final thumb = _decorationUnder(
        tester,
        find.byKey(const ValueKey('mode-thumb')),
      );
      expect(thumb.color, colors.surfaceContainerLowest);
      expect(thumb.boxShadow, lightElevationTokens['level-1-row']);
      expect(
        tester.getSize(find.byKey(const ValueKey('mode-thumb'))).height,
        SegmentedControlTokens.itemMinHeight,
      );
      expect(
        tester.getSize(find.byKey(const ValueKey('mode-day'))).height,
        SegmentedControlTokens.minTouchTarget,
      );
    });

    testWidgets('tap selects another segment, not the selected one', (
      tester,
    ) async {
      setUpTestView(tester);
      final changes = <_Mode>[];
      await tester.pumpWidget(
        themedApp(home: _control(onSelected: changes.add)),
      );

      await tester.tap(find.byKey(const ValueKey('mode-day')));
      await tester.tap(find.byKey(const ValueKey('mode-week')));

      expect(changes, [_Mode.week]);
    });

    testWidgets('the arrow keys select the previous and next segment', (
      tester,
    ) async {
      setUpTestView(tester);
      var selected = _Mode.calendar;
      late StateSetter update;
      await tester.pumpWidget(
        themedApp(
          home: StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return _control(
                selected: selected,
                onSelected: (mode) => selected = mode,
              );
            },
          ),
        ),
      );
      // Focus the middle segment with the keyboard.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      expect(selected, _Mode.week);
      update(() {});
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      expect(selected, _Mode.calendar);
    });

    testWidgets('reads "name, selected, i of n"', (tester) async {
      setUpTestView(tester);
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(themedApp(home: _control(onSelected: (_) {})));

      final day = tester.getSemantics(find.byKey(const ValueKey('mode-day')));
      expect(day, isSemantics(isSelected: true, hasSelectedState: true));
      expect(day.label, 'Ngày, đã chọn, 1 trên 3');
      expect(
        tester.getSemantics(find.byKey(const ValueKey('mode-week'))).label,
        'Tuần, 3 trên 3',
      );
      handle.dispose();
    });

    testWidgets('too many segments scroll sideways and the selected one is '
        'scrolled into view', (tester) async {
      setUpTestView(tester, size: const Size(320, 640));
      await tester.pumpWidget(
        themedApp(
          home: _control(
            values: _Mode.values,
            selected: _Mode.notes,
            onSelected: (_) {},
            width: 320,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(SingleChildScrollView), findsOneWidget);
      final notes = tester.getRect(find.byKey(const ValueKey('mode-notes')));
      expect(notes.right, lessThanOrEqualTo(320));
      expect(notes.left, greaterThanOrEqualTo(0));
      expect(tester.takeException(), isNull);
    });

    testWidgets('the thumb slides in 200 ms', (tester) async {
      setUpTestView(tester);
      var selected = _Mode.day;
      late StateSetter update;
      await tester.pumpWidget(
        themedApp(
          home: StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return _control(selected: selected, onSelected: (_) {});
            },
          ),
        ),
      );
      final thumb = find.byKey(const ValueKey('mode-thumb'));
      final before = tester.getTopLeft(thumb);

      selected = _Mode.week;
      update(() {});
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final middle = tester.getTopLeft(thumb);
      await tester.pump(const Duration(milliseconds: 150));
      final end = tester.getTopLeft(thumb);

      expect(middle.dx, greaterThan(before.dx));
      expect(middle.dx, lessThan(end.dx));
      expect(
        end.dx,
        closeTo(
          tester.getTopLeft(find.byKey(const ValueKey('mode-week'))).dx,
          1,
        ),
      );
    });

    testWidgets('reduced motion: the thumb jumps', (tester) async {
      setUpTestView(tester, disableAnimations: true);
      var selected = _Mode.day;
      late StateSetter update;
      await tester.pumpWidget(
        themedApp(
          home: StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return _control(selected: selected, onSelected: (_) {});
            },
          ),
        ),
      );

      selected = _Mode.week;
      update(() {});
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));

      expect(
        tester.getTopLeft(find.byKey(const ValueKey('mode-thumb'))).dx,
        closeTo(
          tester.getTopLeft(find.byKey(const ValueKey('mode-week'))).dx,
          1,
        ),
      );
    });

    testWidgets('selectedColorOf colours the selected label only', (
      tester,
    ) async {
      setUpTestView(tester);
      await tester.pumpWidget(
        themedApp(
          home: Scaffold(
            body: SegmentedControl<_Mode>(
              label: 'Loại',
              keyPrefix: 'kind',
              values: const [_Mode.day, _Mode.week],
              selected: _Mode.week,
              labelOf: (mode) => _names[mode]!,
              onSelected: (_) {},
              selectedColorOf: (mode) => mode == _Mode.week
                  ? AppColors.defaultLight.expenseText
                  : null,
            ),
          ),
        ),
      );

      expect(
        tester.widget<Text>(find.text('Tuần')).style?.color,
        AppColors.defaultLight.expenseText,
      );
      expect(
        tester.widget<Text>(find.text('Ngày')).style?.color,
        AppColors.defaultLight.onSurfaceVariant,
      );
    });

    testWidgets('a null onSelected disables it at 40%', (tester) async {
      setUpTestView(tester);
      await tester.pumpWidget(themedApp(home: _control()));

      await tester.tap(find.byKey(const ValueKey('mode-week')));
      expect(
        tester
            .widget<Opacity>(
              find.descendant(
                of: find.byType(SegmentedControl<_Mode>),
                matching: find.byType(Opacity),
              ),
            )
            .opacity,
        ButtonTonalTokens.disabledOpacity,
      );
    });

    testWidgets('dark: thumb surface-container-highest and no shadow', (
      tester,
    ) async {
      setUpTestView(tester, brightness: Brightness.dark);
      await tester.pumpWidget(themedApp(home: _control(onSelected: (_) {})));

      final thumb = _decorationUnder(
        tester,
        find.byKey(const ValueKey('mode-thumb')),
      );
      expect(thumb.color, AppColors.defaultDark.surfaceContainerHighest);
      expect(thumb.boxShadow, isEmpty);
    });

    testWidgets('200% text keeps every label whole', (tester) async {
      setUpTestView(tester, size: const Size(320, 640), textScale: 2);
      await tester.pumpWidget(
        themedApp(
          home: _control(values: _Mode.values, onSelected: (_) {}, width: 320),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('HeroCard', () {
    Widget period() => _page(
      HeroCard.period(
        eyebrow: 'Tháng 12',
        figure: const HeroFigure('+4.260.000 ₫'),
        chips: const [
          HeroChip(label: 'Thu', figure: '+12.500.000 ₫'),
          HeroChip(label: 'Chi', figure: '−8.240.000 ₫'),
        ],
        progress: 0.4,
        progressLabel: 'Ngày 12/31',
      ),
    );

    testWidgets('white figure in tabular 34/800, eyebrow at 80%, champagne '
        'hairline at 45%, level-hero shadow', (tester) async {
      setUpTestView(tester);
      await tester.pumpWidget(themedApp(home: period()));

      final figure = tester.widget<Text>(find.text('+4.260.000 ₫'));
      expect(figure.style?.color, heroForeground);
      expect(figure.style?.fontSize, 34);
      expect(figure.style?.fontWeight, FontWeight.w800);
      expect(
        figure.style?.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );
      expect(
        tester.widget<Text>(find.text('Tháng 12')).style?.color,
        heroForeground.withValues(alpha: 0.80),
      );
      final decoration = _decorationUnder(tester, find.byType(HeroCard));
      expect(decoration.gradient, isA<RadialGradient>());
      expect(
        (decoration.border! as Border).top.color,
        AppColors.defaultLight.heroAccent.withValues(alpha: 0.45),
      );
      expect(decoration.boxShadow, lightElevationTokens['level-hero']);
      expect(
        decoration.borderRadius,
        const BorderRadius.all(Radius.circular(AppRadius.xl)),
      );
    });

    testWidgets('dark: no shadow, and the gradient still comes from the light '
        'scheme', (tester) async {
      setUpTestView(tester, brightness: Brightness.dark);
      await tester.pumpWidget(themedApp(home: period()));

      final decoration = _decorationUnder(tester, find.byType(HeroCard));
      expect(decoration.boxShadow, isEmpty);
      expect(
        (decoration.gradient! as RadialGradient).colors[1],
        AppColors.defaultLight.onPrimaryFixedVariant,
      );
    });

    testWidgets('high contrast: the plain base colour, no gradient', (
      tester,
    ) async {
      setUpTestView(tester, highContrast: true);
      await tester.pumpWidget(themedApp(home: period()));

      final decoration = _decorationUnder(tester, find.byType(HeroCard));
      expect(decoration.gradient, isNull);
      expect(decoration.color, AppColors.defaultLight.onPrimaryFixedVariant);
    });

    testWidgets('the progress bar is hidden from screen readers and its '
        'label says the same', (tester) async {
      setUpTestView(tester);
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(themedApp(home: period()));

      expect(find.bySemanticsLabel('Ngày 12/31'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(HeroProgress),
          matching: find.byType(ExcludeSemantics),
        ),
        findsWidgets,
      );
      handle.dispose();
    });

    testWidgets('onTap makes the card a button', (tester) async {
      setUpTestView(tester);
      var taps = 0;
      await tester.pumpWidget(
        themedApp(
          home: _page(
            HeroCard.netWorth(
              eyebrow: 'Tài sản ròng',
              figure: const HeroFigure('+1 ₫'),
              semanticLabel: 'Tài sản ròng, 1 đồng',
              onTap: () => taps++,
            ),
          ),
        ),
      );

      await tester.tap(find.text('+1 ₫'));
      expect(taps, 1);
    });

    testWidgets('the transaction variant shows the icon tile, kind, figure '
        'and date', (tester) async {
      setUpTestView(tester);
      await tester.pumpWidget(
        themedApp(
          home: _page(
            HeroCard.transaction(
              icon: const SizedBox.square(dimension: 24),
              eyebrow: 'Chi · Ăn uống',
              figure: const HeroFigure('−392.000 ₫'),
              caption: '12/12/2026 · 08:30',
            ),
          ),
        ),
      );

      expect(find.text('Chi · Ăn uống'), findsOneWidget);
      expect(find.text('12/12/2026 · 08:30'), findsOneWidget);
      expect(
        tester.getSize(find.byType(HeroIconTile)),
        const Size.square(HeroCardTokens.iconTileSize),
      );
    });

    test('heroFigureText always carries the sign', () {
      expect(
        heroFigureText(const Money(120000, 'VND'), AppLanguage.vi),
        startsWith('+'),
      );
      expect(
        heroFigureText(const Money(-120000, 'VND'), AppLanguage.vi),
        startsWith('−'),
      );
      expect(
        heroFigureText(const Money(0, 'VND'), AppLanguage.vi),
        isNot(anyOf(startsWith('+'), startsWith('−'))),
      );
    });

    testWidgets('200% text and a long figure stay inside the card', (
      tester,
    ) async {
      setUpTestView(tester, size: const Size(320, 640), textScale: 2);
      await tester.pumpWidget(
        themedApp(
          home: _page(
            HeroCard.period(
              eyebrow: 'Tháng 12 · Tài khoản riêng của Lan',
              figure: const HeroFigure('+123.456.789.000 ₫'),
              chips: const [
                HeroChip(label: 'Thu', figure: '+12.500.000 ₫'),
                HeroChip(label: 'Chi', figure: '−8.240.000 ₫'),
              ],
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('BottomActionBar', () {
    Widget bar({Widget? start, Widget? end}) => Scaffold(
      body: const SizedBox.expand(),
      bottomNavigationBar: BottomActionBar(start: start, end: end),
    );
    final delete = DangerTonalButton(
      key: const ValueKey('delete'),
      onPressed: () {},
      child: const Text('Xoá'),
    );
    final edit = FilledButton(
      key: const ValueKey('edit'),
      onPressed: () {},
      child: const Text('Sửa Giao dịch'),
    );

    testWidgets('delete at the start at its label width, edit fills the '
        'rest', (tester) async {
      setUpTestView(tester);
      await tester.pumpWidget(
        themedApp(
          home: bar(start: delete, end: edit),
        ),
      );

      final deleteRect = tester.getRect(find.byKey(const ValueKey('delete')));
      final editRect = tester.getRect(find.byKey(const ValueKey('edit')));
      expect(deleteRect.left, AppSpacing.margin);
      expect(editRect.left, greaterThan(deleteRect.right));
      expect(editRect.right, 360 - AppSpacing.margin);
      expect(editRect.width, greaterThan(deleteRect.width));
    });

    testWidgets('at 200% both buttons are full width, edit on top', (
      tester,
    ) async {
      setUpTestView(tester, textScale: 2);
      await tester.pumpWidget(
        themedApp(
          home: bar(start: delete, end: edit),
        ),
      );

      final deleteRect = tester.getRect(find.byKey(const ValueKey('delete')));
      final editRect = tester.getRect(find.byKey(const ValueKey('edit')));
      expect(editRect.bottom, lessThanOrEqualTo(deleteRect.top));
      expect(deleteRect.width, editRect.width);
    });

    testWidgets('no actions, no bar; one action fills it', (tester) async {
      setUpTestView(tester);
      await tester.pumpWidget(themedApp(home: bar()));
      expect(find.byType(BackdropFilter), findsNothing);

      await tester.pumpWidget(themedApp(home: bar(end: edit)));
      expect(
        tester.getSize(find.byKey(const ValueKey('edit'))).width,
        360 - 2 * AppSpacing.margin,
      );
    });

    testWidgets('is surface at 92% over a 24 px blur', (tester) async {
      setUpTestView(tester);
      await tester.pumpWidget(themedApp(home: bar(end: edit)));

      expect(find.byType(BackdropFilter), findsOneWidget);
      final decoration = _decorationUnder(tester, find.byType(BottomActionBar));
      expect(
        decoration.color,
        AppColors.defaultLight.surface.withValues(alpha: 0.92),
      );
    });
  });
}
