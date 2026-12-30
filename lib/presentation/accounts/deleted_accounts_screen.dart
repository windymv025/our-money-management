import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_deletion.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/account_card.dart'
    show accountCardIconSize, accountCardMinHeight;
import 'package:our_money/presentation/accounts/account_type_labels.dart';
import 'package:our_money/presentation/accounts/private_fund_badge.dart';
import 'package:our_money/presentation/book/row_focus.dart';
import 'package:our_money/presentation/common/confirm_dialog.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/common/write_access_gate.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/full_screen_page.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// S28, the deleted money accounts (FR-7, UX-DR167, Story 3.16): a root
/// route outside the navigation shell ([FullScreenPage], ✕, no bottom bar
/// or sidebar), behind a [WriteAccessGate] of
/// manage_accounts_and_categories for the owner, of
/// manage_own_private_funds for anyone else. The owner opens it from the
/// end of S24; anyone with a deleted private fund from the end of S29.
///
/// A line says what restoring does, then one card per deleted account
/// ([deletedAccounts]: shared accounts and the user's own private funds,
/// the latest deleted first): its name, its type (the `private-fund-badge`
/// for a private fund), "Đã xoá {ngày}" (the day on the device's clock)
/// and "Khôi phục", on when the user may restore that row (a shared
/// account: manage_accounts_and_categories; a private fund:
/// manage_own_private_funds).
/// No balance: with the account deleted its incomes and expenses count for
/// nothing, so a number would mislead. A debit card whose bank is deleted
/// too has "Khôi phục {ngân hàng} trước" instead of the button.
///
/// "Xoá vĩnh viễn", on under the same conditions, asks first with the number
/// of incomes and expenses it erases ([purgedTransactionCount]), then calls
/// the `purgeAccount` Command, which needs the network.
///
/// Restoring asks nothing (`RestoreAccount`, at any time after the
/// deletion), says "Đã khôi phục {tên}." and gives the focus to the next
/// card's button; the card leaves the list. A failure shows in a snackbar.
/// While the ledger loads: a progress ring; nothing deleted: "Không có Tài
/// khoản tiền nào đã xoá".
class DeletedAccountsScreen extends ConsumerWidget {
  /// Creates S28.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final household = ref.watch(currentHouseholdProvider);
    final ledger = ref.watch(ledgerStateProvider);
    final state = ledger.value;
    final Widget body;
    if (household.isLoading ||
        ledger.isLoading ||
        (state != null && !state.loaded)) {
      body = const Center(child: CircularProgressIndicator());
    } else {
      final current = household.value;
      final canShared =
          current?.can(HouseholdPermission.manageAccountsAndCategories) ??
          false;
      final canPrivate =
          current?.can(HouseholdPermission.manageOwnPrivateFunds) ?? false;
      body = WriteAccessGate(
        permission: canShared
            ? HouseholdPermission.manageAccountsAndCategories
            : HouseholdPermission.manageOwnPrivateFunds,
        builder: (context, canWrite) => RowFocusGroup(
          child: _DeletedAccountsList(
            snapshot: state?.snapshot ?? LedgerSnapshot(),
            canRestoreShared: canWrite && canShared,
            canRestorePrivate: canWrite && canPrivate,
          ),
        ),
      );
    }
    return FullScreenPage(
      title: l10n.deletedAccountsTitle,
      onClose: () {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go(AppRoutes.accounts);
        }
      },
      child: body,
    );
  }
}

class _DeletedAccountsList extends StatelessWidget {
  const new({
    required this.snapshot,
    required this.canRestoreShared,
    required this.canRestorePrivate,
  });

