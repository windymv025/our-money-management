import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/create_household.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/household_settings_repository.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/period/period.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/confirm_dialog.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/household/currency_rates_section.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/record/record_pickers.dart'
    show PickerSheetFrame, pickerSheetConstraintsOf;
import 'package:our_money/presentation/settings/settings_choice_row.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';
import 'package:our_money/presentation/theme/motion.dart';

/// The content of S23, for `DestinationPage(body:)`.
Widget householdSettingsBody(BuildContext context, EdgeInsets padding) =>
    HouseholdSettingsBody(padding: padding);

/// Key of the dialog that confirms a new period start day or first day of
/// the week.
const ValueKey<String> householdSettingsConfirmKey = ValueKey(
  'household-settings-confirm',
);

/// Key of the dialog that confirms turning carry-over on or off.
const ValueKey<String> householdSettingsCarryOverConfirmKey = ValueKey(
  'household-settings-carry-over-confirm',
);

/// The key of the choice [value] in the sheet of a day setting of S23.
ValueKey<String> householdSettingsChoiceKey(int value) =>
    ValueKey('household-settings-choice-$value');

/// The name of weekday [day] (`DateTime.monday` to `DateTime.sunday`) in
/// the language of [l10n].
String weekdayName(AppLocalizations l10n, int day) => l10n.bookWeekday('$day');

/// S23, the household settings (FR-12, FR-23): "Ngày bắt đầu Kỳ" and "Ngày
/// đầu tuần", then "Danh mục con" with its helper.
///
/// The owner (manage_accounts_and_categories) taps a day row to open a
/// sheet of choices (days 1 to 28, or Monday to Sunday); choosing another
/// value asks with a [ConfirmDialog] that reports will be worked out again,
/// and "Đổi" saves it. The owner turns subcategories on or off with a
/// switch. Editors and viewers see the values only.
///
/// Every row follows the household as read ([CurrentHousehold]): the
/// device cache gives the new value at once, offline too, so the screen
/// never waits for the server, and Home and the book work out the periods
/// again from it. A refused write shows its message in a snackbar, and the
/// row goes back to the value read.
class HouseholdSettingsBody extends ConsumerWidget {
  /// Creates S23's content, keeping [padding] clear of the bars.
  const new({super.key, this.padding = EdgeInsets.zero});

  /// Space kept clear of the bars and the window edges.
  final EdgeInsets padding;

