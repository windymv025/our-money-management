import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/router.dart' show AppRoutes;
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/nutrition/food_rules.dart';
import 'package:our_money/domain/nutrition/nutrition_food.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/common/grouped_list.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/nutrition/nutrition_format.dart';
import 'package:our_money/presentation/nutrition/nutrition_providers.dart';
import 'package:our_money/presentation/record/record_fields.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/destination_page.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/sync/pending_sync_pill.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Key of the search field.
const ValueKey<String> mealsFoodsSearchKey = ValueKey('meals-foods-search');

/// Key of the "Thêm Thực phẩm" button of the app bar.
const ValueKey<String> mealsFoodsAddKey = ValueKey('meals-foods-add');

/// Key of the empty state of the list.
const ValueKey<String> mealsFoodsEmptyKey = ValueKey('meals-foods-empty');

/// Key of the "Thêm Thực phẩm" button of the empty state.
const ValueKey<String> mealsFoodsEmptyAddKey = ValueKey(
  'meals-foods-empty-add',
);

/// Key of the "Nhập từ Excel" button of the empty state.
const ValueKey<String> mealsFoodsEmptyImportKey = ValueKey(
  'meals-foods-empty-import',
);

/// Key of the line shown when the filters match nothing.
const ValueKey<String> mealsFoodsNoMatchKey = ValueKey('meals-foods-no-match');

/// Key of the ⭐ filter chip.
const ValueKey<String> mealsFoodsFavoritesKey = ValueKey(
  'meals-foods-favorites',
);

/// Key of the chip that shows every group.
const ValueKey<String> mealsFoodsAllGroupsKey = ValueKey(
  'meals-foods-group-all',
);

/// Key of the chip of the group [group].
ValueKey<String> mealsFoodsGroupKey(String group) =>
    ValueKey('meals-foods-group-$group');

/// Key of the table of the expanded window.
const ValueKey<String> mealsFoodsTableKey = ValueKey('meals-foods-table');

/// Key of the sortable header of the column [sort].
ValueKey<String> mealsFoodsSortKey(FoodSort sort) =>
    ValueKey('meals-foods-sort-${sort.name}');

/// Key of the row of the food [id].
ValueKey<String> mealsFoodRowKey(String id) => ValueKey('meals-food-$id');

/// Key of the section of deleted foods.
const ValueKey<String> mealsFoodsDeletedKey = ValueKey('meals-foods-deleted');

/// Key of the restore button of the deleted food [id].
ValueKey<String> mealsFoodRestoreKey(String id) =>
    ValueKey('meals-food-restore-$id');

/// The route that edits the food [id].
String mealsFoodRoute(String id) =>
    '${AppRoutes.meals}/${AppRoutes.mealsFoodSegment}/$id';

/// S64, "Thực phẩm" (UX-DR517, FR-74): the household's foods with a search
/// that ignores case and diacritics, group chips and a ⭐ filter. A compact or
/// medium window lists them by group, one row each; an expanded window shows
/// a table with sortable columns. The owner and an unlocked recorder add and
/// edit (tap a row) and see the deleted foods to restore; everyone else only
/// reads.
class NutritionFoodsScreen extends ConsumerWidget {
  /// Creates the screen.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final canEdit = ref.watch(canEditMealsProvider);
    return DestinationPage(
      destination: AppDestination.meals,
      title: l10n.mealsMenuFoods,
      actions: canEdit
          ? [
              IconButton(
                key: mealsFoodsAddKey,
                tooltip: l10n.mealsFoodAdd,
                icon: const Icon(Symbols.add_rounded),
                onPressed: () =>
                    unawaited(context.push(AppRoutes.mealsNewFood)),
              ),
            ]
          : null,
      body: (context, padding) => NutritionFoodsBody(padding: padding),
    );
  }
}

/// The content of S64, keeping [padding] clear of the bars.
class NutritionFoodsBody extends ConsumerStatefulWidget {
  /// Creates the content.
  const new({super.key, this.padding = EdgeInsets.zero});

  /// Space kept clear of the bars and the window edges.
  final EdgeInsets padding;

  @override
  ConsumerState<NutritionFoodsBody> createState() => _NutritionFoodsBodyState();
}

