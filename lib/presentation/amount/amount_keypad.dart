import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/money/amount_expression.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/amount/amount_input_controller.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';
import 'package:our_money/presentation/theme/motion.dart';

/// How many keys a row of the keypad has (DESIGN `keypad-key` `columns`).
const int keypadColumns = 4;

/// Minimum height of a key (DESIGN `keypad-key` `minHeight`); a key grows
/// with its glyph.
const double keypadKeyMinHeight = AppSpacing.minTouchTarget;

/// The largest text scale of a key's glyph (DESIGN `keypad-key`
/// `glyphMaxScale`); its screen reader label never changes.
const double keypadGlyphMaxScale = 1.5;

/// Space between keys, across and down (DESIGN `keypad-key` `gap`).
const double keypadGap = AppSpacing.spaceSm;

/// Padding around the keys: 8 on top, 16 on the sides, 4 at the bottom.
const EdgeInsets keypadPadding = EdgeInsets.fromLTRB(
  AppSpacing.spaceMd,
  AppSpacing.spaceSm,
  AppSpacing.spaceMd,
  AppSpacing.spaceXs,
);

/// Size of the ⌫ icon at 100% text size.
const double keypadDeleteIconSize = 24;

/// The keys of the keypad, row by row (DESIGN `keypad-key`): `7 8 9 ÷ / 4 5
/// 6 × / 1 2 3 − / 000 0 ⌫ +`, with the decimal mark instead of `000` when
/// the currency has decimals ([hasDecimals]).
List<List<AmountKey>> keypadRows({required bool hasDecimals}) => [
  const [
    AmountKey.digit7,
    AmountKey.digit8,
    AmountKey.digit9,
    AmountKey.divide,
  ],
  const [AmountKey.digit4, AmountKey.digit5, AmountKey.digit6, AmountKey.times],
  const [AmountKey.digit1, AmountKey.digit2, AmountKey.digit3, AmountKey.minus],
  [
    if (hasDecimals) AmountKey.decimal else AmountKey.tripleZero,
    AmountKey.digit0,
    AmountKey.backspace,
    AmountKey.plus,
  ],
];

/// What a screen reader says for [key]: the digit, "cộng", "trừ", "nhân",
/// "chia", "ba số không", "xoá" or "dấu phẩy".
String keypadKeyLabel(AppLocalizations l10n, AmountKey key) => switch (key) {
  AmountKey.tripleZero => l10n.keypadTripleZero,
  AmountKey.decimal => l10n.keypadDecimal,
  AmountKey.plus => l10n.keypadPlus,
  AmountKey.minus => l10n.keypadMinus,
  AmountKey.times => l10n.keypadTimes,
  AmountKey.divide => l10n.keypadDivide,
  AmountKey.backspace => l10n.keypadDelete,
  _ => '${key.digit}',
};

/// The numeric keypad of the amount field (DESIGN `keypad-key` and
/// `keypad-key-operator`): four columns of keys on `surface`, the operators
/// in the last column. Each key presses [controller]; a long press on ⌫
/// clears it. Tapping a key leaves the focus where it is (on the amount
/// field).
class AmountKeypad extends StatelessWidget {
  /// Creates the keypad of [controller].
  const new({super.key, required this.controller, required this.language});

  /// The amount the keys type into, shared with the field.
  final AmountInputController controller;

