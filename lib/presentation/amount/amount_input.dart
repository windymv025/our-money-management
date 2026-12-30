import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/money/amount_expression.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/amount/amount_input_controller.dart';
import 'package:our_money/presentation/common/field_error.dart';
import 'package:our_money/presentation/common/money_speech.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Width of the (invisible) border of the amount field at rest. DESIGN
/// `amount-input` has no border at rest (Calm Layers); the transparent 1px
/// keeps the box the same size when the focus border appears.
const double amountInputBorderWidth = 1;

/// Border width of the amount field with focus or an error (DESIGN
/// `amount-input` `focusedBorderWidth`).
const double amountInputFocusedBorderWidth = 1.5;

/// Width of the caret of a focused amount field.
const double amountInputCaretWidth = 2;

/// How long after the last change an error of the expression is announced
/// to screen readers, so they never read each key.
const Duration amountErrorAnnounceDelay = Duration(seconds: 1);

/// The message of [error] for an amount of [currency], such as "Không chia
/// được cho 0". [EmptyAmountExpression] gives "Nhập số tiền", the reason a
/// Save button stays off; the field itself shows no error when it is empty.
String amountExpressionErrorMessage(
  AppLocalizations l10n,
  AmountExpressionError error,
  String currency,
) => switch (error) {
  EmptyAmountExpression() => l10n.amountErrorEmpty,
  AmountStartsWithOperator(:final operator) => l10n.amountErrorStartsWith(
    operator.symbol,
  ),
  IncompleteAmountExpression(:final operator) => l10n.amountErrorIncomplete(
    operator.symbol,
  ),
  AmountTooManyFractionDigits() => l10n.amountErrorTooManyDecimals(
    currencySymbolOf(currency),
    minorDigitsOf(currency),
  ),
  AmountDivideByZero() => l10n.amountErrorDivideByZero,
  AmountTooLarge() => l10n.amountErrorTooLarge,
  ZeroAmount() => l10n.amountErrorZero,
  InvalidAmountExpression() => l10n.amountErrorInvalid,
};

/// [expression] as the user sees it in [language]: the decimal mark of the
/// language ([decimalMarkOf]) instead of `.`.
String displayedAmountExpression(String expression, AppLanguage language) =>
    expression.replaceAll(expressionDecimalMark, decimalMarkOf(language));

final RegExp _operatorPattern = RegExp('[+−×÷]');

/// A zero-width space: a place where a line may break.
const String _wordBreak = '\u200B';

/// [expression] as a screen reader says it: the numbers as typed, the
/// operators in words ("cộng", "trừ", "nhân", "chia") and a `−` at the start
/// as "âm": `350000+42000` is "350000 cộng 42000".
String spokenAmountExpression(
  AppLocalizations l10n,
  String expression,
  AppLanguage language,
) {
  final parts = <String>[];
  final number = StringBuffer();
  var negative = false;
  void addNumber() {
    if (number.isEmpty) return;
    final text = displayedAmountExpression(number.toString(), language);
    parts.add(negative ? l10n.amountSpokenNegative(text) : text);
    negative = false;
    number.clear();
  }

  for (var i = 0; i < expression.length; i++) {
    final operator = AmountOperator.fromSymbol(expression[i]);
    if (operator == null) {
      number.write(expression[i]);
    } else if (i == 0 && operator == AmountOperator.minus) {
      negative = true;
    } else {
      addNumber();
      parts.add(switch (operator) {
        AmountOperator.plus => l10n.keypadPlus,
        AmountOperator.minus => l10n.keypadMinus,
        AmountOperator.times => l10n.keypadTimes,
        AmountOperator.divide => l10n.keypadDivide,
      });
    }
  }
  if (negative && number.isEmpty) {
    parts.add(l10n.amountSpokenNegative('').trim());
    negative = false;
  }
  addNumber();
  return parts.join(' ');
}

/// DESIGN `amount-input`: the amount field of the record form, the balance
/// adjustment, budgets and rates (FR-16, FR-45).
///
/// A box with the fixed [label] ("Số tiền" by default), the currency
/// symbol and the typed expression of [controller] (wrapping when long,
/// with a caret while it has focus), and under it the result "= 392.000 ₫"
/// in the colour of [tone] (a negative result in `expense-text`), " (đã làm
/// tròn)" when it was rounded, or a `field-error` instead when the
/// expression is wrong.
///
/// A tap gives it focus and calls [onTap]; it never opens the system
/// keyboard. The numbers come from an `AmountKeypad` on the same
/// controller, or from a hardware keyboard while it has focus: characters
/// through [amountKeyForCharacter], Backspace, and Enter for [onSubmitted].
///
/// Screen readers read it as a text field ("Số tiền, Chi" and "350000 cộng
/// 42000, bằng 392.000 đồng") that they can set the text of, with a "Xoá
/// hết" action; an error is announced once typing has stopped for
/// [amountErrorAnnounceDelay].
class AmountInput extends StatefulWidget {
  /// Creates the field of [controller].
  const new({
    super.key,
    required this.controller,
    required this.language,
    this.tone = AmountTone.neutral,
    this.focusNode,
    this.autofocus = false,
    this.onTap,
    this.onSubmitted,
    this.onTab,
    this.label,
  });