class _NutritionFoodsBodyState extends ConsumerState<NutritionFoodsBody> {
  final TextEditingController _search = TextEditingController();
  String? _group;
  bool _favoritesOnly = false;
  FoodSort _sort = FoodSort.order;
  bool _ascending = true;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  FoodsQuery get _query => (
    query: _search.text,
    group: _group,
    favoritesOnly: _favoritesOnly,
    sort: _sort,
    ascending: _ascending,
  );

  void _sortBy(FoodSort sort) => setState(() {
    if (_sort == sort) {
      _ascending = !_ascending;
    } else {
      _sort = sort;
      _ascending = true;
    }
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final loaded = ref.watch(nutritionLoadedProvider);
    final hasFoods = ref.watch(
      liveFoodsProvider.select((foods) => foods.isNotEmpty),
    );
    final canEdit = ref.watch(canEditMealsProvider);
    // The chosen group is gone when its last food moved or was deleted.
    if (_group != null && !ref.watch(foodGroupsProvider).contains(_group)) {
      _group = null;
    }
    if (!loaded) {
      return const Center(child: CircularProgressIndicator());
    }
    if (!hasFoods) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: EmptyState(
              key: mealsFoodsEmptyKey,
              icon: AppDestination.meals.icon,
              title: l10n.mealsFoodsEmptyTitle,
              body: l10n.mealsFoodsEmptyBody,
              padding: widget.padding,
              // Both buttons write; a viewer or a locked recorder sees none.
              action: canEdit
                  ? Wrap(
                      alignment: WrapAlignment.center,
                      spacing: AppSpacing.spaceSm,
                      runSpacing: AppSpacing.spaceSm,
                      children: [
                        FilledButton(
                          key: mealsFoodsEmptyAddKey,
                          onPressed: () =>
                              unawaited(context.push(AppRoutes.mealsNewFood)),
                          child: Text(l10n.mealsFoodAdd),
                        ),
                        TonalButton(
                          key: mealsFoodsEmptyImportKey,
                          onPressed: () =>
                              unawaited(context.push(AppRoutes.mealsImport)),
                          child: Text(l10n.mealsEmptyImport),
                        ),
                      ],
                    )
                  : null,
            ),
          ),
          if (canEdit)
            Padding(
              padding: EdgeInsets.only(
                left: widget.padding.left,
                right: widget.padding.right,
                bottom: widget.padding.bottom,
              ),
              child: const _DeletedFoods(),
            ),
        ],
      );
    }
    final table = windowClassOf(context) == WindowClass.expanded;
    final query = _query;
    final groups = ref.watch(foodGroupsProvider);
    final maxWidth = table ? expandedMaxContentWidth : mediumMaxContentWidth;
    final side = widget.padding.copyWith(top: 0, bottom: 0);
    final header = Padding(
      padding: EdgeInsets.only(top: widget.padding.top + AppSpacing.spaceMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: mealsFoodsSearchKey,
            controller: _search,
            decoration: recordFieldDecoration(
              l10n.mealsFoodSearchHint,
              suffixIcon: const Icon(Symbols.search_rounded),
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: AppSpacing.spaceSm),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                FilterChip(
                  key: mealsFoodsFavoritesKey,
                  avatar: const Icon(Symbols.star_rounded),
                  label: Text(l10n.mealsFoodFavorites),
                  selected: _favoritesOnly,
                  onSelected: (value) => setState(() => _favoritesOnly = value),
                ),
                const SizedBox(width: AppSpacing.spaceSm),
                ChoiceChip(
                  key: mealsFoodsAllGroupsKey,
                  label: Text(l10n.mealsFoodGroupAll),
                  selected: _group == null,
                  onSelected: (_) => setState(() => _group = null),
                ),
                for (final group in groups) ...[
                  const SizedBox(width: AppSpacing.spaceSm),
                  ChoiceChip(
                    key: mealsFoodsGroupKey(group),
                    label: Text(group),
                    selected: _group == group,
                    onSelected: (_) => setState(() => _group = group),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.spaceMd),
        ],
      ),
    );
    final bottom = SliverPadding(
      padding: EdgeInsets.only(
        top: AppSpacing.spaceLg,
        bottom: widget.padding.bottom + AppSpacing.spaceLg,
      ),
      sliver: SliverToBoxAdapter(
        child: canEdit ? const _DeletedFoods() : const SizedBox.shrink(),
      ),
    );
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: EdgeInsets.only(left: side.left, right: side.right),
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(child: header),
              if (table)
                _FoodsTable(query: query, onSort: _sortBy)
              else
                _FoodsSections(query: query),
              bottom,
            ],
          ),
        ),
      ),
    );
  }
}

