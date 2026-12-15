import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/nutrition/nutrition_totals.dart';
import 'package:our_money/domain/nutrition/week_table.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/grouped_list.dart';
import 'package:our_money/presentation/nutrition/nutrition_format.dart';
import 'package:our_money/presentation/nutrition/nutrition_providers.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Key of the Bảng 7 tuần card (`nutrition-week-table`).
const ValueKey<String> mealsWeekTableKey = ValueKey('meals-week-table');

/// Key of the "‹" button: the 7 weeks before.
const ValueKey<String> mealsWeeksPrevKey = ValueKey('meals-weeks-prev');

/// Key of the "›" button: the 7 weeks after.
const ValueKey<String> mealsWeeksNextKey = ValueKey('meals-weeks-next');

/// Key of the row "Cả kế hoạch".
const ValueKey<String> mealsWeeksTotalKey = ValueKey('meals-weeks-total');

/// Key of the week [number], a card on a compact window, a row of the table
/// on a wider one.
ValueKey<String> mealsWeekKey(int number) => ValueKey('meals-week-$number');

/// Width of one column of the wide table.
const double _columnWidth = 112;

/// Width of the column that can read "Vượt … – cần bù".
const double _remainingWidth = 184;

/// Width of the pinned first column of the wide table.
const double _firstColumnWidth = 132;

/// The Bảng 7 tuần card of the Cá nhân tab (FR-77, UX-DR521): seven weeks as
/// cards that fold on a compact window, or as a table with the first column
/// pinned and a horizontal scroll on a wider one, the row "Cả kế hoạch" last,
/// and ‹ › to move seven weeks.
class NutritionWeekTableCard extends ConsumerStatefulWidget {
  /// Creates the card for the profile [profileId].
  const new({super.key, required this.profileId});

  /// The profile shown.
  final String profileId;

  @override
  ConsumerState<NutritionWeekTableCard> createState() =>
      _NutritionWeekTableCardState();
}

class _NutritionWeekTableCardState
    extends ConsumerState<NutritionWeekTableCard> {
  int? _from;
  Set<int>? _open;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final profile = ref.watch(nutritionProfileProvider(widget.profileId));
    final today = ref.watch(appTodayProvider);
    final language = ref.watch(appLanguageProvider);
    final current = profile == null ? null : planWeekOf(profile, today);
    final from = _from ?? (((current?.number ?? 1) - 1) ~/ 7) * 7 + 1;
    final data = ref.watch(weekTableOfProvider(widget.profileId, from));
    final colors = context.appColors;
    final wide =
        WindowClass.fromWidth(MediaQuery.sizeOf(context).width) !=
        WindowClass.compact;
    final planWeeks = data?.planWeeks ?? 0;
    final canNext = from + weekTablePageSize <= planWeeks;
    final lastShown = from + weekTablePageSize - 1;
    return GroupedListSection(
      key: mealsWeekTableKey,
      title: l10n.mealsWeeksCardTitle,
      rows: [
        if (data == null)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.spaceMd),
            child: Text(
              l10n.mealsCardEmpty,
              style: AppTypography.bodyMd.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          )
        else ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.spaceXs),
            child: Row(
              children: [
                IconButton(
                  key: mealsWeeksPrevKey,
                  tooltip: l10n.mealsWeeksPrev,
                  onPressed: from > 1
                      ? () => setState(() {
                          _from = from - weekTablePageSize;
                          _open = null;
                        })
                      : null,
                  icon: const Icon(Symbols.chevron_left_rounded),
                ),
                Expanded(
                  child: Text(
                    '${l10n.mealsDeficitTableWeek} $from–$lastShown',
                    textAlign: TextAlign.center,
                    style: AppTypography.labelLg.copyWith(
                      color: colors.onSurface,
                    ),
                  ),
                ),
                IconButton(
                  key: mealsWeeksNextKey,
                  tooltip: l10n.mealsWeeksNext,
                  onPressed: canNext
                      ? () => setState(() {
                          _from = from + weekTablePageSize;
                          _open = null;
                        })
                      : null,
                  icon: const Icon(Symbols.chevron_right_rounded),
                ),
              ],
            ),
          ),
          if (wide)
            _WideTable(data: data, language: language)
          else ...[
            for (final row in data.rows)
              _WeekCard(
                row: row,
                language: language,
                open: (_open ?? {current?.number ?? from}).contains(row.number),
                onToggle: () => setState(() {
                  final open = {
                    ..._open ?? {current?.number ?? from},
                  };
                  if (!open.add(row.number)) open.remove(row.number);
                  _open = open;
                }),
              ),
            _TotalCard(total: data.total),
          ],
        ],
      ],
    );
  }
}

String _range(WeekRow row, AppLanguage language) =>
    '${formatDayMonth(row.start.month, row.start.day, language)}–'
    '${formatDayMonth(row.end.month, row.end.day, language)}';

