import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/nutrition/meal_item_use_cases.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/meals_today.dart';
import 'package:our_money/domain/nutrition/nutrition_totals.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/grouped_list.dart';
import 'package:our_money/presentation/common/segmented_control.dart';
import 'package:our_money/presentation/nutrition/meal_add_sheet.dart';
import 'package:our_money/presentation/nutrition/meal_item_sheet.dart';
import 'package:our_money/presentation/nutrition/meal_sheet_common.dart';
import 'package:our_money/presentation/nutrition/nutrition_format.dart';
import 'package:our_money/presentation/nutrition/nutrition_providers.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/sync/pending_sync_pill.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Key of the date button of the Today tab.
const ValueKey<String> mealsDayButtonKey = ValueKey('meals-day-button');

/// Key of the "previous day" button.
const ValueKey<String> mealsDayPreviousKey = ValueKey('meals-day-previous');

/// Key of the "next day" button.
const ValueKey<String> mealsDayNextKey = ValueKey('meals-day-next');

/// Key of the empty state of a day without a meal plan.
const ValueKey<String> mealsDayEmptyKey = ValueKey('meals-day-empty');

/// Key of the intake card of the profile [id].
ValueKey<String> mealsIntakeKey(String id) => ValueKey('meals-intake-$id');

/// Key of the meal group [meal].
ValueKey<String> mealsGroupKey(MealType meal) =>
    ValueKey('meals-group-${meal.wireName}');

/// Key of the meal row of the item [itemId] (the first item of a joined row).
ValueKey<String> mealsRowKey(String itemId) => ValueKey('meals-row-$itemId');

/// Height of the bar of an intake card.
const double mealsKcalBarHeight = 12;

/// The width of one intake card in the row that scrolls on a compact window.
const double _compactCardWidth = 296;

final DateTime _firstPickable = DateTime(2020);
final DateTime _lastPickable = DateTime(2100);

DateTime _clamp(DateTime date) => date.isBefore(_firstPickable)
    ? _firstPickable
    : date.isAfter(_lastPickable)
    ? _lastPickable
    : date;

/// The width of the column of intake cards on an expanded window.
const double _expandedCardsWidth = 360;

/// The Today tab (S61, UX-DR512 to UX-DR514): the date, Cả nhà or one person,
/// the intake cards and the four meals of the day. Every number comes from a
/// provider; the rows are read only until Story 21.8.
class MealsTodayTab extends ConsumerWidget {
  /// Creates the tab, keeping [padding] clear of the bars.
  const new({super.key, this.padding = EdgeInsets.zero});

