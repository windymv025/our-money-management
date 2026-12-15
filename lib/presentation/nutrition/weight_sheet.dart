import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/nutrition/weight_entry.dart';
import 'package:our_money/domain/nutrition/weight_rules.dart';
import 'package:our_money/domain/nutrition/weight_use_cases.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/field_error.dart';
import 'package:our_money/presentation/nutrition/meal_add_sheet.dart'
    show pickMealDay;
import 'package:our_money/presentation/nutrition/meal_sheet_common.dart';
import 'package:our_money/presentation/nutrition/nutrition_format.dart';
import 'package:our_money/presentation/nutrition/nutrition_providers.dart';
import 'package:our_money/presentation/record/record_fields.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Key of the "Ghi cân nặng" sheet.
const ValueKey<String> mealsWeightSheetKey = ValueKey('meals-weight-sheet');

/// Key of the day field of the sheet.
const ValueKey<String> mealsWeightDayKey = ValueKey('meals-weight-day');

/// Key of the weight field of the sheet.
const ValueKey<String> mealsWeightKgKey = ValueKey('meals-weight-kg');

/// Key of the note field of the sheet.
const ValueKey<String> mealsWeightNoteKey = ValueKey('meals-weight-note');

/// Key of the save button of the sheet.
const ValueKey<String> mealsWeightSaveKey = ValueKey('meals-weight-save');

/// Key of the delete button of the sheet.
const ValueKey<String> mealsWeightDeleteKey = ValueKey('meals-weight-delete');

/// Key of the error line of the sheet.
const ValueKey<String> mealsWeightErrorKey = ValueKey('meals-weight-error');

/// Key of the row of the weigh-in [id] in the log.
ValueKey<String> mealsWeightRowKey(String id) =>
    ValueKey('meals-weight-row-$id');

/// The number typed in the weight field, with a comma or a point as the
/// decimal mark, or `null` when it is not a number.
double? parseWeightText(String text) =>
    double.tryParse(text.trim().replaceAll(',', '.'));

/// Opens the "Ghi cân nặng" sheet for [profileId]: a new weigh-in, or the
/// change of [entry]. Saved at once on "Lưu", offline too; a delete shows a
/// snackbar with "Hoàn tác".
Future<void> openWeightSheet(
  BuildContext context, {
  required String profileId,
  WeightEntry? entry,
}) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final l10n = AppLocalizations.of(context);
  final container = ProviderScope.containerOf(context);
  final deleted = await showMealSheet<bool>(
    context,
    (_) =>
        _WeightSheet(profileId: profileId, entry: entry, messenger: messenger),
  );
  if (deleted != true || entry == null) return;
  final useCases = container.read(nutritionWeightUseCasesProvider);
  if (useCases == null) return;
  final result = await useCases.delete(entry);
  switch (result) {
    case Ok(:final value):
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(l10n.mealsWeightDeleted),
            duration: const Duration(seconds: 5),
            action: SnackBarAction(
              label: l10n.mealsFoodUndo,
              onPressed: () =>
                  unawaited(_undoDelete(messenger, l10n, useCases, value)),
            ),
          ),
        );
    case Err(:final error):
      showMealFailure(messenger, l10n, error);
  }
}

Future<void> _undoDelete(
  ScaffoldMessengerState messenger,
  AppLocalizations l10n,
  NutritionWeightUseCases useCases,
  WeightEntry deleted,
) async {
  final result = await useCases.restore(deleted);
  if (result case Err(:final error)) {
    showMealFailure(messenger, l10n, error);
  }
}

class _WeightSheet extends ConsumerStatefulWidget {
  const new({
    required this.profileId,
    required this.entry,
    required this.messenger,
  });

  final String profileId;
  final WeightEntry? entry;
  final ScaffoldMessengerState? messenger;

  @override
  ConsumerState<_WeightSheet> createState() => _WeightSheetState();
}

class _WeightSheetState extends ConsumerState<_WeightSheet> {
  late CalendarDay _day =
      widget.entry?.occurredOn ?? ref.read(appTodayProvider);
  late final TextEditingController _kg = TextEditingController(
    text: widget.entry == null
        ? ''
        : formatQuantityField(
            widget.entry!.weightKg,
            Localizations.localeOf(context).toString(),
          ),
  );
  late final TextEditingController _note = TextEditingController(
    text: widget.entry?.note ?? '',
  );
  bool _showError = false;
  bool _saving = false;

  @override
  void dispose() {
    _kg.dispose();
    _note.dispose();
    super.dispose();
  }

  double? get _value {
    final parsed = parseWeightText(_kg.text);
    if (parsed == null) return null;
    final rounded = roundWeightKg(parsed);
    return weightKgValid(rounded) ? rounded : null;
  }

  Future<void> _save() async {
    final value = _value;
    if (value == null) {
      setState(() => _showError = true);
      return;
    }
    final useCases = ref.read(nutritionWeightUseCasesProvider);
    if (useCases == null || _saving) return;
    setState(() => _saving = true);
    final l10n = AppLocalizations.of(context);
    final stored = widget.entry;
    final result = stored == null
        ? await useCases.add(
            profileId: widget.profileId,
            day: _day,
            weightKg: value,
            note: _note.text,
          )
        : await useCases.edit(
            stored,
            day: _day,
            weightKg: value,
            note: _note.text,
          );
    if (!mounted) return;
    switch (result) {
      case Ok():
        Navigator.of(context).pop(false);
      case Err(:final error):
        setState(() => _saving = false);
        showMealFailure(widget.messenger, l10n, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final today = ref.watch(appTodayProvider);
    final editing = widget.entry != null;
    return MealSheetFrame(
      key: mealsWeightSheetKey,
      title: editing ? l10n.mealsWeightSheetEdit : l10n.mealsWeightAdd,
      children: [
        RecordPickerField(
          key: mealsWeightDayKey,
          label: l10n.mealsWeightDay,
          value: mealsDayLabel(l10n, _day, today),
          placeholder: '',
          onTap: () => unawaited(() async {
            final picked = await pickMealDay(context, _day);
            if (picked != null && mounted) setState(() => _day = picked);
          }()),
        ),
        const SizedBox(height: AppSpacing.spaceMd),
        TextField(
          key: mealsWeightKgKey,
          controller: _kg,
          autofocus: !editing,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp('[0-9.,]')),
            LengthLimitingTextInputFormatter(6),
          ],
          onChanged: (_) => setState(() {}),
          decoration: recordFieldDecoration(l10n.mealsWeightKg)
              .copyWith(suffixText: 'kg'),
        ),
        if (_showError && _value == null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.spaceXs),
            child: Semantics(
              liveRegion: true,
              child: FieldError(
                key: mealsWeightErrorKey,
                message: l10n.mealsWeightKgError,
              ),
            ),
          ),
        const SizedBox(height: AppSpacing.spaceMd),
        TextField(
          key: mealsWeightNoteKey,
          controller: _note,
          inputFormatters: [
            LengthLimitingTextInputFormatter(weightNoteMaxLength),
          ],
          decoration: recordFieldDecoration(l10n.mealsWeightNote),
        ),
        const SizedBox(height: AppSpacing.spaceMd),
        FilledButton(
          key: mealsWeightSaveKey,
          onPressed: _saving ? null : () => unawaited(_save()),
          child: Text(l10n.mealsWeightSave),
        ),
        if (editing)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.spaceXs),
            child: TextButton(
              key: mealsWeightDeleteKey,
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(l10n.mealsWeightDelete),
            ),
          ),
      ],
    );
  }
}
