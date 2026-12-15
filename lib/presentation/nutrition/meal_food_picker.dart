import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/nutrition/food_rules.dart';
import 'package:our_money/domain/nutrition/nutrition_food.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/nutrition/meal_sheet_common.dart';
import 'package:our_money/presentation/nutrition/nutrition_format.dart';
import 'package:our_money/presentation/nutrition/nutrition_providers.dart';
import 'package:our_money/presentation/record/record_fields.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Key of the search field of the food picker.
const ValueKey<String> mealsPickerSearchKey = ValueKey('meals-picker-search');

/// Key of the "Thực phẩm mới" row of the food picker.
const ValueKey<String> mealsPickerNewKey = ValueKey('meals-picker-new');

/// Key of the row of the food [id] in the picker.
ValueKey<String> mealsPickerFoodKey(String id) =>
    ValueKey('meals-picker-food-$id');

/// What the food picker returns: a food, or the wish to make a new one.
typedef FoodPick = ({String? foodId, bool createNew});

/// Opens the food picker (S63): a search without diacritics, the favorites
/// first, then the groups, and "Thực phẩm mới" that asks for the form of
/// Story 21.5.
Future<FoodPick?> showMealFoodPicker(BuildContext context) =>
    showMealSheet<FoodPick>(context, (_) => const _FoodPicker());

class _FoodPicker extends ConsumerStatefulWidget {
  const new();

  @override
  ConsumerState<_FoodPicker> createState() => _FoodPickerState();
}

class _FoodPickerState extends ConsumerState<_FoodPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final colors = context.appColors;
    final sections = ref.watch(foodPickerSectionsProvider(_query));
    // One flat list of headings and foods, so the list builds lazily.
    final entries = <Object>[
      for (final section in sections) ...[section, ...section.foods],
    ];
    final height = MediaQuery.sizeOf(context).height * 0.5;
    return MealSheetFrame(
      title: l10n.mealsPickerTitle,
      children: [
        TextField(
          key: mealsPickerSearchKey,
          onChanged: (value) => setState(() => _query = value),
          decoration: recordFieldDecoration(l10n.mealsPickerSearch),
        ),
        const SizedBox(height: AppSpacing.spaceSm),
        ListTile(
          key: mealsPickerNewKey,
          contentPadding: EdgeInsets.zero,
          minTileHeight: AppSpacing.minTouchTarget,
          leading: const Icon(Symbols.add_rounded),
          title: Text(l10n.mealsPickerNew),
          onTap: () =>
              Navigator.of(context)
                  .pop<FoodPick>((foodId: null, createNew: true)),
        ),
        if (entries.isEmpty)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.spaceMd),
            child: Text(
              l10n.mealsPickerEmpty,
              style: AppTypography.bodyMd.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          )
        else
          SizedBox(
            height: height,
            child: ListView.builder(
              itemCount: entries.length,
              itemBuilder: (context, index) {
                final entry = entries[index];
                if (entry is NutritionFood) {
                  return _FoodTile(food: entry, locale: locale);
                }
                final section = entry as PickerSection;
                final title = section.favorites
                    ? l10n.mealsPickerFavorites
                    : section.group.isEmpty
                    ? l10n.mealsPickerNoGroup
                    : section.group;
                return Padding(
                  padding: const EdgeInsets.only(
                    top: AppSpacing.spaceSm,
                    bottom: AppSpacing.spaceXs,
                  ),
                  child: Semantics(
                    header: true,
                    child: Text(
                      section.favorites ? '★ $title' : title,
                      style: AppTypography.labelMd.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

class _FoodTile extends StatelessWidget {
  const new({required this.food, required this.locale});

  final NutritionFood food;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final shortName = food.shortName?.trim() ?? '';
    final portion = foodPortionKcal(food);
    return ListTile(
      key: mealsPickerFoodKey(food.id),
      contentPadding: EdgeInsets.zero,
      minTileHeight: AppSpacing.minTouchTarget,
      title: Text(shortName.isEmpty ? food.name : shortName),
      subtitle: Text(
        '${food.unit} · ${l10n.mealsPickerKcal(formatWhole(portion, locale))}',
      ),
      onTap: () =>
          Navigator.of(context)
              .pop<FoodPick>((foodId: food.id, createNew: false)),
    );
  }
}
