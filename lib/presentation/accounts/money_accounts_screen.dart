import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/accounts/account_group.dart';
import 'package:our_money/domain/accounts/account_layout.dart';
import 'package:our_money/domain/accounts/account_use_cases.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/account_sections.dart';
import 'package:our_money/presentation/accounts/account_type_labels.dart';
import 'package:our_money/presentation/accounts/accounts_providers.dart';
import 'package:our_money/presentation/accounts/net_worth_chart.dart';
import 'package:our_money/presentation/accounts/price_strip.dart';
import 'package:our_money/presentation/auth/password_field.dart'
    show fieldErrorBuilder;
import 'package:our_money/presentation/common/confirm_dialog.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/common/reorder_row.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The content of S24, for `DestinationPage(body:)`.
Widget moneyAccountsBody(BuildContext context, EdgeInsets padding) =>
    MoneyAccountsBody(padding: padding);

/// The message under the group name field for [error].
String accountGroupNameErrorMessage(AppLocalizations l10n, NameError error) =>
    switch (error) {
      NameError.empty => l10n.accountGroupNameEmpty,
      NameError.tooLong => l10n.accountGroupNameTooLong(
        accountGroupNameMaxLength,
      ),
    };

/// The buttons of S24 for the top bar (`DestinationPage.actions`, Story
/// 4.18): for the owner (manage_accounts_and_categories) "+" ("Tạo Tài khoản
/// tiền", S25) and a menu ⋮ with "Tạo nhóm" and "Sắp xếp"; nothing for
/// editors and viewers, and nothing while sorting (the empty state has its
/// own button too).
class MoneyAccountsActions extends ConsumerWidget {
  /// Creates the buttons.
  const new({super.key});

  Future<void> _createGroup(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final name = await showAccountGroupNameDialog(
      context,
      title: l10n.accountGroupCreate,
    );
    if (name == null) return;
    final useCases = ref.read(accountUseCasesProvider);
    final snapshot = ref.read(ledgerStateProvider).value?.snapshot;
    final result = useCases == null || snapshot == null
        ? const Err<void, Failure>(NotFoundFailure())
        : await useCases.createGroup(snapshot, name);
    if (!context.mounted) return;
    if (result case Err(:final error)) {
      ScaffoldMessenger.maybeOf(context)
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(failureMessage(l10n, error))));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final current = shownHouseholdOf(ref.watch(currentHouseholdProvider));
    final canManage =
        current?.can(HouseholdPermission.manageAccountsAndCategories) ?? false;
    if (!canManage || ref.watch(moneyAccountsReorderingProvider)) {
      return const SizedBox.shrink();
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          key: const ValueKey('money-accounts-create'),
          tooltip: l10n.homeCreateMoneyAccount,
          icon: const Icon(Symbols.add_rounded),
          onPressed: () => unawaited(context.push(AppRoutes.newMoneyAccount)),
        ),
        PopupMenuButton<VoidCallback>(
          key: const ValueKey('money-accounts-menu'),
          tooltip: l10n.moneyAccountsMenu,
          icon: const Icon(Symbols.more_vert_rounded),
          onSelected: (action) => action(),
          itemBuilder: (context) => [
            PopupMenuItem(
              value: () => unawaited(_createGroup(context, ref)),
              child: Text(l10n.accountGroupCreate),
            ),
            PopupMenuItem(
              value: () =>
                  ref.read(moneyAccountsReorderingProvider.notifier).enter(),
              child: Text(l10n.moneyAccountsReorder),
            ),
          ],
        ),
      ],
    );
  }
}

