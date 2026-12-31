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
import 'package:our_money/presentation/accounts/account_type_labels.dart';
import 'package:our_money/presentation/common/grouped_list.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The title of [section]: the group name, "Chưa xếp nhóm", the name of the
/// default group of its type, or "Đã ẩn (N)".
String accountSectionTitle(AppLocalizations l10n, AccountSection section) =>
    switch (section.kind) {
      AccountSectionKind.group => section.group!.name,
      AccountSectionKind.ungrouped => l10n.accountSectionUngrouped,
      AccountSectionKind.type => defaultGroupName(l10n, section.type!),
      AccountSectionKind.hidden => l10n.accountSectionHidden(
        section.entries.length,
      ),
    };

/// Where the hairline between two account rows starts: under the name, past
/// the icon.
const double accountRowDividerInset =
    GroupedListTokens.textInset + accountCardIconSize + AppSpacing.spaceSmMd;

/// One group of accounts as a grouped list: the [header] (title, total,
/// chevron) outside the card, then the card with a row per [cards] entry, or
/// [emptyText] when there is none, unless the group is [collapsed].
class AccountGroupList extends StatelessWidget {
  /// Creates the group.
  const new({
    super.key,
    required this.header,
    required this.cards,
    required this.collapsed,
    this.emptyText,
  });

  /// The group title row.
  final Widget header;

  /// The [AccountCard] rows.
  final List<Widget> cards;

  /// Whether only the header shows.
  final bool collapsed;

  /// The line shown in the card when [cards] is empty, or `null` for none.
  final String? emptyText;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        if (!collapsed && (cards.isNotEmpty || emptyText != null))
          GroupedListSection(
            dividerInsetStart: accountRowDividerInset,
            rows: [
              if (cards.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.spaceMd,
                    vertical: AppSpacing.spaceSmMd,
                  ),
                  child: Text(
                    emptyText!,
                    style: AppTypography.bodySm.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                )
              else
                ...cards,
            ],
          ),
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
/// [AccountCard] rows in a grouped list. Each section collapses on its own,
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
    final toggled = ref.watch(collapsedGroupsProvider);
    final hidden = layout.hidden;
    final sections = [
      for (final section in layout.sections)
        if (showEmptyGroups || !section.isEmpty) section,
      if (showHidden && hidden != null) hidden,
    ];

    List<Widget> cards(AccountSection section) {
      final isHidden = section.kind == AccountSectionKind.hidden;
      final onTap = onTapAccount;
      return [
        for (final entry in section.entries)
          AccountCard(
            key: ValueKey('account-card-${entry.account.id}'),
            entry: entry,
            language: language,
            onTap: onTap == null ? null : () => onTap(entry),
            action: isHidden ? hiddenAction?.call(entry) : null,
          ),
      ];
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AccountTotalLine(total: layout.total, language: language),
        for (final section in sections) ...[
          const SizedBox(height: AppSpacing.spaceSm),
          AccountGroupList(
            header: AccountGroupHeader(
              key: ValueKey('account-group-header-${section.key}'),
              title: accountSectionTitle(l10n, section),
              total: section.total,
              language: language,
              collapsed: isSectionCollapsed(section.key, toggled),
              onToggle: () => ref
                  .read(collapsedGroupsProvider.notifier)
                  .toggle(section.key),
              trailing: sectionTrailing?.call(section),
            ),
            cards: cards(section),
            collapsed: isSectionCollapsed(section.key, toggled),
            emptyText: l10n.accountSectionEmpty,
          ),
        ],
      ],
    );
  }
}