  final LedgerSnapshot snapshot;
  final bool canRestoreShared;
  final bool canRestorePrivate;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final accounts = deletedAccounts(snapshot);
    // Only the rows with a "Khôi phục" button take the focus.
    final rowFocus = RowFocusGroup.maybeOf(context)
      ?..order = [
        for (final account in accounts)
          if (restoreBlockerOf(snapshot, account) == null) account.id,
      ];
    if (accounts.isEmpty) {
      return Focus(
        focusNode: rowFocus?.emptyFocus,
        child: EmptyState(
          key: const ValueKey('deleted-accounts-empty'),
          icon: AppDestination.accounts.icon,
          title: l10n.deletedAccountsEmptyTitle,
          body: l10n.deletedAccountsEmptyBody,
        ),
      );
    }
    final margin = windowClassOf(context).margin;
    return CustomScrollView(
      key: const ValueKey('deleted-accounts-list'),
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            margin,
            AppSpacing.spaceMd,
            margin,
            AppSpacing.spaceMd,
          ),
          sliver: SliverConstrainedCrossAxis(
            maxExtent: mediumMaxContentWidth,
            sliver: SliverToBoxAdapter(
              child: Text(
                l10n.deletedAccountsIntro,
                style: AppTypography.bodyMd.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(margin, 0, margin, AppSpacing.spaceXl),
          sliver: SliverConstrainedCrossAxis(
            maxExtent: mediumMaxContentWidth,
            sliver: SliverList.builder(
              itemCount: accounts.length,
              findChildIndexCallback: (key) {
                if (key is! ValueKey<String>) return null;
                final index = accounts.indexWhere(
                  (account) => 'deleted-account-${account.id}' == key.value,
                );
                return index < 0 ? null : index;
              },
              itemBuilder: (context, index) {
                final account = accounts[index];
                return Padding(
                  key: ValueKey('deleted-account-${account.id}'),
                  padding: const EdgeInsets.only(bottom: AppSpacing.spaceSm),
                  child: DeletedAccountRow(
                    account: account,
                    blocker: restoreBlockerOf(snapshot, account),
                    canRestore: account.visibility is PrivateVisibility
                        ? canRestorePrivate
                        : canRestoreShared,
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

/// One card of S28: the deleted [account], with "Khôi phục" when
/// [canRestore], or "Khôi phục {ngân hàng} trước" when [blocker], its
/// deleted bank, must be restored first.
class DeletedAccountRow extends ConsumerStatefulWidget {
  /// Creates the card of [account].
  const new({
    super.key,
    required this.account,
    required this.blocker,
    required this.canRestore,
  });

  /// The deleted account.
  final Account account;

  /// The deleted bank that must be restored before this debit card, or
  /// `null`.
  final Account? blocker;

  /// Whether the user may restore it now.
  final bool canRestore;

  @override
  ConsumerState<DeletedAccountRow> createState() => _DeletedAccountRowState();
}

class _DeletedAccountRowState extends ConsumerState<DeletedAccountRow> {
  final FocusNode _focus = FocusNode(debugLabel: 'DeletedAccountRow restore');
  RowFocusController? _group;
  bool _busy = false;

  Account get _account => widget.account;

  @override
  void didUpdateWidget(DeletedAccountRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldId = oldWidget.account.id;
    if (oldId != _account.id) _group?.detach(oldId, _focus);
  }

  @override
  void dispose() {
    _group?.detach(_account.id, _focus);
    _focus.dispose();
    super.dispose();
  }

  Future<void> _restore() async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final group = _group;
    final before = group?.order ?? const <String>[];
    final id = _account.id;
    final name = _account.name;
    final useCases = ref.read(accountUseCasesProvider);
    final snapshot = ref.read(ledgerStateProvider).value?.snapshot;
    setState(() => _busy = true);
    final Result<void, Failure> result;
    if (useCases == null || snapshot == null) {
      result = const Err(NotFoundFailure());
    } else {
      result = await useCases.restoreAccount(snapshot, id);
    }
    if (mounted) setState(() => _busy = false);
    switch (result) {
      case Ok():
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              key: const ValueKey('account-restored-snackbar'),
              content: Text(l10n.accountRestored(name)),
            ),
          );
        group?.focusAfterDelete(id, before);
      case Err(:final error):
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              key: const ValueKey('account-restore-failed-snackbar'),
              content: Text(failureMessage(l10n, error)),
            ),
          );
    }
  }

  Future<void> _purge() async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final group = _group;
    final account = _account;
    final snapshot = ref.read(ledgerStateProvider).value?.snapshot;
    if (snapshot == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => ConfirmDialog(
        title: l10n.deletedAccountsPurgeTitle(account.name),
        body: l10n.deletedAccountsPurgeBody(
          purgedTransactionCount(snapshot, account),
        ),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            key: const ValueKey('deleted-account-purge-confirm'),
            style: TextButton.styleFrom(
              foregroundColor: context.appColors.error,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.deletedAccountsPurge),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final before = group?.order ?? const <String>[];
    setState(() => _busy = true);
    final result =
        await ref.read(accountPurgerProvider)?.purge(account) ??
        const Err<void, Failure>(NotFoundFailure());
    if (mounted) setState(() => _busy = false);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          key: const ValueKey('account-purge-snackbar'),
          content: Text(switch (result) {
            Ok() => l10n.deletedAccountsPurged(account.name),
            Err(:final error) => failureMessage(l10n, error),
          }),
        ),
      );
    if (result.isOk) group?.focusAfterDelete(account.id, before);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final language = ref.watch(appLanguageProvider);
    final account = _account;
    final blocker = widget.blocker;
    _group = RowFocusGroup.maybeOf(context);
    if (blocker == null) {
      _group?.attach(account.id, _focus);
    } else {
      _group?.detach(account.id, _focus);
    }
    final deletedOn = account.deletedAt!.toLocal();
    final secondary = AppTypography.bodySm.copyWith(
      color: colors.onSurfaceVariant,
    );
    final content = MergeSemantics(
      child: Row(
        children: [
          ExcludeSemantics(
            child: Container(
              width: accountCardIconSize,
              height: accountCardIconSize,
              decoration: BoxDecoration(
                color: colors.surfaceContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                accountTypeIcon(account.type),
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.spaceSmMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // A private fund's name is in the badge's label already.
                ExcludeSemantics(
                  excluding: showsPrivateFundBadge(account),
                  child: Text(
                    account.name,
                    style: AppTypography.labelLg.copyWith(
                      color: colors.onSurface,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.space2xs),
                if (showsPrivateFundBadge(account))
                  Semantics(
                    label: privateFundOwnerLabel(l10n, account),
                    excludeSemantics: true,
                    child: const PrivateFundBadge(),
                  )
                else
                  Text(accountTypeLabel(l10n, account.type), style: secondary),
                Text(
                  l10n.deletedAccountsDeletedOn(
                    formatDay(
                      deletedOn.year,
                      deletedOn.month,
                      deletedOn.day,
                      language,
                    ),
                  ),
                  key: ValueKey('deleted-account-date-${account.id}'),
                  style: secondary,
                ),
              ],
            ),
          ),
        ],
      ),
    );
    final onPurge = widget.canRestore && !_busy
        ? () => unawaited(_purge())
        : null;
    final purge = Semantics(
      button: true,
      enabled: onPurge != null,
      label: l10n.deletedAccountsPurgeLabel(account.name),
      excludeSemantics: true,
      onTap: onPurge,
      child: TextButton.icon(
        key: ValueKey('deleted-account-purge-${account.id}'),
        style: TextButton.styleFrom(foregroundColor: colors.error),
        onPressed: onPurge,
        icon: const Icon(Symbols.delete_forever_rounded),
        label: Text(l10n.deletedAccountsPurge),
      ),
    );
    final Widget restore;
    if (blocker != null) {
      restore = Padding(
        padding: const EdgeInsets.only(top: AppSpacing.spaceSm),
        child: Text(
          l10n.deletedAccountsRestoreFirst(blocker.name),
          key: ValueKey('deleted-account-blocked-${account.id}'),
          style: AppTypography.bodyMd.copyWith(color: colors.onSurfaceVariant),
        ),
      );
    } else {
      final onPressed = widget.canRestore && !_busy
          ? () => unawaited(_restore())
          : null;
      restore = Semantics(
        button: true,
        enabled: onPressed != null,
        label: l10n.deletedAccountsRestoreLabel(account.name),
        excludeSemantics: true,
        onTap: onPressed,
        child: TextButton.icon(
          key: ValueKey('deleted-account-restore-${account.id}'),
          focusNode: _focus,
          onPressed: onPressed,
          icon: const Icon(Symbols.restore_rounded),
          label: Text(l10n.trashRestore),
        ),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.md)),
        boxShadow: context.appElevation.level1,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: accountCardMinHeight),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.spaceMd),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              content,
              Wrap(
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpacing.spaceSm,
                children: [purge, restore],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
