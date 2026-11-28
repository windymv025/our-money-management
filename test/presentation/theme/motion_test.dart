import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/theme/motion.dart';

import '../../support/theme_harness.dart';

const Key _firstPage = Key('first-page');
const Key _secondPage = Key('second-page');
const Key _sheet = Key('sheet');
const Key _pressable = Key('pressable');

/// The opacity [finder] is painted with: the product of every opacity
/// render object above it.
double _effectiveOpacity(WidgetTester tester, Finder finder) {
  var opacity = 1.0;
  RenderObject? node = tester.renderObject(finder);
  while (node != null) {
    if (node is RenderAnimatedOpacityMixin) {
      opacity *= node.opacity.value;
    } else if (node is RenderOpacity) {
      opacity *= node.opacity;
    }
    node = node.parent;
  }
  return opacity;
}

Widget _home() => Builder(
  builder: (context) => Scaffold(
    key: _firstPage,
    body: Center(
      child: PressScale(
        child: Container(
          key: _pressable,
          width: 200,
          height: 100,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    ),
  ),
);

void _pushSecondPage(WidgetTester tester) {
  tester
      .state<NavigatorState>(find.byType(Navigator))
      .push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(key: _secondPage, body: SizedBox()),
        ),
      );
}

void _openSheet(WidgetTester tester) {
  unawaited(
    showAppModalBottomSheet<void>(
      context: tester.element(find.byKey(_firstPage)),
      builder: (_) => const SizedBox(key: _sheet, height: 200),
    ),
  );
}

