import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/common/field_error.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:yaml/yaml.dart';

import '../../support/design_md.dart';
import '../../support/theme_harness.dart';

/// Compares the `text-field`, `field-error` and `checkbox` themes with the
/// DESIGN.md frontmatter, in light and dark.
void main() {
  final frontmatter = readDesignFrontmatter();
  final components = frontmatter['components'] as YamlMap;
  final spacing = frontmatter['spacing'] as YamlMap;
  final rounded = frontmatter['rounded'] as YamlMap;

  YamlMap component(String name) => components[name] as YamlMap;

  double length(Object? value) {
    final text = '$value'.trim();
    final match = RegExp(r'^\{(spacing|rounded)\.([\w-]+)\}$').firstMatch(text);
    if (match == null) return parsePx(text);
    final group = match.group(1) == 'spacing' ? spacing : rounded;
    return parsePx(group[match.group(2)]);
  }

  /// The colour a `{colors.x}` reference names, in [colors].
  Color color(Object? reference, AppColors colors) {
    final match = RegExp(r'^\{colors\.([\w-]+)\}$').firstMatch('$reference');
    expect(match, isNotNull, reason: '$reference');
    return colors[match!.group(1)!];
  }

  TextStyle typography(Object? reference) {
    final match = RegExp(r'^\{typography\.([\w-]+)\}$')
        .firstMatch('$reference');
    expect(match, isNotNull, reason: '$reference');
    return AppTypography.byToken[match!.group(1)!]!;
  }

  for (final brightness in Brightness.values) {
    final colors = brightness == Brightness.dark
        ? AppColors.defaultDark
        : AppColors.defaultLight;
    final theme = buildAppTheme(brightness);

    group(brightness.name, () {
      test('text-field', () {
        final field = component('text-field');
        final decoration = theme.inputDecorationTheme;
        final fill = decoration.fillColor! as WidgetStateColor;
        expect(decoration.filled, isTrue);
        expect(fill.resolve(const {}), color(field['background'], colors));
        expect(
          fill.resolve({WidgetState.disabled}),
          color(field['disabledBackground'], colors),
        );

        OutlineInputBorder outline(InputBorder? border) =>
            border! as OutlineInputBorder;
        final radius = BorderRadius.circular(length(field['radius']));
        for (final (border, colour, width) in [
          (decoration.border, field['border'], field['borderWidth']),
          (decoration.enabledBorder, field['border'], field['borderWidth']),
          (
            decoration.disabledBorder,
            field['disabledBorder'],
            field['borderWidth'],
          ),
          (
            decoration.focusedBorder,
            field['focusedBorder'],
            field['focusedBorderWidth'],
          ),
          (
            decoration.errorBorder,
            field['errorBorder'],
            field['errorBorderWidth'],
          ),
          (
            decoration.focusedErrorBorder,
            field['errorBorder'],
            field['focusedBorderWidth'],
          ),
        ]) {
          expect(outline(border).borderRadius, radius);
          expect(outline(border).borderSide.color, color(colour, colors));
          expect(outline(border).borderSide.width, parsePx(width));
        }

        expect(decoration.constraints?.minHeight, parsePx(field['minHeight']));
        final padding = '${field['padding']}'.split(RegExp(r'\s+'));
        expect(
          decoration.contentPadding,
          EdgeInsets.symmetric(
            vertical: length(padding[0]),
            horizontal: length(padding[1]),
          ),
        );
        final resting = typography(field['restingLabelTypography']);
        final restingLabel = (decoration.labelStyle! as WidgetStateTextStyle)
            .resolve(<WidgetState>{});
        expect(restingLabel.fontSize, resting.fontSize);
        expect(restingLabel.fontWeight, resting.fontWeight);
        expect(restingLabel.color, color(field['labelColor'], colors));
        final label = typography(field['labelTypography']);
        final floating = decoration.floatingLabelStyle! as WidgetStateTextStyle;
        final unfocused = floating.resolve(<WidgetState>{});
        final focused = floating.resolve({WidgetState.focused});
        expect(unfocused.fontSize, label.fontSize);
        expect(unfocused.fontWeight, label.fontWeight);
        expect(unfocused.color, color(field['labelColor'], colors));
        expect(focused.color, color(field['focusedLabelColor'], colors));
        expect(decoration.floatingLabelBehavior, FloatingLabelBehavior.auto);
        final helper = typography(field['helperTypography']);
        expect(decoration.helperStyle?.fontSize, helper.fontSize);
        expect(
          decoration.helperStyle?.color,
          color(field['helperColor'], colors),
        );
        final input = typography(field['inputTypography']);
        expect(theme.textTheme.bodyLarge?.fontSize, input.fontSize);
      });

      test('field-error', () {
        final error = component('field-error');
        expect(error['icon'], 'error');
        expect(parsePx(error['iconSize']), fieldErrorIconSize);
        final style = theme.inputDecorationTheme.errorStyle!;
        final body = typography(error['typography']);
        expect(style.fontSize, body.fontSize);
        expect(style.color, color(error['textColor'], colors));
        expect(error['iconColor'], error['textColor']);
      });

      test('checkbox', () {
        final checkbox = component('checkbox');
        final data = theme.checkboxTheme;
        expect(parsePx(checkbox['size']), Checkbox.width);
        expect(
          data.shape,
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(length(checkbox['radius'])),
          ),
        );
        const selected = {WidgetState.selected};
        expect(
          data.fillColor!.resolve(selected),
          color(checkbox['checkedBackground'], colors),
        );
        expect(
          data.checkColor!.resolve(selected),
          color(checkbox['checkedForeground'], colors),
        );
        final side = data.side! as WidgetStateBorderSide;
        final unchecked = side.resolve(const {})!;
        expect(unchecked.color, color(checkbox['border'], colors));
        expect(unchecked.width, parsePx(checkbox['borderWidth']));
        expect(length(checkbox['minTouchTarget']), AppSpacing.minTouchTarget);
        expect(theme.materialTapTargetSize, MaterialTapTargetSize.padded);
      });
    });
  }

  testWidgets('a text field is at least 56 tall and an error shows its icon', (
    tester,
  ) async {
    setUpTestView(tester);
    await tester.pumpWidget(
      themedApp(
        home: Scaffold(
          body: Column(
            children: [
              const TextField(decoration: InputDecoration(labelText: 'Email')),
              TextFormField(
                forceErrorText: 'Email không hợp lệ',
                errorBuilder: (_, message) => FieldError(message: message),
                decoration: const InputDecoration(labelText: 'Email 2'),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final box = tester.getSize(
      find.descendant(
        of: find.byType(TextField).first,
        matching: find.byType(InputDecorator),
      ),
    );
    expect(box.height, greaterThanOrEqualTo(textFieldMinHeight));
    final icon = tester.widget<Icon>(
      find.descendant(of: find.byType(FieldError), matching: find.byType(Icon)),
    );
    expect(icon.icon, Symbols.error_rounded);
    expect(icon.size, fieldErrorIconSize);
    expect(icon.color, AppColors.defaultLight.error);
  });
}
