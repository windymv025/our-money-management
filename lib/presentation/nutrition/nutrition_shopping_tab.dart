import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/shopping_list.dart';
import 'package:our_money/domain/nutrition/shopping_range.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/grouped_list.dart';
import 'package:our_money/presentation/common/segmented_control.dart';
import 'package:our_money/presentation/nutrition/meal_add_sheet.dart'
    show pickMealDay;
import 'package:our_money/presentation/nutrition/nutrition_format.dart';
import 'package:our_money/presentation/nutrition/nutrition_providers.dart';
import 'package:our_money/presentation/nutrition/shopping_range_sheet.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Key of the empty state of a range with nothing to buy.
const ValueKey<String> mealsShoppingEmptyKey = ValueKey('meals-shopping-empty');

/// Key of the range line under the chips.
const ValueKey<String> mealsShoppingRangeKey = ValueKey('meals-shopping-range');

/// Key of the range chip [preset].
ValueKey<String> mealsShoppingPresetKey(MealRangePreset preset) =>
    ValueKey('meals-shopping-preset-${preset.name}');

/// Key of the list of the food groups.
const ValueKey<String> mealsShoppingGroupListKey = ValueKey(
  'meals-shopping-groups',
);

/// Key of the list of the meals.
const ValueKey<String> mealsShoppingMealListKey = ValueKey(
  'meals-shopping-meals',
);

/// Key of the shopping row of the food [foodId], in the section [section].
ValueKey<String> mealsShoppingRowKey(String section, String foodId) =>
    ValueKey('meals-shopping-row-$section-$foodId');

/// The Đi chợ tab (S67, UX-DR520 to UX-DR522): the range chips, the range
/// line, Theo nhóm · Theo bữa and the rows. Every number comes from
/// `shoppingListForProvider`.
class MealsShoppingTab extends ConsumerWidget {
  /// Creates the tab, keeping [padding] clear of the bars.
  const new({super.key, this.padding = EdgeInsets.zero});

  /// Space kept clear of the bars and the window edges.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final list = ref.watch(shoppingListForProvider);
    final byMeal = ref.watch(shoppingByMealProvider);
    final expanded =
        WindowClass.fromWidth(MediaQuery.sizeOf(context).width) ==
        WindowClass.expanded;
    final names = {
      for (final profile in ref.watch(liveProfilesProvider))
        profile.id: profile.displayName,
    };
    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _RangeChips(),
        const _RangeLine(),
        if (!expanded) ...[
          const SizedBox(height: AppSpacing.spaceSm),
          SegmentedControl<bool>(
            label: l10n.mealsShoppingViewLabel,
            keyPrefix: 'meals-shopping-view',
            values: const [false, true],
            selected: byMeal,
            labelOf: (meal) =>
                meal ? l10n.mealsShoppingByMeal : l10n.mealsShoppingByGroup,
            keyOf: (meal) => meal ? 'meal' : 'group',
            onSelected: (meal) =>
                ref.read(shoppingByMealProvider.notifier).select(value: meal),
          ),
        ],
        const SizedBox(height: AppSpacing.spaceMd),
      ],
    );
    final empty = list == null || list.isEmpty;
    final body = empty
        ? EmptyState(
            key: mealsShoppingEmptyKey,
            icon: Symbols.shopping_basket_rounded,
            title: l10n.mealsShoppingEmptyTitle,
            body: l10n.mealsShoppingEmptyBody,
          )
        : null;
    final top = EdgeInsets.fromLTRB(
      padding.left,
      AppSpacing.spaceMd,
      padding.right,
      0,
    );
    if (expanded) {
      return Padding(
        padding: top,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header,
            Expanded(
              child:
                  body ??
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _ShoppingColumn(
                          bottom: padding.bottom,
                          children: _groupSections(context, list!, names),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.spaceLg),
                      Expanded(
                        child: _ShoppingColumn(
                          bottom: padding.bottom,
                          children: _mealSections(context, list, names),
                        ),
                      ),
                    ],
                  ),
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: top,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          Expanded(
            child:
                body ??
                _ShoppingColumn(
                  bottom: padding.bottom,
                  children: byMeal
                      ? _mealSections(context, list!, names)
                      : _groupSections(context, list!, names),
                ),
          ),
        ],
      ),
    );
  }
}