  /// Runs [save] on the household settings repository and, when it fails,
  /// shows why in a snackbar.
  Future<void> _save(
    BuildContext context,
    WidgetRef ref,
    Future<Result<void, Failure>> Function(HouseholdSettingsRepository) save,
  ) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final l10n = AppLocalizations.of(context);
    final result = await save(ref.read(householdSettingsRepositoryProvider));
    if (result case Err(:final error)) {
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(failureMessage(l10n, error))));
    }
  }

  /// Opens the sheet of [choices] (value and label) titled [title], with
  /// [current] checked; when another value is chosen, asks with
  /// [confirmTitle] and the body [confirmBody] gives for it, then runs
  /// [save] with it.
  Future<void> _choose(
    BuildContext context,
    WidgetRef ref, {
    required String title,
    required List<(int, String)> choices,
    required int current,
    required String confirmTitle,
    required String Function(int value) confirmBody,
    required Future<Result<void, Failure>> Function(
      HouseholdSettingsRepository repository,
      int value,
    )
    save,
  }) async {
    final chosen = await showAppModalBottomSheet<int>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: pickerSheetConstraintsOf(context),
      builder: (_) =>
          _DayChoiceSheet(title: title, choices: choices, selected: current),
    );
    if (chosen == null || chosen == current || !context.mounted) return;
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => ConfirmDialog(
        key: householdSettingsConfirmKey,
        title: confirmTitle,
        body: confirmBody(chosen),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.householdSettingsChange),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await _save(context, ref, (repository) => save(repository, chosen));
  }

  /// Asks with a [ConfirmDialog] that the views of the book will be worked
  /// out again, then turns carry-over to [enabled] for household
  /// [householdId] (FR-54, UX-DR361).
  Future<void> _confirmCarryOver(
    BuildContext context,
    WidgetRef ref,
    String householdId, {
    required bool enabled,
  }) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => ConfirmDialog(
        key: householdSettingsCarryOverConfirmKey,
        title: enabled
            ? l10n.householdSettingsCarryOverOnTitle
            : l10n.householdSettingsCarryOverOffTitle,
        body: l10n.householdSettingsCarryOverConfirmBody,
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.householdSettingsChange),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await _save(
      context,
      ref,
      (repository) =>
          repository.setCarryOverEnabled(householdId, enabled: enabled),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final household = ref.watch(currentHouseholdProvider);
    if (household.isLoading) {
      return Padding(
        padding: padding,
        child: const Center(child: CircularProgressIndicator()),
      );
    }
    final current = shownHouseholdOf(household);
    final canManage =
        current?.can(HouseholdPermission.manageAccountsAndCategories) ?? false;
    final enabled = current?.subcategoriesEnabled ?? true;
    final periodStartDay = current?.periodStartDay ?? defaultPeriodStartDay;
    final weekStartDay = current?.weekStartDay ?? defaultWeekStartDay;
    final manager = canManage ? current : null;
    final periodRow = _SettingValueRow(
      key: const ValueKey('household-settings-period-start'),
      label: l10n.householdSettingsPeriodStart,
      value: l10n.createHouseholdPeriodDay(periodStartDay),
      valueKey: const ValueKey('household-settings-period-start-value'),
      onTap: manager == null
          ? null
          : () => unawaited(
              _choose(
                context,
                ref,
                title: l10n.householdSettingsPeriodStartTitle,
                choices: [
                  for (final day in periodStartDays)
                    (day, l10n.createHouseholdPeriodDay(day)),
                ],
                current: periodStartDay,
                confirmTitle: l10n.householdSettingsPeriodConfirmTitle,
                confirmBody: l10n.householdSettingsPeriodConfirmBody,
                save: (repository, day) =>
                    repository.setPeriodStartDay(manager.id, day: day),
              ),
            ),
    );
    final weekRow = _SettingValueRow(
      key: const ValueKey('household-settings-week-start'),
      label: l10n.householdSettingsWeekStart,
      value: weekdayName(l10n, weekStartDay),
      valueKey: const ValueKey('household-settings-week-start-value'),
      onTap: manager == null
          ? null
          : () => unawaited(
              _choose(
                context,
                ref,
                title: l10n.householdSettingsWeekStartTitle,
                choices: [
                  for (final day in weekStartDays)
                    (day, weekdayName(l10n, day)),
                ],
                current: weekStartDay,
                confirmTitle: l10n.householdSettingsWeekConfirmTitle,
                confirmBody: (day) => l10n.householdSettingsWeekConfirmBody(
                  weekdayName(l10n, day),
                ),
                save: (repository, day) =>
                    repository.setWeekStartDay(manager.id, day: day),
              ),
            ),
    );
    final title = Text(
      l10n.householdSettingsSubcategories,
      style: AppTypography.bodyLg.copyWith(color: colors.onSurface),
    );
    final helper = Text(
      l10n.householdSettingsSubcategoriesHelper,
      style: AppTypography.bodyMd.copyWith(color: colors.onSurfaceVariant),
    );
    final Widget row;
    if (canManage && current != null) {
      row = SwitchListTile(
        key: const ValueKey('household-settings-subcategories'),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.spaceSm,
        ),
        title: title,
        subtitle: helper,
        value: enabled,
        onChanged: (value) => unawaited(
          _save(
            context,
            ref,
            (repository) =>
                repository.setSubcategoriesEnabled(current.id, enabled: value),
          ),
        ),
      );
    } else {
      row = MergeSemantics(
        child: Padding(
          key: const ValueKey('household-settings-subcategories'),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.spaceSm,
            vertical: AppSpacing.spaceSm,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [title, helper],
                ),
              ),
              const SizedBox(width: AppSpacing.spaceMd),
              Text(
                enabled ? l10n.settingOn : l10n.settingOff,
                key: const ValueKey('household-settings-subcategories-value'),
                style: AppTypography.bodyLg.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    }
    final carryEnabled = current?.carryOverEnabled ?? false;
    final carryTitle = Text(
      l10n.householdSettingsCarryOver,
      style: AppTypography.bodyLg.copyWith(color: colors.onSurface),
    );
    final carryHelper = Text(
      l10n.householdSettingsCarryOverHelper,
      style: AppTypography.bodyMd.copyWith(color: colors.onSurfaceVariant),
    );
    final Widget carryRow;
    if (canManage && current != null) {
      carryRow = SwitchListTile(
        key: const ValueKey('household-settings-carry-over'),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.spaceSm,
        ),
        title: carryTitle,
        subtitle: carryHelper,
        value: carryEnabled,
        onChanged: (value) => unawaited(
          _confirmCarryOver(context, ref, current.id, enabled: value),
        ),
      );
    } else {
      carryRow = MergeSemantics(
        child: Padding(
          key: const ValueKey('household-settings-carry-over'),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.spaceSm,
            vertical: AppSpacing.spaceSm,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [carryTitle, carryHelper],
                ),
              ),
              const SizedBox(width: AppSpacing.spaceMd),
              Text(
                carryEnabled ? l10n.settingOn : l10n.settingOff,
                key: const ValueKey('household-settings-carry-over-value'),
                style: AppTypography.bodyLg.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return SingleChildScrollView(
      padding: padding.add(
        const EdgeInsets.symmetric(vertical: AppSpacing.spaceSm),
      ),
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: mediumMaxContentWidth),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              periodRow,
              weekRow,
              row,
              carryRow,
              if (current != null) ...[
                const Divider(height: AppSpacing.spaceLg),
                CurrencyRatesSection(
                  householdId: current.id,
                  mainCurrency: current.mainCurrency,
                  canManage: canManage,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Minimum height of a [_SettingValueRow], above the 48 dp touch target.
const double _settingValueRowMinHeight = 56;

/// A row of S23 that shows a setting's [label] and its [value], read as
/// one item. With [onTap] (the owner) it is a button with a chevron that
/// opens the choices; without it, the value is read only.
class _SettingValueRow extends StatelessWidget {
  const new({
    super.key,
    required this.label,
    required this.value,
    required this.valueKey,
    this.onTap,
  });

  final String label;
  final String value;
  final Key valueKey;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final onTap = this.onTap;
    const radius = BorderRadius.all(Radius.circular(AppRadius.base));
    final content = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: _settingValueRowMinHeight),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.spaceSm),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: AppTypography.bodyLg.copyWith(color: colors.onSurface),
              ),
            ),
            const SizedBox(width: AppSpacing.spaceMd),
            Flexible(
              child: Text(
                value,
                key: valueKey,
                textAlign: TextAlign.end,
                style: AppTypography.bodyLg.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
            if (onTap != null) ...[
              const SizedBox(width: AppSpacing.spaceXs),
              Icon(
                Symbols.chevron_right_rounded,
                color: colors.onSurfaceVariant,
              ),
            ],
          ],
        ),
      ),
    );
    if (onTap == null) return MergeSemantics(child: content);
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: Material(
          type: MaterialType.transparency,
          child: FocusRing(
            borderRadius: radius,
            child: InkWell(onTap: onTap, borderRadius: radius, child: content),
          ),
        ),
      ),
    );
  }
}

