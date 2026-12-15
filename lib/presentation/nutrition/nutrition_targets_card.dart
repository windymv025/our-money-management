import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/nutrition/energy_plan.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/grouped_list.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/nutrition/nutrition_format.dart';
import 'package:our_money/presentation/nutrition/nutrition_providers.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Key of the Mục tiêu card.
const ValueKey<String> mealsTargetsCardKey = ValueKey('meals-targets-card');

/// Key of the ★ daily target of the Mục tiêu card.
const ValueKey<String> mealsTargetsDailyKey = ValueKey('meals-targets-daily');

/// Key of the daily target row of the live preview in the form.
const ValueKey<String> mealsPreviewDailyKey = ValueKey('meals-preview-daily');

/// Key of the "Sửa hồ sơ" button of the Mục tiêu card.
const ValueKey<String> mealsTargetsEditKey = ValueKey('meals-targets-edit');

/// Key of the live preview in the profile form.
const ValueKey<String> mealsTargetsPreviewKey = ValueKey(
  'meals-targets-preview',
);

/// A row of a targets card: [label] and [value], both free to wrap so large
/// text never overflows.
class TargetRow extends StatelessWidget {
  /// Creates the row.
  const new({
    super.key,
    required this.label,
    required this.value,
    this.leading,
    this.emphasis = false,
  });

  /// What the number is.
  final String label;

  /// The number, formatted.
  final String value;

  /// An icon before the label, or `null`.
  final Widget? leading;

  /// Whether the row is the ★ target: larger and bold.
  final bool emphasis;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final labelStyle = AppTypography.bodyMd.copyWith(
      color: colors.onSurfaceVariant,
    );
    final valueStyle =
        (emphasis ? AppTypography.headlineSm : AppTypography.labelLg).copyWith(
          color: colors.onSurface,
        );
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.spaceMd,
        vertical: AppSpacing.spaceSmMd,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (leading case final leading?) ...[
            ExcludeSemantics(child: leading),
            const SizedBox(width: AppSpacing.spaceSm),
          ],
          Expanded(child: Text(label, style: labelStyle)),
          const SizedBox(width: AppSpacing.spaceSm),
          Flexible(
            child: Text(value, style: valueStyle, textAlign: TextAlign.end),
          ),
        ],
      ),
    );
  }
}

/// The plan assessment as a paragraph row.
class _AssessmentRow extends StatelessWidget {
  const new(this.assessment);

  final PlanAssessment assessment;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(AppSpacing.spaceMd),
    child: Text(
      assessmentText(AppLocalizations.of(context), assessment),
      style: AppTypography.bodyMd.copyWith(
        color: context.appColors.onSurfaceVariant,
      ),
    ),
  );
}

Widget _starIcon(BuildContext context) => Icon(
  Symbols.star_rounded,
  size: 20,
  color: context.appColors.onSurfaceVariant,
);

/// The Mục tiêu card of the Cá nhân tab (UX-DR518): the ★ target and the
/// numbers `energyPlan` derives from the profile [profileId]. Nothing is
/// stored; it rebuilds when the profile changes. [onEdit] adds "Sửa hồ sơ"
/// (`null` for a viewer or a locked recorder).
class NutritionTargetsCard extends ConsumerWidget {
  /// Creates the card for the profile [profileId].
  const new({super.key, required this.profileId, this.onEdit});

  /// The profile shown.
  final String profileId;

