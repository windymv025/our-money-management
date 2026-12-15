import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/nutrition/meal_item_use_cases.dart';
import 'package:our_money/domain/nutrition/weight_rules.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/grouped_list.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/nutrition/nutrition_format.dart';
import 'package:our_money/presentation/nutrition/nutrition_providers.dart';
import 'package:our_money/presentation/nutrition/weight_chart.dart';
import 'package:our_money/presentation/nutrition/weight_sheet.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Key of the Cân nặng card.
const ValueKey<String> mealsWeightCardKey = ValueKey('meals-weight-card');

/// Key of the "Ghi cân nặng" button of the card.
const ValueKey<String> mealsWeightAddKey = ValueKey('meals-weight-add');

/// Key of the empty state of the card.
const ValueKey<String> mealsWeightEmptyKey = ValueKey('meals-weight-empty');

/// The Cân nặng card of the Cá nhân tab (FR-77): the chart of the weigh-ins
/// against the plan, "Ghi cân nặng", and the log, newest first, each line with
/// how it stands against the plan. A member who may not change the profile
/// reads the log and gets no button to write, change or delete.
class NutritionWeightCard extends ConsumerWidget {
  /// Creates the card for the profile [profileId].
  const new({super.key, required this.profileId});

  /// The profile shown.
  final String profileId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final rows = ref.watch(weightLogOfProvider(profileId));
    final data = ref.watch(weightChartOfProvider(profileId));
    final language = ref.watch(appLanguageProvider);
    final right = ref.watch(mealsEditRightProvider);
    final canEdit = canEditItem(
      canEditAll: right.all,
      ownProfileId: right.ownProfileId,
      profileId: profileId,
    );
    void write() => unawaited(openWeightSheet(context, profileId: profileId));
    final colors = context.appColors;
    return GroupedListSection(
      key: mealsWeightCardKey,
      title: l10n.mealsWeightCardTitle,
      titleTrailing: canEdit && rows.isNotEmpty
          ? TextButton.icon(
              key: mealsWeightAddKey,
              onPressed: write,
              icon: const Icon(Symbols.add_rounded),
              label: Text(l10n.mealsWeightAdd),
            )
          : null,
      rows: [
        if (data == null)
          Padding(
            key: mealsWeightEmptyKey,
            padding: const EdgeInsets.all(AppSpacing.spaceMd),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.mealsWeightEmpty,
                  style: AppTypography.bodyMd.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                if (canEdit) ...[
                  const SizedBox(height: AppSpacing.spaceSm),
                  TonalButton.icon(
                    key: mealsWeightAddKey,
                    onPressed: write,
                    icon: const Icon(Symbols.add_rounded),
                    label: Text(l10n.mealsWeightAdd),
                  ),
                ],
              ],
            ),
          )
        else ...[
          WeightChart(data: data, rows: rows, language: language),
          for (final row in rows)
            _WeightRow(
              key: mealsWeightRowKey(row.entry.id),
              row: row,
              language: language,
              onTap: canEdit
                  ? () => unawaited(
                      openWeightSheet(
                        context,
                        profileId: profileId,
                        entry: row.entry,
                      ),
                    )
                  : null,
            ),
        ],
      ],
    );
  }
}

class _WeightRow extends StatelessWidget {
  const new({
    super.key,
    required this.row,
    required this.language,
    required this.onTap,
  });

  final WeightLogRow row;
  final AppLanguage language;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final locale = Localizations.localeOf(context).toString();
    final entry = row.entry;
    final weight = l10n.mealsWeightValue(
      formatOneDecimal(entry.weightKg, locale),
    );
    final day = weightDayText(entry.occurredOn, language);
    final vs = row.vsPlan;
    final detail = vs == null
        ? null
        : vs.onTrack
        ? l10n.mealsWeightOnTrack(formatOneDecimal(vs.planKg, locale))
        : l10n.mealsWeightBehind(
            formatOneDecimal(vs.planKg, locale),
            formatOneDecimal(vs.behindKg, locale),
          );
    final note = entry.note;
    final content = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.spaceMd,
        vertical: AppSpacing.spaceSm,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$day · $weight',
                    style: AppTypography.labelLg.copyWith(
                      color: colors.onSurface,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  if (detail != null)
                    Text(
                      detail,
                      style: AppTypography.bodySm.copyWith(
                        color: vs!.onTrack
                            ? colors.incomeText
                            : colors.onSurfaceVariant,
                      ),
                    ),
                  if (note != null && note.isNotEmpty)
                    Text(
                      note,
                      style: AppTypography.bodySm.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            if (onTap != null)
              Icon(
                Symbols.edit_rounded,
                size: 20,
                color: colors.onSurfaceVariant,
              ),
          ],
        ),
      ),
    );
    return Semantics(
      container: true,
      label: l10n.mealsWeightRowSpoken(day, weight, detail ?? ''),
      button: onTap != null,
      excludeSemantics: true,
      onTap: onTap,
      child: onTap == null ? content : InkWell(onTap: onTap, child: content),
    );
  }
}
