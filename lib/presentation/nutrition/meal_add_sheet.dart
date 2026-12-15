import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart' show AppRoutes;
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/nutrition/meal_item_use_cases.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/nutrition/meals_today.dart';
import 'package:our_money/domain/nutrition/nutrition_food.dart';
import 'package:our_money/domain/nutrition/nutrition_profile.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/common/field_error.dart';
import 'package:our_money/presentation/common/segmented_control.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/nutrition/meal_food_picker.dart';
import 'package:our_money/presentation/nutrition/meal_sheet_common.dart';
import 'package:our_money/presentation/nutrition/nutrition_format.dart';
import 'package:our_money/presentation/nutrition/nutrition_providers.dart';
import 'package:our_money/presentation/record/record_fields.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Key of the add sheet (S63).
const ValueKey<String> mealsAddSheetKey = ValueKey('meals-add-sheet');

/// Key of the + button of the Today tab.
const ValueKey<String> mealsAddButtonKey = ValueKey('meals-add');

/// Key of the "Thêm" button (Phát sinh).
const ValueKey<String> mealsAddSubmitKey = ValueKey('meals-add-submit');

/// Key of the "Thêm vào thực đơn" button.
const ValueKey<String> mealsAddPlanSubmitKey = ValueKey(
  'meals-add-plan-submit',
);

/// Key of the food field of the Phát sinh mode.
const ValueKey<String> mealsAddFoodKey = ValueKey('meals-add-food');

/// Key of the day field of "Lên thực đơn".
const ValueKey<String> mealsAddDayKey = ValueKey('meals-add-day');

/// Key of the "Thêm thực phẩm" button.
const ValueKey<String> mealsAddMoreKey = ValueKey('meals-add-more');

/// Key of the "Chép từ ngày khác" button.
const ValueKey<String> mealsAddCopyKey = ValueKey('meals-add-copy');

/// Key of the copy sheet.
const ValueKey<String> mealsCopySheetKey = ValueKey('meals-copy-sheet');

/// Key of the "Chép" button of the copy sheet.
const ValueKey<String> mealsCopySubmitKey = ValueKey('meals-copy-submit');

/// Key of the source day field of the copy sheet.
const ValueKey<String> mealsCopyDayKey = ValueKey('meals-copy-day');

/// Key of the error line of a sheet.
const ValueKey<String> mealsAddErrorKey = ValueKey('meals-add-error');

/// Key of the person chip of the Phát sinh mode.
ValueKey<String> mealsAddPersonKey(String id) =>
    ValueKey('meals-add-person-$id');

/// Key of the person chip of "Lên thực đơn".
ValueKey<String> mealsAddPlanPersonKey(String id) =>
    ValueKey('meals-add-plan-person-$id');

/// Key of the meal chip [meal].
ValueKey<String> mealsAddMealKey(MealType meal) =>
    ValueKey('meals-add-meal-${meal.wireName}');

/// Key of the food field of the plan line [line] (from 0).
ValueKey<String> mealsAddLineFoodKey(int line) =>
    ValueKey('meals-add-line-$line-food');

/// Key of the person chip of the copy sheet (`family` for Cả nhà).
ValueKey<String> mealsCopyPersonKey(String id) =>
    ValueKey('meals-copy-person-$id');

/// Key of the meal chip of the copy sheet (`day` for the whole day).
ValueKey<String> mealsCopyMealKey(String name) =>
    ValueKey('meals-copy-meal-$name');

enum _AddMode { extra, plan }

final DateTime _firstPickable = DateTime(2020);
final DateTime _lastPickable = DateTime(2100);

/// Asks for a day with the date picker, starting at [initial]; `null` when the
/// member backs out.
Future<CalendarDay?> pickMealDay(
  BuildContext context,
  CalendarDay initial,
) async {
  var start = DateTime(initial.year, initial.month, initial.day);
  if (start.isBefore(_firstPickable)) start = _firstPickable;
  if (start.isAfter(_lastPickable)) start = _lastPickable;
  final picked = await showDatePicker(
    context: context,
    initialDate: start,
    firstDate: _firstPickable,
    lastDate: _lastPickable,
  );
  if (picked == null) return null;
  return CalendarDay(picked.year, picked.month, picked.day);
}