String _summary(AppLocalizations l10n, NutritionFood food, String locale) {
  final kcal = formatWhole(food.kcalPer100g, locale);
  final protein = formatOneDecimal(food.proteinPer100g, locale);
  return isGramUnit(food.unit)
      ? l10n.mealsFoodSummaryGram(kcal, protein)
      : l10n.mealsFoodSummary(
          food.unit,
          formatOneDecimal(food.gramsPerUnit, locale),
          kcal,
          protein,
        );
}

void _open(BuildContext context, String id) =>
    unawaited(context.push(mealsFoodRoute(id)));

class _NoMatch extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(AppSpacing.spaceMd),
    child: Text(
      AppLocalizations.of(context).mealsFoodsNoMatch,
      key: mealsFoodsNoMatchKey,
      textAlign: TextAlign.center,
      style: AppTypography.bodyMd.copyWith(
        color: context.appColors.onSurfaceVariant,
      ),
    ),
  );
}

/// The compact and medium list: one section per group.
class _FoodsSections extends ConsumerWidget {
  const new({required this.query});

  final FoodsQuery query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sections = ref.watch(foodSectionsProvider(query));
    if (sections.isEmpty) {
      return const SliverToBoxAdapter(child: _NoMatch());
    }
    final canEdit = ref.watch(canEditMealsProvider);
    return SliverList.separated(
      itemCount: sections.length,
      separatorBuilder: (_, _) =>
          const SizedBox(height: GroupedListTokens.groupGap),
      itemBuilder: (context, index) {
        final section = sections[index];
        return GroupedListSection(
          title: section.group.isEmpty ? null : section.group,
          rows: [
            for (final food in section.foods)
              _FoodRow(key: mealsFoodRowKey(food.id), food: food, tap: canEdit),
          ],
        );
      },
    );
  }
}

class _FoodRow extends ConsumerWidget {
  const new({super.key, required this.food, required this.tap});

