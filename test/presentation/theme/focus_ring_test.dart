import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';

import '../../support/theme_harness.dart';

final Finder _ring = find.byWidgetPredicate(
  (widget) => widget is CustomPaint && widget.painter is FocusRingPainter,
);

FocusRingPainter _painter(WidgetTester tester) =>
    tester.widget<CustomPaint>(_ring).painter! as FocusRingPainter;

Finder _buttonMaterial(Type type) =>
    find.descendant(of: find.byType(type), matching: find.byType(Material));

Widget _page() => Scaffold(
  body: Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FilledButton(onPressed: () {}, child: const Text('Lưu')),
        const SizedBox(height: 24),
        TextButton(onPressed: () {}, child: const Text('Huỷ')),
        const SizedBox(height: 24),
        TonalButton(onPressed: () {}, child: const Text('Sửa')),
        const SizedBox(height: 24),
        ElevatedButton(onPressed: () {}, child: const Text('Xem')),
        const SizedBox(height: 24),
        IconButton(
          onPressed: () {},
          icon: const SizedBox.square(dimension: 24),
        ),
      ],
    ),
  ),
);

void main() {
  for (final brightness in Brightness.values) {
    final colors = brightness == Brightness.dark
        ? AppColors.defaultDark
        : AppColors.defaultLight;

    group('${brightness.name} theme', () {
      testWidgets('Tab to the jade FilledButton draws both rings outside it', (
        tester,
      ) async {
        setUpTestView(tester, brightness: brightness);
        await tester.pumpWidget(themedApp(home: _page()));
        expect(_ring, findsNothing);

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();

        expect(_ring, findsOneWidget);
        final painter = _painter(tester);
        expect(painter.innerColor, colors.surface);
        expect(painter.outerColor, colors.onSurface);
        final button = tester.getRect(_buttonMaterial(FilledButton));
        expect(tester.getRect(_ring), button);

        final (inner, outer) = painter.ringsFor(button.size);
        final local = Offset.zero & button.size;
        // Inner ring: 0-2px outside, outer ring: 2-4px outside.
        expect(inner.outerRect, local.inflate(1));
        expect(outer.outerRect, local.inflate(3));
        // Outer edge radius = button radius (rounded.md) + 4.
        expect(outer.tlRadiusX + focusRingWidth / 2, AppRadius.md + 4);
        expect(
          _ring,
          paints
            ..rrect(
              rrect: inner,
              color: colors.surface,
              strokeWidth: focusRingWidth,
              style: PaintingStyle.stroke,
            )
            ..rrect(
              rrect: outer,
              color: colors.onSurface,
              strokeWidth: focusRingWidth,
              style: PaintingStyle.stroke,
            ),
        );
      });

      testWidgets('Tab to the TextButton on surface moves the ring there', (
        tester,
      ) async {
        setUpTestView(tester, brightness: brightness);
        await tester.pumpWidget(themedApp(home: _page()));

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();

        expect(_ring, findsOneWidget);
        final button = tester.getRect(_buttonMaterial(TextButton));
        expect(tester.getRect(_ring), button);
        final (_, outer) = _painter(tester).ringsFor(button.size);
        // button-text uses rounded.md since Calm Layers.
        expect(
          outer.tlRadiusX + focusRingWidth / 2,
          closeTo(AppRadius.md + focusRingOutset, 1e-9),
        );
      });

      testWidgets('Tab reaches every theme button and rings each one', (
        tester,
      ) async {
        setUpTestView(tester, brightness: brightness);
        await tester.pumpWidget(themedApp(home: _page()));

        // Tab order and DESIGN radius of each theme button.
        const buttons = [
          (FilledButton, AppRadius.md),
          (TextButton, AppRadius.md),
          (TonalButton, AppRadius.md),
          (ElevatedButton, AppRadius.md),
          (IconButton, AppRadius.full),
        ];
        for (final (type, radius) in buttons) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();

          expect(_ring, findsOneWidget, reason: '$type');
          final button = tester.getRect(_buttonMaterial(type));
          expect(tester.getRect(_ring), button, reason: '$type');
          final painter = _painter(tester);
          expect(painter.innerColor, colors.surface, reason: '$type');
          expect(painter.outerColor, colors.onSurface, reason: '$type');
          final (_, outer) = painter.ringsFor(button.size);
          final effectiveRadius = radius < button.height / 2
              ? radius
              : button.height / 2;
          expect(
            outer.tlRadiusX + focusRingWidth / 2,
            closeTo(effectiveRadius + focusRingOutset, 1e-9),
            reason: '$type',
          );
        }
      });

      testWidgets('after a touch the focused button shows no ring', (
        tester,
      ) async {
        setUpTestView(tester, brightness: brightness);
        await tester.pumpWidget(themedApp(home: _page()));
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(_ring, findsOneWidget);

        await tester.tapAt(const Offset(10, 10));
        await tester.pump();

        expect(FocusManager.instance.highlightMode, FocusHighlightMode.touch);
        final focused = FocusManager.instance.primaryFocus!.context!;
        expect(
          find.ancestor(
            of: find.byElementPredicate((element) => element == focused),
            matching: find.byType(FilledButton),
          ),
          findsOneWidget,
        );
        expect(_ring, findsNothing);
      });
    });
  }

  testWidgets('without an Overlay the ring follows the child focus in place', (
    tester,
  ) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: FocusRing(
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: Focus(
              focusNode: node,
              child: const SizedBox(width: 100, height: 40),
            ),
          ),
        ),
      ),
    );
    expect(_ring, findsNothing);
    // No WidgetsApp, so no Tab traversal: focus directly in keyboard mode.
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );

    node.requestFocus();
    await tester.pump();
    expect(node.hasFocus, isTrue);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is CustomPaint &&
            widget.foregroundPainter is FocusRingPainter,
      ),
      findsOneWidget,
    );
    final painter =
        tester
                .widget<CustomPaint>(
                  find.byWidgetPredicate(
                    (widget) =>
                        widget is CustomPaint &&
                        widget.foregroundPainter is FocusRingPainter,
                  ),
                )
                .foregroundPainter!
            as FocusRingPainter;
    // No Theme: the light tokens are used.
    expect(painter.innerColor, AppColors.defaultLight.surface);
    expect(painter.outerColor, AppColors.defaultLight.onSurface);

    node.unfocus();
    // The focus change lands in a microtask after the first frame.
    await tester.pump();
    await tester.pump();
    expect(node.hasFocus, isFalse);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is CustomPaint &&
            widget.foregroundPainter is FocusRingPainter,
      ),
      findsNothing,
    );
  });

  test('FocusRingPainter repaints only when its values change', () {
    final a = FocusRingPainter(
      borderRadius: BorderRadius.circular(4),
      innerColor: AppColors.defaultLight.surface,
      outerColor: AppColors.defaultLight.onSurface,
    );
    final same = FocusRingPainter(
      borderRadius: BorderRadius.circular(4),
      innerColor: AppColors.defaultLight.surface,
      outerColor: AppColors.defaultLight.onSurface,
    );
    final dark = FocusRingPainter(
      borderRadius: BorderRadius.circular(4),
      innerColor: AppColors.defaultDark.surface,
      outerColor: AppColors.defaultDark.onSurface,
    );
    expect(a.shouldRepaint(same), isFalse);
    expect(a.shouldRepaint(dark), isTrue);
  });
}