/// A scrolling column of sections.
class _ShoppingColumn extends StatelessWidget {
  const new({required this.children, required this.bottom});

  final List<Widget> children;
  final double bottom;

  @override
  Widget build(BuildContext context) => ListView.builder(
    padding: EdgeInsets.only(bottom: bottom + AppSpacing.spaceLg),
    itemCount: children.length,
    itemBuilder: (_, index) => children[index],
  );
}

List<Widget> _groupSections(
  BuildContext context,
  ShoppingList list,
  Map<String, String> names,
) {
  final l10n = AppLocalizations.of(context);
  Widget section(String key, String title, List<ShoppingRow> rows) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.spaceMd),
    child: GroupedList(
      sections: [
        GroupedListSection(
          title: title,
          rows: [
            for (final row in rows)
              ShoppingRowTile(
                key: mealsShoppingRowKey(key, row.foodId),
                row: row,
                names: names,
              ),
          ],
        ),
      ],
    ),
  );
  return [
    for (final (index, group) in list.sections.indexed)
      section(
        'group$index',
        group.group.isEmpty ? l10n.mealsShoppingNoGroup : group.group,
        group.rows,
      ),
    if (list.readyMade.isNotEmpty)
      section('ready', l10n.mealsShoppingReadyMade, list.readyMade),
  ];
}

List<Widget> _mealSections(
  BuildContext context,
  ShoppingList list,
  Map<String, String> names,
) {
  final l10n = AppLocalizations.of(context);
  return [
    for (final meal in list.meals)
      Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.spaceMd),
        child: GroupedList(
          sections: [
            GroupedListSection(
              title: l10n.mealsShoppingMealTitle(
                mealName(l10n, meal.meal),
                l10n.mealsWeekdayShort('${meal.day.weekday}'),
                _dayMonth(meal.day),
              ),
              rows: [
                for (final row in meal.rows)
                  ShoppingRowTile(
                    key: mealsShoppingRowKey(
                      '${meal.day.iso}-${meal.meal.number}',
                      row.foodId,
                    ),
                    row: row,
                    names: names,
                  ),
              ],
            ),
          ],
        ),
      ),
  ];
}

String _dayMonth(CalendarDay day) =>
    '${day.day.toString().padLeft(2, '0')}/'
    '${day.month.toString().padLeft(2, '0')}';

/// The text of one end of a range: "Tối T7 13/12".
String shoppingMealCodeText(AppLocalizations l10n, MealCode code) =>
    l10n.mealsShoppingMealCode(
      l10n.mealsShoppingMealShort('${code.meal.number}'),
      l10n.mealsWeekdayShort('${code.day.weekday}'),
      _dayMonth(code.day),
    );

String _presetText(AppLocalizations l10n, MealRangePreset preset) =>
    switch (preset) {
      MealRangePreset.tonightAndTomorrow =>
        l10n.mealsShoppingPresetTonightAndTomorrow,
      MealRangePreset.tonightAndTomorrowMorning =>
        l10n.mealsShoppingPresetTonightAndTomorrowMorning,
      MealRangePreset.today => l10n.mealsShoppingPresetToday,
      MealRangePreset.tomorrow => l10n.mealsShoppingPresetTomorrow,
      MealRangePreset.weekend => l10n.mealsShoppingPresetWeekend,
      MealRangePreset.custom => l10n.mealsShoppingPresetCustom,
    };

