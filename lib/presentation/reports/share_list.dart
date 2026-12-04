import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/reports/category_breakdown.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/money_speech.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/reports/category_breakdown_list.dart'
    show categoryRowMinHeight;
import 'package:our_money/presentation/reports/category_chart.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/motion.dart';

/// "Chi tiết theo Tài khoản tiền" / "Chi tiết theo Người tạo" of the
/// reports (Story 4.7, FR-24): under its [heading], a row per row of
/// [breakdown], largest first: its colour marker ([ChartSlotMarker]), its
/// name ([nameOf]), its amount signed and coloured as an income or an
/// expense, and its share ("99%", only above 0). Each row is at least
/// [categoryRowMinHeight] tall, keyed `<keyPrefix>-<id>`, one item for
/// screen readers ("Ví, Chi 392.000 đồng, 99%"), and not a button.
///
/// [ShareListState.reveal] scrolls to a row (a part of the chart tapped).
/// Above `periodRowStackedTextScale` the name and the amount stack; text
/// wraps, nothing shrinks or is cut. A breakdown without rows says
/// [emptyText].
class ShareList extends StatefulWidget {
  /// Creates the list of [breakdown].
  const new({
    super.key,
    required this.breakdown,
    required this.keyPrefix,
    required this.currency,
    required this.language,
    required this.nameOf,
    required this.heading,
    required this.emptyText,
  });

  /// The rows shown.
  final ChartBreakdown breakdown;

  /// The start of the key of each row: `reports-account`, `reports-creator`.
  final String keyPrefix;

  /// The ISO 4217 code of the household's main currency.
  final String currency;

  /// The language of the numbers.
  final AppLanguage language;

  /// The name of a row, by its ID.
  final String Function(String id) nameOf;

  /// The heading above the rows ("Chi tiết theo Tài khoản tiền").
  final String heading;

  /// What a breakdown without rows says.
  final String emptyText;

  @override
  State<ShareList> createState() => ShareListState();
}

/// The state of a [ShareList]: where its rows are.
class ShareListState extends State<ShareList> {
  final Map<String, GlobalKey> _rowKeys = {};

  /// Scrolls to the row of [id].
  void reveal(String id) {
    final target = _rowKeys[id]?.currentContext;
    if (target == null || !target.mounted) return;
    final reduce = reduceMotionOf(context);
    Scrollable.ensureVisible(
      target,
      alignment: 0.2,
      duration: reduce ? Duration.zero : const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final breakdown = widget.breakdown;
    final stacked = reportsTextStacked(context);
    final ids = {for (final row in breakdown.rows) row.id};
    _rowKeys.removeWhere((id, _) => !ids.contains(id));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          container: true,
          header: true,
          child: Text(
            widget.heading,
            style: AppTypography.headlineSm.copyWith(color: colors.onSurface),
          ),
        ),
        const SizedBox(height: AppSpacing.spaceSm),
        if (breakdown.rows.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.spaceSm),
            child: Text(
              widget.emptyText,
              key: const ValueKey('reports-kind-empty'),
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
                  for (final (index, row) in breakdown.rows.indexed) ...[
                    if (index > 0)
                      Divider(height: 1, color: colors.outlineVariant),
                    KeyedSubtree(
                      key: _rowKeys.putIfAbsent(row.id, GlobalKey.new),
                      child: _ShareRow(
                        key: ValueKey('${widget.keyPrefix}-${row.id}'),
                        row: row,
                        tone: categoryAmountTone(breakdown.kind),
                        currency: widget.currency,
                        language: widget.language,
                        name: widget.nameOf(row.id),
                        stacked: stacked,
                      ),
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

/// A row of the list: marker · name · amount · share.
class _ShareRow extends StatelessWidget {
  const new({
    super.key,
    required this.row,
    required this.tone,
    required this.currency,
    required this.language,
    required this.name,
    required this.stacked,
  });

  final ChartShare row;
  final AmountTone tone;
  final String currency;
  final AppLanguage language;
  final String name;
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final money = Money(row.amount, currency);
    final percent = row.percent;
    final nameText = Text(
      name,
      style: AppTypography.labelLg.copyWith(color: colors.onSurface),
    );
    final figures = Column(
      crossAxisAlignment: stacked
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.end,
      children: [
        Text(
          formatSignedMoney(money, tone, language),
          textAlign: stacked ? TextAlign.start : TextAlign.end,
          style: AppTypography.labelLg.copyWith(
            color: moneyColor(colors, money, tone, neutral: colors.onSurface),
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        if (percent != null)
          Text(
            l10n.reportsPercent(percent),
            style: AppTypography.bodySm.copyWith(
              color: colors.onSurfaceVariant,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
      ],
    );
    // "Ví, Chi 392.000 đồng, 99%".
    var spoken = l10n.reportsRowSpoken(
      name,
      amountSpokenLabel(l10n, language, money, tone),
    );
    if (percent != null) {
      spoken = l10n.reportsSpokenMore(spoken, l10n.reportsPercent(percent));
    }
    return Semantics(
      container: true,
      label: spoken,
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: categoryRowMinHeight),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.spaceSm),
          child: Row(
            children: [
              ChartSlotMarker(slot: row.slot),
              const SizedBox(width: AppSpacing.spaceSmMd),
              Expanded(
                child: stacked
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [nameText, figures],
                      )
                    : Row(
                        children: [
                          Expanded(child: nameText),
                          const SizedBox(width: AppSpacing.spaceSm),
                          figures,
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
