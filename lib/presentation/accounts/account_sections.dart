import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/accounts/account_layout.dart';
import 'package:our_money/domain/accounts/collapsed_groups_repository.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/account_card.dart';
import 'package:our_money/presentation/accounts/account_group_header.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The title of [section]: the group name, "Chưa xếp nhóm" or "Đã ẩn (N)".
String accountSectionTitle(AppLocalizations l10n, AccountSection section) =>
    switch (section.kind) {
      AccountSectionKind.group => section.group!.name,
      AccountSectionKind.ungrouped => l10n.accountSectionUngrouped,
      AccountSectionKind.hidden => l10n.accountSectionHidden(
        section.entries.length,
      ),
    };

/// How many account cards sit side by side: 1, 2 or 3 on compact, medium
/// and expanded windows (DESIGN Layout).
int accountColumnsOf(BuildContext context) => switch (windowClassOf(context)) {
  WindowClass.compact => 1,
  WindowClass.medium => 2,
  WindowClass.expanded => 3,
};

/// [cards] in rows of [columns] cards, or of [accountColumnsOf] cards (1, 2
/// or 3 columns) without it.
class AccountCardGrid extends StatelessWidget {
  /// Creates the grid of [cards].
  const new({super.key, required this.cards, this.columns});

  /// The cards, in order.
  final List<Widget> cards;

  /// How many cards sit side by side, or `null` for [accountColumnsOf].
  final int? columns;

  @override
  Widget build(BuildContext context) {
    final columns = this.columns ?? accountColumnsOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var start = 0; start < cards.length; start += columns) ...[
          if (start > 0) const SizedBox(height: AppSpacing.spaceSm),
          if (columns == 1)
            cards[start]
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = start; i < start + columns; i++) ...[
                  if (i > start) const SizedBox(width: AppSpacing.gutterSm),
                  Expanded(
                    child: i < cards.length
                        ? cards[i]
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
        ],
      ],
    );
  }
}

/// The "Tổng" line over the account sections: every account that counts in
/// the total, hidden ones included.
class AccountTotalLine extends StatelessWidget {
  /// Creates the line of [total].
  const new({super.key, required this.total, required this.language});

  /// The total.
  final Money total;

  /// The language of the amount.
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.spaceXs,
          vertical: AppSpacing.spaceSm,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) => Row(
            children: [
              Expanded(
                child: Text(
                  l10n.moneyAccountsTotal,
                  style: AppTypography.labelLg.copyWith(
                    color: colors.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.spaceSm),
              boundedAmount(
                constraints.maxWidth,
                MoneyText(
                  total,
                  language: language,
                  textAlign: TextAlign.end,
                  style: AppTypography.currencyBody,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The account sections of an [AccountLayout] (S24, Home's "Số dư"): the
/// "Tổng" line, then each section as an [AccountGroupHeader] over its
/// [AccountCard]s, in 1, 2 or 3 columns. Each section collapses on its own,
/// for the signed-in user on this device ([collapsedGroupsProvider]).
///
/// Empty groups show only with [showEmptyGroups] (the owner on S24); the
/// hidden section only with [showHidden].
class AccountSections extends ConsumerWidget {
  /// Creates the sections of [layout].
  const new({
    super.key,
    required this.layout,
    required this.language,
    this.showEmptyGroups = false,
    this.showHidden = false,
    this.onTapAccount,
    this.sectionTrailing,
    this.hiddenAction,
  });

  /// The accounts, grouped.
  final AccountLayout layout;

  /// The language of the amounts.
  final AppLanguage language;

  /// Whether a group with no account shows.
  final bool showEmptyGroups;

  /// Whether the hidden section shows.
  final bool showHidden;

  /// What a tap on a card does, or `null` when cards do nothing.
  final void Function(AccountEntry entry)? onTapAccount;

  /// A widget after a section header (the owner's menu), or `null`.
  final Widget? Function(AccountSection section)? sectionTrailing;

  /// A button on each card of the hidden section ("Bỏ ẩn"), or `null`.
  final Widget? Function(AccountEntry entry)? hiddenAction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final toggled = ref.watch(collapsedGroupsProvider);
    final hidden = layout.hidden;
    final sections = [
      for (final section in layout.sections)
        if (showEmptyGroups || !section.isEmpty) section,
      if (showHidden && hidden != null) hidden,
    ];

    Widget cards(AccountSection section) {
      final isHidden = section.kind == AccountSectionKind.hidden;
      final onTap = onTapAccount;
      final built = [
        for (final entry in section.entries)
          AccountCard(
            key: ValueKey('account-card-${entry.account.id}'),
            entry: entry,
            language: language,
            onTap: onTap == null ? null : () => onTap(entry),
            action: isHidden ? hiddenAction?.call(entry) : null,
          ),
      ];
      if (built.isEmpty) {
        return Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.spaceXs,
            vertical: AppSpacing.spaceSm,
          ),
          child: Text(
            l10n.accountSectionEmpty,
            style: AppTypography.bodySm.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        );
      }
      return AccountCardGrid(cards: built);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AccountTotalLine(total: layout.total, language: language),
        for (final section in sections) ...[
          const SizedBox(height: AppSpacing.spaceSm),
          AccountGroupHeader(
            key: ValueKey('account-group-header-${section.key}'),
            title: accountSectionTitle(l10n, section),
            total: section.total,
            language: language,
            collapsed: isSectionCollapsed(section.key, toggled),
            onToggle: () =>
                ref.read(collapsedGroupsProvider.notifier).toggle(section.key),
            trailing: sectionTrailing?.call(section),
          ),
          if (!isSectionCollapsed(section.key, toggled)) cards(section),
        ],
      ],
    );
  }
}