/// The six range chips (DESIGN `filter-chip`); "Tuỳ chọn…" opens the sheet.
class _RangeChips extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final choice = ref.watch(shoppingRangeChoiceProvider);
    return Semantics(
      container: true,
      label: l10n.mealsShoppingRangesLabel,
      child: Wrap(
        spacing: AppSpacing.spaceSm,
        runSpacing: AppSpacing.spaceSm,
        children: [
          for (final preset in MealRangePreset.values)
            FilterChip(
              key: mealsShoppingPresetKey(preset),
              label: Text(_presetText(l10n, preset)),
              selected: choice.preset == preset,
              onSelected: (_) => preset == MealRangePreset.custom
                  ? unawaited(_openCustom(context, ref))
                  : ref
                        .read(shoppingRangeChoiceProvider.notifier)
                        .selectPreset(preset),
            ),
        ],
      ),
    );
  }
}

Future<void> _openCustom(BuildContext context, WidgetRef ref) async {
  final shown = ref.read(shoppingRangeProvider);
  final today = ref.read(appTodayProvider);
  final base = ref.read(shoppingRangeChoiceProvider).base ?? today;
  final picked = await openShoppingRangeSheet(
    context,
    from: shown?.first ?? MealCode(base, MealType.breakfast),
    to: shown?.last ?? MealCode(base, MealType.dinner),
  );
  if (picked == null) return;
  ref
      .read(shoppingRangeChoiceProvider.notifier)
      .selectCustom(picked.from, picked.to);
}

/// The meals the list covers, "Tối T7 13/12 → Phụ CN 14/12"; a tap changes the
/// base day (the custom range opens its sheet).
class _RangeLine extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final range = ref.watch(shoppingRangeProvider);
    final choice = ref.watch(shoppingRangeChoiceProvider);
    final today = ref.watch(appTodayProvider);
    Future<void> change() async {
      if (choice.preset == MealRangePreset.custom) {
        await _openCustom(context, ref);
        return;
      }
      final base = choice.base ?? today;
      final picked = await pickMealDay(context, base);
      if (picked == null || !context.mounted) return;
      ref.read(shoppingRangeChoiceProvider.notifier).selectBase(picked);
    }

    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Tooltip(
        message: l10n.mealsShoppingRangeChange,
        child: TextButton(
          key: mealsShoppingRangeKey,
          onPressed: () => unawaited(change()),
          child: Text(
            range == null
                ? l10n.mealsShoppingRangeInvalid
                : l10n.mealsShoppingRangeLine(
                    shoppingMealCodeText(l10n, range.first),
                    shoppingMealCodeText(l10n, range.last),
                  ),
            style: AppTypography.labelLg,
          ),
        ),
      ),
    );
  }
}

/// DESIGN `shopping-row`: the food, "3 phần · 450 g" and each person's part.
/// The "Đã mua" box joins in Story 22.2.
class ShoppingRowTile extends StatelessWidget {
  /// Creates the row.
  const new({super.key, required this.row, required this.names});

  /// What the row shows.
  final ShoppingRow row;

  /// The names of the profiles by ID.
  final Map<String, String> names;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final colors = context.appColors;
    final title = row.foodDeleted
        ? l10n.mealsItemDeletedFood(row.name)
        : row.name;
    final quantity = quantityText(l10n, row.quantity, row.unit, locale);
    final detail = row.unitIsGram
        ? quantity
        : l10n.mealsShoppingDetail(quantity, formatWhole(row.grams, locale));
    final parts = [
      for (final part in row.parts)
        l10n.mealsShoppingPart(
          names[part.profileId] ?? '',
          formatQuantity(part.quantity, locale),
        ),
    ].join(' · ');
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.spaceMd,
          vertical: AppSpacing.spaceSm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: AppTypography.bodyLg.copyWith(color: colors.onSurface),
            ),
            Text(
              detail,
              style: AppTypography.bodySm.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            if (row.parts.length > 1 || names.length > 1)
              Text(
                parts,
                style: AppTypography.bodySm.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
