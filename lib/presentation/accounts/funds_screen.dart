import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_deletion.dart';
import 'package:our_money/domain/accounts/account_layout.dart';
import 'package:our_money/domain/accounts/account_use_cases.dart';
import 'package:our_money/domain/accounts/collapsed_groups_repository.dart';
import 'package:our_money/domain/accounts/private_funds.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/account_card.dart';
import 'package:our_money/presentation/accounts/account_group_header.dart';
import 'package:our_money/presentation/accounts/account_sections.dart';
import 'package:our_money/presentation/accounts/money_accounts_screen.dart'
    show DeletedAccountsEntry;
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/common/grouped_list.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The buttons of S29 for the top bar (`DestinationPage.actions`, Story
/// 4.18): "+" ("Tạo Quỹ", S25 with the fund type) for the owner
/// (manage_accounts_and_categories) and for editors (manage_own_private_funds,
/// who create private funds only); nothing for viewers.
class FundsActions extends ConsumerWidget {
  /// Creates the buttons.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = shownHouseholdOf(ref.watch(currentHouseholdProvider));
    final canCreate =
        (current?.can(HouseholdPermission.manageAccountsAndCategories) ??
            false) ||
        (current?.can(HouseholdPermission.manageOwnPrivateFunds) ?? false);
    if (!canCreate) return const SizedBox.shrink();
    return IconButton(
      key: const ValueKey('funds-create'),
      tooltip: AppLocalizations.of(context).fundCreate,
      icon: const Icon(Symbols.add_rounded),
      onPressed: () => unawaited(context.push(AppRoutes.newFund)),
    );
  }
}

/// The content of S29, for `DestinationPage(body:)`.
Widget fundsBody(BuildContext context, EdgeInsets padding) =>
    FundsBody(padding: padding);

/// S29, the funds (FR-13): the shared funds of the household and the user's
/// own private funds (Story 6.1; nobody else's ever reach the device), with
/// the "Tổng" line, the funds that are not archived as [AccountCard]s in 1,
/// 2 or 3 columns (a private fund with its `private-fund-badge`), and the
/// collapsed "Đã lưu trữ (N)" section at the end. A fund is a money account
/// of type fund; archiving it is hiding it ([fundLayout]).
///
/// "Tạo Quỹ" (S25 with the fund type), the "+" of [FundsActions] on the top
/// bar and, with no fund, the button of the empty state, shows for the owner
/// (manage_accounts_and_categories) and for editors
/// (manage_own_private_funds), who create private funds only. A card opens
/// S25 to edit, and an archived card has "Bỏ lưu trữ", when the user
/// manages that fund: a shared fund needs manage_accounts_and_categories, a
/// private fund manage_own_private_funds. Otherwise a tap does nothing.
/// With deleted private funds, "Tài khoản tiền đã xoá (N)" at the end opens
/// S28; N counts every row S28 lists.
///
/// A progress ring shows until the ledger has loaded; with no fund, the
/// "Chưa có Quỹ" empty state.
class FundsBody extends ConsumerStatefulWidget {
  /// Creates S29's content, keeping [padding] clear of the bars.
  const new({super.key, this.padding = EdgeInsets.zero});

  /// Space kept clear of the bars and the window edges.
  final EdgeInsets padding;

  @override
  ConsumerState<FundsBody> createState() => _FundsBodyState();
}

