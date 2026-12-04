import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/reports/report_breakdowns.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/money_speech.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/reports/category_breakdown_list.dart'
    show categoryRowMinHeight;
import 'package:our_money/presentation/reports/category_chart.dart'
    show reportsTextStacked;
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The narrowest row of a fund that puts its four cells on one line;
/// narrower, they go two by two.
const double fundRowOneLineWidth = 560;

/// "Chi tiết theo Quỹ" of the reports (Story 4.7, UX-DR212): under its
/// [heading], a row per fund of [funds] (keyed `reports-fund-<id>`): its
/// name ([nameOf]), then four cells, each a label over its amount: Thu
/// (signed, as an income), Chi (signed, as an expense), Nạp vào and Rút ra
/// (unsigned, neutral), keyed `reports-fund-<id>-<cell>` where the cell
/// is `income`, `expense`, `deposit` or `withdrawal`. The cells are on
/// one line from [fundRowOneLineWidth] on, two by two below it, and one
/// per line when text is scaled past `periodRowStackedTextScale`. Each
/// row is one item for screen readers ("Quỹ nhà: Thu 0 đồng, Chi 200.000
/// đồng, Nạp vào 1.000.000 đồng, Rút ra 300.000 đồng") and not a button.
/// No funds: "Không có Giao dịch của Quỹ trong khoảng này"
/// (`reports-fund-empty`).
class FundFlowList extends StatelessWidget {
  /// Creates the list of [funds].
  const new({
    super.key,
    required this.funds,
    required this.currency,
    required this.language,
    required this.nameOf,
    required this.heading,
  });

  /// The rows shown, in the order of the funds.
  final List<FundFlow> funds;

  /// The ISO 4217 code of the household's main currency.
  final String currency;

  /// The language of the numbers.
  final AppLanguage language;

  /// The name of a fund, by its ID.
  final String Function(String id) nameOf;

  /// The heading above the rows ("Chi tiết theo Quỹ").
  final String heading;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final stacked = reportsTextStacked(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          container: true,
          header: true,
          child: Text(
            heading,
            style: AppTypography.headlineSm.copyWith(color: colors.onSurface),
          ),
        ),
        const SizedBox(height: AppSpacing.spaceSm),
        if (funds.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.spaceSm),
            child: Text(
              l10n.reportsFundEmpty,
              key: const ValueKey('reports-fund-empty'),
              style: AppTypography.bodyMd.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          )
        else
          DecoratedBox(
            decoration: BoxDecoration(
              color: colors.surfaceContainerLowest,
              borderRadius: const BorderRadius.all(
                Radius.circular(AppRadius.md),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.spaceSm,
                vertical: AppSpacing.spaceXs,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (index, fund) in funds.indexed) ...[
                    if (index > 0)
                      Divider(height: 1, color: colors.outlineVariant),
                    _FundRow(
                      key: ValueKey('reports-fund-${fund.accountId}'),
                      fund: fund,
                      name: nameOf(fund.accountId),
                      currency: currency,
                      language: language,
                      stacked: stacked,
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// One cell of a fund row: its label and its amount, how it is shown and
/// how it is read.
typedef _Cell = ({
  String id,
  String label,
  String text,
  Color color,
  String spoken,
});

class _FundRow extends StatelessWidget {
  const new({
    super.key,
    required this.fund,
    required this.name,
    required this.currency,
    required this.language,
    required this.stacked,
  });

  final FundFlow fund;
  final String name;
  final String currency;
  final AppLanguage language;
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    _Cell signed(String id, String label, int minor, AmountTone tone) {
      final money = Money(minor, currency);
      return (
        id: id,
        label: label,
        text: formatSignedMoney(money, tone, language),
        color: moneyColor(colors, money, tone, neutral: colors.onSurface),
        // "Thu 0 đồng", "Chi 200.000 đồng", "Hoàn tiền 50.000 đồng".
        spoken: amountSpokenLabel(l10n, language, money, tone),
      );
    }

    _Cell plain(String id, String label, int minor) {
      final money = Money(minor, currency);
      return (
        id: id,
        label: label,
        text: formatMoney(money, language),
        color: colors.onSurface,
        spoken: l10n.reportsFundCellSpoken(
          label,
          spokenMoney(l10n, language, money),
        ),
      );
    }

    final cells = [
      signed('income', l10n.homePeriodIncome, fund.income, AmountTone.income),
      signed(
        'expense',
        l10n.homePeriodExpense,
        fund.expense,
        AmountTone.expense,
      ),
      plain('deposit', l10n.reportsFundDeposit, fund.deposit),
      plain('withdrawal', l10n.reportsFundWithdrawal, fund.withdrawal),
    ];
    Widget cell(_Cell cell) => Column(
      key: ValueKey('reports-fund-${fund.accountId}-${cell.id}'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          cell.label,
          style: AppTypography.labelMd.copyWith(color: colors.onSurfaceVariant),
        ),
        Text(
          cell.text,
          style: AppTypography.labelLg.copyWith(
            color: cell.color,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
    Widget line(List<_Cell> items) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (index, item) in items.indexed) ...[
          if (index > 0) const SizedBox(width: AppSpacing.spaceSm),
          Expanded(child: cell(item)),
        ],
      ],
    );
    const gap = SizedBox(height: AppSpacing.spaceXs);
    final grid = stacked
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, item) in cells.indexed) ...[
                if (index > 0) gap,
                cell(item),
              ],
            ],
          )
        : LayoutBuilder(
            builder: (context, constraints) =>
                constraints.maxWidth >= fundRowOneLineWidth
                ? line(cells)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      line(cells.sublist(0, 2)),
                      gap,
                      line(cells.sublist(2)),
                    ],
                  ),
          );
    return Semantics(
      container: true,
      label: l10n.reportsFundRowSpoken(
        name,
        cells[0].spoken,
        cells[1].spoken,
        cells[2].spoken,
        cells[3].spoken,
      ),
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: categoryRowMinHeight),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.spaceSm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                name,
                style: AppTypography.labelLg.copyWith(color: colors.onSurface),
              ),
              const SizedBox(height: AppSpacing.spaceXs),
              grid,
            ],
          ),
        ),
      ),
    );
  }
}
