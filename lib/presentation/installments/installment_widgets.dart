import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/accounts/credit_card.dart';
import 'package:our_money/domain/installments/installment_plan.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/installments/installment_actions.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// "đã trả 1/6 · Còn lại 10.000.000 ₫ trên 12.000.000 ₫" for [progress]
/// (Story 7.3), computed from the plan and never stored.
String installmentProgressText(
  AppLocalizations l10n,
  AppLanguage language,
  InstallmentProgress progress,
) => l10n.installmentProgress(
  progress.paid,
  progress.n,
  formatMoney(progress.remaining, language),
  formatMoney(progress.total, language),
);

/// The "Trả góp" block of the transaction details (S12) and one row of the
/// running installments of a card (S27): the progress line, the amount of
/// one period and, once every part has closed, "Đã trả hết".
class InstallmentBlock extends StatelessWidget {
  /// Creates the block for [entry].
  const new({
    super.key,
    required this.entry,
    required this.language,
    this.showTitle = true,
    this.canChange = false,
  });

  /// The plan and its progress.
  final CardInstallment entry;

  /// The language amounts are written in.
  final AppLanguage language;

  /// Whether the "Trả góp" title shows (S12); S27 shows its own heading and
  /// names the purchase instead.
  final bool showTitle;

  /// Whether the "Sửa" and "Tất toán sớm" buttons show (Story 7.4): the
  /// reader may record transactions.
  final bool canChange;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final progress = entry.progress;
    final lines = [
      installmentProgressText(l10n, language, progress),
      l10n.installmentPart(formatMoney(entry.plan.partAmount, language)),
      if (progress.isDone) l10n.installmentDone,
      if (!progress.isDone && entry.plan.settleCycle != null)
        l10n.installmentSettled,
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.md)),
        boxShadow: context.appElevation.level1,
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.spaceMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (showTitle) ...[
              Semantics(
                header: true,
                child: Text(
                  l10n.installmentBlockTitle,
                  style: AppTypography.labelLg.copyWith(
                    color: colors.onSurface,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.spaceXs),
            ],
            for (final (index, line) in lines.indexed)
              Text(
                line,
                key: ValueKey(
                  index == 0
                      ? 'installment-progress'
                      : 'installment-line-$index',
                ),
                style: AppTypography.bodyMd.copyWith(color: colors.onSurface),
              ),
            if (canChange)
              InstallmentActions(
                key: ValueKey('installment-actions-${entry.plan.id}'),
                entry: entry,
              ),
          ],
        ),
      ),
    );
  }
}