void main() {
  testWidgets('reduceMotionOf reads MediaQuery.disableAnimations', (
    tester,
  ) async {
    late bool reduce;
    Widget probe(bool disableAnimations) => MediaQuery(
      data: MediaQueryData(disableAnimations: disableAnimations),
      child: Builder(
        builder: (context) {
          reduce = reduceMotionOf(context);
          return const SizedBox();
        },
      ),
    );
    await tester.pumpWidget(probe(true));
    expect(reduce, isTrue);
    await tester.pumpWidget(probe(false));
    expect(reduce, isFalse);
  });

  group('reduced motion on', () {
    testWidgets('a pushed route only fades in, without moving', (tester) async {
      setUpTestView(tester, disableAnimations: true);
      await tester.pumpWidget(themedApp(home: _home()));
      expect(reduceMotionOf(tester.element(find.byKey(_firstPage))), isTrue);

      _pushSecondPage(tester);
      await tester.pump();
      // The platform flag runs route animations 20 times faster (for
      // example 300 ms becomes 15 ms); 5 ms is inside every transition.
      await tester.pump(const Duration(milliseconds: 5));

      expect(tester.getTopLeft(find.byKey(_secondPage)), Offset.zero);
      expect(tester.getTopLeft(find.byKey(_firstPage)), Offset.zero);
      final opacity = _effectiveOpacity(tester, find.byKey(_secondPage));
      expect(opacity, greaterThan(0));
      expect(opacity, lessThan(1));

      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byKey(_secondPage)), Offset.zero);
      expect(_effectiveOpacity(tester, find.byKey(_secondPage)), 1);
    }, variant: TargetPlatformVariant.all());

    testWidgets('the bottom sheet stays in place and fades in and out', (
      tester,
    ) async {
      setUpTestView(tester, disableAnimations: true);
      await tester.pumpWidget(themedApp(home: _home()));

      _openSheet(tester);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final midTop = tester.getTopLeft(find.byKey(_sheet));
      final midOpacity = _effectiveOpacity(tester, find.byKey(_sheet));

      await tester.pump(reducedMotionFadeDuration);
      await tester.pumpAndSettle();
      final finalTop = tester.getTopLeft(find.byKey(_sheet));

      expect(finalTop.dy, 640 - 200);
      expect(midTop, finalTop);
      expect(midOpacity, closeTo(0.5, 0.05));
      expect(_effectiveOpacity(tester, find.byKey(_sheet)), 1);

      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.getTopLeft(find.byKey(_sheet)), finalTop);
      expect(_effectiveOpacity(tester, find.byKey(_sheet)), lessThan(1));

      await tester.pumpAndSettle();
      expect(find.byKey(_sheet), findsNothing);
    });

    testWidgets('PressScale keeps scale 1.0 while pressed', (tester) async {
      setUpTestView(tester, disableAnimations: true);
      await tester.pumpWidget(themedApp(home: _home()));
      final rest = tester.getRect(find.byKey(_pressable));

      final gesture = await tester.startGesture(rest.center);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.getRect(find.byKey(_pressable)), rest);
      await tester.pump(pressScaleDuration);
      expect(tester.getRect(find.byKey(_pressable)), rest);

      await gesture.up();
      await tester.pumpAndSettle();
    });
  });

  group('reduced motion off', () {
    testWidgets(
      'a pushed route uses the platform transition, which moves',
      (tester) async {
        setUpTestView(tester);
        await tester.pumpWidget(themedApp(home: _home()));
        expect(reduceMotionOf(tester.element(find.byKey(_firstPage))), isFalse);

        _pushSecondPage(tester);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));

        expect(tester.getTopLeft(find.byKey(_secondPage)), isNot(Offset.zero));

        await tester.pumpAndSettle();
        expect(tester.getTopLeft(find.byKey(_secondPage)), Offset.zero);
      },
      // The sliding transitions; the desktop zoom scales a snapshot, which
      // a hit-test position does not show.
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );

    testWidgets('every platform keeps the framework default transition', (
      tester,
    ) async {
      setUpTestView(tester);
      await tester.pumpWidget(themedApp(home: _home()));

      final theme = Theme.of(tester.element(find.byKey(_firstPage)));
      final builder =
          theme.pageTransitionsTheme.builders[theme.platform]!
              as ReducedMotionPageTransitionsBuilder;
      final frameworkDefault =
          const PageTransitionsTheme().builders[theme.platform] ??
          const ZoomPageTransitionsBuilder();
      expect(builder.platformBuilder.runtimeType, frameworkDefault.runtimeType);
      expect(builder.transitionDuration, frameworkDefault.transitionDuration);
    }, variant: TargetPlatformVariant.all());

    testWidgets('the bottom sheet slides up', (tester) async {
      setUpTestView(tester);
      await tester.pumpWidget(themedApp(home: _home()));

      _openSheet(tester);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final midTop = tester.getTopLeft(find.byKey(_sheet));
      expect(_effectiveOpacity(tester, find.byKey(_sheet)), 1);

      await tester.pumpAndSettle();
      final finalTop = tester.getTopLeft(find.byKey(_sheet));

      expect(finalTop.dy, 640 - 200);
      expect(midTop.dy, greaterThan(finalTop.dy));
    });

    testWidgets('PressScale: press then drag beyond slop restores full size', (
      tester,
    ) async {
      setUpTestView(tester);
      await tester.pumpWidget(themedApp(home: _home()));
      final rest = tester.getRect(find.byKey(_pressable));

      final gesture = await tester.startGesture(rest.center);
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byKey(_pressable)).width,
        closeTo(rest.width * pressedScale, 1e-6),
      );

      await gesture.moveBy(const Offset(0, kTouchSlop + 1));
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byKey(_pressable)), rest);

      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('PressScale: two pointers, still pressed after the first '
        'lifts', (tester) async {
      setUpTestView(tester);
      await tester.pumpWidget(themedApp(home: _home()));
      final rest = tester.getRect(find.byKey(_pressable));
      final pressedWidth = rest.width * pressedScale;

      final first = await tester.startGesture(rest.center, pointer: 1);
      final second = await tester.startGesture(
        rest.center + const Offset(20, 0),
        pointer: 2,
      );
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byKey(_pressable)).width,
        closeTo(pressedWidth, 1e-6),
      );

      await first.up();
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byKey(_pressable)).width,
        closeTo(pressedWidth, 1e-6),
      );

      await second.up();
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byKey(_pressable)), rest);
    });

    testWidgets('PressScale shrinks to 0.97 while pressed and comes back', (
      tester,
    ) async {
      setUpTestView(tester);
      await tester.pumpWidget(themedApp(home: _home()));
      final rest = tester.getRect(find.byKey(_pressable));

      final gesture = await tester.startGesture(rest.center);
      await tester.pump();
      await tester.pump(pressScaleDuration ~/ 2);
      final midWidth = tester.getRect(find.byKey(_pressable)).width;
      expect(midWidth, lessThan(rest.width));
      expect(midWidth, greaterThan(rest.width * pressedScale));

      await tester.pump(pressScaleDuration);
      final pressed = tester.getRect(find.byKey(_pressable));
      expect(pressed.width, closeTo(rest.width * pressedScale, 1e-6));
      expect(pressed.height, closeTo(rest.height * pressedScale, 1e-6));
      expect(pressed.center, rest.center);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byKey(_pressable)), rest);
    });
  });
}
