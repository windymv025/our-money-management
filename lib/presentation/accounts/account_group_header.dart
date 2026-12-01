import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/account_card.dart'
    show boundedAmount;
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';

/// Minimum height of an [AccountGroupHeader] (DESIGN `minHeight`).
const double accountGroupHeaderMinHeight = 48;

/// DESIGN `account-group-header`: the section [title] (`label-lg`,
/// `on-surface-variant`), its [total] (`label-lg`; a negative total has `−`
/// and `expense-text`; none when `null`, as for the hidden categories of
/// S30) and a chevron. The whole row is the button that collapses or opens
/// the section; screen readers read it as a heading
/// with "đã mở" / "đã thu gọn". [trailing] (the owner's menu) sits after
/// it, outside the button.
class AccountGroupHeader extends StatelessWidget {
  /// Creates the header.
  const new({
    super.key,
    required this.title,
    required this.language,
    required this.collapsed,
    required this.onToggle,
    this.total,
    this.trailing,
  });

  /// The section name.
  final String title;

  /// The section total, or `null` for a section without one.
  final Money? total;

  /// The language of the total.
  final AppLanguage language;

  /// Whether the section's accounts are hidden.
  final bool collapsed;

  /// Collapses or opens the section.
  final VoidCallback onToggle;

  /// A widget after the row, or `null`.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final style = AppTypography.labelLg;
    final total = this.total;
    Widget row(double width) => ConstrainedBox(
      constraints: const BoxConstraints(minHeight: accountGroupHeaderMinHeight),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.spaceXs,
          vertical: AppSpacing.spaceXs,
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: style.copyWith(color: colors.onSurfaceVariant),
              ),
            ),
            if (total != null) ...[
              const SizedBox(width: AppSpacing.spaceSm),
              boundedAmount(
                width,
                Text(
                  formatMoney(total, language),
                  textAlign: TextAlign.end,
                  style: style.copyWith(
                    color: total.minor < 0
                        ? colors.expenseText
                        : colors.onSurface,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
            const SizedBox(width: AppSpacing.spaceXs),
            RotatedBox(
              quarterTurns: collapsed ? 3 : 0,
              child: Icon(Icons.expand_more, color: colors.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
    final button = Semantics(
      header: true,
      button: true,
      value: collapsed
          ? l10n.accountSectionCollapsed
          : l10n.accountSectionExpanded,
      child: Material(
        type: MaterialType.transparency,
        child: FocusRing(
          borderRadius: const BorderRadius.all(Radius.circular(AppRadius.base)),
          child: InkWell(
            onTap: onToggle,
            borderRadius: const BorderRadius.all(
              Radius.circular(AppRadius.base),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) => row(constraints.maxWidth),
            ),
          ),
        ),
      ),
    );
    final trailing = this.trailing;
    return Row(
      children: [
        Expanded(child: MergeSemantics(child: button)),
        ?trailing,
      ],
    );
  }
}