/// The sheet of choices of a day setting (DESIGN `picker-sheet`): [title],
/// then one [SettingsChoiceRow] per choice, [selected] checked and scrolled
/// into view. Closes with the value chosen, or `null` when closed.
class _DayChoiceSheet extends StatefulWidget {
  const new({
    required this.title,
    required this.choices,
    required this.selected,
  });

  final String title;
  final List<(int, String)> choices;
  final int selected;

  @override
  State<_DayChoiceSheet> createState() => _DayChoiceSheetState();
}

class _DayChoiceSheetState extends State<_DayChoiceSheet> {
  final GlobalKey _selectedKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    // The checked row in view: day 25 is far down a list of 28.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final selected = _selectedKey.currentContext;
      if (selected == null || !selected.mounted) return;
      Scrollable.ensureVisible(selected, alignment: 0.5);
    });
  }

  @override
  Widget build(BuildContext context) => PickerSheetFrame(
    title: widget.title,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (value, label) in widget.choices)
          KeyedSubtree(
            key: value == widget.selected ? _selectedKey : null,
            child: SettingsChoiceRow(
              key: householdSettingsChoiceKey(value),
              label: label,
              selected: value == widget.selected,
              onSelected: () => Navigator.of(context).pop(value),
            ),
          ),
      ],
    ),
  );
}
