import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/money/gold_quantity.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/auth/password_field.dart'
    show fieldErrorBuilder;
import 'package:our_money/presentation/gold/gold_labels.dart';

/// The message under a gold quantity field for [error] (the quantity is
/// counted in [goldCode]), or `null` for an empty field.
String? goldQuantityErrorMessage(
  AppLocalizations l10n,
  AmountInputError error,
  String goldCode,
) => switch (error) {
  AmountInputError.empty => null,
  AmountInputError.invalid => l10n.goldQuantityInvalid,
  AmountInputError.tooManyFractionDigits => l10n.goldQuantityTooManyDecimals(
    '${minorDigitsOf(goldCode)}',
  ),
  AmountInputError.tooLarge => l10n.goldQuantityTooLarge,
};

/// DESIGN `quantity-input` (Story 16.2): the field of a gold quantity. The
/// unit of the gold type is the suffix (`chỉ`, `lượng`, `g`), the decimal
/// mark is the one of the language, there is no `000` key (the keyboard is
/// a decimal one) and no more digits than the unit has are accepted. A
/// screen reader reads the label with the unit.
///
/// The text is read only through [parseGoldQuantity] (integer maths, never a
/// `double`). An empty field is valid unless [required]. [valueLine] is the
/// approximate value under the field ("≈ 106.500.000 ₫"), when known.
class QuantityInput extends StatelessWidget {
  /// Creates the field of a quantity of [goldCode].
  const new({
    super.key,
    required this.controller,
    required this.goldCode,
    required this.language,
    required this.label,
    this.enabled = true,
    this.required = false,
    this.onChanged,
    this.valueLine,
    this.textInputAction = TextInputAction.next,
  });

  /// The text of the quantity.
  final TextEditingController controller;

  /// The gold code the quantity is counted in.
  final String goldCode;

  /// The language of the decimal mark.
  final AppLanguage language;

  /// The label of the field.
  final String label;

  /// Whether the field takes input.
  final bool enabled;

  /// Whether an empty field is an error.
  final bool required;

  /// Called when the text changes.
  final ValueChanged<String>? onChanged;

  /// The line under the field: the value in money, or `null`.
  final String? valueLine;

  /// What the keyboard's action key does.
  final TextInputAction textInputAction;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final unit = goldUnitOfCode(goldCode);
    final symbol = unit == null ? '' : goldUnitSymbol(unit, language);
    final spokenUnit = unit == null ? '' : goldUnitSpoken(l10n, unit);
    return Semantics(
      label: '$label, $spokenUnit',
      child: TextFormField(
        controller: controller,
        enabled: enabled,
        onChanged: onChanged,
        textInputAction: textInputAction,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[0-9.,]'))],
        decoration: InputDecoration(
          labelText: label,
          suffixText: symbol,
          helperText:
              valueLine ??
              l10n.goldQuantityHelper('${minorDigitsOf(goldCode)}'),
          helperMaxLines: 3,
        ),
        validator: (value) => switch (parseGoldQuantity(
          value ?? '',
          goldCode,
          language,
        )) {
          Ok(value: Money(:final minor)) when minor >= 0 => null,
          Ok() => l10n.goldQuantityInvalid,
          Err(error: AmountInputError.empty) =>
            required ? l10n.goldQuantityInvalid : null,
          Err(:final error) => goldQuantityErrorMessage(l10n, error, goldCode),
        },
        errorBuilder: fieldErrorBuilder,
      ),
    );
  }
}
