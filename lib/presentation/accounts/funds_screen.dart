import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/accounts/account_layout.dart';
import 'package:our_money/domain/accounts/account_use_cases.dart';
import 'package:our_money/domain/accounts/collapsed_groups_repository.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/account_card.dart';
import 'package:our_money/presentation/accounts/account_group_header.dart';
import 'package:our_money/presentation/accounts/account_sections.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The content of S29, for `DestinationPage(body:)`.
Widget fundsBody(BuildContext context, EdgeInsets padding) =>
    FundsBody(padding: padding);

/// S29, the shared funds of the household (FR-13): the "Tổng" line, the
/// funds that are not archived as [AccountCard]s in 1, 2 or 3 columns, and
/// the collapsed "Đã lưu trữ (N)" section at the end. A shared fund is a
/// money account of type fund; archiving it is hiding it ([fundLayout]).
///
/// The owner (manage_accounts_and_categories) also gets "Tạo Quỹ" (S25 with
/// the fund type), cards that open S25 to edit, and "Bỏ lưu trữ" on
/// archived cards. Editors and viewers only read: no button, and a tap on a
/// card does nothing.
///
/// A progress ring shows until the ledger has loaded; with no shared fund,
/// the "Chưa có Quỹ" empty state.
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
    final canManage =
        current?.can(HouseholdPermission.manageAccountsAndCategories) ?? false;
    final layout = current == null || state == null
        ? null
        : fundLayout(state.snapshot, current.mainCurrency);
    if (layout == null || layout.isEmpty) {
      return EmptyState(
        icon: AppDestination.funds.icon,
        title: l10n.emptyFundsTitle,
        body: canManage ? l10n.emptyFundsOwnerBody : l10n.emptyFundsOthersBody,
        action: canManage
            ? FilledButton(onPressed: _openNew, child: Text(l10n.fundCreate))
            : null,
        padding: padding,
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (canManage) ...[
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilledButton.icon(
                onPressed: _openNew,
                icon: const Icon(Icons.add),
                label: Text(l10n.fundCreate),
              ),
            ),
            const SizedBox(height: AppSpacing.spaceSm),
          ],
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
            AccountCardGrid(
              cards: [
                for (final entry in layout.active)
                  _card(entry, language, canManage: canManage),
              ],
            ),
          if (archived != null) ...[
            const SizedBox(height: AppSpacing.spaceSm),
            AccountGroupHeader(
              key: ValueKey('account-group-header-${archived.key}'),
              title: l10n.fundsArchivedSection(archived.entries.length),
              total: archived.total,
              language: language,
              collapsed: isSectionCollapsed(archived.key, toggled),
              onToggle: () => ref
                  .read(collapsedGroupsProvider.notifier)
                  .toggle(archived.key),
            ),
            if (!isSectionCollapsed(archived.key, toggled))
              AccountCardGrid(
                cards: [
                  for (final entry in archived.entries)
                    _card(
                      entry,
                      language,
                      canManage: canManage,
                      action: canManage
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
        ],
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
