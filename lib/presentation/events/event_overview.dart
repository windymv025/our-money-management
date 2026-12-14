import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/accounts/account.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/events/event_summary.dart';
import 'package:our_money/domain/events/event_totals.dart' show EventGoldRow;
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/budgets/budget_bar.dart';
import 'package:our_money/presentation/common/money_speech.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/events/events_providers.dart';
import 'package:our_money/presentation/events/grouped_rows_sliver.dart';
import 'package:our_money/presentation/gold/gold_labels.dart';
import 'package:our_money/presentation/record/open_record_form.dart';
import 'package:our_money/presentation/record/record_form_screen.dart'
    show EventCostPrefill;
import 'package:our_money/presentation/reports/category_chart.dart'
    show ChartSlotMarker, chartSlotColor, paintChartSlot;
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';
import 'package:our_money/presentation/theme/motion.dart';

/// The Overview tab of S49 as slivers (Stories 15.2, 15.5): the
/// `event-summary` (Thu, Chi, Tổng, budget, gift money, guests), the strip
/// that reconciles the guest list with the book, the three `chart-frame`s and
/// the planned costs as a lazy group. Every number comes from
/// [eventTotalsViewProvider], worked out once per ledger change.
class EventOverviewSlivers extends ConsumerWidget {
  /// Creates the tab of [event].
  const new({super.key, required this.event});

  /// The event shown.
  final Event event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(eventTotalsViewProvider(event.id));
    if (view == null) return const SliverToBoxAdapter(child: SizedBox());
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final language = ref.watch(appLanguageProvider);
    final items = event.budgetItems;
    const gap = SliverToBoxAdapter(
      child: SizedBox(height: GroupedListTokens.groupGap),
    );
    final totals = view.totals;
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: EventSummaryCard(event: event, view: view, language: language),
        ),
        if (totals.guestGiftTotal.minor > 0 ||
            totals.cashIncome.minor > 0 ||
            view.goldRows.isNotEmpty) ...[
          gap,
          SliverToBoxAdapter(
            child: EventReconcileStrip(
              eventId: event.id,
              view: view,
              language: language,
            ),
          ),
        ],
        if (view.categoryShares.isNotEmpty) ...[
          gap,
          SliverToBoxAdapter(
            child: _CategoryChart(view: view, language: language),
          ),
        ],
        if (totals.budgetVsActual.isNotEmpty) ...[
          gap,
          SliverToBoxAdapter(
            child: _BudgetChart(view: view, language: language),
          ),
        ],
        if (view.relationRows.isNotEmpty) ...[
          gap,
          SliverToBoxAdapter(
            child: _RelationChart(view: view, language: language),
          ),
        ],
        gap,
        if (items.isEmpty)
          SliverToBoxAdapter(
            child: Text(
              l10n.eventsOverviewItemsNone,
              key: const ValueKey('event-overview-items-none'),
              style: AppTypography.bodyMd.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          )
        else
          GroupedRowsSliver(
            title: l10n.eventsBudgetItemsTitle,
            count: items.length,
            idOf: (index) => items[index].id,
            rowBuilder: (context, index) => _BudgetItemRow(
              key: ValueKey('event-overview-item-${items[index].id}'),
              item: items[index],
              language: language,
            ),
          ),
      ],
    );
  }
}

BoxDecoration _cardDecoration(BuildContext context) {
  final colors = context.appColors;
  return BoxDecoration(
    color: colors.surfaceContainerLowest,
    borderRadius: const BorderRadius.all(Radius.circular(AppRadius.lg)),
    border: Border.all(color: colors.outlineVariant),
    boxShadow: context.appElevation.level1,
  );
}

/// One line "label … value" of the summary, one item for screen readers.
class _SummaryLine extends StatelessWidget {
  const new({
    super.key,
    required this.label,
    required this.value,
    required this.spoken,
    required this.color,
    this.bold = false,
  });