  /// Space kept clear of the bars and the window edges.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final day = ref.watch(shownMealsDayProvider);
    final view = ref.watch(shownMealsViewProvider);
    final profiles = ref.watch(liveProfilesProvider);
    final groups = ref.watch(mealGroupsForProvider(view, day));
    final names = {
      for (final profile in profiles) profile.id: profile.displayName,
    };
    final shownIds = view == null
        ? [for (final profile in profiles) profile.id]
        : [view];
    final windowClass = WindowClass.fromWidth(MediaQuery.sizeOf(context).width);
    final dayEmpty = groups.every((group) => group.rows.isEmpty);

    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _DayBar(day: day),
        if (profiles.length > 1) ...[
          const SizedBox(height: AppSpacing.spaceSm),
          SegmentedControl<String>(
            label: l10n.mealsViewLabel,
            keyPrefix: 'meals-view',
            values: ['', for (final profile in profiles) profile.id],
            selected: view ?? '',
            labelOf: (id) =>
                id.isEmpty ? l10n.mealsViewFamily : names[id] ?? '',
            keyOf: (id) => id.isEmpty ? 'family' : id,
            onSelected: (id) => ref
                .read(mealsViewProvider.notifier)
                .select(id.isEmpty ? null : id),
          ),
        ],
        const SizedBox(height: AppSpacing.spaceMd),
      ],
    );

    final meals = dayEmpty
        ? [
            EmptyState(
              key: mealsDayEmptyKey,
              icon: Symbols.restaurant_rounded,
              title: l10n.mealsDayEmptyTitle,
              body: l10n.mealsDayEmptyBody,
            ),
          ]
        : [
            for (final group in groups)
              _MealGroupView(
                group: group,
                names: names,
                showParts: view == null,
              ),
          ];

    final cardsPadding = padding.copyWith(top: AppSpacing.spaceMd);
    if (windowClass == WindowClass.expanded) {
      return Padding(
        padding: cardsPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header,
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: _expandedCardsWidth,
                    child: ListView(
                      padding: EdgeInsets.only(bottom: padding.bottom),
                      children: [
                        for (final id in shownIds) ...[
                          _IntakeCard(profileId: id, day: day),
                          const SizedBox(height: AppSpacing.spaceMd),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.spaceLg),
                  Expanded(
                    child: ListView.builder(
                      padding: EdgeInsets.only(
                        bottom: padding.bottom + AppSpacing.spaceLg,
                      ),
                      itemCount: meals.length,
                      itemBuilder: (_, index) => meals[index],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    Widget cards() {
      if (shownIds.length == 1) {
        return _IntakeCard(profileId: shownIds.first, day: day);
      }
      if (windowClass == WindowClass.medium) {
        return LayoutBuilder(
          builder: (context, constraints) {
            final width = (constraints.maxWidth - AppSpacing.spaceMd) / 2;
            return Wrap(
              spacing: AppSpacing.spaceMd,
              runSpacing: AppSpacing.spaceMd,
              children: [
                for (final id in shownIds)
                  SizedBox(
                    width: width,
                    child: _IntakeCard(profileId: id, day: day),
                  ),
              ],
            );
          },
        );
      }
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final id in shownIds) ...[
                SizedBox(
                  width: _compactCardWidth,
                  child: _IntakeCard(profileId: id, day: day),
                ),
                if (id != shownIds.last)
                  const SizedBox(width: AppSpacing.spaceMd),
              ],
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: cardsPadding.copyWith(
        bottom: padding.bottom + AppSpacing.spaceLg,
      ),
      itemCount: meals.length + 2,
      itemBuilder: (_, index) => switch (index) {
        0 => header,
        1 => Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.spaceMd),
          child: cards(),
        ),
        _ => meals[index - 2],
      },
    );
  }
}

/// The row "‹ Hôm nay, T7 13/12 ›": the arrows move a day, the label opens
/// the calendar.
class _DayBar extends ConsumerWidget {
  const new({required this.day});

  final CalendarDay day;

  Future<void> _pick(BuildContext context, WidgetRef ref) async {
    final picked = await showDatePicker(
      context: context,
      // The arrows can go past the calendar's range: stay inside it.
      initialDate: _clamp(DateTime(day.year, day.month, day.day)),
      firstDate: _firstPickable,
      lastDate: _lastPickable,
    );
    if (picked == null || !context.mounted) return;
    ref
        .read(mealsDayProvider.notifier)
        .select(CalendarDay(picked.year, picked.month, picked.day));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final today = ref.watch(appTodayProvider);
    final right = ref.watch(mealsEditRightProvider);
    void move(int days) =>
        ref.read(mealsDayProvider.notifier).select(day.addDays(days));
    return Row(
      children: [
        IconButton(
          key: mealsDayPreviousKey,
          tooltip: l10n.mealsDayPrevious,
          onPressed: () => move(-1),
          icon: const Icon(Symbols.chevron_left_rounded),
        ),
        Expanded(
          child: TextButton(
            key: mealsDayButtonKey,
            onPressed: () => unawaited(_pick(context, ref)),
            child: Text(
              mealsDayLabel(l10n, day, today),
              textAlign: TextAlign.center,
              style: AppTypography.labelLg,
            ),
          ),
        ),
        IconButton(
          key: mealsDayNextKey,
          tooltip: l10n.mealsDayNext,
          onPressed: () => move(1),
          icon: const Icon(Symbols.chevron_right_rounded),
        ),
        // The owner and an unlocked recorder add anything; a member linked
        // to a profile adds an extra item for it.
        if (right.all || right.ownProfileId != null)
          IconButton(
            key: mealsAddButtonKey,
            tooltip: l10n.mealsAddTooltip,
            onPressed: () => unawaited(
              openMealAdd(
                context,
                day: day,
                view: ref.read(shownMealsViewProvider),
              ),
            ),
            icon: const Icon(Symbols.add_rounded),
          ),
      ],
    );
  }
}

/// The intake card of one person (UX-DR512): kcal against the target with a
/// bar, protein, the status tag and the week so far.
class _IntakeCard extends ConsumerWidget {
  const new({required this.profileId, required this.day});

  final String profileId;
  final CalendarDay day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final colors = context.appColors;
    final intake = ref.watch(personIntakeOfProvider(profileId, day));
    final name = ref.watch(
      nutritionProfileProvider(profileId)
          .select((profile) => profile?.displayName ?? ''),
    );
    if (intake == null) return const SizedBox.shrink();
    final over = intake.kcal - intake.dailyTarget;
    final eaten = formatWhole(intake.kcal, locale);
    final target = formatWhole(intake.dailyTarget, locale);
    final status = dayStatusText(l10n, intake.status);
    final week = intake.weekNumber;
    return Semantics(
      container: true,
      label: l10n.mealsIntakeSpoken(name, eaten, target, status),
      excludeSemantics: true,
      child: GroupedList(
        key: mealsIntakeKey(profileId),
        sections: [
          GroupedListSection(
            title: name,
            titleTrailing: intake.isPlan
                ? _Tag(label: l10n.mealsIntakePlanned, color: colors.primary)
                : null,
            rows: [
              Padding(
                padding: const EdgeInsets.all(AppSpacing.spaceMd),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.mealsIntakeOf(eaten, target),
                      style: AppTypography.headlineSm.copyWith(
                        color: colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.spaceSm),
                    _KcalBar(value: intake.kcal, target: intake.dailyTarget),
                    if (over > 0) ...[
                      const SizedBox(height: AppSpacing.spaceXs),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Symbols.error_rounded,
                            size: 16,
                            color: colors.expenseText,
                          ),
                          const SizedBox(width: AppSpacing.spaceXs),
                          Expanded(
                            child: Text(
                              l10n.mealsIntakeOver(formatWhole(over, locale)),
                              style: AppTypography.labelMd.copyWith(
                                color: colors.expenseText,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: AppSpacing.spaceSm),
                    Text(
                      l10n.mealsIntakeProtein(
                        formatWhole(intake.protein, locale),
                        formatWhole(intake.proteinTarget, locale),
                      ),
                      style: AppTypography.bodyMd.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.spaceSm),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: IntakeStatusTag(status: intake.status),
                    ),
                    if (week != null) ...[
                      const SizedBox(height: AppSpacing.spaceSm),
                      Text(
                        l10n.mealsIntakeWeek(
                          week,
                          formatWhole(intake.weekKcal, locale),
                          formatWhole(intake.weekTarget, locale),
                        ),
                        style: AppTypography.bodySm.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The small label of a row or card: [label] in [color] on a quiet fill.
class _Tag extends StatelessWidget {
  const new({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.appColors.surfaceContainer,
      borderRadius: const BorderRadius.all(Radius.circular(AppRadius.full)),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.spaceSm,
        vertical: AppSpacing.space2xs,
      ),
      child: Text(label, style: AppTypography.labelSm.copyWith(color: color)),
    ),
  );
}

/// DESIGN `intake-status-tag`: the day status as text and an icon, so it is
/// never only a colour.
class IntakeStatusTag extends StatelessWidget {
  /// Creates the tag of [status].
  const new({super.key, required this.status});

  /// How the day went.
  final DayStatus status;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final (icon, color) = switch (status) {
      DayStatus.noData => (Symbols.remove_rounded, colors.onSurfaceVariant),
      DayStatus.overTdee => (Symbols.error_rounded, colors.expenseText),
      DayStatus.overTarget => (Symbols.error_rounded, colors.expenseText),
      DayStatus.tooLow => (
        Symbols.arrow_downward_rounded,
        colors.onSurfaceVariant,
      ),
      DayStatus.onTarget => (Symbols.check_circle_rounded, colors.incomeText),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.full)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.spaceSm,
          vertical: AppSpacing.space2xs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(child: Icon(icon, size: 16, color: color)),
            const SizedBox(width: AppSpacing.spaceXs),
            Flexible(
              child: Text(
                dayStatusText(AppLocalizations.of(context), status),
                style: AppTypography.labelSm.copyWith(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The bar of an intake card: `primary` within the target, `expense` over it
/// after a gap, like the budget bar.
class _KcalBar extends StatelessWidget {
  const new({required this.value, required this.target});

  final double value;
  final double target;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final whole = math.max(math.max(value, target), 1);
    final within = value <= 0 ? 0.0 : math.min(value, target) / whole;
    final over = value > target ? (value - target) / whole : 0.0;
    return ClipRRect(
      borderRadius: const BorderRadius.all(Radius.circular(AppRadius.full)),
      child: SizedBox(
        height: mealsKcalBarHeight,
        child: ColoredBox(
          color: colors.surfaceContainer,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final withinWidth = constraints.maxWidth * within;
              return Stack(
                children: [
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: withinWidth,
                    child: ColoredBox(color: colors.primary),
                  ),
                  if (over > 0) ...[
                    Positioned(
                      left: withinWidth,
                      top: 0,
                      bottom: 0,
                      right: 0,
                      child: ColoredBox(color: colors.expense),
                    ),
                    if (withinWidth > 0)
                      Positioned(
                        left: withinWidth,
                        top: 0,
                        bottom: 0,
                        width: 2,
                        child: ColoredBox(color: colors.surfaceContainerLowest),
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

/// One meal: its title (outside the card, with its kcal) over the rows, or
/// "Chưa có món".
class _MealGroupView extends ConsumerStatefulWidget {
  const new({
    required this.group,
    required this.names,
    required this.showParts,
  });

  final MealGroup group;
  final Map<String, String> names;
  final bool showParts;

  @override
  ConsumerState<_MealGroupView> createState() => _MealGroupViewState();
}

/// What a built row was built from, and the row.
typedef _BuiltRow = ({
  MealRow row,
  Map<String, String> names,
  bool showParts,
  ItemEditRight access,
  bool hasOwnProfile,
  Widget widget,
});

class _MealGroupViewState extends ConsumerState<_MealGroupView> {
  /// The rows built last time by item ID. A row whose inputs are the same
  /// keeps its widget, so one changed item builds that row only.
  Map<String, _BuiltRow> _built = {};

  @override
  Widget build(BuildContext context) {
    final group = widget.group;
    final names = widget.names;
    final showParts = widget.showParts;
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final colors = context.appColors;
    // Read once for the whole meal; a row gets what it shows.
    final right = ref.watch(mealsEditRightProvider);
    ItemEditRight accessOf(MealRow row) {
      if (row.parts.length == 1) {
        return itemEditRight(
          canEditAll: right.all,
          ownProfileId: right.ownProfileId,
          profileId: row.parts.first.profileId,
        );
      }
      // A joined row opens the list of people when any of them may change.
      final any = row.parts.any(
        (part) => canEditItem(
          canEditAll: right.all,
          ownProfileId: right.ownProfileId,
          profileId: part.profileId,
        ),
      );
      return any ? ItemEditRight.full : ItemEditRight.none;
    }

    final built = <String, _BuiltRow>{};
    Widget rowWidget(MealRow row) {
      final itemId = row.parts.first.itemId;
      final access = accessOf(row);
      final hasOwnProfile = right.ownProfileId != null;
      final last = _built[itemId];
      if (last != null &&
          last.row == row &&
          last.showParts == showParts &&
          last.access == access &&
          last.hasOwnProfile == hasOwnProfile &&
          mapEquals(last.names, names)) {
        built[itemId] = last;
        return last.widget;
      }
      final widget = MealItemRow(
        key: mealsRowKey(itemId),
        row: row,
        names: names,
        showParts: showParts,
        access: access,
        hasOwnProfile: hasOwnProfile,
      );
      built[itemId] = (
        row: row,
        names: names,
        showParts: showParts,
        access: access,
        hasOwnProfile: hasOwnProfile,
        widget: widget,
      );
      return widget;
    }

    final rows = group.rows.isEmpty
        ? null
        : [for (final row in group.rows) rowWidget(row)];
    _built = built;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.spaceMd),
      child: GroupedList(
        key: mealsGroupKey(group.meal),
        sections: [
          GroupedListSection(
            title: l10n.mealsMealHeader(
              mealName(l10n, group.meal),
              formatWhole(group.kcal, locale),
            ),
            rows:
                rows ??
                [
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.spaceMd),
                    child: Text(
                      l10n.mealsMealEmpty,
                      style: AppTypography.bodyMd.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
          ),
        ],
      ),
    );
  }
}

/// DESIGN `meal-item-row`: the status icon, the short name with how it is
/// cooked, the quantity and the kcal. A skipped item is struck through; an
/// extra one carries the "Phát sinh" tag. In Cả nhà a row that joins several
/// people says how many and how much, with each person's part below.
///
/// The icon moves the status on (UX-DR527); on a joined row it opens the list
/// of people instead. A tap on the rest opens S62 (the list of people for a
/// joined row). When the member may not change the row, the icon is off and a
/// note says why.
class MealItemRow extends ConsumerWidget {
  /// Creates the row.
  const new({
    super.key,
    required this.row,
    required this.names,
    this.showParts = false,
    this.access = ItemEditRight.none,
    this.hasOwnProfile = false,
  });

  /// What the row shows.
  final MealRow row;

  /// The names of the profiles by ID.
  final Map<String, String> names;

  /// Whether the row lists each person's part when it joins several.
  final bool showParts;

  /// What the member may change on this row; for a joined row, whether any
  /// person's item may be changed.
  final ItemEditRight access;

  /// Whether a profile is linked to the member: it picks the note of a row
  /// that is off.
  final bool hasOwnProfile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final colors = context.appColors;
    final status = row.status;
    final skipped = status == ItemStatus.skipped;
    final joined = row.people > 1;
    final itemId = row.parts.first.itemId;
    // Only a single row shows its own "waiting" state.
    final pending = !joined && ref.watch(nutritionPendingProvider(itemId));
    var title = row.cooking == null
        ? row.name
        : l10n.mealsItemCooking(row.name, row.cooking!);
    if (row.foodDeleted) title = l10n.mealsItemDeletedFood(title);
    final quantity = quantityText(l10n, row.quantity, row.unit, locale);
    final kcal = formatWhole(row.kcal, locale);
    final statusText = itemStatusText(l10n, status);
    final titleStyle = AppTypography.bodyLg.copyWith(
      color: skipped ? colors.onSurfaceVariant : colors.onSurface,
      decoration: skipped ? TextDecoration.lineThrough : null,
    );
    final detailStyle = AppTypography.bodySm.copyWith(
      color: colors.onSurfaceVariant,
    );
    final editable = access != ItemEditRight.none;
    final itemIds = [for (final part in row.parts) part.itemId];
    void open() => unawaited(
      joined
          ? openMealParts(context, itemIds)
          : openMealItem(context, ref, itemId),
    );
    // An unplanned item is always eaten: no status to move.
    VoidCallback? onStatus;
    if (editable && joined) {
      onStatus = () => unawaited(openMealParts(context, itemIds));
    } else if (editable && !row.unplanned) {
      onStatus = () => unawaited(cycleMealItem(context, ref, itemId));
    }
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: AppSpacing.spaceXs,
            ),
            child: MealStatusButton(
              key: mealsStatusKey(itemId),
              status: status,
              onPressed: onStatus,
            ),
          ),
          Expanded(
            child: Semantics(
              container: true,
              label: l10n.mealsItemSpoken(title, quantity, kcal, statusText),
              excludeSemantics: true,
              onTap: editable ? open : null,
              child: InkWell(
                onTap: editable ? open : null,
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(
                    start: AppSpacing.spaceXs,
                    end: AppSpacing.spaceMd,
                    top: AppSpacing.spaceSm,
                    bottom: AppSpacing.spaceSm,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title, style: titleStyle),
                            if (joined)
                              Text(
                                l10n.mealsItemPeople(row.people, quantity),
                                style: detailStyle,
                              ),
                            if (joined && showParts)
                              for (final part in row.parts)
                                Text(
                                  l10n.mealsPartRow(
                                    names[part.profileId] ?? '',
                                    quantityText(
                                      l10n,
                                      part.quantity,
                                      row.unit,
                                      locale,
                                    ),
                                    formatWhole(part.kcal, locale),
                                  ),
                                  style: detailStyle,
                                ),
                            if (row.unplanned)
                              Padding(
                                padding: const EdgeInsets.only(
                                  top: AppSpacing.spaceXs,
                                ),
                                child: _Tag(
                                  label: l10n.mealsItemUnplanned,
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            if (!editable)
                              Text(
                                itemReadOnlyNote(
                                  l10n,
                                  hasOwnProfile: hasOwnProfile,
                                ),
                                style: detailStyle,
                              ),
                            if (pending)
                              Padding(
                                padding: const EdgeInsets.only(
                                  top: AppSpacing.spaceXs,
                                ),
                                child: PendingSyncPill(l10n.bookPendingSync),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.spaceSm),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          if (!joined) Text(quantity, style: detailStyle),
                          Text(
                            l10n.mealsTargetsKcal(kcal),
                            style: AppTypography.labelMd.copyWith(
                              color: colors.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