  final NutritionFood food;
  final bool tap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final locale = Localizations.localeOf(context).toString();
    final pending = ref.watch(nutritionPendingProvider(food.id));
    final summary = _summary(l10n, food, locale);
    return InkWell(
      onTap: tap ? () => _open(context, food.id) : null,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.spaceMd,
            vertical: AppSpacing.spaceSmMd,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            food.name,
                            style: AppTypography.labelLg.copyWith(
                              color: colors.onSurface,
                            ),
                          ),
                        ),
                        if (food.favorite) ...[
                          const SizedBox(width: AppSpacing.spaceXs),
                          Icon(
                            Symbols.star_rounded,
                            size: 16,
                            color: colors.onSurfaceVariant,
                            semanticLabel: l10n.mealsFoodFavorites,
                          ),
                        ],
                      ],
                    ),
                    Text(
                      summary,
                      style: AppTypography.bodySm.copyWith(
                        color: colors.onSurfaceMuted,
                      ),
                    ),
                    if (pending) ...[
                      const SizedBox(height: AppSpacing.spaceXs),
                      PendingSyncPill(l10n.bookPendingSync),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

const List<({FoodSort sort, int flex})> _tableColumns = [
  (sort: FoodSort.name, flex: 8),
  (sort: FoodSort.unit, flex: 3),
  (sort: FoodSort.gramsPerUnit, flex: 3),
  (sort: FoodSort.kcal, flex: 3),
  (sort: FoodSort.protein, flex: 2),
  (sort: FoodSort.carb, flex: 2),
  (sort: FoodSort.fat, flex: 2),
  (sort: FoodSort.group, flex: 5),
  (sort: FoodSort.favorite, flex: 2),
];

bool _numeric(FoodSort sort) =>
    sort == FoodSort.gramsPerUnit ||
    sort == FoodSort.kcal ||
    sort == FoodSort.protein ||
    sort == FoodSort.carb ||
    sort == FoodSort.fat;

String _columnLabel(AppLocalizations l10n, FoodSort sort) => switch (sort) {
  FoodSort.name || FoodSort.order => l10n.mealsFoodColName,
  FoodSort.unit => l10n.mealsFoodColUnit,
  FoodSort.gramsPerUnit => l10n.mealsFoodColGrams,
  FoodSort.kcal => l10n.mealsFoodColKcal,
  FoodSort.protein => l10n.mealsFoodColProtein,
  FoodSort.carb => l10n.mealsFoodColCarb,
  FoodSort.fat => l10n.mealsFoodColFat,
  FoodSort.group => l10n.mealsFoodColGroup,
  FoodSort.favorite => l10n.mealsFoodFavorites,
};

/// The table of the expanded window: sortable column headers and one row per
/// food, built lazily.
class _FoodsTable extends ConsumerWidget {
  const new({required this.query, required this.onSort});

  final FoodsQuery query;
  final void Function(FoodSort sort) onSort;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final foods = ref.watch(foodsViewProvider(query));
    final canEdit = ref.watch(canEditMealsProvider);
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final headerRow = DecoratedBox(
      key: mealsFoodsTableKey,
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        border: Border(bottom: BorderSide(color: colors.outlineVariant)),
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadius.lg),
        ),
      ),
      child: Row(
        children: [
          for (final column in _tableColumns)
            Expanded(
              flex: column.flex,
              child: _HeaderCell(
                sort: column.sort,
                label: _columnLabel(l10n, column.sort),
                active: query.sort == column.sort,
                ascending: query.ascending,
                onTap: () => onSort(column.sort),
              ),
            ),
        ],
      ),
    );
    if (foods.isEmpty) {
      return SliverMainAxisGroup(
        slivers: [
          SliverToBoxAdapter(child: headerRow),
          const SliverToBoxAdapter(child: _NoMatch()),
        ],
      );
    }
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(child: headerRow),
        SliverList.builder(
          itemCount: foods.length,
          itemBuilder: (context, index) => _TableRow(
            key: mealsFoodRowKey(foods[index].id),
            food: foods[index],
            tap: canEdit,
            last: index == foods.length - 1,
          ),
        ),
      ],
    );
  }
}

class _HeaderCell extends StatelessWidget {
  const new({
    required this.sort,
    required this.label,
    required this.active,
    required this.ascending,
    required this.onTap,
  });