  final String label;
  final String value;
  final String spoken;
  final Color color;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Semantics(
      container: true,
      label: '$label, $spoken',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.spaceXs),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                label,
                style: (bold ? AppTypography.labelLg : AppTypography.bodyMd)
                    .copyWith(
                      color: bold ? colors.onSurface : colors.onSurfaceVariant,
                    ),
              ),
            ),
            const SizedBox(width: AppSpacing.spaceSm),
            Flexible(
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: (bold ? AppTypography.headlineSm : AppTypography.bodyLg)
                    .copyWith(
                      color: color,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// DESIGN `event-summary`: Thu, Chi and the signed Tổng = Thu − Chi (never
/// "profit" or "loss": `income-text` with a `+`, `expense-text` with a `−`,
/// neutral at 0, "—" while the event has no Thu and no Chi); the budget with
/// its `budget-bar` (only when there is one); the gift money of the guest
/// list, the guests and the people who come; and a note that other members'
/// private funds are not counted.
class EventSummaryCard extends StatelessWidget {
  /// Creates the card of [event] from [view].
  const new({
    super.key,
    required this.event,
    required this.view,
    required this.language,
  });

  /// The event, for its budget.
  final Event event;

  /// The numbers.
  final EventTotalsView view;

  /// The language of the numbers.
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final totals = view.totals;
    String say(Money money) => spokenMoney(l10n, language, money);
    final net = totals.net;
    final (netText, netColor, netSpoken) = switch (view.netState) {
      SummaryNetState.none => (
        l10n.eventsSummaryNetNone,
        colors.onSurfaceVariant,
        l10n.eventsSummaryNetNone,
      ),
      _ => (
        formatSignedMoney(net, AmountTone.income, language),
        moneyColor(colors, net, AmountTone.income, neutral: colors.onSurface),
        say(net),
      ),
    };
    final budget = event.budget;
    final hasBudget = totals.budgetRemaining != null && budget != null;
    return DecoratedBox(
      key: const ValueKey('event-summary'),
      decoration: _cardDecoration(context),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.spaceMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SummaryLine(
              key: const ValueKey('event-summary-income'),
              label: l10n.eventsSummaryIncome,
              value: formatSignedMoney(
                totals.income,
                AmountTone.income,
                language,
              ),
              spoken: say(totals.income),
              color: moneyColor(
                colors,
                totals.income,
                AmountTone.income,
                neutral: colors.onSurface,
              ),
            ),
            _SummaryLine(
              key: const ValueKey('event-summary-spent'),
              label: l10n.eventsSummarySpent,
              value: formatSignedMoney(
                totals.spent,
                AmountTone.expense,
                language,
              ),
              spoken: say(totals.spent),
              color: moneyColor(
                colors,
                totals.spent,
                AmountTone.expense,
                neutral: colors.onSurface,
              ),
            ),
            _SummaryLine(
              key: const ValueKey('event-summary-net'),
              label: l10n.eventsSummaryNet,
              value: netText,
              spoken: netSpoken,
              color: netColor,
              bold: true,
            ),
            if (hasBudget) ...[
              Divider(color: colors.outlineVariant),
              _SummaryLine(
                key: const ValueKey('event-summary-budget'),
                label: l10n.eventsFieldBudget,
                value: formatMoney(budget, language),
                spoken: say(budget),
                color: colors.onSurface,
              ),
              BudgetBar(
                keyPrefix: 'event-budget-bar',
                name: l10n.eventsFieldBudget,
                limit: budget.minor,
                spent: totals.spent.minor,
                currency: budget.currency,
                language: language,
              ),
            ],
            Divider(color: colors.outlineVariant),
            _SummaryLine(
              key: const ValueKey('event-summary-gift-total'),
              label: l10n.eventsSummaryGiftTotal,
              value: formatMoney(totals.guestGiftTotal, language),
              spoken: say(totals.guestGiftTotal),
              color: colors.onSurface,
            ),
            _SummaryLine(
              key: const ValueKey('event-summary-guests'),
              label: l10n.eventsSummaryGuests,
              value: '${totals.guestCount}',
              spoken: '${totals.guestCount}',
              color: colors.onSurface,
            ),
            _SummaryLine(
              key: const ValueKey('event-summary-attendees'),
              label: l10n.eventsSummaryAttendees,
              value: '${totals.attendeeCount}',
              spoken: '${totals.attendeeCount}',
              color: colors.onSurface,
            ),
            const SizedBox(height: AppSpacing.spaceXs),
            Text(
              l10n.eventsSummaryPrivateNote,
              key: const ValueKey('event-summary-private-note'),
              style: AppTypography.bodySm.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The strip under the summary that reconciles the guest list with the
/// book: "Danh sách Khách mời: X · Đã ghi sổ: Y" and the difference. When the
/// list has more, those who may record get "Ghi phần chênh vào sổ": it opens
/// the sheet that proposes the parts (when guests gave both cash and by
/// transfer), then the Thu form filled in with the amount, the event and the
/// category used last for it. It never saves by itself. A book with more than
/// the list only says so.
class EventReconcileStrip extends ConsumerWidget {
  /// Creates the strip of event [eventId] from [view].
  const new({
    super.key,
    required this.eventId,
    required this.view,
    required this.language,
  });

  /// The event.
  final String eventId;

  /// The numbers.
  final EventTotalsView view;

  /// The language of the numbers.
  final AppLanguage language;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final totals = view.totals;
    final difference = totals.giftDifference;
    final canWrite = ref.watch(canWriteEventsProvider);
    final showCash =
        totals.guestGiftTotal.minor > 0 || totals.cashIncome.minor > 0;
    final line = l10n.eventsReconcileLine(
      formatMoney(totals.guestGiftTotal, language),
      formatMoney(totals.cashIncome, language),
    );
    final differenceText = difference.minor > 0
        ? l10n.eventsReconcileDifference(formatMoney(difference, language))
        : difference.minor < 0
        ? l10n.eventsReconcileBookedMore(
            formatMoney(
              Money(-difference.minor, difference.currency),
              language,
            ),
          )
        : l10n.eventsReconcileMatch;
    return DecoratedBox(
      key: const ValueKey('event-reconcile'),
      decoration: _cardDecoration(context),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.spaceMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showCash) ...[
              Text(
                line,
                key: const ValueKey('event-reconcile-line'),
                style: AppTypography.bodyMd.copyWith(color: colors.onSurface),
              ),
              const SizedBox(height: AppSpacing.spaceXs),
              Text(
                differenceText,
                key: const ValueKey('event-reconcile-difference'),
                style: AppTypography.labelLg.copyWith(
                  color: difference.minor > 0
                      ? colors.onSurface
                      : colors.onSurfaceVariant,
                ),
              ),
              if (difference.minor > 0 && canWrite) ...[
                const SizedBox(height: AppSpacing.spaceMd),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TonalButton.icon(
                    key: const ValueKey('event-reconcile-record'),
                    onPressed: () => unawaited(_record(context)),
                    icon: const Icon(Symbols.add_rounded),
                    label: Text(l10n.eventsReconcileRecord),
                  ),
                ),
              ],
            ],
            for (final (index, row) in view.goldRows.indexed) ...[
              if (showCash || index > 0)
                const SizedBox(height: AppSpacing.spaceMd),
              _GoldReconcile(
                eventId: eventId,
                row: row,
                accounts: view.goldAccounts[row.code] ?? const [],
                categoryId: view.lastGiftCategoryId,
                language: language,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _record(BuildContext context) async {
    final split = view.giftSplit;
    var amount = view.totals.giftDifference;
    if (split != null && split.hasChoice) {
      final chosen = await showAppModalBottomSheet<Money>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (_) => _SplitSheet(split: split, language: language),
      );
      if (chosen == null || !context.mounted) return;
      amount = chosen;
    }
    if (!context.mounted) return;
    await openRecordForm(
      context,
      kind: TransactionKind.income,
      eventId: eventId,
      eventPrefill: EventCostPrefill(
        categoryId: view.lastGiftCategoryId,
        amountMinor: amount.minor,
      ),
    );
  }
}

/// The reconcile lines of one gold type (Story 16.5): "Vàng theo danh sách:
/// 5 chỉ · Đã ghi vào Tài khoản vàng: 3 chỉ", the difference, and, for those
/// who may record, "Ghi phần vàng chênh vào sổ". It opens the Thu form on a
/// gold account of that type with the difference as the quantity, the event
/// and the category used last; nothing is saved before the user saves.
/// With no gold account of the type, the owner may create one and a recorder
/// is told to ask the owner. The widget watches only the name of its own
/// gold type.
class _GoldReconcile extends ConsumerWidget {
  const new({
    required this.eventId,
    required this.row,
    required this.accounts,
    required this.categoryId,
    required this.language,
  });

  final String eventId;
  final EventGoldRow row;
  final List<Account> accounts;
  final String? categoryId;
  final AppLanguage language;

  Future<void> _record(BuildContext context) async {
    final account = accounts.length == 1
        ? accounts.first
        : await showAppModalBottomSheet<Account>(
            context: context,
            isScrollControlled: true,
            useSafeArea: true,
            showDragHandle: true,
            builder: (_) => _GoldAccountSheet(accounts: accounts),
          );
    if (account == null || !context.mounted) return;
    await openRecordForm(
      context,
      kind: TransactionKind.income,
      eventId: eventId,
      eventPrefill: EventCostPrefill(
        categoryId: categoryId,
        amountMinor: row.difference.minor,
        accountId: account.id,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final typeName = ref.watch(
      householdGoldNamesProvider.select((names) => names[row.code]),
    );
    final canWrite = ref.watch(canWriteEventsProvider);
    final isOwner = ref.watch(
      currentHouseholdProvider.select(
        (state) => state.value?.role == HouseholdRole.owner,
      ),
    );
    final difference = row.difference;
    final absolute = Money(difference.minor.abs(), difference.currency);
    final line = l10n.eventsReconcileGoldLine(
      goldQuantityLine(row.listed, language),
      goldQuantityLine(row.recorded, language),
    );
    final spokenLine = l10n.eventsReconcileGoldLine(
      spokenGoldQuantity(l10n, language, row.listed),
      spokenGoldQuantity(l10n, language, row.recorded),
    );
    final differenceText = difference.minor > 0
        ? l10n.eventsReconcileGoldDifference(
            goldQuantityLine(absolute, language),
          )
        : difference.minor < 0
        ? l10n.eventsReconcileGoldBookedMore(
            goldQuantityLine(absolute, language),
          )
        : l10n.eventsReconcileGoldMatch;
    final spokenDifference = difference.minor > 0
        ? l10n.eventsReconcileGoldDifference(
            spokenGoldQuantity(l10n, language, absolute),
          )
        : difference.minor < 0
        ? l10n.eventsReconcileGoldBookedMore(
            spokenGoldQuantity(l10n, language, absolute),
          )
        : differenceText;
    final id = row.code;
    Widget? action;
    if (difference.minor > 0 && canWrite) {
      if (accounts.isNotEmpty) {
        action = TonalButton.icon(
          key: ValueKey('event-reconcile-gold-record-$id'),
          onPressed: () => unawaited(_record(context)),
          icon: const Icon(Symbols.add_rounded),
          label: Text(l10n.eventsReconcileGoldRecord),
        );
      } else if (isOwner) {
        action = TonalButton.icon(
          key: ValueKey('event-reconcile-gold-create-$id'),
          onPressed: () =>
              unawaited(context.push<void>(AppRoutes.newMoneyAccount)),
          icon: const Icon(Symbols.add_rounded),
          label: Text(l10n.eventsReconcileGoldCreate),
        );
      } else {
        action = Text(
          l10n.eventsReconcileGoldAsk,
          key: ValueKey('event-reconcile-gold-ask-$id'),
          style: AppTypography.bodyMd.copyWith(color: colors.onSurfaceVariant),
        );
      }
    }
    return Column(
      key: ValueKey('event-reconcile-gold-$id'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (typeName != null) ...[
          Text(
            l10n.eventsReconcileGoldHeading(typeName),
            style: AppTypography.labelLg.copyWith(color: colors.onSurface),
          ),
          const SizedBox(height: AppSpacing.spaceXs),
        ],
        Semantics(
          container: true,
          label: spokenLine,
          excludeSemantics: true,
          child: Text(
            line,
            key: ValueKey('event-reconcile-gold-line-$id'),
            style: AppTypography.bodyMd.copyWith(color: colors.onSurface),
          ),
        ),
        const SizedBox(height: AppSpacing.spaceXs),
        Semantics(
          container: true,
          label: spokenDifference,
          excludeSemantics: true,
          child: Text(
            differenceText,
            key: ValueKey('event-reconcile-gold-difference-$id'),
            style: AppTypography.labelLg.copyWith(
              color: difference.minor > 0
                  ? colors.onSurface
                  : colors.onSurfaceVariant,
            ),
          ),
        ),
        if (action != null) ...[
          const SizedBox(height: AppSpacing.spaceMd),
          Align(alignment: AlignmentDirectional.centerStart, child: action),
        ],
      ],
    );
  }
}

/// The sheet that picks the account of a gold income when the household has
/// several of the type (a gold account, or the own private gold fund of it
/// for the member). A tap closes it with that account.
class _GoldAccountSheet extends StatelessWidget {
  const new({required this.accounts});

  final List<Account> accounts;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    const radius = BorderRadius.all(Radius.circular(AppRadius.base));
    return SingleChildScrollView(
      key: const ValueKey('event-reconcile-gold-sheet'),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.spaceMd,
        0,
        AppSpacing.spaceMd,
        AppSpacing.spaceLg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.eventsReconcileGoldPickTitle,
              style: AppTypography.headlineSm.copyWith(color: colors.onSurface),
            ),
          ),
          const SizedBox(height: AppSpacing.spaceXs),
          Text(
            l10n.eventsReconcileGoldPickBody,
            style: AppTypography.bodyMd.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.spaceSm),
          for (final account in accounts)
            Semantics(
              button: true,
              label: account.name,
              excludeSemantics: true,
              onTap: () => Navigator.of(context).pop(account),
              child: FocusRing(
                borderRadius: radius,
                child: InkWell(
                  key: ValueKey('event-reconcile-gold-account-${account.id}'),
                  borderRadius: radius,
                  onTap: () => Navigator.of(context).pop(account),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: AppSpacing.minTouchTarget,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.spaceMd,
                        vertical: AppSpacing.spaceSm,
                      ),
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          account.name,
                          style: AppTypography.bodyLg.copyWith(
                            color: colors.onSurface,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The sheet that proposes the parts of the difference: the whole, what came
/// in cash and what came by transfer. A tap closes it with that amount.
class _SplitSheet extends StatelessWidget {
  const new({required this.split, required this.language});

  final GiftDifferenceSplit split;
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    Widget option(String id, String name, Money amount) {
      final text = l10n.eventsReconcileOption(
        name,
        formatMoney(amount, language),
      );
      const radius = BorderRadius.all(Radius.circular(AppRadius.base));
      return Semantics(
        button: true,
        label: l10n.eventsReconcileOption(
          name,
          spokenMoney(l10n, language, amount),
        ),
        excludeSemantics: true,
        onTap: () => Navigator.of(context).pop(amount),
        child: FocusRing(
          borderRadius: radius,
          child: InkWell(
            key: ValueKey('event-reconcile-option-$id'),
            borderRadius: radius,
            onTap: () => Navigator.of(context).pop(amount),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppSpacing.minTouchTarget,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.spaceMd,
                  vertical: AppSpacing.spaceSm,
                ),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    text,
                    style: AppTypography.bodyLg.copyWith(
                      color: colors.onSurface,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      key: const ValueKey('event-reconcile-sheet'),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.spaceMd,
        0,
        AppSpacing.spaceMd,
        AppSpacing.spaceLg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.eventsReconcileSheetTitle,
              style: AppTypography.headlineSm.copyWith(color: colors.onSurface),
            ),
          ),
          const SizedBox(height: AppSpacing.spaceXs),
          Text(
            l10n.eventsReconcileSheetBody,
            style: AppTypography.bodyMd.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.spaceSm),
          option('whole', l10n.eventsReconcileWhole, split.whole),
          if (split.offersCash)
            option('cash', l10n.eventsReconcileCash, split.cash),
          if (split.offersTransfer)
            option('transfer', l10n.eventsReconcileTransfer, split.transfer),
        ],
      ),
    );
  }
}

/// DESIGN `chart-frame`: [title] (a heading), a line of text that sums the
/// chart up and the [child]. The data of the chart is read from the rows in
/// [child], one item each (the data table for screen readers), never from the
/// drawing.
class _ChartFrame extends StatelessWidget {
  const new({
    required this.frameKey,
    required this.title,
    required this.summary,
    required this.child,
  });

  final String frameKey;
  final String title;
  final String summary;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    return DecoratedBox(
      key: ValueKey(frameKey),
      decoration: _cardDecoration(context),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.spaceMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              label: l10n.eventsChartTable(title),
              excludeSemantics: true,
              child: Text(
                title,
                style: AppTypography.labelLg.copyWith(color: colors.onSurface),
              ),
            ),
            const SizedBox(height: AppSpacing.spaceXs),
            Text(
              summary,
              key: ValueKey('$frameKey-summary'),
              style: AppTypography.bodyMd.copyWith(color: colors.onSurface),
            ),
            const SizedBox(height: AppSpacing.spaceSmMd),
            child,
          ],
        ),
      ),
    );
  }
}

/// The donut "Chi theo Danh mục": a ring of the slices in `chart-1…` order
/// (largest first, as the Reports order them) and a legend of the rows.
class _CategoryChart extends StatelessWidget {
  const new({required this.view, required this.language});

  final EventTotalsView view;
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final shares = view.categoryShares;
    final currency = view.totals.spent.currency;
    String nameOf(String id) =>
        view.categoryNames[id] ?? l10n.bookMissingCategory;
    String amountAndPercent(EventCategoryShare share) =>
        '${formatMoney(Money(share.amount, currency), language)}'
        ' · ${share.percent ?? 0}%';
    final largest = shares.first;
    return _ChartFrame(
      frameKey: 'event-chart-category',
      title: l10n.eventsChartCategoryTitle,
      summary: l10n.eventsChartCategorySummary(
        nameOf(largest.id),
        formatMoney(Money(largest.amount, currency), language),
        largest.percent ?? 0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExcludeSemantics(
            child: Center(
              child: SizedBox.square(
                dimension: _donutSize,
                child: CustomPaint(
                  key: const ValueKey('event-chart-category-donut'),
                  painter: _DonutPainter(
                    shares: shares,
                    colors: colors,
                    hatchColor: colors.surfaceContainerLowest,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.spaceSm),
          for (final share in shares)
            Semantics(
              container: true,
              excludeSemantics: true,
              label: l10n.eventsChartCategoryRow(
                nameOf(share.id),
                spokenMoney(l10n, language, Money(share.amount, currency)),
                share.percent ?? 0,
              ),
              child: Padding(
                key: ValueKey('event-chart-category-row-${share.id}'),
                padding: const EdgeInsets.symmetric(
                  vertical: AppSpacing.spaceXs,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: ChartSlotMarker(slot: share.slot),
                    ),
                    const SizedBox(width: AppSpacing.spaceSm),
                    Expanded(
                      child: Text(
                        nameOf(share.id),
                        style: AppTypography.bodyMd.copyWith(
                          color: colors.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.spaceSm),
                    Flexible(
                      child: Text(
                        amountAndPercent(share),
                        textAlign: TextAlign.end,
                        style: AppTypography.bodyMd.copyWith(
                          color: colors.onSurfaceVariant,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

const double _donutSize = 160;
const double _donutRing = 28;
const double _donutGapDegrees = 2;

/// Paints the ring: a slice per share, its width in proportion to its amount,
/// in its chart colour (hatched when the colour is taken again).
class _DonutPainter extends CustomPainter {
  const new({
    required this.shares,
    required this.colors,
    required this.hatchColor,
  });

  final List<EventCategoryShare> shares;
  final AppColors colors;
  final Color hatchColor;

  @override
  void paint(Canvas canvas, Size size) {
    final total = shares.fold(0, (sum, share) => sum + share.amount);
    if (total <= 0) return;
    final outer = Offset.zero & size;
    final inner = outer.deflate(_donutRing);
    final gap = shares.length > 1 ? _donutGapDegrees * math.pi / 180 : 0.0;
    var start = -math.pi / 2;
    for (final share in shares) {
      final sweep = 2 * math.pi * share.amount / total;
      final from = start + gap / 2;
      final length = math.max(sweep - gap, 0.001);
      final path = Path()
        ..arcTo(outer, from, length, true)
        ..arcTo(inner, from + length, -length, false)
        ..close();
      canvas
        ..save()
        ..clipPath(path);
      paintChartSlot(
        canvas,
        outer,
        color: chartSlotColor(colors, share.slot),
        hatched: share.slot.hatched,
        hatchColor: hatchColor,
      );
      canvas.restore();
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) =>
      old.colors != colors ||
      old.hatchColor != hatchColor ||
      old.shares.length != shares.length ||
      !_same(old.shares, shares);

  static bool _same(List<EventCategoryShare> a, List<EventCategoryShare> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// "Ngân sách so với thực chi" per planned category: a `budget-bar` each,
/// stacked.
class _BudgetChart extends StatelessWidget {
  const new({required this.view, required this.language});

  final EventTotalsView view;
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rows = view.totals.budgetVsActual;
    return _ChartFrame(
      frameKey: 'event-chart-budget',
      title: l10n.eventsChartBudgetTitle,
      summary: l10n.eventsChartBudgetSummary(rows.length, overPlanCount(rows)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final row in rows)
            BudgetBar(
              keyPrefix: 'event-chart-budget-${row.categoryId}',
              name:
                  view.categoryNames[row.categoryId] ??
                  l10n.bookMissingCategory,
              limit: row.planned.minor,
              spent: row.actual.minor,
              currency: row.planned.currency,
              language: language,
            ),
        ],
      ),
    );
  }
}

/// "Tiền mừng theo quan hệ": a horizontal bar per relation, in proportion to
/// what its guests gave, labelled "quan hệ · số người" with the total.
class _RelationChart extends StatelessWidget {
  const new({required this.view, required this.language});

  final EventTotalsView view;
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final rows = view.relationRows;
    String nameOf(RelationGiftRow row) =>
        row.relation.isEmpty ? l10n.eventsChartRelationNone : row.relation;
    final largest = rows.first;
    final most = math.max(largest.total.minor, 1);
    return _ChartFrame(
      frameKey: 'event-chart-relation',
      title: l10n.eventsChartRelationTitle,
      summary: l10n.eventsChartRelationSummary(
        nameOf(largest),
        formatMoney(largest.total, language),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, row) in rows.indexed)
            Semantics(
              container: true,
              excludeSemantics: true,
              label: l10n.eventsChartRelationRow(
                nameOf(row),
                row.guestCount,
                spokenMoney(l10n, language, row.total),
              ),
              child: Padding(
                key: ValueKey('event-chart-relation-row-$index'),
                padding: const EdgeInsets.symmetric(
                  vertical: AppSpacing.spaceXs,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: AppSpacing.spaceSm,
                      children: [
                        Text(
                          l10n.eventsChartRelationLabel(
                            nameOf(row),
                            row.guestCount,
                          ),
                          style: AppTypography.bodyMd.copyWith(
                            color: colors.onSurface,
                          ),
                        ),
                        Text(
                          formatMoney(row.total, language),
                          style: AppTypography.bodyMd.copyWith(
                            color: colors.onSurfaceVariant,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.spaceXs),
                    ClipRRect(
                      borderRadius: const BorderRadius.all(
                        Radius.circular(AppRadius.full),
                      ),
                      child: SizedBox(
                        height: budgetBarHeight,
                        child: ColoredBox(
                          color: colors.surfaceContainer,
                          child: FractionallySizedBox(
                            alignment: AlignmentDirectional.centerStart,
                            widthFactor: row.total.minor / most,
                            child: ColoredBox(color: colors.chart1),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _BudgetItemRow extends StatelessWidget {
  const new({super.key, required this.item, required this.language});

  final EventBudgetItem item;
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final label = item.label.isEmpty ? l10n.eventsBudgetItemsTitle : item.label;
    final amount = formatMoney(item.amount, language);
    return Semantics(
      container: true,
      label: '$label, $amount',
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: GroupedListTokens.rowMinHeight,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.spaceMd,
            vertical: AppSpacing.spaceSm,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: AppTypography.bodyLg.copyWith(color: colors.onSurface),
                ),
              ),
              const SizedBox(width: AppSpacing.spaceSm),
              Text(
                amount,
                style: AppTypography.bodyLg.copyWith(color: colors.onSurface),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
