import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';

/// The message under a plain amount field (`parseMoneyInput`) for [error],
/// or `null` for an empty field, which each form reads its own way (0 in
/// the account form, no fee in the record form).
String? amountErrorMessage(AppLocalizations l10n, AmountInputError error) =>
    switch (error) {
      AmountInputError.empty => null,
      AmountInputError.invalid => l10n.accountFormAmountInvalid,
      AmountInputError.tooManyFractionDigits =>
        l10n.accountFormAmountTooManyDigits,
      AmountInputError.tooLarge => l10n.accountFormAmountTooLarge,
    };
