import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/accounts/account_layout.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/account_card.dart';
import 'package:our_money/presentation/accounts/account_group_header.dart';
import 'package:our_money/presentation/accounts/account_sections.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The key of a group on Home in the collapsed-state store, apart from S24's
/// (Story 4.15): on one column the group is collapsed by default, so the key
/// is stored when it is open.
String homeSectionKey(String sectionKey) => 'home:$sectionKey';

/// The key of a group on Home's two columns, where the groups are open by
/// default, so the key is stored when it is collapsed.
String homeWideSectionKey(String sectionKey) => 'home-wide:$sectionKey';

/// Home's "Số dư" (Story 4.15): one [AccountGroupHeader] per group with its
/// total, collapsed by default (open by default on [wide], Home's right
/// column), the [AccountCard]s of a group below its header when it is open,
/// then the "Tổng" line and the link "Xem Tài khoản tiền". The hidden
/// section never shows, and a group without accounts neither. A tap on a
/// card calls [onTapAccount]. The collapsed state is kept for the signed-in
/// user, apart from S24's ([collapsedGroupsProvider]).
class HomeBalances extends ConsumerWidget {
  /// Creates the balances of [layout].
  const new({
    super.key,
    required this.layout,
    required this.language,
    this.wide = false,
    this.onTapAccount,
  });

  /// The accounts, grouped.
  final AccountLayout layout;

  /// The language of the amounts.
  final AppLanguage language;

  /// Whether Home has two columns: the groups are open by default and the
  /// cards sit in one column.
  final bool wide;

  /// What a tap on a card does, or `null` when cards do nothing.
  final void Function(AccountEntry entry)? onTapAccount;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final toggled = ref.watch(collapsedGroupsProvider);
    final sections = [
      for (final section in layout.sections)
        if (!section.isEmpty) section,
    ];
    final onTap = onTapAccount;

    bool collapsed(AccountSection section) => wide
        ? toggled.contains(homeWideSectionKey(section.key))
        : !toggled.contains(homeSectionKey(section.key));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final section in sections) ...[
          AccountGroupHeader(
            key: ValueKey('account-group-header-${section.key}'),
            title: accountSectionTitle(l10n, section),
            total: section.total,
            language: language,
            collapsed: collapsed(section),
            onToggle: () => ref
                .read(collapsedGroupsProvider.notifier)
                .toggle(
                  wide
                      ? homeWideSectionKey(section.key)
                      : homeSectionKey(section.key),
                ),
          ),
          if (!collapsed(section)) ...[
            AccountCardGrid(
              columns: 1,
              cards: [
                for (final entry in section.entries)
                  AccountCard(
                    key: ValueKey('account-card-${entry.account.id}'),
                    entry: entry,
                    language: language,
                    onTap: onTap == null ? null : () => onTap(entry),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.spaceSm),
          ],
        ],
        AccountTotalLine(total: layout.total, language: language),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            key: const ValueKey('home-see-accounts'),
            onPressed: () => context.go(AppDestination.moneyAccounts.path),
            icon: const Icon(Symbols.arrow_forward_rounded),
            iconAlignment: IconAlignment.end,
            label: Text(l10n.homeSeeMoneyAccounts),
          ),
        ),
      ],
    );
  }
}