  /// The fixed label above the expression, "Số tiền" by default (the
  /// balance adjustment says "Số dư thực tế").
  final String? label;

  /// The expression and its value, shared with the keypad.
  final AmountInputController controller;

  /// The language of the numbers and the decimal mark.
  final AppLanguage language;

  /// The kind of amount: the colour of the result and the kind read after
  /// the label (none for a neutral amount).
  final AmountTone tone;

  /// The focus of the field, or `null` for its own.
  final FocusNode? focusNode;

  /// Whether the field takes focus when it is first shown.
  final bool autofocus;

  /// Called when the field is tapped.
  final VoidCallback? onTap;

  /// Called when Enter is pressed on a hardware keyboard.
  final VoidCallback? onSubmitted;

  /// Called when Tab is pressed on a hardware keyboard; the focus then moves
  /// on as usual.
  final VoidCallback? onTab;

  @override
  State<AmountInput> createState() => _AmountInputState();
}

class _AmountInputState extends State<AmountInput> {
  FocusNode? _ownFocusNode;
  Timer? _announceTimer;

  FocusNode get _focusNode =>
      widget.focusNode ??
      (_ownFocusNode ??= FocusNode(debugLabel: 'AmountInput'));

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_handleChange);
    _focusNode.addListener(_handleFocusChange);
  }

  @override
  void didUpdateWidget(AmountInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleChange);
      widget.controller.addListener(_handleChange);
    }
    if (oldWidget.focusNode != widget.focusNode) {
      (oldWidget.focusNode ?? _ownFocusNode)?.removeListener(
        _handleFocusChange,
      );
      _focusNode.addListener(_handleFocusChange);
    }
  }

  @override
  void dispose() {
    _announceTimer?.cancel();
    widget.controller.removeListener(_handleChange);
    _focusNode.removeListener(_handleFocusChange);
    _ownFocusNode?.dispose();
    super.dispose();
  }

  void _handleChange() {
    setState(() {});
    _announceTimer?.cancel();
    _announceTimer = Timer(amountErrorAnnounceDelay, _announceError);
  }

  void _handleFocusChange() => setState(() {});

  void _announceError() {
    if (!mounted) return;
    final controller = widget.controller;
    final evaluation = controller.evaluation;
    if (evaluation is! Err<AmountValue, AmountExpressionError>) return;
    final error = evaluation.error;
    if (error is EmptyAmountExpression) return;
    unawaited(
      SemanticsService.sendAnnouncement(
        View.of(context),
        amountExpressionErrorMessage(
          AppLocalizations.of(context),
          error,
          controller.currency,
        ),
        Directionality.of(context),
      ),
    );
  }

  void _handleTap() {
    _focusNode.requestFocus();
    widget.onTap?.call();
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed ||
        keyboard.isMetaPressed ||
        keyboard.isAltPressed) {
      return KeyEventResult.ignored;
    }
    final logicalKey = event.logicalKey;
    if (logicalKey == LogicalKeyboardKey.backspace) {
      widget.controller.press(AmountKey.backspace);
      return KeyEventResult.handled;
    }
    if (logicalKey == LogicalKeyboardKey.enter ||
        logicalKey == LogicalKeyboardKey.numpadEnter) {
      // Holding Enter submits once, not once per repeat.
      if (event is KeyDownEvent) widget.onSubmitted?.call();
      return KeyEventResult.handled;
    }
    if (logicalKey == LogicalKeyboardKey.tab) {
      if (event is KeyDownEvent && !keyboard.isShiftPressed) {
        widget.onTab?.call();
      }
      return KeyEventResult.ignored;
    }
    // The numpad decimal key types `.` whatever the language, so it is the
    // decimal mark even in Vietnamese, where `.` is a thousands separator.
    if (logicalKey == LogicalKeyboardKey.numpadDecimal) {
      widget.controller.press(AmountKey.decimal);
      return KeyEventResult.handled;
    }
    final character = event.character;
    // No character, or a control character such as Tab: not for the field.
    if (character == null ||
        character.isEmpty ||
        character.codeUnitAt(0) < 0x20) {
      return KeyEventResult.ignored;
    }
    final key = amountKeyForCharacter(character, widget.language);
    if (key != null) widget.controller.press(key);
    // A skipped character (a thousands separator, a letter) is still typed
    // into the field, so it never triggers a shortcut elsewhere.
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final controller = widget.controller;
    final language = widget.language;
    final evaluation = controller.evaluation;
    final value = switch (evaluation) {
      Ok(:final value) => value,
      Err() => null,
    };
    final error = switch (evaluation) {
      Err(:final error) when error is! EmptyAmountExpression => error,
      _ => null,
    };
    final errorMessage = error == null
        ? null
        : amountExpressionErrorMessage(l10n, error, controller.currency);
    final focused = _focusNode.hasFocus;
    final borderColor = error != null
        ? colors.error
        : focused
        ? colors.primary
        : colors.outlineField;
    final borderWidth = error != null || focused
        ? amountInputFocusedBorderWidth
        : amountInputBorderWidth;

    // The expression line: symbol, expression and caret in one wrapping
    // paragraph.
    final expression = controller.expression;
    final expressionStyle = AppTypography.displayLgMobile.copyWith(
      color: colors.onSurface,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final symbolStyle = AppTypography.headlineLg.copyWith(
      color: colors.onSurfaceVariant,
    );
    final symbol = currencySymbolOf(controller.currency);
    final caret = focused
        ? WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: SizedBox(
              width: amountInputCaretWidth,
              height: MediaQuery.textScalerOf(context)
                  .scale(expressionStyle.fontSize!),
              child: ColoredBox(color: colors.primary),
            ),
          )
        : null;
    final typed = expression.isEmpty
        ? TextSpan(
            text: '0',
            style: expressionStyle.copyWith(color: colors.onSurfaceVariant),
          )
        : TextSpan(
            // A long expression wraps after an operator rather than inside
            // a number.
            text: displayedAmountExpression(expression, language)
                .replaceAllMapped(
                  _operatorPattern,
                  (match) => '${match[0]}$_wordBreak',
                ),
          );
    // An empty field shows "0" as a hint, with the caret before it.
    final number = <InlineSpan>[
      if (expression.isEmpty) ?caret,
      typed,
      if (expression.isNotEmpty) ?caret,
    ];
    const space = '\u00A0';
    final spans = switch (language) {
      AppLanguage.vi => [
        ...number,
        TextSpan(text: '$space$symbol', style: symbolStyle),
      ],
      AppLanguage.en => [
        TextSpan(
          text: symbol == controller.currency ? '$symbol$space' : symbol,
          style: symbolStyle,
        ),
        ...number,
      ],
    };

    final resultColor = value == null || value.money.minor < 0
        ? colors.expenseText
        : switch (widget.tone) {
            AmountTone.income => colors.incomeText,
            AmountTone.expense => colors.expenseText,
            AmountTone.transfer => colors.transfer,
            AmountTone.neutral => colors.onSurface,
          };
    final resultLine = value == null
        ? null
        : Text(
            '= ${formatMoney(value.money, language)}'
            '${value.rounded ? ' ${l10n.amountResultRounded}' : ''}',
            style: AppTypography.headlineMd.copyWith(
              color: resultColor,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          );

    final box = DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        border: Border.all(color: borderColor, width: borderWidth),
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.md)),
      ),
      child: Padding(
        // The thicker border takes its width from the padding, so the
        // content never moves.
        padding: EdgeInsets.all(
          AppSpacing.spaceMd + amountInputBorderWidth - borderWidth,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.label ?? l10n.amountInputLabel,
              style: AppTypography.labelMd.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.spaceXs),
            Text.rich(TextSpan(style: expressionStyle, children: spans)),
            if (resultLine != null) ...[
              const SizedBox(height: AppSpacing.spaceXs),
              resultLine,
            ] else if (errorMessage != null) ...[
              const SizedBox(height: AppSpacing.spaceSm),
              FieldError(message: errorMessage),
            ],
          ],
        ),
      ),
    );

    final toneWord = switch (widget.tone) {
      AmountTone.income => l10n.amountToneIncome,
      AmountTone.expense => l10n.amountToneExpense,
      AmountTone.transfer => l10n.amountToneTransfer,
      AmountTone.neutral => null,
    };
    final spokenExpression = spokenAmountExpression(l10n, expression, language);
    final spokenOutcome = value != null
        ? [
            l10n.amountResultSpoken(spokenMoney(l10n, language, value.money)),
            if (value.rounded) l10n.amountRoundedSpoken,
          ].join(', ')
        : errorMessage;
    final label = [widget.label ?? l10n.amountInputLabel, ?toneWord].join(', ');
    final spokenValue = [
      if (spokenExpression.isNotEmpty) spokenExpression,
      ?spokenOutcome,
    ].join(', ');
    // Tagged with the app language, as MoneyText is (UX-DR303).
    AttributedString inLanguage(String text) => AttributedString(
      text,
      attributes: [
        if (text.isNotEmpty)
          LocaleStringAttribute(
            range: TextRange(start: 0, end: text.length),
            locale: Locale(language.code),
          ),
      ],
    );
    return Semantics(
      textField: true,
      focusable: true,
      focused: focused,
      attributedLabel: inLanguage(label),
      attributedValue: inLanguage(spokenValue),
      onTap: _handleTap,
      onSetText: (text) => controller.replaceText(text, language),
      customSemanticsActions: {
        CustomSemanticsAction(label: l10n.amountClearAll): controller.clear,
      },
      excludeSemantics: true,
      child: Focus(
        focusNode: _focusNode,
        autofocus: widget.autofocus,
        onKeyEvent: _handleKey,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _handleTap,
          child: box,
        ),
      ),
    );
  }
}