  /// Opens the profile form, or `null` for a member who cannot edit.
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(profilePlanProvider(profileId));
    if (plan == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final language = ref.watch(appLanguageProvider);
    String kcal(double value) =>
        l10n.mealsTargetsKcal(formatWhole(value, locale));
    String grams(double value) =>
        l10n.mealsTargetsGrams(formatWhole(value, locale));
    final weeksIfOnTarget = plan.weeksIfOnTarget;
    final expectedOn = plan.expectedOn;
    return GroupedListSection(
      key: mealsTargetsCardKey,
      title: l10n.mealsTargetsTitle,
      rows: [
        MergeSemantics(
          child: TargetRow(
            key: mealsTargetsDailyKey,
            leading: _starIcon(context),
            label: l10n.mealsTargetsDaily,
            value: kcal(plan.dailyTarget),
            emphasis: true,
          ),
        ),
        TargetRow(
          label: l10n.mealsTargetsWeekly,
          value: kcal(plan.weeklyTarget),
        ),
        TargetRow(label: l10n.mealsTargetsMin, value: kcal(plan.minKcal)),
        TargetRow(label: l10n.mealsTargetsBmr, value: kcal(plan.bmr)),
        TargetRow(label: l10n.mealsTargetsTdee, value: kcal(plan.tdee)),
        TargetRow(
          label: l10n.mealsTargetsBmi,
          value: l10n.mealsTargetsBmiValue(
            formatOneDecimal(plan.bmi, locale),
            bmiLabelText(l10n, plan.bmiLabel),
          ),
        ),
        TargetRow(
          label: l10n.mealsTargetsDeficit,
          value: kcal(plan.deficitPerDay),
        ),
        TargetRow(
          label: l10n.mealsTargetsKgPerWeek,
          value: l10n.mealsTargetsKgPerWeekValue(
            formatOneDecimal(plan.kgPerWeek, locale),
          ),
        ),
        TargetRow(
          label: l10n.mealsTargetsWeeks,
          value: weeksIfOnTarget == null
              ? l10n.mealsTargetsCannotLose
              : l10n.mealsTargetsWeeksValue(
                  formatOneDecimal(weeksIfOnTarget, locale),
                ),
        ),
        if (plan.minWeeks > 0)
          TargetRow(
            label: l10n.mealsTargetsMinWeeks,
            value: l10n.mealsTargetsWeeksValue('${plan.minWeeks}'),
          ),
        if (expectedOn != null)
          TargetRow(
            label: l10n.mealsTargetsExpected,
            value: formatDay(
              expectedOn.year,
              expectedOn.month,
              expectedOn.day,
              language,
            ),
          ),
        TargetRow(label: l10n.mealsTargetsProtein, value: grams(plan.proteinG)),
        TargetRow(label: l10n.mealsTargetsCarb, value: grams(plan.carbG)),
        TargetRow(label: l10n.mealsTargetsFat, value: grams(plan.fatG)),
        _AssessmentRow(plan.assessment),
      ],
      action: onEdit == null
          ? null
          : TonalButton.icon(
              key: mealsTargetsEditKey,
              onPressed: onEdit,
              icon: const Icon(Symbols.edit_rounded),
              label: Text(l10n.mealsTargetsEdit),
            ),
    );
  }
}

/// The `intake-card` preview of the profile form (UX-DR519): the ★ target,
/// the macros and the assessment of [plan], recalculated as the form
/// changes, or a hint while the numbers are not valid.
class NutritionTargetsPreview extends StatelessWidget {
  /// Creates the preview of [plan]; `null` shows the hint.
  const new({super.key, required this.plan});

  /// The plan of the values typed so far, or `null` when some are invalid.
  final EnergyPlan? plan;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final plan = this.plan;
    return GroupedListSection(
      key: mealsTargetsPreviewKey,
      title: l10n.mealsProfilePreviewTitle,
      rows: plan == null
          ? [
              Padding(
                padding: const EdgeInsets.all(AppSpacing.spaceMd),
                child: Text(
                  l10n.mealsProfilePreviewEmpty,
                  style: AppTypography.bodyMd.copyWith(
                    color: context.appColors.onSurfaceVariant,
                  ),
                ),
              ),
            ]
          : [
              MergeSemantics(
                child: TargetRow(
                  key: mealsPreviewDailyKey,
                  leading: _starIcon(context),
                  label: l10n.mealsTargetsDaily,
                  value: l10n.mealsTargetsKcal(
                    formatWhole(plan.dailyTarget, locale),
                  ),
                  emphasis: true,
                ),
              ),
              TargetRow(
                label: l10n.mealsTargetsProtein,
                value: l10n.mealsTargetsGrams(
                  formatWhole(plan.proteinG, locale),
                ),
              ),
              TargetRow(
                label: l10n.mealsTargetsCarb,
                value: l10n.mealsTargetsGrams(formatWhole(plan.carbG, locale)),
              ),
              TargetRow(
                label: l10n.mealsTargetsFat,
                value: l10n.mealsTargetsGrams(formatWhole(plan.fatG, locale)),
              ),
              _AssessmentRow(plan.assessment),
            ],
    );
  }
}
