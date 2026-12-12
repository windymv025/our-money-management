import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

import '../../support/theme_harness.dart';

const Key _clipped = Key('clipped');
const Key _reference = Key('reference');

/// A card as DESIGN draws it (`rounded.md`, `space-md` padding) holding the
/// four diacritic samples in [style]. [clip] clips the content to the card,
/// the strictest case for diacritics.
Widget _card(TextStyle style, {required bool clip}) => Material(
  color: AppColors.light.surfaceContainerLowest,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(AppRadius.md)),
  ),
  clipBehavior: clip ? Clip.antiAlias : Clip.none,
  child: Padding(
    padding: const EdgeInsets.all(AppSpacing.spaceMd),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final sample in diacriticSamples)
          Text(sample, style: style.copyWith(color: AppColors.light.onSurface)),
      ],
    ),
  ),
);

/// Two copies of the card, clipped and not, each in its own boundary with a
/// margin around it so ink outside the unclipped card is still captured.
Widget _page(TextStyle style) => Scaffold(
  body: SingleChildScrollView(
    child: Column(
      children: [
        for (final (key, clip) in [(_clipped, true), (_reference, false)])
          RepaintBoundary(
            key: key,
            child: ColoredBox(
              color: AppColors.light.surface,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.margin),
                child: _card(style, clip: clip),
              ),
            ),
          ),
      ],
    ),
  ),
);

/// The bounding box of the dark text ink in the boundary [key]: pixels with
/// any channel below 200, which neither light background (`surface`,
/// `surface-container-lowest`) nor the blend of their edges reaches.
Future<Rect?> _inkBounds(WidgetTester tester, Key key) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
  final bytes = (await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = await image.toByteData();
    final result = (data!, image.width, image.height);
    image.dispose();
    return result;
  }))!;
  final (data, width, height) = bytes;
  int? left;
  int? top;
  int? right;
  int? bottom;
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final offset = (y * width + x) * 4;
      final dark =
          data.getUint8(offset + 3) > 0 &&
          (data.getUint8(offset) < 200 ||
              data.getUint8(offset + 1) < 200 ||
              data.getUint8(offset + 2) < 200);
      if (!dark) continue;
      left = left == null || x < left ? x : left;
      right = right == null || x > right ? x : right;
      top ??= y;
      bottom = y;
    }
  }
  if (left == null) return null;
  return Rect.fromLTRB(
    left.toDouble(),
    top!.toDouble(),
    right!.toDouble() + 1,
    bottom!.toDouble() + 1,
  );
}

/// The line metrics of [paragraph], from a [TextPainter] laid out the same
/// way.
List<ui.LineMetrics> _lineMetrics(RenderParagraph paragraph) {
  final painter = TextPainter(
    text: paragraph.text,
    textAlign: paragraph.textAlign,
    textDirection: paragraph.textDirection,
    textScaler: paragraph.textScaler,
    textHeightBehavior: paragraph.textHeightBehavior,
    textWidthBasis: paragraph.textWidthBasis,
    locale: paragraph.locale,
    strutStyle: paragraph.strutStyle,
  )..layout(maxWidth: paragraph.size.width);
  final lines = painter.computeLineMetrics();
  painter.dispose();
  return lines;
}

void main() {
  for (final scale in [1.0, 2.0]) {
    group('at ${(scale * 100).round()}% text size, 360 wide', () {
      for (final MapEntry(key: name, value: token)
          in typographyTokens.entries) {
        testWidgets('$name: line height, no overflow, diacritics not cut', (
          tester,
        ) async {
          setUpTestView(tester, size: const Size(360, 3000), textScale: scale);
          await tester.pumpWidget(
            themedApp(home: _page(AppTypography.byToken[name]!)),
          );
          expect(tester.takeException(), isNull);

          final paragraphs = tester
              .renderObjectList<RenderParagraph>(
                find.descendant(
                  of: find.byKey(_clipped),
                  matching: find.byType(RichText),
                ),
              )
              .toList();
          expect(paragraphs, hasLength(diacriticSamples.length));
          for (final paragraph in paragraphs) {
            final lines = _lineMetrics(paragraph);
            expect(lines, isNotEmpty);
            for (final line in lines) {
              expect(
                line.height,
                closeTo(token.lineHeight * scale, 0.01),
                reason: '${paragraph.text.toPlainText()} line height',
              );
            }
            expect(
              paragraph.size.height,
              closeTo(token.lineHeight * scale * lines.length, 0.01),
            );
            expect(paragraph.didExceedMaxLines, isFalse);
            expect(
              paragraph.textSize.width,
              lessThanOrEqualTo(paragraph.size.width + 0.01),
            );
          }

          final clippedInk = await _inkBounds(tester, _clipped);
          final referenceInk = await _inkBounds(tester, _reference);
          expect(clippedInk, isNotNull);
          expect(referenceInk, isNotNull);
          for (final (side, a, b) in [
            ('top', clippedInk!.top, referenceInk!.top),
            ('bottom', clippedInk.bottom, referenceInk.bottom),
            ('left', clippedInk.left, referenceInk.left),
            ('right', clippedInk.right, referenceInk.right),
          ]) {
            expect(a, closeTo(b, 1), reason: 'ink $side cut by the card');
          }
        });
      }
    });
  }

  test('display and currency tokens use tabular figures', () {
    for (final style in [
      AppTypography.displayLg,
      AppTypography.displayLgMobile,
      AppTypography.currencyDisplay,
      AppTypography.currencyBody,
    ]) {
      expect(style.fontFeatures, [const ui.FontFeature.tabularFigures()]);
    }
  });
}
