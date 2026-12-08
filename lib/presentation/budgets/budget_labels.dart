import 'package:our_money/l10n/gen/app_localizations.dart';

/// The name of the period labelled [label] (`YYYY-MM`): "Kỳ 12/2026". A text
/// that is not a label is shown as it is.
String budgetPeriodText(AppLocalizations l10n, String label) {
  final parts = label.split('-');
  if (parts.length != 2) return l10n.budgetPeriodName(label);
  return l10n.budgetPeriodName('${parts[1]}/${parts[0]}');
}
