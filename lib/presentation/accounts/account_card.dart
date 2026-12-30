import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_layout.dart';
import 'package:our_money/domain/money/currency_code.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/account_type_labels.dart';
import 'package:our_money/presentation/accounts/private_fund_badge.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/gold/gold_account_row.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';

/// Minimum height of an [AccountCard] (DESIGN `account-card` `minHeight`).
const double accountCardMinHeight = 64;

/// Size of the icon circle of an [AccountCard] (DESIGN `iconSize`).
const double accountCardIconSize = 40;

/// The largest share of its row an amount takes; a longer one (large text)
/// wraps inside it, so the row never overflows.
const double amountMaxShare = 0.5;

/// [amount] (a [MoneyText]) at the end of a row: at most [amountMaxShare]
/// of [rowWidth], aligned to the end and wrapping inside that width.
Widget boundedAmount(double rowWidth, Widget amount) => ConstrainedBox(
  constraints: BoxConstraints(maxWidth: rowWidth * amountMaxShare),
  child: amount,
);

/// DESIGN `account-card`: one row of a grouped list (the card around it comes
/// from `GroupedListSection`): the tonal type icon, the name (`label-lg`), the
/// type line (`body-sm`) with the "Không tính vào tổng" tag when the account is
/// left out of the totals, and the balance at the end (`currency-body`; a
/// negative one has `−` and `expense-text`).
///
/// A debit card has no balance of its own: its type line is "Thẻ ghi nợ ·
/// Trừ vào `linked account`" and it shows no amount.
///
/// A private fund (Story 6.1) has the [PrivateFundBadge] in place of its
/// type line, and screen readers hear "`tên Quỹ`, Tài khoản riêng, chỉ bạn
/// thấy" for its name and badge.
///
/// An account that counts gold (Story 16.2) is shown as a [GoldAccountRow]:
/// the gold type, the quantity with its unit and the value in money.
///
/// Tappable only with [onTap]; [action] (such as "Bỏ ẩn") sits under the
/// content, outside the tap area.
class AccountCard extends StatelessWidget {
  /// Creates the card of [entry].
  const new({
    super.key,
    required this.entry,
    required this.language,
    this.onTap,
    this.action,
    this.typeLine,
    this.semanticsLabel,
    this.balanceBuilder,
  });

  /// The account and its balance.
  final AccountEntry entry;

  /// The language of the amount.
  final AppLanguage language;

  /// What a tap does, or `null` when the card does nothing.
  final VoidCallback? onTap;

  /// A button under the content, or `null`.
  final Widget? action;

  /// The line under the name instead of the account type, or `null`.
  final String? typeLine;

  /// What screen readers read for the whole row, or `null` for the texts
  /// shown.
  final String? semanticsLabel;

  /// Builds what shows at the end of the row, given the width of the row,
  /// instead of the balance; `null` for the balance.
  final Widget Function(BuildContext context, double rowWidth)? balanceBuilder;

  @override
  Widget build(BuildContext context) {
    if (balanceBuilder == null && isGoldCode(entry.account.currency)) {
      return GoldAccountRow(
        entry: entry,
        language: language,
        onTap: this.onTap,
        action: this.action,
      );
    }
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final account = entry.account;
    final isCard = account.type == AccountType.debitCard;
    final linkedName = entry.linked?.name;
    final typeText =
        typeLine ??
        (isCard && linkedName != null
            ? l10n.accountDebitCardLine(linkedName)
            : accountTypeLabel(l10n, account.type));
    final balance = entry.balance;
    final private = showsPrivateFundBadge(account);
    final nameAndType = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          account.name,
          style: AppTypography.labelLg.copyWith(color: colors.onSurface),
        ),
        const SizedBox(height: AppSpacing.space2xs),
        Wrap(
          spacing: AppSpacing.spaceSm,
          runSpacing: AppSpacing.spaceXs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (private) const PrivateFundBadge(),
            if (!private ||
                typeLine != null ||
                account.type != AccountType.fund)
              Text(
                typeText,
                style: AppTypography.bodySm.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            if (!account.includeInTotal && !isCard)
              AccountTag(l10n.accountTagNotInTotal),
          ],
        ),
      ],
    );
    final content = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: accountCardMinHeight),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.spaceMd,
          vertical: AppSpacing.spaceSmMd,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) => Row(
            children: [
              ExcludeSemantics(
                child: Container(
                  width: accountCardIconSize,
                  height: accountCardIconSize,
                  decoration: BoxDecoration(
                    color: dark
                        ? colors.primaryContainer
                        : Color.alphaBlend(
                            colors.primary.withValues(
                              alpha: ButtonTonalTokens.backgroundOpacity,
                            ),
                            colors.surfaceContainerLowest,
                          ),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    accountTypeIcon(account.type),
                    color: dark ? colors.onPrimaryContainer : colors.primary,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.spaceSmMd),
              Expanded(
                child: private
                    ? Semantics(
                        label: [
                          privateFundOwnerLabel(l10n, account),
                          if (!account.includeInTotal)
                            l10n.accountTagNotInTotal,
                        ].join(', '),
                        excludeSemantics: true,
                        child: nameAndType,
                      )
                    : nameAndType,
              ),
              if (!isCard) ...[
                const SizedBox(width: AppSpacing.spaceSm),
                if (balanceBuilder case final build?)
                  build(context, constraints.maxWidth)
                else
                  boundedAmount(
                    constraints.maxWidth,
                    MoneyText(
                      balance,
                      language: language,
                      textAlign: TextAlign.end,
                      style: AppTypography.currencyBody,
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
    final onTap = this.onTap;
    final tappable = onTap == null
        ? content
        : FocusRing(
            borderRadius: BorderRadius.zero,
            child: InkWell(onTap: onTap, child: content),
          );
    final action = this.action;
    return Material(
      type: MaterialType.transparency,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (semanticsLabel == null)
            MergeSemantics(
              child: Semantics(button: onTap != null, child: tappable),
            )
          else
            Semantics(
              button: onTap != null,
              label: semanticsLabel,
              excludeSemantics: true,
              onTap: onTap,
              child: tappable,
            ),
          if (action != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(
                start: AppSpacing.spaceSm,
                end: AppSpacing.spaceSm,
                bottom: AppSpacing.spaceXs,
              ),
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: action,
              ),
            ),
        ],
      ),
    );
  }
}

/// DESIGN `row-tag`: a short label on `surface-container-high`, such as
/// "Không tính vào tổng".
class AccountTag extends StatelessWidget {
  /// Creates the tag [text].
  const new(this.text, {super.key});

  /// The label.
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerHigh,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.sm)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.spaceXs,
          vertical: AppSpacing.space2xs,
        ),
        child: Text(
          text,
          style: AppTypography.labelSm.copyWith(color: colors.onSurfaceVariant),
        ),
      ),
    );
  }
}