/// S24, the money accounts of the household (FR-7): the "Tổng" line, the
/// groups with their totals and accounts ([AccountSections]), the accounts
/// with no group, and the collapsed "Đã ẩn (N)" section at the end.
///
/// The owner (manage_accounts_and_categories) also gets "Tạo Tài khoản
/// tiền" (S25), "Tạo nhóm" and "Sắp xếp" (a mode with drag handles and Lên /
/// Xuống buttons) on the top bar ([MoneyAccountsActions]), a menu on each
/// group ("Đổi tên nhóm", "Xoá nhóm" when empty), and "Bỏ ẩn" on hidden
/// cards; empty groups show for the owner only. Editors and viewers only
/// read: no button. A tap on a card, hidden ones included, opens its details
/// (S26, [AppRoutes.accountDetail]) for every member; S25 opens from there.
///
/// When some account is deleted, the owner also gets a last row, "Tài
/// khoản tiền đã xoá (N)" ([DeletedAccountsEntry]), that opens S28
/// ([AppRoutes.deletedMoneyAccounts]), under the empty state too; only the
/// owner may restore, so editors and viewers do not get it.
///
/// A progress ring shows until the ledger has loaded; with no live
/// account, the "Chưa có Tài khoản tiền" empty state, as in the book.
class MoneyAccountsBody extends ConsumerStatefulWidget {
  /// Creates S24's content, keeping [padding] clear of the bars.
  const new({super.key, this.padding = EdgeInsets.zero});

  /// Space kept clear of the bars and the window edges.
  final EdgeInsets padding;

  @override
  ConsumerState<MoneyAccountsBody> createState() => _MoneyAccountsBodyState();
}

class _MoneyAccountsBodyState extends ConsumerState<MoneyAccountsBody> {
  LedgerSnapshot? get _snapshot =>
      ref.read(ledgerStateProvider).value?.snapshot;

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
    final snapshot = _snapshot;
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

  Future<void> _renameGroup(AccountGroup group) async {
    final l10n = AppLocalizations.of(context);
    final name = await showAccountGroupNameDialog(
      context,
      title: l10n.accountGroupRename,
      initialName: group.name,
    );
    if (name == null) return;
    await _run(
      (useCases, snapshot) => useCases.renameGroup(snapshot, group.id, name),
    );
  }

  Future<void> _deleteGroup(AccountGroup group) async {
    if (!await confirmDeleteAccountGroup(context, group) || !mounted) return;
    await _run(
      (useCases, snapshot) => useCases.deleteGroup(snapshot, group.id),
    );
  }

  void _openNew() => unawaited(context.push(AppRoutes.newMoneyAccount));

  void _openDeleted() =>
      unawaited(context.push(AppRoutes.deletedMoneyAccounts));