/// Opens S63 on [day] (UX-DR516): "Phát sinh hôm nay" or "Lên thực đơn". [view]
/// is the person the tab shows, or `null` for Cả nhà. A member who may only
/// change the items of their own profile gets Phát sinh for that person.
Future<void> openMealAdd(
  BuildContext context, {
  required CalendarDay day,
  required String? view,
}) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final l10n = AppLocalizations.of(context);
  final router = GoRouter.of(context);
  final copied = await showMealSheet<int>(
    context,
    (_) => _MealAddSheet(
      day: day,
      view: view,
      onNewFood: () => unawaited(router.push<void>(AppRoutes.mealsNewFood)),
    ),
  );
  if (copied != null && copied > 0) {
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l10n.mealsCopyDone(copied))));
  }
}

class _Line {
  new(this.id);

  final int id;
  String? foodId;
  double? quantity;
}

class _MealAddSheet extends ConsumerStatefulWidget {
  const new({required this.day, required this.view, required this.onNewFood});

  final CalendarDay day;
  final String? view;
  final VoidCallback onNewFood;

  @override
  ConsumerState<_MealAddSheet> createState() => _MealAddSheetState();
}

class _MealAddSheetState extends ConsumerState<_MealAddSheet> {
  _AddMode _mode = _AddMode.extra;
  late MealType _meal;
  late CalendarDay _planDay;
  String? _person;
  String? _foodId;
  double? _quantity;
  late final Set<String> _people;
  final List<_Line> _lines = [_Line(0)];
  int _nextLine = 1;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final right = ref.read(mealsEditRightProvider);
    final profiles = ref.read(liveProfilesProvider);
    _meal = nextMealAt(ref.read(appClockProvider)().toLocal().hour);
    _planDay = widget.day;
    _person = right.all
        ? (widget.view ?? (profiles.isEmpty ? null : profiles.first.id))
        : right.ownProfileId;
    _people = {
      if (widget.view != null)
        widget.view!
      else
        for (final profile in profiles) profile.id,
    };
  }

  Future<void> _pickFood(void Function(NutritionFood food) onPicked) async {
    final pick = await showMealFoodPicker(context);
    if (!mounted || pick == null) return;
    if (pick.createNew) {
      Navigator.of(context).pop();
      widget.onNewFood();
      return;
    }
    final food = ref.read(nutritionFoodProvider(pick.foodId!));
    if (food == null) return;
    setState(() {
      _error = null;
      onPicked(food);
    });
  }

  Future<void> _submitExtra() async {
    final useCases = ref.read(nutritionMealUseCasesProvider);
    final food = _foodId == null
        ? null
        : ref.read(nutritionFoodProvider(_foodId!));
    final person = _person;
    final quantity = _quantity;
    if (useCases == null ||
        food == null ||
        person == null ||
        quantity == null) {
      return;
    }
    setState(() => _busy = true);
    final result = await useCases.addUnplanned(
      profileId: person,
      day: widget.day,
      meal: _meal,
      food: food,
      quantity: quantity,
    );
    if (!mounted) return;
    _finish(result);
  }

  Future<void> _submitPlan() async {
    final useCases = ref.read(nutritionMealUseCasesProvider);
    if (useCases == null) return;
    final lines = <MealLine>[];
    for (final line in _lines) {
      final food = line.foodId == null
          ? null
          : ref.read(nutritionFoodProvider(line.foodId!));
      final quantity = line.quantity;
      if (food == null || quantity == null) return;
      lines.add((food: food, quantity: quantity));
    }
    // The people in the order of the list, not of the taps.
    final ids = [
      for (final profile in ref.read(liveProfilesProvider))
        if (_people.contains(profile.id)) profile.id,
    ];
    setState(() => _busy = true);
    final result = await useCases.addToPlan(
      day: _planDay,
      meal: _meal,
      profileIds: ids,
      lines: lines,
    );
    if (!mounted) return;
    _finish(result);
  }

  void _finish<T extends Object>(Result<T, Failure> result) {
    switch (result) {
      case Ok():
        Navigator.of(context).pop();
      case Err(:final error):
        setState(() {
          _busy = false;
          _error = failureMessage(AppLocalizations.of(context), error);
        });
    }
  }

  Future<void> _copy() async {
    final copied = await showMealSheet<int>(
      context,
      (_) => _CopySheet(target: widget.day),
    );
    if (!mounted || copied == null) return;
    Navigator.of(context).pop(copied);
  }

  Widget _gap() => const SizedBox(height: AppSpacing.spaceMd);

  Widget _mealChips(AppLocalizations l10n) => Wrap(
    spacing: AppSpacing.spaceSm,
    runSpacing: AppSpacing.spaceSm,
    children: [
      for (final meal in MealType.values)
        ChoiceChip(
          key: mealsAddMealKey(meal),
          label: Text(mealName(l10n, meal)),
          selected: _meal == meal,
          onSelected: (_) => setState(() => _meal = meal),
        ),
    ],
  );

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.spaceSm),
    child: Text(
      text,
      style: AppTypography.labelMd.copyWith(
        color: context.appColors.onSurfaceVariant,
      ),
    ),
  );

  Widget _foodField(
    AppLocalizations l10n, {
    required Key key,
    required String? foodId,
    required void Function(NutritionFood food) onPicked,
  }) => Consumer(
    builder: (context, ref, _) {
      final food = foodId == null
          ? null
          : ref.watch(nutritionFoodProvider(foodId));
      final shortName = food?.shortName?.trim() ?? '';
      return RecordPickerField(
        key: key,
        label: l10n.mealsAddFood,
        value: food == null
            ? null
            : (shortName.isEmpty ? food.name : shortName),
        placeholder: l10n.mealsAddFoodPick,
        onTap: () => unawaited(_pickFood(onPicked)),
      );
    },
  );

  List<Widget> _extra(
    AppLocalizations l10n,
    List<NutritionProfile> profiles,
    MealsEditRight right,
  ) {
    final food = _foodId == null
        ? null
        : ref.watch(nutritionFoodProvider(_foodId!));
    final ready = food != null && _quantity != null && _person != null;
    return [
      if (right.all) ...[
        _label(l10n.mealsAddPerson),
        Wrap(
          spacing: AppSpacing.spaceSm,
          runSpacing: AppSpacing.spaceSm,
          children: [
            for (final profile in profiles)
              ChoiceChip(
                key: mealsAddPersonKey(profile.id),
                label: Text(profile.displayName),
                selected: _person == profile.id,
                onSelected: (_) => setState(() => _person = profile.id),
              ),
          ],
        ),
        _gap(),
      ],
      _label(l10n.mealsAddMeal),
      _mealChips(l10n),
      _gap(),
      _foodField(
        l10n,
        key: mealsAddFoodKey,
        foodId: _foodId,
        onPicked: (food) {
          _foodId = food.id;
          _quantity = defaultMealQuantity(food);
        },
      ),
      if (food != null) ...[
        _gap(),
        MealQuantityField(
          key: ValueKey('meals-add-qty-${food.id}'),
          quantity: _quantity ?? defaultMealQuantity(food),
          unit: food.unit,
          keyPrefix: 'meals-add-quantity',
          onChanged: (value) => setState(() => _quantity = value),
        ),
      ],
      ..._errorLine(),
      _gap(),
      FilledButton(
        key: mealsAddSubmitKey,
        onPressed: ready && !_busy ? () => unawaited(_submitExtra()) : null,
        child: Text(l10n.mealsAddSubmit),
      ),
    ];
  }

  List<Widget> _errorLine() => [
    if (_error != null)
      Padding(
        padding: const EdgeInsets.only(top: AppSpacing.spaceSm),
        child: Semantics(
          liveRegion: true,
          child: FieldError(key: mealsAddErrorKey, message: _error!),
        ),
      ),
  ];

  List<Widget> _plan(
    AppLocalizations l10n,
    List<NutritionProfile> profiles,
    CalendarDay today,
  ) {
    final lineReady = _lines.every(
      (line) => line.foodId != null && line.quantity != null,
    );
    final ready = _people.isNotEmpty && lineReady && _lines.isNotEmpty;
    return [
      RecordPickerField(
        key: mealsAddDayKey,
        label: l10n.mealsAddDay,
        value: mealsDayLabel(l10n, _planDay, today),
        placeholder: '',
        onTap: () => unawaited(() async {
          final picked = await pickMealDay(context, _planDay);
          if (picked != null && mounted) setState(() => _planDay = picked);
        }()),
      ),
      _gap(),
      _label(l10n.mealsAddMeal),
      _mealChips(l10n),
      _gap(),
      _label(l10n.mealsAddPeople),
      Wrap(
        spacing: AppSpacing.spaceSm,
        runSpacing: AppSpacing.spaceSm,
        children: [
          for (final profile in profiles)
            FilterChip(
              key: mealsAddPlanPersonKey(profile.id),
              label: Text(profile.displayName),
              selected: _people.contains(profile.id),
              onSelected: (on) => setState(() {
                if (on) {
                  _people.add(profile.id);
                } else {
                  _people.remove(profile.id);
                }
              }),
            ),
        ],
      ),
      _gap(),
      for (final (index, line) in _lines.indexed) ...[
        _PlanLine(
          key: ValueKey('meals-add-line-${line.id}'),
          index: index,
          line: line,
          removable: _lines.length > 1,
          foodField: _foodField(
            l10n,
            key: mealsAddLineFoodKey(index),
            foodId: line.foodId,
            onPicked: (food) => line
              ..foodId = food.id
              ..quantity = defaultMealQuantity(food),
          ),
          onRemove: () => setState(() => _lines.remove(line)),
          onQuantity: (value) => setState(() => line.quantity = value),
        ),
        _gap(),
      ],
      TonalButton.icon(
        key: mealsAddMoreKey,
        expand: true,
        onPressed: () => setState(() => _lines.add(_Line(_nextLine++))),
        icon: const Icon(Symbols.add_rounded),
        label: Text(l10n.mealsAddFoodMore),
      ),
      ..._errorLine(),
      _gap(),
      FilledButton(
        key: mealsAddPlanSubmitKey,
        onPressed: ready && !_busy ? () => unawaited(_submitPlan()) : null,
        child: Text(l10n.mealsAddPlanSubmit),
      ),
      const SizedBox(height: AppSpacing.spaceSm),
      TonalButton(
        key: mealsAddCopyKey,
        expand: true,
        onPressed: () => unawaited(_copy()),
        child: Text(l10n.mealsCopyButton),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final right = ref.watch(mealsEditRightProvider);
    final profiles = ref.watch(liveProfilesProvider);
    final today = ref.watch(appTodayProvider);
    // Only the owner and an unlocked recorder plan meals (the Rules).
    final mode = right.all ? _mode : _AddMode.extra;
    return MealSheetFrame(
      key: mealsAddSheetKey,
      title: l10n.mealsAddTitle,
      children: [
        if (right.all) ...[
          SegmentedControl<_AddMode>(
            label: l10n.mealsAddModeLabel,
            keyPrefix: 'meals-add-mode',
            values: _AddMode.values,
            selected: mode,
            labelOf: (value) => value == _AddMode.extra
                ? l10n.mealsAddModeExtra
                : l10n.mealsAddModePlan,
            keyOf: (value) => value.name,
            onSelected: (value) => setState(() {
              _mode = value;
              _error = null;
            }),
          ),
          _gap(),
        ],
        if (mode == _AddMode.extra)
          ..._extra(l10n, profiles, right)
        else
          ..._plan(l10n, profiles, today),
      ],
    );
  }
}

/// One food line of "Lên thực đơn": the food field and its quantity, with a
/// button that removes the line while there is more than one.
class _PlanLine extends StatelessWidget {
  const new({
    super.key,
    required this.index,
    required this.line,
    required this.removable,
    required this.foodField,
    required this.onRemove,
    required this.onQuantity,
  });

  final int index;
  final _Line line;
  final bool removable;
  final Widget foodField;
  final VoidCallback onRemove;
  final ValueChanged<double?> onQuantity;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Consumer(
      builder: (context, ref, _) {
        final foodId = line.foodId;
        final food = foodId == null
            ? null
            : ref.watch(nutritionFoodProvider(foodId));
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: foodField),
                if (removable)
                  IconButton(
                    key: ValueKey('meals-add-line-$index-remove'),
                    tooltip: l10n.mealsAddLineRemove,
                    onPressed: onRemove,
                    icon: const Icon(Symbols.close_rounded),
                  ),
              ],
            ),
            if (food != null) ...[
              const SizedBox(height: AppSpacing.spaceSm),
              MealQuantityField(
                key: ValueKey('meals-add-line-${line.id}-${food.id}'),
                quantity: line.quantity ?? defaultMealQuantity(food),
                unit: food.unit,
                keyPrefix: 'meals-add-line-$index-qty',
                onChanged: onQuantity,
              ),
            ],
          ],
        );
      },
    );
  }
}

