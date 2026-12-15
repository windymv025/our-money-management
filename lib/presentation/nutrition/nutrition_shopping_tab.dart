import 'dart:async';

import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/shopping_list.dart';
import 'package:our_money/domain/nutrition/shopping_range.dart';
import 'package:our_money/domain/nutrition/shopping_share_text.dart';
import 'package:our_money/domain/nutrition/shopping_ticks.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/confirm_dialog.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/common/grouped_list.dart';
import 'package:our_money/presentation/common/segmented_control.dart';
import 'package:our_money/presentation/nutrition/meal_add_sheet.dart'
    show pickMealDay;
import 'package:our_money/presentation/nutrition/nutrition_format.dart';
import 'package:our_money/presentation/nutrition/nutrition_providers.dart';
import 'package:our_money/presentation/nutrition/shopping_range_sheet.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/sync/pending_sync_pill.dart';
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

/// Key of the "Đã mua" box of the food [foodId], in the section [section].
ValueKey<String> mealsShoppingBoxKey(String section, String foodId) =>
    ValueKey('meals-shopping-box-$section-$foodId');

/// Key of the "Gửi danh sách" button.
const ValueKey<String> mealsShoppingShareKey = ValueKey('meals-shopping-share');

/// Key of the "Đã mua n/m" line.
const ValueKey<String> mealsShoppingProgressKey = ValueKey(
  'meals-shopping-progress',
);