class _FundsBodyState extends ConsumerState<FundsBody> {
  /// Runs [action] with the account use cases and the ledger now, and shows
  /// the failure in a snackbar.
  Future<void> _run(
    Future<Result<void, Failure>> Function(
      AccountUseCases useCases,
      LedgerSnapshot snapshot,
    )
    action,
  ) async {
    final useCases = ref.read(accountUseCasesProvider);
    final snapshot = ref.read(ledgerStateProvider).value?.snapshot;
    final Result<void, Failure> result;
    if (useCases == null || snapshot == null) {
      result = const Err(NotFoundFailure());
    } else {
      result = await action(useCases, snapshot);
    }
    if (!mounted) return;
    if (result case Err(:final error)) {
      final l10n = AppLocalizations.of(context);
      ScaffoldMessenger.maybeOf(context)
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(failureMessage(l10n, error))));
    }
  }

  void _openNew() => unawaited(context.push(AppRoutes.newFund));

  void _openDeleted() =>
      unawaited(context.push(AppRoutes.deletedMoneyAccounts));

  void _openEdit(AccountEntry entry) =>
      unawaited(context.push(AppRoutes.editMoneyAccount(entry.account.id)));

  void _unarchive(AccountEntry entry) => unawaited(
    _run(
      (useCases, snapshot) =>
          useCases.setHidden(snapshot, entry.account.id, hidden: false),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final padding = widget.padding;
    final household = ref.watch(currentHouseholdProvider);
    final ledger = ref.watch(ledgerStateProvider);
    final state = ledger.value;
    if (household.isLoading ||
        ledger.isLoading ||
        (state != null && !state.loaded)) {
      return Padding(
        padding: padding,
        child: const Center(child: CircularProgressIndicator()),
      );
    }
    final current = shownHouseholdOf(household);
    final canManageShared =
        current?.can(HouseholdPermission.manageAccountsAndCategories) ?? false;
    final canManagePrivate =
        current?.can(HouseholdPermission.manageOwnPrivateFunds) ?? false;
    final canCreate = canManageShared || canManagePrivate;
    bool canManage(AccountEntry entry) =>
        entry.account.visibility is PrivateVisibility
        ? canManagePrivate
        : canManageShared;
    final layout = current == null || state == null
        ? null
        : fundLayout(
            state.snapshot,
            current.mainCurrency,
            goldTypes: ref.watch(goldTypesByCodeProvider),
          );
    // The count is what S28 lists, shared accounts included.
    final deleted = canManagePrivate && state != null
        ? deletedAccounts(state.snapshot)
        : const <Account>[];
    final deletedCount = deleted.any(isPrivateFund) ? deleted.length : 0;
    final deletedEntry = deletedCount == 0
        ? null
        : DeletedAccountsEntry(count: deletedCount, onTap: _openDeleted);
    if (layout == null || layout.isEmpty) {
      final empty = EmptyState(
        icon: AppDestination.funds.icon,
        title: l10n.emptyFundsTitle,
        body: canManageShared
            ? l10n.emptyFundsOwnerBody
            : canManagePrivate
            ? l10n.emptyFundsEditorBody
            : l10n.emptyFundsOthersBody,
        action: canCreate
            ? FilledButton(onPressed: _openNew, child: Text(l10n.fundCreate))
            : null,
        padding: deletedEntry == null ? padding : padding.copyWith(bottom: 0),
      );
      if (deletedEntry == null) return empty;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: empty),
          Padding(
            padding: padding.copyWith(
              top: 0,
              bottom: padding.bottom + AppSpacing.spaceMd,
            ),
            child: deletedEntry,
          ),
        ],
      );
    }
    final language = ref.watch(appLanguageProvider);
    final toggled = ref.watch(collapsedGroupsProvider);
    final archived = layout.archived;
    return SingleChildScrollView(
      padding: padding.copyWith(
        top: padding.top + AppSpacing.spaceSmMd,
        bottom: padding.bottom + AppSpacing.spaceXl,
      ),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: mediumMaxContentWidth),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AccountTotalLine(total: layout.total, language: language),
              const SizedBox(height: AppSpacing.spaceSm),
              if (layout.active.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.spaceXs,
                    vertical: AppSpacing.spaceSm,
                  ),
                  child: Text(
                    l10n.fundsAllArchived,
                    key: const ValueKey('funds-all-archived'),
                    style: AppTypography.bodyMd.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                )
              else
                GroupedListSection(
                  dividerInsetStart: accountRowDividerInset,
                  rows: [
                    for (final entry in layout.active)
                      _card(entry, language, canManage: canManage(entry)),
                  ],
                ),
              if (archived != null) ...[
                const SizedBox(height: AppSpacing.spaceSm),
                AccountGroupList(
                  header: AccountGroupHeader(
                    key: ValueKey('account-group-header-${archived.key}'),
                    title: l10n.fundsArchivedSection(archived.entries.length),
                    total: archived.total,
                    language: language,
                    collapsed: isSectionCollapsed(archived.key, toggled),
                    onToggle: () => ref
                        .read(collapsedGroupsProvider.notifier)
                        .toggle(archived.key),
                  ),
                  collapsed: isSectionCollapsed(archived.key, toggled),
                  cards: [
                    for (final entry in archived.entries)
                      _card(
                        entry,
                        language,
                        canManage: canManage(entry),
                        action: canManage(entry)
                            ? TextButton(
                                key: ValueKey(
                                  'fund-unarchive-${entry.account.id}',
                                ),
                                onPressed: () => _unarchive(entry),
                                child: Text(
                                  l10n.fundUnarchive,
                                  semanticsLabel: l10n.fundUnarchiveLabel(
                                    entry.account.name,
                                  ),
                                ),
                              )
                            : null,
                      ),
                  ],
                ),
              ],
              if (deletedEntry != null) ...[
                const SizedBox(height: AppSpacing.spaceMd),
                deletedEntry,
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _card(
    AccountEntry entry,
    AppLanguage language, {
    required bool canManage,
    Widget? action,
  }) => AccountCard(
    key: ValueKey('account-card-${entry.account.id}'),
    entry: entry,
    language: language,
    onTap: canManage ? () => _openEdit(entry) : null,
    action: action,
  );
}
