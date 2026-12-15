import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/proposals/ai_proposal.dart';
import 'package:our_money/domain/proposals/proposal_card.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/nutrition/meal_plan_proposal_providers.dart';
import 'package:our_money/presentation/nutrition/meal_plan_proposal_views.dart';
import 'package:our_money/presentation/proposals/proposal_card_view.dart';
import 'package:our_money/presentation/proposals/proposal_edit_sheet.dart';
import 'package:our_money/presentation/proposals/proposals_providers.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/destination_page.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Key of the button "Xác nhận tất cả".
const ValueKey<String> proposalsConfirmAllKey = ValueKey(
  'proposals-confirm-all',
);

/// Key of the empty state of S42.
const ValueKey<String> proposalsEmptyKey = ValueKey('proposals-empty');

/// S42, "Đề xuất từ AI" (Story 14.4): the pending proposals of the signed-in
/// member as cards, each to confirm into the book or dismiss. On a wide
/// window it is the side panel of the settings pages like the others.
class ProposalsScreen extends StatelessWidget {
  /// Creates the screen.
  const new({super.key});

  @override
  Widget build(BuildContext context) => DestinationPage(
    destination: AppDestination.settings,
    title: AppLocalizations.of(context).proposalsTitle,
    body: (context, padding) => ProposalsBody(padding: padding),
  );
}

/// The content of S42, keeping [padding] clear of the bars.
class ProposalsBody extends ConsumerStatefulWidget {
  /// Creates the content.
  const new({super.key, this.padding = EdgeInsets.zero});

  /// Space kept clear of the bars and the window edges.
  final EdgeInsets padding;

  @override
  ConsumerState<ProposalsBody> createState() => _ProposalsBodyState();
}

class _ProposalsBodyState extends ConsumerState<ProposalsBody> {
  /// The values the member edited on a card, by proposal ID.
  final Map<String, ProposalValues> _edited = {};

  /// The proposals whose warning the member has reviewed.
  final Set<String> _reviewed = {};

  /// The proposals being written now.
  final Set<String> _busy = {};

  bool _confirmingAll = false;

  Future<Result<void, Failure>> _confirm(
    AiProposal proposal,
    CurrentHousehold household,
  ) async {
    final useCase = ref.read(confirmProposalProvider);
    final snapshot = ref.read(ledgerStateProvider).value?.snapshot;
    if (useCase == null || snapshot == null) {
      return const Err(NotFoundFailure());
    }
    final result = await useCase(
      snapshot: snapshot,
      proposal: proposal,
      canRecord: household.can(HouseholdPermission.recordTransactions),
      now: ref.read(appClockProvider)(),
      values: _edited[proposal.id],
      reviewed: _reviewed.contains(proposal.id),
      mainCurrency: household.mainCurrency,
      rates: ref.read(currencyRatesProvider).value ?? const {},
    );
    return result;
  }

  Future<void> _confirmOne(
    AiProposal proposal,
    CurrentHousehold household,
  ) async {
    if (!_busy.add(proposal.id)) return;
    setState(() {});
    final result = await _confirm(proposal, household);
    _busy.remove(proposal.id);
    if (!mounted) return;
    setState(() {});
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    switch (result) {
      case Ok():
        _edited.remove(proposal.id);
        _reviewed.remove(proposal.id);
        // The card goes with the proposal: hide it until the status shows.
        ref.read(confirmedProposalsProvider.notifier).add(proposal.id);
        messenger.showSnackBar(
          SnackBar(
            key: const ValueKey('proposal-saved-snackbar'),
            content: Text(l10n.proposalSaved),
          ),
        );
      case Err(:final error):
        messenger.showSnackBar(
          SnackBar(
            key: const ValueKey('proposal-failed-snackbar'),
            content: Text(failureMessage(l10n, error)),
          ),
        );
    }
  }

