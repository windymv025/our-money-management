import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/money_speech.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';

/// How an amount is shown and read: as the income or expense of a
/// transaction, a transfer, or a plain amount (a balance, a total, a
/// budget limit).
enum AmountTone {
  /// Income: `+` in `income-text`, read "Thu …".
  income,

  /// Expense: `−` in `expense-text`, read "Chi …".
  expense,

  /// A transfer: no sign of its own, read "Chuyển khoản …".
  transfer,

  /// Any other amount: no sign of its own, read as the amount alone.
  neutral,
}

/// The sign shown in front of a formatted amount.
enum _ShownSign { plus, minus, none }

_ShownSign _shownSign(Money money, AmountTone tone) {
  if (money.minor == 0) return _ShownSign.none;
  final positive = money.minor > 0;
  return switch (tone) {
    AmountTone.income => positive ? _ShownSign.plus : _ShownSign.minus,
    // A negative expense is a refund: money comes in.
    AmountTone.expense => positive ? _ShownSign.minus : _ShownSign.plus,
    AmountTone.transfer ||
    AmountTone.neutral => positive ? _ShownSign.none : _ShownSign.minus,
  };
}

/// [money] formatted for [language] with the sign of [tone]: an income has
/// `+` (a negative one `−`), an expense `−` (a negative one, a refund, `+`);
/// a transfer or a neutral amount has no sign of its own, so only a negative
/// one has the `−` of [formatMoney]. Zero never has a sign.
String formatSignedMoney(Money money, AmountTone tone, AppLanguage language) {
  final absolute = formatMoney(
    Money(money.minor.abs(), money.currency),
    language,
  );
  return switch (_shownSign(money, tone)) {
    _ShownSign.plus => '+$absolute',
    _ShownSign.minus => '$minusSign$absolute',
    _ShownSign.none => absolute,
  };
}

/// The colour of [money] shown with [tone]: `income-text` with a `+`,
/// `expense-text` with a `−`, and otherwise `transfer` for a transfer or
/// [neutral] for a neutral amount.
Color moneyColor(
  AppColors colors,
  Money money,
  AmountTone tone, {
  required Color neutral,
}) => switch (_shownSign(money, tone)) {
  _ShownSign.plus => colors.incomeText,
  _ShownSign.minus => colors.expenseText,
  _ShownSign.none => tone == AmountTone.transfer ? colors.transfer : neutral,
};

/// An amount on screen (DESIGN "Hiển thị số tiền"): [formatSignedMoney] in
/// tabular figures, coloured by its sign ([moneyColor]; a neutral amount
/// without a sign takes the colour of [style], or `on-surface`).
///
/// Screen readers read [semanticsLabel], or by default the label built from
/// the value ([amountSpokenLabel], such as "Chi 392.000 đồng") instead of
/// the characters `−` and `₫`, in the voice of [language].
class MoneyText extends StatelessWidget {
  /// Creates the text of [money].
  const new(
    this.money, {
    super.key,
    required this.language,
    this.tone = AmountTone.neutral,
    this.style,
    this.textAlign,
    this.semanticsLabel,
  });

  /// The amount.
  final Money money;

  /// The language of the number and of the screen reader label.
  final AppLanguage language;

  /// How the amount is signed, coloured and read.
  final AmountTone tone;

  /// The text style, `currency-body` by default; its colour is used only
  /// for a neutral amount without a sign.
  final TextStyle? style;

  /// How the text is aligned.
  final TextAlign? textAlign;

  /// What screen readers read instead of the label built from the value.
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final base = style ?? AppTypography.currencyBody;
    final label =
        semanticsLabel ?? amountSpokenLabel(l10n, language, money, tone);
    return Semantics(
      attributedLabel: AttributedString(
        label,
        attributes: [
          LocaleStringAttribute(
            range: TextRange(start: 0, end: label.length),
            locale: Locale(language.code),
          ),
        ],
      ),
      excludeSemantics: true,
      child: Text(
        formatSignedMoney(money, tone, language),
        textAlign: textAlign,
        style: base.copyWith(
          color: moneyColor(
            colors,
            money,
            tone,
            neutral: base.color ?? colors.onSurface,
          ),
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
