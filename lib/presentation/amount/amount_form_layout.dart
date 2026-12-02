import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The text scale from which the fields and the keypad of an
/// [AmountFormLayout] scroll together (175%, the step where the Save label
/// drops the amount, UX-DR297).
const double amountLargeTextScale = 1.75;

/// The share of a landscape window the keypad takes, at most
/// [amountKeypadSideWidth].
const double amountKeypadSideShare = 0.45;

/// The widest the keypad gets beside the fields in landscape.
const double amountKeypadSideWidth = 420;

/// The text scale of [context], measured at the body size because Android
/// 14+ scales large text less (nonlinear).
double amountTextScaleOf(BuildContext context) {
  final bodySize = AppTypography.bodyLg.fontSize ?? 16;
  return MediaQuery.textScalerOf(context).scale(bodySize) / bodySize;
}

/// The frame of a form with an amount field and its numeric keypad (S11,
/// balance adjustment, budgets): the [fields] in a scroll view at most
/// [mediumMaxContentWidth] wide, the [saveButton] in a bar stuck to the
/// bottom, and the [keypad] when it is not `null`.
///
/// - Portrait, text under [amountLargeTextScale]: the fields scroll, the
///   Save bar sits right above the keypad, the keypad at the bottom.
/// - Portrait, text from [amountLargeTextScale]: the fields and the keypad
///   scroll together above the Save bar.
/// - Landscape (wider than high): the fields scroll on the left, the keypad
///   scrolls on the right ([amountKeypadSideShare] of the width, at most
///   [amountKeypadSideWidth]), and the Save bar spans both under them.
///
/// Whatever sits at the bottom keeps clear of the system bars.
class AmountFormLayout extends StatelessWidget {
  /// Creates the layout.
  const new({
    super.key,
    required this.fields,
    required this.saveButton,
    this.keypad,
  });

  /// The form fields, the amount field first.
  final Widget fields;

  /// The Save button, stretched across the bar.
  final Widget saveButton;

  /// The numeric keypad, or `null` when it is hidden.
  final Widget? keypad;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final margin = windowClassOf(context).margin;
    final keypad = this.keypad;

    Widget constrained(Widget child) => Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: mediumMaxContentWidth),
        child: child,
      ),
    );

    final paddedFields = Padding(
      padding: EdgeInsets.symmetric(
        horizontal: margin,
        vertical: AppSpacing.spaceMd,
      ),
      child: constrained(fields),
    );
    final scrolledFields = SingleChildScrollView(child: paddedFields);

    Widget saveBar({required bool atBottom}) {
      final bar = Padding(
        padding: EdgeInsets.symmetric(
          horizontal: margin,
          vertical: AppSpacing.spaceSm,
        ),
        child: constrained(SizedBox(width: double.infinity, child: saveButton)),
      );
      return DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surface,
          border: Border(top: BorderSide(color: colors.outlineVariant)),
        ),
        child: atBottom ? SafeArea(top: false, child: bar) : bar,
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        if (keypad == null) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: scrolledFields),
              saveBar(atBottom: true),
            ],
          );
        }
        final size = MediaQuery.sizeOf(context);
        if (size.width > size.height) {
          final keypadWidth = math.min(
            constraints.maxWidth * amountKeypadSideShare,
            amountKeypadSideWidth,
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                // Keeps the keypad clear of a side system bar or cutout.
                child: SafeArea(
                  top: false,
                  bottom: false,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: scrolledFields),
                      SizedBox(
                        width: keypadWidth,
                        child: ColoredBox(
                          color: colors.surface,
                          child: SingleChildScrollView(child: keypad),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              saveBar(atBottom: true),
            ],
          );
        }
        if (amountTextScaleOf(context) >= amountLargeTextScale) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [paddedFields, keypad],
                  ),
                ),
              ),
              saveBar(atBottom: true),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: scrolledFields),
            saveBar(atBottom: false),
            ColoredBox(
              color: colors.surface,
              child: SafeArea(top: false, child: keypad),
            ),
          ],
        );
      },
    );
  }
}
