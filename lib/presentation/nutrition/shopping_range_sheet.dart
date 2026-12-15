import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/shopping_range.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/field_error.dart';
import 'package:our_money/presentation/nutrition/meal_add_sheet.dart'
    show pickMealDay;
import 'package:our_money/presentation/nutrition/meal_sheet_common.dart';
import 'package:our_money/presentation/nutrition/nutrition_format.dart';
import 'package:our_money/presentation/record/record_fields.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Key of the custom range sheet.
const ValueKey<String> mealsShoppingSheetKey = ValueKey('meals-shopping-sheet');

/// Key of the day field of the end [end] (`from` or `to`) of the sheet.
ValueKey<String> mealsShoppingDayKey(String end) =>
    ValueKey('meals-shopping-day-$end');

/// Key of the meal chip [meal] of the end [end] of the sheet.
ValueKey<String> mealsShoppingMealKey(String end, MealType meal) =>
    ValueKey('meals-shopping-meal-$end-${meal.wireName}');

/// Key of the "Xem danh sách" button of the sheet.
const ValueKey<String> mealsShoppingApplyKey = ValueKey('meals-shopping-apply');

/// Key of the error line of the sheet.
const ValueKey<String> mealsShoppingErrorKey = ValueKey('meals-shopping-error');

/// Opens the custom range sheet (S67, UX-DR520) with [from] and [to] shown
/// first; returns the range the member applied, or `null`.
Future<({MealCode from, MealCode to})?> openShoppingRangeSheet(
  BuildContext context, {
  required MealCode from,
  required MealCode to,
}) => showMealSheet<({MealCode from, MealCode to})>(
  context,
  (_) => ShoppingRangeSheet(from: from, to: to),
);

/// Sheet "Từ → Đến" (day and meal each); the error shows in place while the
/// end comes before the start.
class ShoppingRangeSheet extends ConsumerStatefulWidget {
  /// Creates the sheet with [from] and [to] shown first.
  const new({super.key, required this.from, required this.to});

  /// The first meal shown.
  final MealCode from;

  /// The last meal shown.
  final MealCode to;

  @override
  ConsumerState<ShoppingRangeSheet> createState() => _ShoppingRangeSheetState();
}

class _ShoppingRangeSheetState extends ConsumerState<ShoppingRangeSheet> {
  late MealCode _from = widget.from;
  late MealCode _to = widget.to;

  Widget _end(
    AppLocalizations l10n,
    CalendarDay today, {
    required String end,
    required String label,
    required MealCode value,
    required ValueChanged<MealCode> onChanged,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      RecordPickerField(
        key: mealsShoppingDayKey(end),
        label: label,
        value: mealsDayLabel(l10n, value.day, today),
        placeholder: '',
        onTap: () => unawaited(() async {
          final picked = await pickMealDay(context, value.day);
          if (picked != null && mounted) {
            onChanged(MealCode(picked, value.meal));
          }
        }()),
      ),
      const SizedBox(height: AppSpacing.spaceSm),
      Wrap(
        spacing: AppSpacing.spaceSm,
        runSpacing: AppSpacing.spaceSm,
        children: [
          for (final meal in MealType.values)
            ChoiceChip(
              key: mealsShoppingMealKey(end, meal),
              label: Text(mealName(l10n, meal)),
              selected: value.meal == meal,
              onSelected: (_) => onChanged(MealCode(value.day, meal)),
            ),
        ],
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final today = ref.watch(appTodayProvider);
    final valid = mealRange(
      MealRangePreset.custom,
      today,
      from: _from,
      to: _to,
    ).isOk;
    return MealSheetFrame(
      key: mealsShoppingSheetKey,
      title: l10n.mealsShoppingSheetTitle,
      children: [
        _end(
          l10n,
          today,
          end: 'from',
          label: l10n.mealsShoppingFrom,
          value: _from,
          onChanged: (code) => setState(() => _from = code),
        ),
        const SizedBox(height: AppSpacing.spaceMd),
        _end(
          l10n,
          today,
          end: 'to',
          label: l10n.mealsShoppingTo,
          value: _to,
          onChanged: (code) => setState(() => _to = code),
        ),
        if (!valid)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.spaceSm),
            child: Semantics(
              liveRegion: true,
              child: FieldError(
                key: mealsShoppingErrorKey,
                message: l10n.mealsShoppingRangeInvalid,
              ),
            ),
          ),
        const SizedBox(height: AppSpacing.spaceMd),
        FilledButton(
          key: mealsShoppingApplyKey,
          onPressed: valid
              ? () => Navigator.of(context).pop((from: _from, to: _to))
              : null,
          child: Text(l10n.mealsShoppingApply),
        ),
      ],
    );
  }
}
