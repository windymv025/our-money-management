import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart' show AppRoutes;
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/nutrition/food_rules.dart';
import 'package:our_money/domain/nutrition/food_use_cases.dart';
import 'package:our_money/domain/nutrition/nutrition_food.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/confirm_dialog.dart';
import 'package:our_money/presentation/common/danger_zone.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/common/field_error.dart';
import 'package:our_money/presentation/common/write_access_gate.dart';
import 'package:our_money/presentation/nutrition/nutrition_format.dart';
import 'package:our_money/presentation/nutrition/nutrition_providers.dart';
import 'package:our_money/presentation/record/record_fields.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/destination_page.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Key of the field of [name] (`name`, `short-name`, `unit`, `grams`, `kcal`,
/// `protein`, `carb`, `fat`, `group`, `portion`, `note`).
ValueKey<String> mealsFoodFieldKey(String name) =>
    ValueKey('meals-food-field-$name');

/// Key of the error line under the field [name].
ValueKey<String> mealsFoodErrorKey(String name) =>
    ValueKey('meals-food-field-$name-error');

/// Key of the suggestion chip of the unit [unit].
ValueKey<String> mealsFoodUnitChipKey(String unit) =>
    ValueKey('meals-food-unit-$unit');

/// Key of the suggestion chip of the group [group].
ValueKey<String> mealsFoodGroupChipKey(String group) =>
    ValueKey('meals-food-group-$group');

/// Key of the chip of the way of buying [wireName].
ValueKey<String> mealsFoodShoppingKey(String wireName) =>
    ValueKey('meals-food-shopping-$wireName');

/// Key of the favorite switch.
const ValueKey<String> mealsFoodFavoriteKey = ValueKey('meals-food-favorite');

/// Key of the preview line of the portion.
const ValueKey<String> mealsFoodPortionPreviewKey = ValueKey(
  'meals-food-portion-preview',
);

/// Key of the "Lưu" button.
const ValueKey<String> mealsFoodSaveKey = ValueKey('meals-food-save');

/// Key of the "Xoá Thực phẩm" button of the danger zone.
const ValueKey<String> mealsFoodDeleteKey = ValueKey('meals-food-delete');

/// Key of the confirm button of the delete dialog.
const ValueKey<String> mealsFoodDeleteConfirmKey = ValueKey(
  'meals-food-delete-confirm',
);

/// Key of the state shown when the food is gone.
const ValueKey<String> mealsFoodGoneKey = ValueKey('meals-food-gone');

/// The form of a food (Thực phẩm, FR-74): create one when [foodId] is `null`,
/// otherwise edit that food.
///
/// Ranges are those of AD-35. An error shows in place and nothing is written;
/// the name must be unique among live foods (case, diacritics and extra spaces
/// ignored). With the unit "g" the grams per unit are hidden and stored as 1.
/// Works offline. Editing adds the danger zone "Xoá Thực phẩm" (soft delete,
/// Undo in a snackbar).
class NutritionFoodFormScreen extends ConsumerStatefulWidget {
  /// Creates the form for a new food, or for the food [foodId].
  const new({super.key, this.foodId});

  /// The food edited, or `null` to create one.
  final String? foodId;

  @override
  ConsumerState<NutritionFoodFormScreen> createState() =>
      _NutritionFoodFormScreenState();
}

