import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_deletion.dart';
import 'package:our_money/domain/accounts/account_group.dart';
import 'package:our_money/domain/accounts/account_layout.dart';
import 'package:our_money/domain/accounts/account_use_cases.dart';
import 'package:our_money/domain/accounts/private_funds.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/account_sections.dart';
import 'package:our_money/presentation/accounts/account_type_labels.dart';
import 'package:our_money/presentation/accounts/accounts_providers.dart';
import 'package:our_money/presentation/accounts/money_accounts_screen.dart'
    show
        AccountGroupMenu,
        AccountReorderView,
        DeletedAccountsEntry,
        confirmDeleteAccountGroup,
        showAccountGroupNameDialog;
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Runs [action] with the account use cases and the ledger now, and shows the
/// failure in a snackbar; completes with whether it worked.
Future<bool> _runUseCase(
  BuildContext context,
  WidgetRef ref,
  Future<Result<void, Failure>> Function(
    AccountUseCases useCases,
    LedgerSnapshot snapshot,
  )
  action,
) async {
  final useCases = ref.read(accountUseCasesProvider);
  final snapshot = ref.read(ledgerStateProvider).value?.snapshot;
  final result = useCases == null || snapshot == null
      ? const Err<void, Failure>(NotFoundFailure())
      : await action(useCases, snapshot);
  if (result case Err(:final error)) {
    if (!context.mounted) return false;
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(failureMessage(l10n, error))));
    return false;
  }
  return true;
}

/// The buttons of S29 for the top bar (`DestinationPage.actions`, Story
/// 4.18), for the owner and editors (manage_own_private_funds): "+" ("Tạo Tài
/// khoản riêng", S25) and a menu ⋮ with "Tạo nhóm" and "Sắp xếp", like S24
/// (Story 24.19); nothing for viewers and nothing while sorting.
class FundsActions extends ConsumerWidget {
  /// Creates the buttons.
  const new({super.key});

  Future<void> _createGroup(BuildContext context, WidgetRef ref) async {
    final name = await showAccountGroupNameDialog(
      context,
      title: AppLocalizations.of(context).accountGroupCreate,
    );
    if (name == null || !context.mounted) return;
    await _runUseCase(
      context,
      ref,
      (useCases, snapshot) =>
          useCases.createGroup(snapshot, name, scope: AccountScope.private),
    );
  }

  /// Opens the sort mode. Accounts still in a group of the household get a
  /// private group first, since only private groups move here.
  Future<void> _reorder(BuildContext context, WidgetRef ref) async {
    final adopted = await _runUseCase(
      context,
      ref,
      (useCases, snapshot) => useCases.adoptGroups(snapshot),
    );
    if (!adopted || !context.mounted) return;
    ref.read(privateAccountsReorderingProvider.notifier).enter();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final current = shownHouseholdOf(ref.watch(currentHouseholdProvider));
    final canCreate =
        current?.can(HouseholdPermission.manageOwnPrivateFunds) ?? false;
    if (!canCreate || ref.watch(privateAccountsReorderingProvider)) {
      return const SizedBox.shrink();
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          key: const ValueKey('funds-create'),
          tooltip: l10n.fundCreate,
          icon: const Icon(Symbols.add_rounded),
          onPressed: () => unawaited(context.push(AppRoutes.newFund)),
        ),
        PopupMenuButton<VoidCallback>(
          key: const ValueKey('funds-menu'),
          tooltip: l10n.moneyAccountsMenu,
          icon: const Icon(Symbols.more_vert_rounded),
          onSelected: (action) => action(),
          itemBuilder: (_) => [
            PopupMenuItem(
              value: () => unawaited(_createGroup(context, ref)),
              child: Text(l10n.accountGroupCreate),
            ),
            PopupMenuItem(
              value: () => unawaited(_reorder(context, ref)),
              child: Text(l10n.moneyAccountsReorder),
            ),
          ],
        ),
      ],
    );
  }
}

/// The content of S29, for `DestinationPage(body:)`.
Widget fundsBody(BuildContext context, EdgeInsets padding) =>
    FundsBody(padding: padding);