/// Key of the confirm button of "Bỏ hết dấu đã mua".
const ValueKey<String> mealsShoppingClearConfirmKey = ValueKey(
  'meals-shopping-clear-confirm',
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
    final bought = ref.watch(shoppingBoughtIdsProvider);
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
        if (list != null && !list.isEmpty) const _ShoppingActions(),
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
                          children: _groupSections(
                            context,
                            list!,
                            names,
                            bought,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.spaceLg),
                      Expanded(
                        child: _ShoppingColumn(
                          bottom: padding.bottom,
                          children: _mealSections(context, list, names, bought),
                        ),
                      ),
                    ],
                  ),
            ),
          ],
        ),
      );
    }
    // The range, the view switch and the actions scroll with the list, so a
    // short window or large text never overflows them.
    if (body == null) {
      return Padding(
        padding: top,
        child: _ShoppingColumn(
          bottom: padding.bottom,
          children: [
            header,
            ...byMeal
                ? _mealSections(context, list!, names, bought)
                : _groupSections(context, list!, names, bought),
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
          Expanded(child: body),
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
  Set<String> bought,
) {
  final l10n = AppLocalizations.of(context);
  Widget section(
    String key,
    String title,
    List<ShoppingRow> rows, {
    bool ticks = true,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.spaceMd),
    child: GroupedList(
      sections: [
        GroupedListSection(
          title: title,
          rows: [
            for (final row in ticks ? boughtLast(rows, bought) : rows)
              _TickedRow(
                key: mealsShoppingRowKey(key, row.foodId),
                section: key,
                row: row,
                names: names,
                ticks: ticks,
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
      section(
        'ready',
        l10n.mealsShoppingReadyMade,
        list.readyMade,
        ticks: false,
      ),
  ];
}

List<Widget> _mealSections(
  BuildContext context,
  ShoppingList list,
  Map<String, String> names,
  Set<String> bought,
) {
  final l10n = AppLocalizations.of(context);
  final readyMade = {for (final row in list.readyMade) row.foodId};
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
                for (final row in boughtLast(meal.rows, bought))
                  _TickedRow(
                    key: mealsShoppingRowKey(
                      '${meal.day.iso}-${meal.meal.number}',
                      row.foodId,
                    ),
                    section: '${meal.day.iso}-${meal.meal.number}',
                    row: row,
                    names: names,
                    ticks: !readyMade.contains(row.foodId),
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

/// A row with its "Đã mua" box, wired to the ticks of the range. Only this
/// row rebuilds when its own tick changes.
class _TickedRow extends ConsumerWidget {
  const new({
    super.key,
    required this.section,
    required this.row,
    required this.names,
    required this.ticks,
  });

  final String section;
  final ShoppingRow row;
  final Map<String, String> names;

  /// Whether the row has a box (a ready-made food has none).
  final bool ticks;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ticks) return ShoppingRowTile(row: row, names: names);
    final bought = ref.watch(
      shoppingBoughtIdsProvider.select((ids) => ids.contains(row.foodId)),
    );
    final canEdit = ref.watch(canEditMealsProvider);
    final tickId = ref.watch(
      shoppingTicksOfRangeProvider.select((t) => t[row.foodId]?.id),
    );
    final pending =
        tickId != null && ref.watch(nutritionPendingProvider(tickId));
    return ShoppingRowTile(
      row: row,
      names: names,
      showBox: true,
      boxKey: mealsShoppingBoxKey(section, row.foodId),
      bought: bought,
      pending: pending,
      onToggle: canEdit ? () => unawaited(_toggle(context, ref)) : null,
    );
  }

  Future<void> _toggle(BuildContext context, WidgetRef ref) async {
    final range = ref.read(shoppingRangeProvider);
    final useCases = ref.read(nutritionTickUseCasesProvider);
    if (range == null || useCases == null) return;
    final result = await useCases.toggle(
      rangeKey: range.rangeKey,
      foodId: row.foodId,
      stored: ref.read(shoppingTicksOfRangeProvider)[row.foodId],
    );
    if (!context.mounted) return;
    if (result case Err(:final error)) {
      ScaffoldMessenger.maybeOf(context)
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(failureMessage(AppLocalizations.of(context), error)),
          ),
        );
    }
  }
}

/// "Đã mua n/m", "Chỉ xem" for a member who cannot tick, and "Gửi danh sách".
class _ShoppingActions extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final progress = ref.watch(shoppingProgressForProvider);
    final canEdit = ref.watch(canEditMealsProvider);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.spaceXs),
      child: Row(
        children: [
          Expanded(
            child: Wrap(
              spacing: AppSpacing.spaceSm,
              children: [
                Text(
                  l10n.mealsShoppingProgress(progress.bought, progress.total),
                  key: mealsShoppingProgressKey,
                  style: AppTypography.labelLg.copyWith(
                    color: colors.onSurface,
                  ),
                ),
                if (!canEdit)
                  Text(
                    l10n.mealsShoppingViewOnly,
                    style: AppTypography.bodySm.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            key: mealsShoppingShareKey,
            tooltip: l10n.mealsShoppingShare,
            onPressed: () => unawaited(shareShoppingList(context, ref)),
            icon: const Icon(Symbols.ios_share_rounded),
          ),
        ],
      ),
    );
  }
}

/// Shares the list of the shown range as plain text (FR-76): the system share
/// sheet, or the clipboard where none opens. Offline, with no server.
Future<void> shareShoppingList(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final list = ref.read(shoppingListForProvider);
  final range = ref.read(shoppingRangeProvider);
  if (list == null || range == null || list.isEmpty) return;
  final locale = Localizations.localeOf(context).toString();
  final text = shoppingShareText(
    list: list,
    boughtFoodIds: ref.read(shoppingBoughtIdsProvider),
    strings: ShoppingShareStrings(
      title: l10n.mealsShoppingShareTitle(
        l10n.mealsShoppingRangeLine(
          shoppingMealCodeText(l10n, range.first),
          shoppingMealCodeText(l10n, range.last),
        ),
      ),
      noGroup: l10n.mealsShoppingNoGroup,
      readyMade: l10n.mealsShoppingReadyMade,
      footer: l10n.mealsShoppingShareFooter,
      line: (row) {
        final title = row.foodDeleted
            ? l10n.mealsItemDeletedFood(row.name)
            : row.name;
        final quantity = quantityText(l10n, row.quantity, row.unit, locale);
        final detail = row.unitIsGram
            ? quantity
            : l10n.mealsShoppingDetail(
                quantity,
                formatWhole(row.grams, locale),
              );
        return l10n.mealsShoppingShareLine(title, detail);
      },
    ),
  );
  final messenger = ScaffoldMessenger.maybeOf(context);
  final rows =
      list.sections.fold(0, (sum, section) => sum + section.rows.length) +
      list.readyMade.length;
  final opened = await ref.read(textSharerProvider)(text);
  if (!opened) {
    await Clipboard.setData(ClipboardData(text: text));
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l10n.mealsShoppingCopied)));
  }
  unawaited(
    ref.read(analyticsServiceProvider).logShoppingShared(rowCount: rows),
  );
}

/// "Bỏ hết dấu đã mua": asks first, then sets every tick of the shown range
/// to not bought in one write.
Future<void> clearShoppingTicks(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final colors = context.appColors;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => ConfirmDialog(
      title: l10n.mealsShoppingClearTitle,
      body: l10n.mealsShoppingClearBody,
      actions: [
        TextButton(
          autofocus: true,
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.commonCancel),
        ),
        TextButton(
          key: mealsShoppingClearConfirmKey,
          style: TextButton.styleFrom(foregroundColor: colors.error),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.mealsShoppingClearConfirm),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  final useCases = ref.read(nutritionTickUseCasesProvider);
  if (useCases == null) return;
  final result = await useCases.clearAll(
    ref.read(shoppingTicksOfRangeProvider).values,
  );
  if (!context.mounted) return;
  if (result case Err(:final error)) {
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(failureMessage(l10n, error))));
  }
}

/// DESIGN `shopping-row`: the food, "3 phần · 450 g", each person's part and,
/// for a food to buy, the "Đã mua" box (a bought row is faded and struck).
class ShoppingRowTile extends StatelessWidget {
  /// Creates the row.
  const new({
    super.key,
    required this.row,
    required this.names,
    this.showBox = false,
    this.boxKey,
    this.bought = false,
    this.pending = false,
    this.onToggle,
  });

  /// What the row shows.
  final ShoppingRow row;

  /// The names of the profiles by ID.
  final Map<String, String> names;

  /// Whether the row has a "Đã mua" box.
  final bool showBox;

  /// The key of the box.
  final Key? boxKey;

  /// Whether the food is ticked as bought.
  final bool bought;

  /// Whether the tick waits for the server (`pending-pill`).
  final bool pending;

  /// Flips the tick; `null` turns the box off (a viewer or locked recorder).
  final VoidCallback? onToggle;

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
    final strike = bought ? TextDecoration.lineThrough : null;
    final text = Opacity(
      opacity: bought ? 0.55 : 1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: AppTypography.bodyLg.copyWith(
              color: colors.onSurface,
              decoration: strike,
            ),
          ),
          Text(
            detail,
            style: AppTypography.bodySm.copyWith(
              color: colors.onSurfaceVariant,
              decoration: strike,
            ),
          ),
          if (row.parts.length > 1 || names.length > 1)
            Text(
              parts,
              style: AppTypography.bodySm.copyWith(
                color: colors.onSurfaceVariant,
                decoration: strike,
              ),
            ),
        ],
      ),
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
      child: Padding(
        padding: EdgeInsets.only(
          left: showBox ? AppSpacing.spaceXs : AppSpacing.spaceMd,
          right: AppSpacing.spaceMd,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (showBox)
              Semantics(
                label: l10n.mealsShoppingBoughtLabel(title),
                child: SizedBox.square(
                  dimension: AppSpacing.minTouchTarget,
                  child: Checkbox(
                    key: boxKey,
                    value: bought,
                    onChanged: onToggle == null ? null : (_) => onToggle!(),
                  ),
                ),
              ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: AppSpacing.spaceSm,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    text,
                    if (pending)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.spaceXs),
                        child: PendingSyncPill(l10n.bookPendingSync),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