class _NutritionFoodFormScreenState
    extends ConsumerState<NutritionFoodFormScreen> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _shortName = TextEditingController();
  final TextEditingController _unit = TextEditingController();
  final TextEditingController _grams = TextEditingController();
  final TextEditingController _kcal = TextEditingController();
  final TextEditingController _protein = TextEditingController();
  final TextEditingController _carb = TextEditingController();
  final TextEditingController _fat = TextEditingController();
  final TextEditingController _group = TextEditingController();
  final TextEditingController _portion = TextEditingController();
  final TextEditingController _note = TextEditingController();
  bool _favorite = false;
  FoodShopping _shopping = FoodShopping.cook;
  bool _busy = false;
  bool _showErrors = false;
  bool _canWrite = false;
  bool _closing = false;
  NutritionFood? _stored;
  String? _initial;
  bool _loaded = false;

  bool get _editing => widget.foodId != null;

  List<TextEditingController> get _controllers => [
    _name,
    _shortName,
    _unit,
    _grams,
    _kcal,
    _protein,
    _carb,
    _fat,
    _group,
    _portion,
    _note,
  ];

  @override
  void initState() {
    super.initState();
    for (final controller in _controllers) {
      controller.addListener(_changed);
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  String get _signature => [
    for (final controller in _controllers) controller.text,
    _favorite,
    _shopping,
  ].join('|');

  bool get _dirty => _loaded && _initial != _signature;

  static String _plain(double value) =>
      value == value.roundToDouble() ? '${value.round()}' : '$value';

  /// Fills the form once from [food] when editing.
  void _load(NutritionFood? food) {
    _loaded = true;
    if (food != null) {
      _stored = food;
      _name.text = food.name;
      _shortName.text = food.shortName ?? '';
      _unit.text = food.unit;
      _grams.text = isGramUnit(food.unit) ? '' : _plain(food.gramsPerUnit);
      _kcal.text = _plain(food.kcalPer100g);
      _protein.text = _plain(food.proteinPer100g);
      _carb.text = _plain(food.carbPer100g);
      _fat.text = _plain(food.fatPer100g);
      _group.text = food.group;
      _portion.text = food.portionG == null ? '' : _plain(food.portionG!);
      _note.text = food.note ?? '';
      _favorite = food.favorite;
      _shopping = food.shopping;
    }
    _initial = _signature;
  }

  static double? _parse(String text) =>
      double.tryParse(text.trim().replaceAll(',', '.'));

  bool get _gramUnit => isGramUnit(_unit.text);

  /// The food typed, or `null` while a required number is empty or is not a
  /// number. The values may still be out of range: `foodIssues` tells.
  NutritionFood? _draft() {
    final kcal = _parse(_kcal.text);
    final protein = _parse(_protein.text);
    final carb = _parse(_carb.text);
    final fat = _parse(_fat.text);
    final grams = _gramUnit ? 1.0 : _parse(_grams.text);
    final portionText = _portion.text.trim();
    final portion = portionText.isEmpty ? null : _parse(portionText);
    if (kcal == null ||
        protein == null ||
        carb == null ||
        fat == null ||
        grams == null ||
        (portionText.isNotEmpty && portion == null)) {
      return null;
    }
    final stored = _stored;
    return NutritionFood(
      id: stored?.id ?? 'draft',
      name: _name.text.trim(),
      shortName: _shortName.text.trim().isEmpty ? null : _shortName.text.trim(),
      unit: _unit.text.trim(),
      gramsPerUnit: grams,
      kcalPer100g: kcal,
      proteinPer100g: protein,
      carbPer100g: carb,
      fatPer100g: fat,
      group: _group.text.trim(),
      editedAt: ref.read(appClockProvider)(),
      portionG: portion,
      favorite: _favorite,
      shopping: _shopping,
      note: _note.text.trim().isEmpty ? null : _note.text.trim(),
      sortOrder: stored?.sortOrder,
      importBatchId: stored?.importBatchId,
    );
  }

  Future<void> _close() async {
    if (_closing) return;
    if (_dirty) {
      final l10n = AppLocalizations.of(context);
      final discard = await showDialog<bool>(
        context: context,
        builder: (context) => ConfirmDialog(
          title: l10n.discardChangesTitle,
          body: l10n.discardChangesBody,
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(l10n.discardChangesKeepEditing),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(l10n.discardChangesDiscard),
            ),
          ],
        ),
      );
      if (discard != true || !mounted) return;
    }
    _leave();
  }

  void _leave() {
    _closing = true;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.mealsFoods);
    }
  }

  void _showFailure(Failure failure) {
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(failureMessage(l10n, failure))));
  }

  bool _nameTaken() => foodNameTaken(
    ref.read(liveFoodsProvider),
    _name.text,
    exceptId: _stored?.id,
  );

  Future<void> _save() async {
    if (_busy || _closing || !_canWrite) return;
    final draft = _draft();
    if (draft == null || foodIssues(draft).isNotEmpty || _nameTaken()) {
      setState(() => _showErrors = true);
      return;
    }
    final useCases = ref.read(nutritionFoodUseCasesProvider);
    if (useCases == null) {
      _showFailure(const NotFoundFailure());
      return;
    }
    final stored = _stored;
    final existing = ref.read(liveFoodsProvider);
    setState(() => _busy = true);
    final result = stored == null
        ? await useCases.create(draft, existing: existing)
        : await useCases.update(stored, draft, existing: existing);
    if (!mounted) return;
    switch (result) {
      case Ok():
        _leave();
      case Err(:final error):
        setState(() => _busy = false);
        _showFailure(error);
    }
  }

  Future<void> _delete() async {
    final stored = _stored;
    if (stored == null || _busy || _closing || !_canWrite) return;
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => ConfirmDialog(
        title: l10n.mealsFoodDeleteTitle,
        body: l10n.mealsFoodDeleteBody,
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            key: mealsFoodDeleteConfirmKey,
            style: TextButton.styleFrom(foregroundColor: colors.error),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final useCases = ref.read(nutritionFoodUseCasesProvider);
    if (useCases == null) {
      _showFailure(const NotFoundFailure());
      return;
    }
    // The form is gone when Undo is tapped: keep what that needs.
    final container = ProviderScope.containerOf(context);
    setState(() => _busy = true);
    final result = await useCases.delete(stored);
    if (!mounted) return;
    switch (result) {
      case Ok(:final value):
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(l10n.mealsFoodDeleted),
              duration: const Duration(seconds: 5),
              action: SnackBarAction(
                label: l10n.mealsFoodUndo,
                onPressed: () => unawaited(
                  _undoDelete(container, messenger, l10n, useCases, value),
                ),
              ),
            ),
          );
        _leave();
      case Err(:final error):
        setState(() => _busy = false);
        _showFailure(error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final id = widget.foodId;
    final loaded = ref.watch(nutritionLoadedProvider);
    final stored = id == null ? null : ref.watch(nutritionFoodProvider(id));
    final Widget Function(BuildContext, EdgeInsets) body;
    if (!loaded) {
      body = (context, padding) =>
          const Center(child: CircularProgressIndicator());
    } else if (id != null &&
        !_loaded &&
        (stored == null || stored.deletedAt != null)) {
      body = (context, padding) => EmptyState(
        key: mealsFoodGoneKey,
        icon: AppDestination.meals.icon,
        title: l10n.mealsFoodGoneTitle,
        body: l10n.mealsFoodGoneBody,
        padding: padding,
        action: FilledButton(
          onPressed: _leave,
          child: Text(l10n.mealsFoodGoneBack),
        ),
      );
    } else {
      if (!_loaded) _load(stored);
      body = (context, padding) => WriteAccessGate(
        permission: HouseholdPermission.recordTransactions,
        builder: (context, canWrite) {
          _canWrite = canWrite;
          return _buildForm(context, padding, canWrite: canWrite);
        },
      );
    }
    return PopScope(
      canPop: !_dirty || _closing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_close());
      },
      child: DestinationPage(
        destination: AppDestination.meals,
        title: _editing ? l10n.mealsFoodEditTitle : l10n.mealsFoodNewTitle,
        body: body,
      ),
    );
  }

  Widget _gap([double height = AppSpacing.spaceMd]) => SizedBox(height: height);

  String? _rangeError(
    AppLocalizations l10n,
    String locale,
    FoodField field,
    TextEditingController controller, {
    bool required = true,
  }) {
    final text = controller.text.trim();
    final positive =
        field == FoodField.gramsPerUnit || field == FoodField.portion;
    final message = positive
        ? l10n.mealsFoodErrorPositive(formatOneDecimal(foodMaxGrams, locale))
        : l10n.mealsFoodErrorRange(
            '0',
            formatOneDecimal(
              field == FoodField.kcal
                  ? foodMaxKcalPer100g
                  : foodMaxMacroPer100g,
              locale,
            ),
          );
    if (text.isEmpty) return required && _showErrors ? message : null;
    final value = _parse(text);
    return value == null || !foodValueInRange(field, value) ? message : null;
  }

  Widget _buildForm(
    BuildContext context,
    EdgeInsets padding, {
    required bool canWrite,
  }) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final locale = Localizations.localeOf(context).toString();
    final enabled = !_busy && canWrite;
    final units = ref.watch(foodUnitsProvider);
    final groups = ref.watch(foodGroupsProvider);
    final draft = _draft();
    final gramUnit = _gramUnit;
    final nameText = _name.text.trim();
    final String? nameError;
    if (nameText.length > foodNameMaxLength ||
        (_showErrors && nameText.isEmpty)) {
      nameError = l10n.mealsFoodErrorName(foodNameMaxLength);
    } else if (nameText.isNotEmpty && _nameTaken()) {
      nameError = l10n.mealsFoodErrorNameTaken;
    } else {
      nameError = null;
    }
    final unitText = _unit.text.trim();
    final unitError =
        unitText.length > foodUnitMaxLength || (_showErrors && unitText.isEmpty)
        ? l10n.mealsFoodErrorUnit(foodUnitMaxLength)
        : null;

    Widget errorLine(String name, String? message) => message == null
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: AppSpacing.spaceXs),
            child: Semantics(
              liveRegion: true,
              child: FieldError(key: mealsFoodErrorKey(name), message: message),
            ),
          );

    Widget textField({
      required String name,
      required TextEditingController controller,
      required String label,
      required int maxLength,
      TextInputType? keyboardType,
      List<TextInputFormatter> formatters = const [],
      String? error,
      TextCapitalization capitalization = TextCapitalization.none,
      int maxLines = 1,
    }) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: mealsFoodFieldKey(name),
          controller: controller,
          enabled: enabled,
          keyboardType: keyboardType,
          textCapitalization: capitalization,
          maxLines: maxLines,
          minLines: 1,
          inputFormatters: [
            ...formatters,
            LengthLimitingTextInputFormatter(maxLength),
          ],
          decoration: recordFieldDecoration(label),
        ),
        errorLine(name, error),
      ],
    );

    final decimalFormatter = FilteringTextInputFormatter.allow(
      RegExp('[0-9.,]'),
    );
    const decimalKeyboard = TextInputType.numberWithOptions(decimal: true);

    Widget number(
      String name,
      TextEditingController controller,
      String label,
      FoodField field, {
      bool required = true,
    }) => textField(
      name: name,
      controller: controller,
      label: label,
      maxLength: 7,
      keyboardType: decimalKeyboard,
      formatters: [decimalFormatter],
      error: _rangeError(l10n, locale, field, controller, required: required),
    );

    Widget suggestions(
      List<String> values,
      ValueKey<String> Function(String) keyOf,
      TextEditingController controller,
    ) => values.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: AppSpacing.spaceSm),
            child: Wrap(
              spacing: AppSpacing.spaceSm,
              runSpacing: AppSpacing.spaceSm,
              children: [
                for (final value in values.take(8))
                  ActionChip(
                    key: keyOf(value),
                    label: Text(value),
                    onPressed: enabled ? () => controller.text = value : null,
                  ),
              ],
            ),
          );

    final portionGrams = draft == null ? null : foodPortionGrams(draft);
    final children = <Widget>[
      textField(
        name: 'name',
        controller: _name,
        label: l10n.mealsFoodFieldName,
        maxLength: foodNameMaxLength + 20,
        capitalization: TextCapitalization.sentences,
        error: nameError,
      ),
      _gap(),
      textField(
        name: 'short-name',
        controller: _shortName,
        label: l10n.mealsFoodFieldShortName,
        maxLength: foodShortNameMaxLength + 20,
        error: _shortName.text.trim().length > foodShortNameMaxLength
            ? l10n.mealsFoodErrorText(foodShortNameMaxLength)
            : null,
      ),
      _gap(),
      textField(
        name: 'unit',
        controller: _unit,
        label: l10n.mealsFoodFieldUnit,
        maxLength: foodUnitMaxLength + 10,
        error: unitError,
      ),
      suggestions(units, mealsFoodUnitChipKey, _unit),
      if (!gramUnit) ...[
        _gap(),
        number(
          'grams',
          _grams,
          l10n.mealsFoodFieldGrams,
          FoodField.gramsPerUnit,
        ),
      ],
      _gap(),
      number('kcal', _kcal, l10n.mealsFoodFieldKcal, FoodField.kcal),
      _gap(),
      number(
        'protein',
        _protein,
        l10n.mealsFoodFieldProtein,
        FoodField.protein,
      ),
      _gap(),
      number('carb', _carb, l10n.mealsFoodFieldCarb, FoodField.carb),
      _gap(),
      number('fat', _fat, l10n.mealsFoodFieldFat, FoodField.fat),
      _gap(),
      textField(
        name: 'group',
        controller: _group,
        label: l10n.mealsFoodFieldGroup,
        maxLength: foodGroupMaxLength + 10,
        error: _group.text.trim().length > foodGroupMaxLength
            ? l10n.mealsFoodErrorText(foodGroupMaxLength)
            : null,
      ),
      suggestions(groups, mealsFoodGroupChipKey, _group),
      _gap(),
      number(
        'portion',
        _portion,
        l10n.mealsFoodFieldPortion,
        FoodField.portion,
        required: false,
      ),
      if (draft != null &&
          foodIssues(draft).isEmpty &&
          portionGrams != null) ...[
        _gap(AppSpacing.spaceSm),
        Text(
          l10n.mealsFoodPortionPreview(
            formatOneDecimal(portionGrams, locale),
            formatWhole(foodPortionKcal(draft), locale),
          ),
          key: mealsFoodPortionPreviewKey,
          style: AppTypography.bodyMd.copyWith(color: colors.onSurfaceVariant),
        ),
      ],
      _gap(),
      Semantics(
        container: true,
        label: l10n.mealsFoodFieldShopping,
        child: Wrap(
          spacing: AppSpacing.spaceSm,
          runSpacing: AppSpacing.spaceSm,
          children: [
            for (final shopping in FoodShopping.values)
              ChoiceChip(
                key: mealsFoodShoppingKey(shopping.wireName),
                label: Text(
                  shopping == FoodShopping.cook
                      ? l10n.mealsFoodShoppingCook
                      : l10n.mealsFoodShoppingReadyMade,
                ),
                selected: _shopping == shopping,
                onSelected: enabled
                    ? (_) => setState(() => _shopping = shopping)
                    : null,
              ),
          ],
        ),
      ),
      _gap(),
      SwitchListTile(
        key: mealsFoodFavoriteKey,
        contentPadding: EdgeInsets.zero,
        title: Text(l10n.mealsFoodFieldFavorite),
        value: _favorite,
        onChanged: enabled
            ? (value) => setState(() => _favorite = value)
            : null,
      ),
      _gap(),
      textField(
        name: 'note',
        controller: _note,
        label: l10n.mealsFoodFieldNote,
        maxLength: foodNoteMaxLength + 20,
        maxLines: 4,
        error: _note.text.trim().length > foodNoteMaxLength
            ? l10n.mealsFoodErrorText(foodNoteMaxLength)
            : null,
      ),
      _gap(AppSpacing.spaceLg),
      FilledButton(
        key: mealsFoodSaveKey,
        onPressed: canWrite && enabled ? () => unawaited(_save()) : null,
        child: Text(l10n.commonSave, textAlign: TextAlign.center),
      ),
    ];

    if (_editing && canWrite) {
      children
        ..add(_gap(GroupedListTokens.dangerZoneGap))
        ..add(
          DangerZone(
            actions: [
              DangerZoneAction(
                title: l10n.mealsFoodDeleteAction,
                description: l10n.mealsFoodDeleteConsequence,
                buttonLabel: l10n.mealsFoodDeleteAction,
                icon: const Icon(Symbols.delete_rounded),
                buttonKey: mealsFoodDeleteKey,
                onPressed: enabled ? () => unawaited(_delete()) : null,
              ),
            ],
          ),
        );
    }

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: mediumMaxContentWidth),
        child: ListView(
          padding: padding.copyWith(
            top: padding.top + AppSpacing.spaceMd,
            bottom: padding.bottom + AppSpacing.spaceLg,
          ),
          children: [
            FocusTraversalGroup(
              policy: WidgetOrderTraversalPolicy(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> _undoDelete(
  ProviderContainer container,
  ScaffoldMessengerState messenger,
  AppLocalizations l10n,
  NutritionFoodUseCases useCases,
  NutritionFood deleted,
) async {
  final result = await useCases.restore(
    deleted,
    existing: container.read(liveFoodsProvider),
  );
  if (result case Err(:final error)) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(failureMessage(l10n, error))));
  }
}