String _weekTitle(AppLocalizations l10n, WeekRow row, AppLanguage language) =>
    l10n.mealsWeeksWeekTitle(
      row.number,
      formatDayMonth(row.start.month, row.start.day, language),
      formatDayMonth(row.end.month, row.end.day, language),
    );

/// "Còn dư X kcal" or "Vượt X kcal – cần bù" of a week.
String _remainingText(AppLocalizations l10n, WeekRow row, String locale) {
  final left = row.remainingKcal;
  return left >= 0
      ? l10n.mealsWeeksLeft(formatWhole(left, locale))
      : l10n.mealsWeeksOver(formatWhole(-left, locale));
}

String _totalText(
  AppLocalizations l10n,
  PlanDeficitTotal total,
  String locale,
) => total.enough
    ? l10n.mealsWeeksTotalEnough
    : l10n.mealsWeeksTotalMissing(formatWhole(total.missing, locale));

class _WeekCard extends StatelessWidget {
  const new({
    required this.row,
    required this.language,
    required this.open,
    required this.onToggle,
  });

  final WeekRow row;
  final AppLanguage language;
  final bool open;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final locale = Localizations.localeOf(context).toString();
    final over = row.remainingKcal < 0;
    String kcal(double value) => formatWhole(value, locale);
    String kg(double? value) =>
        value == null ? '–' : formatOneDecimal(value, locale);
    final fields = <(String, String)>[
      (l10n.mealsWeeksColPlan, kcal(row.planKcal)),
      (l10n.mealsWeeksColActual, kcal(row.actualKcal)),
      (l10n.mealsWeeksColTarget, kcal(row.weekTarget)),
      (l10n.mealsWeeksColOverDays, '${row.overDays}'),
      (l10n.mealsWeeksColDone, kcal(row.deficitDone)),
      (l10n.mealsWeeksColNeeded, kcal(row.deficitNeeded)),
      (l10n.mealsWeeksColLoss, kg(row.estimatedLossKg)),
      (l10n.mealsWeeksColCumDone, kcal(row.cumulativeDone)),
      (l10n.mealsWeeksColCumNeeded, kcal(row.cumulativeNeeded)),
      (l10n.mealsWeeksColPlanWeight, kg(row.planWeightEndKg)),
      (l10n.mealsWeeksColAvgWeight, kg(row.avgWeightKg)),
      (l10n.mealsWeeksColProtein, kcal(row.avgProteinG)),
    ];
    return Column(
      key: mealsWeekKey(row.number),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: open,
          excludeSemantics: true,
          label:
              '${_weekTitle(l10n, row, language)}, '
              '${_remainingText(l10n, row, locale)}',
          onTap: onToggle,
          child: InkWell(
            onTap: onToggle,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppSpacing.minTouchTarget,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.spaceMd,
                  vertical: AppSpacing.spaceSm,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _weekTitle(l10n, row, language),
                            style: AppTypography.labelLg.copyWith(
                              color: colors.onSurface,
                            ),
                          ),
                          Text(
                            _remainingText(l10n, row, locale),
                            style: AppTypography.bodySm.copyWith(
                              color: over
                                  ? colors.expenseText
                                  : colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      open
                          ? Symbols.expand_less_rounded
                          : Symbols.expand_more_rounded,
                      color: colors.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (open)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.spaceMd,
              0,
              AppSpacing.spaceMd,
              AppSpacing.spaceSm,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (label, value) in fields)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.space2xs,
                    ),
                    child: Text(
                      l10n.mealsWeeksField(label, value),
                      style: AppTypography.bodyMd.copyWith(
                        color: colors.onSurface,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _TotalCard extends StatelessWidget {
  const new({required this.total});

  final PlanDeficitTotal total;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final locale = Localizations.localeOf(context).toString();
    return Padding(
      key: mealsWeeksTotalKey,
      padding: const EdgeInsets.all(AppSpacing.spaceMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.mealsWeeksTotal,
            style: AppTypography.labelLg.copyWith(color: colors.onSurface),
          ),
          Text(
            _totalText(l10n, total, locale),
            style: AppTypography.bodyMd.copyWith(
              color: total.enough ? colors.incomeText : colors.expenseText,
            ),
          ),
        ],
      ),
    );
  }
}

/// One column of the wide table: its heading and how it reads a week.
typedef _Column = ({
  String label,
  String Function(WeekRow row) value,
  bool Function(WeekRow row) over,
  double width,
});

class _WideTable extends StatelessWidget {
  const new({required this.data, required this.language});

