import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/record/record_pickers.dart'
    show PickerSheetFrame, pickerSheetConstraintsOf, pickerSheetMaxWidth;
import 'package:our_money/presentation/settings/settings_choice_row.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';
import 'package:our_money/presentation/theme/motion.dart';

/// The sample Income amount of the preview: +5.000.000 ₫.
const Money incomeExpensePreviewIncome = Money(5000000, 'VND');

/// The sample Expense amount of the preview: −392.000 ₫.
const Money incomeExpensePreviewExpense = Money(392000, 'VND');

/// The name of [pair] in the language of [l10n].
String incomeExpensePairNameOf(AppLocalizations l10n, IncomeExpensePair pair) =>
    switch (pair.id) {
      'blue_red' => l10n.incomeExpenseColorsPairBlueRed,
      'red_green' => l10n.incomeExpenseColorsPairRedGreen,
      'teal_orange' => l10n.incomeExpenseColorsPairTealOrange,
      'blue_orange' => l10n.incomeExpenseColorsPairBlueOrange,
      _ => l10n.incomeExpenseColorsPairGreenRed,
    };

/// Opens the Income and Expense colour pairs (Story 13.1): a bottom sheet on
/// compact and medium windows, a dialog on expanded ones, with the pair in
/// use ([selectedId]) checked, a preview of each pair in light and dark and
/// "Khôi phục mặc định". Closes with the id of the pair chosen (the default
/// id for the reset); choosing the checked pair, or "Đóng", closes it with
/// `null`.
Future<String?> showIncomeExpenseColorsSheet(
  BuildContext context, {
  required String selectedId,
}) {
  final l10n = AppLocalizations.of(context);
  if (windowClassOf(context) == WindowClass.expanded) {
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.incomeExpenseColorsTitle),
        content: SizedBox(
          width: pickerSheetMaxWidth,
          child: SingleChildScrollView(
            child: _PairList(selectedId: selectedId),
          ),
        ),
        actions: [
          _ResetButton(selectedId: selectedId),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(AppLocalizations.of(context).commonClose),
          ),
        ],
      ),
    );
  }
  return showAppModalBottomSheet<String>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: pickerSheetConstraintsOf(context),
    builder: (context) => PickerSheetFrame(
      title: l10n.incomeExpenseColorsTitle,
      action: _ResetButton(selectedId: selectedId),
      child: _PairList(selectedId: selectedId),
    ),
  );
}

/// "Khôi phục mặc định" (`income-expense-colors-reset`): closes the sheet
/// with the default id; off while the default pair is in use.
class _ResetButton extends StatelessWidget {
  const new({required this.selectedId});

  final String selectedId;

  @override
  Widget build(BuildContext context) => TextButton(
    key: const ValueKey('income-expense-colors-reset'),
    onPressed: selectedId == defaultIncomeExpensePairId
        ? null
        : () => Navigator.of(context).pop(defaultIncomeExpensePairId),
    child: Text(AppLocalizations.of(context).incomeExpenseColorsReset),
  );
}

class _PairList extends StatelessWidget {
  const new({required this.selectedId});

  final String selectedId;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final pair in incomeExpensePairs)
        _PairRow(pair: pair, selected: pair.id == selectedId),
    ],
  );
}

/// One pair: its name (with "Mặc định" on the default), the preview in light
/// and dark, and a check mark when in use.
class _PairRow extends StatelessWidget {
  const new({required this.pair, required this.selected});

  final IncomeExpensePair pair;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final isDefault = pair.id == defaultIncomeExpensePairId;
    final name = incomeExpensePairNameOf(l10n, pair);
    const radius = BorderRadius.all(Radius.circular(AppRadius.base));
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      child: MergeSemantics(
        child: Material(
          type: MaterialType.transparency,
          child: FocusRing(
            borderRadius: radius,
            child: InkWell(
              key: ValueKey('income-expense-pair-${pair.id}'),
              onTap: () => Navigator.of(context).pop(selected ? null : pair.id),
              borderRadius: radius,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: settingsChoiceRowMinHeight,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.spaceSm),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: AppTypography.bodyLg.copyWith(
                                color: colors.onSurface,
                                fontWeight: selected ? FontWeight.w700 : null,
                              ),
                            ),
                            if (isDefault)
                              Text(
                                l10n.incomeExpenseColorsDefaultLabel,
                                style: AppTypography.bodySm.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            const SizedBox(height: AppSpacing.spaceXs),
                            ExcludeSemantics(
                              child: Wrap(
                                spacing: AppSpacing.spaceSm,
                                runSpacing: AppSpacing.spaceSm,
                                children: [
                                  _Preview(
                                    key: ValueKey(
                                      'income-expense-preview-light-${pair.id}',
                                    ),
                                    base: AppColors.light,
                                    tones: pair.light,
                                    modeLabel: l10n.settingsThemeLight,
                                  ),
                                  _Preview(
                                    key: ValueKey(
                                      'income-expense-preview-dark-${pair.id}',
                                    ),
                                    base: AppColors.dark,
                                    tones: pair.dark,
                                    modeLabel: l10n.settingsThemeDark,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.spaceMd),
                      if (selected)
                        Icon(Symbols.check_rounded, color: colors.primary)
                      else
                        const SizedBox.square(dimension: 24),
                    ],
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

/// The two sample amounts on the card colour of one mode, in the tones of the
/// pair for that mode. The sign stays: colour is never the only signal.
class _Preview extends ConsumerWidget {
  const new({
    super.key,
    required this.base,
    required this.tones,
    required this.modeLabel,
  });

  final AppColors base;
  final IncomeExpenseTones tones;
  final String modeLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = ref.watch(appLanguageProvider);
    final style = AppTypography.currencyBody;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: base.surfaceContainerLowest,
        border: Border.all(color: base.outlineVariant),
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.base)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.spaceSm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              modeLabel,
              style: AppTypography.labelSm.copyWith(
                color: base.onSurfaceVariant,
              ),
            ),
            Text(
              formatSignedMoney(
                incomeExpensePreviewIncome,
                AmountTone.income,
                language,
              ),
              style: style.copyWith(color: tones.incomeText),
            ),
            Text(
              formatSignedMoney(
                incomeExpensePreviewExpense,
                AmountTone.expense,
                language,
              ),
              style: style.copyWith(color: tones.expenseText),
            ),
          ],
        ),
      ),
    );
  }
}