  final FoodSort sort;
  final String label;
  final bool active;
  final bool ascending;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final l10n = AppLocalizations.of(context);
    final numeric = _numeric(sort);
    final text = sort == FoodSort.favorite
        ? Icon(Symbols.star_rounded, size: 16, color: colors.onSurfaceVariant)
        : Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.labelSm.copyWith(
                color: active ? colors.onSurface : colors.onSurfaceVariant,
              ),
            ),
          );
    return Semantics(
      button: true,
      label: l10n.mealsFoodSortBy(label),
      excludeSemantics: true,
      child: InkWell(
        key: mealsFoodsSortKey(sort),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.spaceSm,
            vertical: AppSpacing.spaceSmMd,
          ),
          child: Row(
            mainAxisAlignment: numeric
                ? MainAxisAlignment.end
                : MainAxisAlignment.start,
            children: [
              text,
              if (active)
                Icon(
                  ascending
                      ? Symbols.arrow_upward_rounded
                      : Symbols.arrow_downward_rounded,
                  size: 14,
                  color: colors.onSurface,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TableRow extends ConsumerWidget {
  const new({
    super.key,
    required this.food,
    required this.tap,
    required this.last,
  });

  final NutritionFood food;
  final bool tap;
  final bool last;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final locale = Localizations.localeOf(context).toString();
    final pending = ref.watch(nutritionPendingProvider(food.id));
    Widget cell(int flex, Widget child, {bool numeric = false}) => Expanded(
      flex: flex,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.spaceSm,
          vertical: AppSpacing.spaceSmMd,
        ),
        child: Align(
          alignment: numeric
              ? AlignmentDirectional.centerEnd
              : AlignmentDirectional.centerStart,
          child: child,
        ),
      ),
    );
    Widget value(String text, {bool strong = false}) => Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: (strong ? AppTypography.labelLg : AppTypography.bodyMd).copyWith(
        color: colors.onSurface,
      ),
    );
    const radius = BorderRadius.vertical(bottom: Radius.circular(AppRadius.lg));
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        borderRadius: last ? radius : null,
        border: Border(
          bottom: BorderSide(color: colors.outlineVariant),
          left: BorderSide(color: colors.outlineVariant),
          right: BorderSide(color: colors.outlineVariant),
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: tap ? () => _open(context, food.id) : null,
          borderRadius: last ? radius : null,
          child: Row(
            children: [
              cell(
                8,
                Row(
                  children: [
                    Flexible(child: value(food.name, strong: true)),
                    if (pending) ...[
                      const SizedBox(width: AppSpacing.spaceSm),
                      Flexible(child: PendingSyncPill(l10n.bookPendingSync)),
                    ],
                  ],
                ),
              ),
              cell(3, value(food.unit)),
              cell(
                3,
                value(
                  isGramUnit(food.unit)
                      ? '-'
                      : formatOneDecimal(food.gramsPerUnit, locale),
                ),
                numeric: true,
              ),
              cell(
                3,
                value(formatWhole(food.kcalPer100g, locale)),
                numeric: true,
              ),
              cell(
                2,
                value(formatOneDecimal(food.proteinPer100g, locale)),
                numeric: true,
              ),
              cell(
                2,
                value(formatOneDecimal(food.carbPer100g, locale)),
                numeric: true,
              ),
              cell(
                2,
                value(formatOneDecimal(food.fatPer100g, locale)),
                numeric: true,
              ),
              cell(5, value(food.group)),
              cell(
                2,
                food.favorite
                    ? Icon(
                        Symbols.star_rounded,
                        size: 16,
                        color: colors.onSurfaceVariant,
                        semanticLabel: l10n.mealsFoodFavorites,
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The deleted foods that can still be restored (30 days), each with the days
/// left and "Khôi phục". Shown only while one exists, for a member who may
/// edit.
class _DeletedFoods extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final deleted = ref.watch(restorableFoodsProvider);
    if (deleted.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    return GroupedListSection(
      key: mealsFoodsDeletedKey,
      title: l10n.mealsFoodDeletedTitle,
      rows: [
        for (final entry in deleted)
          _DeletedFoodRow(
            key: ValueKey(entry.food.id),
            id: entry.food.id,
            name: entry.food.name,
            daysLeft: entry.daysLeft,
          ),
      ],
    );
  }
}

class _DeletedFoodRow extends ConsumerWidget {
  const new({
    super.key,
    required this.id,
    required this.name,
    required this.daysLeft,
  });

  final String id;
  final String name;
  final int daysLeft;

  Future<void> _restore(BuildContext context, WidgetRef ref) async {
    final food = ref.read(nutritionFoodProvider(id));
    final useCases = ref.read(nutritionFoodUseCasesProvider);
    if (food == null || useCases == null) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final l10n = AppLocalizations.of(context);
    final result = await useCases.restore(
      food,
      existing: ref.read(liveFoodsProvider),
    );
    final message = switch (result) {
      Ok() => l10n.mealsFoodRestored,
      Err(:final error) => failureMessage(l10n, error),
    };
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final stack =
        MediaQuery.textScalerOf(context).scale(1) >=
        GroupedListTokens.dangerActionStackAtScale;
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          name,
          style: AppTypography.labelLg.copyWith(color: colors.onSurface),
        ),
        Text(
          l10n.mealsDeletedProfileDaysLeft(daysLeft),
          style: AppTypography.bodySm.copyWith(color: colors.onSurfaceMuted),
        ),
      ],
    );
    final button = TonalButton(
      key: mealsFoodRestoreKey(id),
      onPressed: () => unawaited(_restore(context, ref)),
      child: Text(l10n.mealsFoodRestore),
    );
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.spaceMd),
      child: stack
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                text,
                const SizedBox(height: AppSpacing.spaceSmMd),
                button,
              ],
            )
          : Row(
              children: [
                Expanded(child: text),
                const SizedBox(width: AppSpacing.spaceSmMd),
                button,
              ],
            ),
    );
  }
}