/// "Chép từ ngày khác": a source day, one person or Cả nhà, and one meal or
/// the whole day; copies to [target] as open items and gives the count.
class _CopySheet extends ConsumerStatefulWidget {
  const new({required this.target});

  final CalendarDay target;

  @override
  ConsumerState<_CopySheet> createState() => _CopySheetState();
}

class _CopySheetState extends ConsumerState<_CopySheet> {
  late CalendarDay _source = widget.target.addDays(-1);
  String _person = '';
  MealType? _meal;
  bool _busy = false;
  String? _error;

  Future<void> _submit() async {
    final useCases = ref.read(nutritionMealUseCasesProvider);
    if (useCases == null) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    final result = await useCases.copyDay(
      source: ref.read(mealsItemsByDayProvider)[_source] ?? const [],
      foods: ref.read(mealsFoodsByIdProvider),
      to: widget.target,
      profileIds: _person.isEmpty ? null : {_person},
      meal: _meal,
    );
    if (!mounted) return;
    switch (result) {
      case Ok(:final value):
        if (value.isEmpty) {
          setState(() {
            _busy = false;
            _error = l10n.mealsCopyNothing;
          });
        } else {
          Navigator.of(context).pop(value.length);
        }
      case Err(:final error):
        setState(() {
          _busy = false;
          _error = failureMessage(l10n, error);
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final today = ref.watch(appTodayProvider);
    final profiles = ref.watch(liveProfilesProvider);
    Widget label(String text) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.spaceSm),
      child: Text(
        text,
        style: AppTypography.labelMd.copyWith(
          color: context.appColors.onSurfaceVariant,
        ),
      ),
    );
    const gap = SizedBox(height: AppSpacing.spaceMd);
    return MealSheetFrame(
      key: mealsCopySheetKey,
      title: l10n.mealsCopyTitle,
      children: [
        RecordPickerField(
          key: mealsCopyDayKey,
          label: l10n.mealsCopySource,
          value: mealsDayLabel(l10n, _source, today),
          placeholder: '',
          onTap: () => unawaited(() async {
            final picked = await pickMealDay(context, _source);
            if (picked != null && mounted) setState(() => _source = picked);
          }()),
        ),
        gap,
        label(l10n.mealsCopyPeople),
        Wrap(
          spacing: AppSpacing.spaceSm,
          runSpacing: AppSpacing.spaceSm,
          children: [
            ChoiceChip(
              key: mealsCopyPersonKey('family'),
              label: Text(l10n.mealsViewFamily),
              selected: _person.isEmpty,
              onSelected: (_) => setState(() => _person = ''),
            ),
            for (final profile in profiles)
              ChoiceChip(
                key: mealsCopyPersonKey(profile.id),
                label: Text(profile.displayName),
                selected: _person == profile.id,
                onSelected: (_) => setState(() => _person = profile.id),
              ),
          ],
        ),
        gap,
        label(l10n.mealsCopyMeal),
        Wrap(
          spacing: AppSpacing.spaceSm,
          runSpacing: AppSpacing.spaceSm,
          children: [
            ChoiceChip(
              key: mealsCopyMealKey('day'),
              label: Text(l10n.mealsCopyWholeDay),
              selected: _meal == null,
              onSelected: (_) => setState(() => _meal = null),
            ),
            for (final meal in MealType.values)
              ChoiceChip(
                key: mealsCopyMealKey(meal.wireName),
                label: Text(mealName(l10n, meal)),
                selected: _meal == meal,
                onSelected: (_) => setState(() => _meal = meal),
              ),
          ],
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.spaceSm),
            child: Semantics(
              liveRegion: true,
              child: FieldError(key: mealsAddErrorKey, message: _error!),
            ),
          ),
        gap,
        FilledButton(
          key: mealsCopySubmitKey,
          onPressed: _busy ? null : () => unawaited(_submit()),
          child: Text(l10n.mealsCopySubmit),
        ),
      ],
    );
  }
}
