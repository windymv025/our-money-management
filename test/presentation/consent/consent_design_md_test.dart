import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:yaml/yaml.dart';

import '../../support/design_md.dart';
import '../../support/theme_harness.dart';

/// Compares the switch theme with the DESIGN.md `toggle-switch` component,
/// in light and dark.
void main() {
  final frontmatter = readDesignFrontmatter();
  final toggle =
      (frontmatter['components'] as YamlMap)['toggle-switch'] as YamlMap;
  final spacing = frontmatter['spacing'] as YamlMap;

  Color color(Object? reference, AppColors colors) {
    final match = RegExp(r'^\{colors\.([\w-]+)\}$').firstMatch('$reference');
    expect(match, isNotNull, reason: '$reference');
    return colors[match!.group(1)!];
  }

  const on = {WidgetState.selected};
  const off = <WidgetState>{};
  const onDisabled = {WidgetState.selected, WidgetState.disabled};
  const offDisabled = {WidgetState.disabled};

  for (final brightness in Brightness.values) {
    final colors = brightness == Brightness.dark
        ? AppColors.defaultDark
        : AppColors.defaultLight;
    final data = buildAppTheme(brightness).switchTheme;

    group(brightness.name, () {
      test('on: primary track, on-primary thumb with a primary check', () {
        expect(data.trackColor!.resolve(on), color(toggle['trackOn'], colors));
        expect(data.thumbColor!.resolve(on), color(toggle['thumbOn'], colors));
        expect(data.trackOutlineColor!.resolve(on), Colors.transparent);
        final icon = data.thumbIcon!.resolve(on)!;
        expect(toggle['thumbOnIcon'], 'check');
        expect(icon.icon, Symbols.check_rounded);
        expect(icon.color, color(toggle['thumbOnIconColor'], colors));
      });

      test('off: highest surface track, 2px outline border, outline thumb', () {
        expect(
          data.trackColor!.resolve(off),
          color(toggle['trackOff'], colors),
        );
        expect(
          data.trackOutlineColor!.resolve(off),
          color(toggle['trackOffBorder'], colors),
        );
        expect(
          data.trackOutlineWidth!.resolve(off),
          parsePx(toggle['trackOffBorderWidth']),
        );
        expect(
          data.thumbColor!.resolve(off),
          color(toggle['thumbOff'], colors),
        );
        expect(data.thumbIcon!.resolve(off), isNull);
      });

      test('disabled: the same colours at the disabled opacity', () {
        final opacity = (toggle['disabledOpacity'] as num).toDouble();
        expect(opacity, disabledOpacity);
        expect(
          data.trackColor!.resolve(onDisabled),
          color(toggle['trackOn'], colors).withValues(alpha: opacity),
        );
        expect(
          data.thumbColor!.resolve(offDisabled),
          color(toggle['thumbOff'], colors).withValues(alpha: opacity),
        );
      });
    });
  }

  testWidgets('a switch is 52x32 with a 48 tap target', (tester) async {
    setUpTestView(tester);
    await tester.pumpWidget(
      themedApp(
        home: Scaffold(
          body: Center(child: Switch(value: true, onChanged: (_) {})),
        ),
      ),
    );

    final size = tester.getSize(find.byType(Switch));
    expect(size.width, greaterThanOrEqualTo(parsePx(toggle['width'])));
    expect(
      size.height,
      greaterThanOrEqualTo(parsePx(spacing['min-touch-target'])),
    );
    expect('${toggle['minTouchTarget']}', '{spacing.min-touch-target}');
    expect(parsePx(spacing['min-touch-target']), AppSpacing.minTouchTarget);
    expect(parsePx(toggle['height']), 32);
  });
}