  final WeekTable data;
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final locale = Localizations.localeOf(context).toString();
    final scale = MediaQuery.textScalerOf(context).scale(10) / 10;
    final factor = scale > 1 ? scale : 1.0;
    final rowHeight = 48 * factor;
    final headHeight = 64 * factor;
    String kcal(double value) => formatWhole(value, locale);
    String kg(double? value) =>
        value == null ? '–' : formatOneDecimal(value, locale);
    bool never(WeekRow row) => false;
    final columns = <_Column>[
      (
        label: l10n.mealsWeeksColPlan,
        value: (row) => kcal(row.planKcal),
        over: never,
        width: _columnWidth,
      ),
      (
        label: l10n.mealsWeeksColActual,
        value: (row) => kcal(row.actualKcal),
        over: never,
        width: _columnWidth,
      ),
      (
        label: l10n.mealsWeeksColTarget,
        value: (row) => kcal(row.weekTarget),
        over: never,
        width: _columnWidth,
      ),
      (
        label: l10n.mealsWeeksColRemaining,
        value: (row) => row.remainingKcal >= 0
            ? kcal(row.remainingKcal)
            : l10n.mealsWeeksOver(kcal(-row.remainingKcal)),
        over: (row) => row.remainingKcal < 0,
        width: _remainingWidth,
      ),
      (
        label: l10n.mealsWeeksColOverDays,
        value: (row) => '${row.overDays}',
        over: (row) => row.overDays > 0,
        width: _columnWidth,
      ),
      (
        label: l10n.mealsWeeksColDone,
        value: (row) => kcal(row.deficitDone),
        over: never,
        width: _columnWidth,
      ),
      (
        label: l10n.mealsWeeksColNeeded,
        value: (row) => kcal(row.deficitNeeded),
        over: never,
        width: _columnWidth,
      ),
      (
        label: l10n.mealsWeeksColLoss,
        value: (row) => kg(row.estimatedLossKg),
        over: never,
        width: _columnWidth,
      ),
      (
        label: l10n.mealsWeeksColCumDone,
        value: (row) => kcal(row.cumulativeDone),
        over: never,
        width: _columnWidth,
      ),
      (
        label: l10n.mealsWeeksColCumNeeded,
        value: (row) => kcal(row.cumulativeNeeded),
        over: never,
        width: _columnWidth,
      ),
      (
        label: l10n.mealsWeeksColPlanWeight,
        value: (row) => kg(row.planWeightEndKg),
        over: never,
        width: _columnWidth,
      ),
      (
        label: l10n.mealsWeeksColAvgWeight,
        value: (row) => kg(row.avgWeightKg),
        over: never,
        width: _columnWidth,
      ),
      (
        label: l10n.mealsWeeksColProtein,
        value: (row) => kcal(row.avgProteinG),
        over: never,
        width: _columnWidth,
      ),
    ];
    final tableWidth = columns.fold<double>(0, (sum, c) => sum + c.width);
    final headStyle = AppTypography.labelMd.copyWith(
      color: colors.onSurfaceVariant,
    );
    final cellStyle = AppTypography.bodyMd.copyWith(
      color: colors.onSurface,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    Widget cell(
      String text,
      TextStyle style,
      double width,
      double height, {
      bool end = true,
    }) => SizedBox(
      width: width,
      height: height,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.spaceXs),
        child: Align(
          alignment: end
              ? AlignmentDirectional.centerEnd
              : AlignmentDirectional.centerStart,
          child: Text(text, style: style, textAlign: TextAlign.end),
        ),
      ),
    );
    final divider = Divider(height: 1, color: colors.outlineVariant);
    final totalText = _totalText(l10n, data.total, locale);
    final totalStyle = AppTypography.labelLg.copyWith(
      color: data.total.enough ? colors.incomeText : colors.expenseText,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.spaceSm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // The pinned column: the week and its days.
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              cell(
                l10n.mealsDeficitTableWeek,
                headStyle,
                _firstColumnWidth,
                headHeight,
                end: false,
              ),
              divider,
              for (final row in data.rows)
                KeyedSubtree(
                  key: mealsWeekKey(row.number),
                  child: cell(
                    '${row.number} · ${_range(row, language)}',
                    cellStyle,
                    _firstColumnWidth,
                    rowHeight,
                    end: false,
                  ),
                ),
              divider,
              KeyedSubtree(
                key: mealsWeeksTotalKey,
                child: cell(
                  l10n.mealsWeeksTotal,
                  AppTypography.labelLg.copyWith(color: colors.onSurface),
                  _firstColumnWidth,
                  rowHeight,
                  end: false,
                ),
              ),
            ],
          ),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      for (final column in columns)
                        cell(column.label, headStyle, column.width, headHeight),
                    ],
                  ),
                  SizedBox(width: tableWidth, child: divider),
                  for (final row in data.rows)
                    Row(
                      children: [
                        for (final column in columns)
                          cell(
                            column.value(row),
                            column.over(row)
                                ? cellStyle.copyWith(color: colors.expenseText)
                                : cellStyle,
                            column.width,
                            rowHeight,
                          ),
                      ],
                    ),
                  SizedBox(width: tableWidth, child: divider),
                  cell(
                    totalText,
                    totalStyle,
                    _columnWidth * 3,
                    rowHeight,
                    end: false,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