  Future<void> _confirmAll(
    List<ProposalCard> cards,
    CurrentHousehold household,
  ) async {
    if (_confirmingAll || _busy.isNotEmpty) return;
    setState(() => _confirmingAll = true);
    var done = 0;
    var skipped = 0;
    for (final card in cards) {
      if (!card.appliesInBulk || _busy.contains(card.proposal.id)) {
        skipped++;
        continue;
      }
      final result = await _confirm(card.proposal, household);
      if (!mounted) return;
      if (result.isOk) {
        done++;
        _edited.remove(card.proposal.id);
        ref.read(confirmedProposalsProvider.notifier).add(card.proposal.id);
      } else {
        skipped++;
      }
    }
    if (!mounted) return;
    setState(() => _confirmingAll = false);
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          key: const ValueKey('proposals-confirm-all-snackbar'),
          content: Text(
            skipped == 0
                ? l10n.proposalConfirmAllDone(done)
                : l10n.proposalConfirmAllPartial(done, skipped),
          ),
        ),
      );
  }

  void _dismiss(AiProposal proposal) {
    ref.read(dismissedProposalsProvider.notifier).dismiss(proposal.id);
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          key: const ValueKey('proposal-dismissed-snackbar'),
          duration: proposalUndoWindow,
          content: Text(l10n.proposalDismissedSnack),
          action: SnackBarAction(
            key: const ValueKey('proposal-undo'),
            label: l10n.proposalUndo,
            onPressed: () =>
                ref.read(dismissedProposalsProvider.notifier).undo(proposal.id),
          ),
        ),
      );
  }

  Future<void> _edit(ProposalCard card) async {
    final values = _edited[card.proposal.id] ?? card.values;
    if (values == null) return;
    final edited = await showProposalEditSheet(context, values: values);
    if (!mounted || edited == null) return;
    setState(() => _edited[card.proposal.id] = edited);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final state = ref.watch(currentHouseholdProvider);
    if (state.isLoading) {
      return Padding(
        padding: widget.padding,
        child: const Center(child: CircularProgressIndicator()),
      );
    }
    final household = shownHouseholdOf(state);
    final snapshot = ref.watch(ledgerStateProvider).value?.snapshot;
    final uid = ref.watch(ledgerScopeProvider.select((scope) => scope?.uid));
    if (household == null || uid == null) {
      return const SizedBox.shrink();
    }
    final proposals = ref.watch(visibleProposalsProvider);
    final mealPlans = ref.watch(visibleMealPlansProvider);
    // Transaction cards wait for the ledger: show nothing meanwhile rather
    // than the empty state.
    if (snapshot == null && proposals.isNotEmpty && mealPlans.isEmpty) {
      return const SizedBox.shrink();
    }
    if (proposals.isEmpty && mealPlans.isEmpty) {
      return Padding(
        padding: widget.padding,
        child: Center(
          child: Text(
            l10n.proposalsEmpty,
            key: proposalsEmptyKey,
            style: AppTypography.bodyMd.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
      );
    }
    final canRecord = household.can(HouseholdPermission.recordTransactions);
    // Meal plans need no ledger; the transaction cards wait for it.
    final cards = [
      if (snapshot != null)
        for (final proposal in proposals)
          buildProposalCard(proposal, snapshot, uid: uid, canRecord: canRecord),
    ];
    final bulk = cards.where((card) => card.appliesInBulk).length;
    return ListView(
      padding: widget.padding.add(const EdgeInsets.all(AppSpacing.spaceMd)),
      children: [
        // A meal plan is previewed on S68; "Xác nhận tất cả" skips it.
        for (final plan in mealPlans) ...[
          MealPlanProposalCard(key: mealPlanCardKey(plan.id), proposal: plan),
          const SizedBox(height: AppSpacing.spaceSm),
        ],
        if (bulk > 0 && cards.length > 1) ...[
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FilledButton.tonal(
              key: proposalsConfirmAllKey,
              onPressed: _confirmingAll
                  ? null
                  : () => unawaited(_confirmAll(cards, household)),
              child: Text(l10n.proposalConfirmAll),
            ),
          ),
          const SizedBox(height: AppSpacing.spaceSm),
        ],
        for (final card in cards) ...[
          ProposalCardView(
            key: ValueKey('proposal-card-${card.proposal.id}'),
            card: card,
            snapshot: snapshot!,
            values: _edited[card.proposal.id] ?? card.values,
            reviewed: _reviewed.contains(card.proposal.id),
            busy: _busy.contains(card.proposal.id) || _confirmingAll,
            onConfirm: () => unawaited(_confirmOne(card.proposal, household)),
            onDismiss: () => _dismiss(card.proposal),
            onEdit: () => unawaited(_edit(card)),
            onReviewed: () => setState(() => _reviewed.add(card.proposal.id)),
          ),
          const SizedBox(height: AppSpacing.spaceSm),
        ],
      ],
    );
  }
}