  void _openDetail(AccountEntry entry) =>
      context.go(AppRoutes.accountDetail(entry.account.id));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final padding = widget.padding;
    final household = ref.watch(currentHouseholdProvider);
    final loading = ref.watch(
      ledgerStateProvider.select(
        (ledger) =>
            ledger.isLoading || (ledger.value != null && !ledger.value!.loaded),
      ),
    );
    if (household.isLoading || loading) {
      return Padding(
        padding: padding,
        child: const Center(child: CircularProgressIndicator()),
      );
    }
    final current = shownHouseholdOf(household);
    final canManage =
        current?.can(HouseholdPermission.manageAccountsAndCategories) ?? false;
    final layout = current == null
        ? null
        : ref.watch(sharedAccountLayoutProvider);
    final deletedCount = canManage ? ref.watch(deletedAccountCountProvider) : 0;
    final deletedEntry = deletedCount == 0
        ? null
        : DeletedAccountsEntry(count: deletedCount, onTap: _openDeleted);
    if (layout == null || layout.isEmpty) {
      final empty = EmptyState(
        icon: AppDestination.accounts.icon,
        title: l10n.emptyMoneyAccountsTitle,
        body: canManage
            ? l10n.homeNoMoneyAccountsOwnerBody
            : l10n.homeNoMoneyAccountsOthersBody,
        action: canManage
            ? FilledButton(
                onPressed: _openNew,
                child: Text(l10n.homeCreateMoneyAccount),
              )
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
    final reordering = ref.watch(moneyAccountsReorderingProvider);
    if (reordering && canManage) {
      return AccountReorderView(
        layout: layout,
        padding: padding,
        onDone: () =>
            ref.read(moneyAccountsReorderingProvider.notifier).leave(),
        run: _run,
      );
    }
    final groupsInUse = canManage
        ? ref.watch(accountGroupsInUseProvider(AccountScope.shared)).ids
        : const <String>{};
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
              NetWorthTrendChart(
                currency: current!.mainCurrency,
                language: language,
              ),
              const PriceStrip(),
              const SizedBox(height: AppSpacing.spaceSm),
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
                          // Hidden accounts are not in the section but still
                          // keep the group from being deleted.
                          canDelete: !groupsInUse.contains(group.id),
                          onRename: () => unawaited(_renameGroup(group)),
                          onDelete: () => unawaited(_deleteGroup(group)),
                        ),
                        null => null,
                      }
                    : null,
                hiddenAction: canManage
                    ? (entry) => TextButton(
                        onPressed: () => unawaited(
                          _run(
                            (useCases, snapshot) => useCases.setHidden(
                              snapshot,
                              entry.account.id,
                              hidden: false,
                            ),
                          ),
                        ),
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
                    (section) =>
                        section.kind == AccountSectionKind.ungrouped &&
                        section.entries.any(
                          (entry) =>
                              entry.account.visibility is SharedVisibility,
                        ),
                  )) ...[
                const SizedBox(height: AppSpacing.spaceMd),
                TonalButton.icon(
                  key: const ValueKey('money-accounts-group-by-type'),
                  onPressed: () => unawaited(
                    _run(
                      (useCases, snapshot) => useCases.groupByType(
                        snapshot,
                        (type) => defaultGroupName(l10n, type),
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

/// The owner's last row of S24 when some account is deleted: a trash
/// icon, "Tài khoản tiền đã xoá ([count])" and a chevron, at least 48 high,
/// read as one button; [onTap] opens S28.
class DeletedAccountsEntry extends StatelessWidget {
  /// Creates the row for [count] deleted accounts.
  const new({super.key, required this.count, required this.onTap});

  /// How many accounts are deleted.
  final int count;

  /// Opens S28.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    const radius = BorderRadius.all(Radius.circular(AppRadius.md));
    return Material(
      type: MaterialType.transparency,
      child: MergeSemantics(
        child: Semantics(
          button: true,
          child: InkWell(
            key: const ValueKey('deleted-accounts-entry'),
            onTap: onTap,
            borderRadius: radius,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.spaceSm,
                  vertical: AppSpacing.spaceSm,
                ),
                child: Row(
                  children: [
                    Icon(
                      Symbols.delete_rounded,
                      color: colors.onSurfaceVariant,
                    ),
                    const SizedBox(width: AppSpacing.spaceSmMd),
                    Expanded(
                      child: Text(
                        l10n.deletedAccountsEntry(count),
                        style: AppTypography.bodyLg.copyWith(
                          color: colors.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.spaceSm),
                    Icon(
                      Symbols.chevron_right_rounded,
                      color: colors.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The menu of a group header (the owner on S24, the holder on S29): rename,
/// and delete when the group has no live account.
class AccountGroupMenu extends StatelessWidget {
  /// Creates the menu of [group].
  const new({
    super.key,
    required this.group,
    required this.canDelete,
    required this.onRename,
    required this.onDelete,
  });

  /// The group.
  final AccountGroup group;

  /// Whether "Xoá nhóm" shows.
  final bool canDelete;

  /// Renames the group.
  final VoidCallback onRename;

  /// Deletes the group.
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopupMenuButton<VoidCallback>(
      key: ValueKey('account-group-menu-${group.id}'),
      tooltip: l10n.accountGroupActions(group.name),
      icon: const Icon(Symbols.more_vert_rounded),
      onSelected: (action) => action(),
      itemBuilder: (context) => [
        PopupMenuItem(value: onRename, child: Text(l10n.accountGroupRename)),
        if (canDelete)
          PopupMenuItem(value: onDelete, child: Text(l10n.accountGroupDelete)),
      ],
    );
  }
}

/// Asks before deleting [group], which holds no account of its own scope.
Future<bool> confirmDeleteAccountGroup(
  BuildContext context,
  AccountGroup group,
) async {
  final l10n = AppLocalizations.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => ConfirmDialog(
      title: l10n.accountGroupDeleteTitle(group.name),
      body: group.visibility is PrivateVisibility
          ? l10n.accountGroupDeletePrivateBody
          : l10n.accountGroupDeleteBody,
      actions: [
        // "Huỷ" first, as in every delete dialog.
        TextButton(
          autofocus: true,
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.commonCancel),
        ),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: context.appColors.error),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.commonDelete),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

/// Asks for a group name (1 to [accountGroupNameMaxLength] characters after
/// trimming) under [title], starting from [initialName]; completes with the
/// name, or `null` when cancelled.
Future<String?> showAccountGroupNameDialog(
  BuildContext context, {
  required String title,
  String initialName = '',
}) => showDialog<String>(
  context: context,
  builder: (context) =>
      _GroupNameDialog(title: title, initialName: initialName),
);

class _GroupNameDialog extends StatefulWidget {
  const new({required this.title, required this.initialName});

  final String title;
  final String initialName;

  @override
  State<_GroupNameDialog> createState() => _GroupNameDialogState();
}

class _GroupNameDialogState extends State<_GroupNameDialog> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  late final TextEditingController _name = TextEditingController(
    text: widget.initialName,
  );

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_form.currentState?.validate() ?? false)) return;
    Navigator.of(context).pop(_name.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: Form(
        key: _form,
        child: TextFormField(
          key: const ValueKey('account-group-name'),
          controller: _name,
          autofocus: true,
          decoration: InputDecoration(labelText: l10n.accountGroupNameLabel),
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.done,
          validator: (value) {
            final error = validateName(value ?? '', accountGroupNameMaxLength);
            return error == null
                ? null
                : accountGroupNameErrorMessage(l10n, error);
          },
          errorBuilder: fieldErrorBuilder,
          onFieldSubmitted: (_) => _submit(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        TextButton(onPressed: _submit, child: Text(l10n.commonSave)),
      ],
    );
  }
}

/// The reorder mode of S24 and, with [scope] private, S29: every live group of
/// [scope] with a drag handle and Lên /
/// Xuống buttons, each with its accounts (handle, Lên / Xuống, "Chuyển tới
/// nhóm…"), then the accounts with no group; that section and the hidden
/// accounts cannot move. "Xong" leaves the mode. Each move writes only the
/// items whose `sort_order` changes.
class AccountReorderView extends StatelessWidget {
  /// Creates the mode over [layout].
  const new({
    super.key,
    required this.layout,
    required this.padding,
    required this.onDone,
    required this.run,
    this.scope = AccountScope.shared,
  });

  /// The accounts, grouped.
  final AccountLayout layout;

  /// Whose accounts and groups move.
  final AccountScope scope;

  /// Space kept clear of the bars and the window edges.
  final EdgeInsets padding;

  /// Leaves the mode ("Xong").
  final VoidCallback onDone;

  /// Runs a use case on the ledger now and shows its failure.
  final Future<void> Function(
    Future<Result<void, Failure>> Function(AccountUseCases, LedgerSnapshot),
  )
  run;

  /// Whether [section] is a group that moves here.
  bool _movable(AccountSection section) => switch (section.group) {
    final AccountGroup group => scope.hasGroup(group),
    null => false,
  };

  List<AccountSection> get _groups => [
    for (final section in layout.sections)
      if (_movable(section)) section,
  ];

  void _moveGroup(int from, int to) {
    final ids = [for (final section in _groups) section.key];
    if (to < 0 || to >= ids.length || from == to) return;
    ids.insert(to, ids.removeAt(from));
    unawaited(
      run(
        (useCases, snapshot) =>
            useCases.reorderGroups(snapshot, ids, scope: scope),
      ),
    );
  }

  void _moveAccount(AccountSection section, int from, int to) {
    final ids = [for (final entry in section.entries) entry.account.id];
    if (to < 0 || to >= ids.length || from == to) return;
    ids.insert(to, ids.removeAt(from));
    unawaited(
      run(
        (useCases, snapshot) =>
            useCases.reorderAccounts(snapshot, section.key, ids, scope: scope),
      ),
    );
  }

  Future<void> _moveToGroup(BuildContext context, AccountEntry entry) async {
    final l10n = AppLocalizations.of(context);
    final targets = [
      for (final section in _groups)
        if (section.key != entry.account.groupId) section.group!,
    ];
    final target = await showDialog<AccountGroup>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(l10n.accountMoveToGroupTitle(entry.account.name)),
        children: [
          for (final group in targets)
            SimpleDialogOption(
              onPressed: () => Navigator.of(context).pop(group),
              child: Text(group.name),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.commonCancel),
          ),
        ],
      ),
    );
    if (target == null) return;
    await run(
      (useCases, snapshot) =>
          useCases.moveToGroup(snapshot, entry.account.id, target.id),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final groups = _groups;
    final ungrouped = [
      for (final section in layout.sections)
        if (!_movable(section)) section,
    ];
    Widget accounts(AccountSection section) {
      // An account in a group needs another group to go to.
      final hasTarget = _movable(section)
          ? groups.length > 1
          : groups.isNotEmpty;
      return _AccountReorderList(
        section: section,
        onMove: (from, to) => _moveAccount(section, from, to),
        onMoveToGroup: hasTarget
            ? (entry) => unawaited(_moveToGroup(context, entry))
            : null,
      );
    }

    return ReorderableListView(
      buildDefaultDragHandles: false,
      padding: padding.copyWith(
        top: padding.top + AppSpacing.spaceSmMd,
        bottom: padding.bottom + AppSpacing.spaceXl,
      ),
      header: Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.spaceSm),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  l10n.moneyAccountsReorder,
                  style: AppTypography.labelLg.copyWith(
                    color: context.appColors.onSurface,
                  ),
                ),
              ),
            ),
            FilledButton(
              onPressed: onDone,
              child: Text(l10n.moneyAccountsReorderDone),
            ),
          ],
        ),
      ),
      footer: ungrouped.isEmpty
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final section in ungrouped) ...[
                  ReorderHeading(accountSectionTitle(l10n, section)),
                  accounts(section),
                ],
              ],
            ),
      onReorderItem: _moveGroup,
      children: [
        for (final (index, section) in groups.indexed)
          Column(
            key: ValueKey('reorder-group-${section.key}'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ReorderRow(
                index: index,
                count: groups.length,
                title: accountSectionTitle(l10n, section),
                heading: true,
                onMove: _moveGroup,
              ),
              accounts(section),
            ],
          ),
      ],
    );
  }
}

/// The accounts of one section in reorder mode.
class _AccountReorderList extends StatelessWidget {
  const new({
    required this.section,
    required this.onMove,
    required this.onMoveToGroup,
  });

  final AccountSection section;
  final void Function(int from, int to) onMove;
  final void Function(AccountEntry entry)? onMoveToGroup;

  @override
  Widget build(BuildContext context) {
    final entries = section.entries;
    return ReorderableListView(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      buildDefaultDragHandles: false,
      onReorderItem: onMove,
      children: [
        for (final (index, entry) in entries.indexed)
          Padding(
            key: ValueKey('reorder-account-${entry.account.id}'),
            padding: const EdgeInsetsDirectional.only(
              start: AppSpacing.spaceMd,
            ),
            child: ReorderRow(
              index: index,
              count: entries.length,
              title: entry.account.name,
              onMove: onMove,
              extra: onMoveToGroup == null
                  ? null
                  : TextButton(
                      onPressed: () => onMoveToGroup!(entry),
                      child: Text(
                        AppLocalizations.of(context).accountMoveToGroup,
                      ),
                    ),
            ),
          ),
      ],
    );
  }
}