  /// The language of the decimal mark.
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: l10n.keypadLabel,
      child: ColoredBox(
        color: colors.surface,
        child: Padding(
          padding: keypadPadding,
          child: ListenableBuilder(
            listenable: controller,
            builder: (context, _) {
              final rows = keypadRows(
                hasDecimals: minorDigitsOf(controller.currency) > 0,
              );
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (index, row) in rows.indexed) ...[
                    if (index > 0) const SizedBox(height: keypadGap),
                    // Kept: the keys of a row share the height of the tallest.
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final (column, key) in row.indexed) ...[
                            if (column > 0) const SizedBox(width: keypadGap),
                            Expanded(
                              child: KeypadKey(
                                key: ValueKey('keypad-key-${key.name}'),
                                amountKey: key,
                                language: language,
                                onPressed: () => controller.press(key),
                                onLongPress: key == AmountKey.backspace
                                    ? controller.clear
                                    : null,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// One key of an [AmountKeypad]: DESIGN `keypad-key`, or
/// `keypad-key-operator` for `÷ × − +`.
///
/// At least [keypadKeyMinHeight] high, growing with its glyph, whose text
/// scale is capped at [keypadGlyphMaxScale].
class KeypadKey extends StatefulWidget {
  /// Creates the key of [amountKey].
  const new({
    super.key,
    required this.amountKey,
    required this.language,
    required this.onPressed,
    this.onLongPress,
  });

  /// The key.
  final AmountKey amountKey;

  /// The language of the decimal mark.
  final AppLanguage language;

  /// Called when the key is pressed.
  final VoidCallback onPressed;

  /// Called on a long press, or `null`.
  final VoidCallback? onLongPress;

  @override
  State<KeypadKey> createState() => _KeypadKeyState();
}

class _KeypadKeyState extends State<KeypadKey> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final key = widget.amountKey;
    final isOperator = key.operator != null;
    // Number keys are white and raised, operator keys tonal as a
    // `TonalButton` (Calm Layers).
    final dark = Theme.brightnessOf(context) == Brightness.dark;
    final tonal = dark
        ? colors.primaryContainer
        : Color.alphaBlend(
            colors.primary.withValues(
              alpha: ButtonTonalTokens.backgroundOpacity,
            ),
            colors.surfaceContainerLowest,
          );
    final background = isOperator
        ? (_pressed
              ? Color.alphaBlend(
                  colors.primary.withValues(
                    alpha: ButtonTonalTokens.stateLayerOpacity,
                  ),
                  tonal,
                )
              : tonal)
        : (_pressed
              ? colors.surfaceContainerHigh
              : colors.surfaceContainerLowest);
    final foreground = isOperator
        ? (dark ? colors.onPrimaryContainer : colors.primary)
        : colors.onSurface;
    final textScaler = MediaQuery.textScalerOf(context)
        .clamp(maxScaleFactor: keypadGlyphMaxScale);
    final glyph = key == AmountKey.backspace
        ? Icon(
            Symbols.backspace_rounded,
            size: textScaler.scale(keypadDeleteIconSize),
            color: foreground,
          )
        : Text(
            switch (key) {
              AmountKey.tripleZero => '000',
              AmountKey.decimal => decimalMarkOf(widget.language),
              _ => key.operator?.symbol ?? '${key.digit}',
            },
            textAlign: TextAlign.center,
            textScaler: textScaler,
            style:
                (isOperator
                        ? AppTypography.headlineMd
                        : AppTypography.headlineSm)
                    .copyWith(color: foreground),
          );
    const radius = BorderRadius.all(Radius.circular(AppRadius.md));
    final onLongPress = widget.onLongPress;
    return Semantics(
      button: true,
      label: keypadKeyLabel(l10n, key),
      onTap: widget.onPressed,
      onLongPress: onLongPress,
      onLongPressHint: onLongPress == null
          ? null
          : l10n.keypadDeleteLongPressHint,
      excludeSemantics: true,
      child: FocusRing(
        borderRadius: radius,
        child: PressScale(
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              boxShadow: isOperator ? null : context.appElevation.level1,
            ),
            child: Material(
              color: background,
              borderRadius: radius,
              child: InkWell(
                onTap: widget.onPressed,
                onLongPress: onLongPress,
                onHighlightChanged: (pressed) =>
                    setState(() => _pressed = pressed),
                borderRadius: radius,
                splashFactory: NoSplash.splashFactory,
                highlightColor: Colors.transparent,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: keypadKeyMinHeight,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.spaceSm,
                      horizontal: AppSpacing.spaceXs,
                    ),
                    child: Center(child: glyph),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
