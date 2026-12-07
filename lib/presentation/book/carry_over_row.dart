import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/money_speech.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Key of the [CarryOverRow].
const ValueKey<String> carryOverRowKey = ValueKey('carry-over-row');

/// The `carry-over-row` at the start of a period in "Ngày", "Lịch" and
/// "Tổng kết" (UX-DR206, FR-54): "Chuyển từ Kỳ trước" and what the earlier
/// periods carry, [minor] in [currency] (already holding what they carried
/// themselves). It is not a transaction: no tap, no focus, no edit; screen
/// readers read it as one item.
class CarryOverRow extends StatelessWidget {
  /// Creates the row for [minor] of [currency] in [language].
  const new({
    super.key = carryOverRowKey,
    required this.minor,
    required this.currency,
    required this.language,
  });

  /// What is carried, in minor units of [currency]; negative when the
  /// earlier periods ended short.
  final int minor;

  /// The ISO 4217 code of the household's main currency.
  final String currency;

  /// The language of the numbers.
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final money = Money(minor, currency);
    return MergeSemantics(
      child: Semantics(
        label:
            '${l10n.bookCarryOverLabel}, '
            '${spokenMoney(l10n, language, money)}',
        excludeSemantics: true,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surfaceContainerLow,
            borderRadius: const BorderRadius.all(
              Radius.circular(AppRadius.base),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.spaceSm,
              vertical: AppSpacing.spaceSm,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.bookCarryOverLabel,
                    style: AppTypography.labelMd.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.spaceSm),
                MoneyText(
                  money,
                  language: language,
                  style: AppTypography.labelLg,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