/// S29, the user's own private accounts ("Tài khoản riêng", FR-13; nobody
/// else's ever reach the device), laid out like S24: the "Tổng" line, the
/// user's private groups (Story 24.19), the household's groups that still hold
/// one of these accounts, one section per type for those with no group, and
/// the collapsed "Đã ẩn (N)" section at the end ([AccountScope.private]).
///
/// "Tạo Tài khoản riêng", the "+" of [FundsActions] on the top bar and, with
/// no account, the button of the empty state, and "Bỏ ẩn" show with
/// manage_own_private_funds (the owner and editors). A tap on a card opens
/// its details (S26). They also get what the owner has on S24: a menu on each
/// group ("Đổi tên nhóm", "Xoá nhóm" when empty), empty groups, "Xếp nhóm theo
/// loại" and the sort mode ([AccountReorderView]). Renaming a group of the
/// household here makes a private group with the new name instead. With
/// deleted private accounts, "Tài khoản tiền đã xoá (N)" at the end opens
/// S28; N counts every row S28 lists.
///
/// A progress ring shows until the ledger has loaded; with no private
/// account, the "Chưa có Tài khoản riêng" empty state.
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
  ) => _runUseCase(context, ref, action);

  Future<void> _renameGroup(AccountGroup group) async {
    final name = await showAccountGroupNameDialog(
      context,
      title: AppLocalizations.of(context).accountGroupRename,
      initialName: group.name,
    );
    if (name == null || !mounted) return;
    await _run(
      (useCases, snapshot) => AccountScope.private.hasGroup(group)
          ? useCases.renameGroup(snapshot, group.id, name)
          : useCases.adoptGroups(snapshot, names: {group.id: name}),
    );
  }

  Future<void> _deleteGroup(AccountGroup group) async {
    if (!await confirmDeleteAccountGroup(context, group) || !mounted) return;
    await _run(
      (useCases, snapshot) => useCases.deleteGroup(snapshot, group.id),
    );
  }

  void _openNew() => unawaited(context.push(AppRoutes.newFund));

  void _openDeleted() =>
      unawaited(context.push(AppRoutes.deletedMoneyAccounts));

  void _openDetail(AccountEntry entry) =>
      context.go(AppRoutes.accountDetail(entry.account.id));

  void _unhide(AccountEntry entry) => unawaited(
    _run(
      (useCases, snapshot) =>
          useCases.setHidden(snapshot, entry.account.id, hidden: false),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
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
    final canManage =
        current?.can(HouseholdPermission.manageOwnPrivateFunds) ?? false;
    final layout = ref.watch(privateAccountLayoutProvider);
    // The count is what S28 lists, shared accounts included.
    final deleted = canManage && state != null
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
        body: canManage ? l10n.emptyFundsBody : l10n.emptyFundsOthersBody,
        action: canManage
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
    if (canManage && ref.watch(privateAccountsReorderingProvider)) {
      return AccountReorderView(
        layout: layout,
        scope: AccountScope.private,
        padding: padding,
        onDone: () =>
            ref.read(privateAccountsReorderingProvider.notifier).leave(),
        run: _run,
      );
    }
    final groupsInUse = canManage
        ? ref.watch(accountGroupsInUseProvider(AccountScope.private)).ids
        : const <String>{};
    final language = ref.watch(appLanguageProvider);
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
              AccountSections(
                layout: layout,
                language: language,
                showEmptyGroups: canManage,
                showHidden: true,
                onTapAccount: _openDetail,
                sectionTrailing: canManage
                    ? (section) => switch (section.group) {
                        final AccountGroup group => AccountGroupMenu(
                          group: group,
                          canDelete: !groupsInUse.contains(group.id),
                          onRename: () => unawaited(_renameGroup(group)),
                          onDelete: () => unawaited(_deleteGroup(group)),
                        ),
                        null => null,
                      }
                    : null,
                hiddenAction: canManage
                    ? (entry) => TextButton(
                        key: ValueKey('fund-unarchive-${entry.account.id}'),
                        onPressed: () => _unhide(entry),
                        child: Text(
                          l10n.accountUnhide,
                          semanticsLabel: l10n.accountUnhideLabel(
                            entry.account.name,
                          ),
                        ),
                      )
                    : null,
              ),
              if (canManage &&
                  layout.sections.any(
                    (section) => section.kind == AccountSectionKind.type,
                  )) ...[
                const SizedBox(height: AppSpacing.spaceMd),
                TonalButton.icon(
                  key: const ValueKey('funds-group-by-type'),
                  onPressed: () => unawaited(
                    _run(
                      (useCases, snapshot) => useCases.groupByType(
                        snapshot,
                        (type) => defaultGroupName(l10n, type),
                        scope: AccountScope.private,
                      ),
                    ),
                  ),
                  icon: const Icon(Symbols.folder_rounded),
                  label: Text(l10n.moneyAccountsGroupByType),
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
}
