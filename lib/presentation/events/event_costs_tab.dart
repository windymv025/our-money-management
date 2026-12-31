import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/events/event_link.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/day_group.dart';
import 'package:our_money/presentation/book/day_group_header.dart';
import 'package:our_money/presentation/book/transaction_row.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/money_text.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/events/events_providers.dart';
import 'package:our_money/presentation/record/open_record_form.dart';
import 'package:our_money/presentation/record/record_form_screen.dart'
    show EventCostPrefill;
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The Chi phí tab of S49 (Story 15.3), as slivers: Thu and Chi of the event
/// at the top with "Ghi khoản chi" (for those who may record), the planned
/// costs with no expense yet as dimmed rows with "Ghi vào sổ", then the
/// transactions linked to the event as `day-group`s of `transaction-row`s,
/// as the book shows them. With nothing at all it is an `EmptyState`.
///
/// The transactions are the ones the member may see: another member's
/// private fund never shows here.
class EventCostsSlivers extends ConsumerWidget {
  /// Creates the tab of [event].
  const new({super.key, required this.event});

  /// The event shown.
  final Event event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(eventCostsProvider(event.id));
    if (view == null) return const SliverToBoxAdapter(child: SizedBox());
    final l10n = AppLocalizations.of(context);
    final language = ref.watch(appLanguageProvider);
    final today = ref.watch(appTodayProvider);
    final canWrite = ref.watch(canWriteEventsProvider);
    final currency = view.income.currency;
    void addExpense() => unawaited(
      openRecordForm(context, kind: TransactionKind.expense, eventId: event.id),
    );
    final addButton = canWrite
        ? TonalButton.icon(
            key: const ValueKey('event-costs-add'),
            onPressed: addExpense,
            icon: const Icon(Symbols.add_rounded),
            label: Text(l10n.eventsCostsAddExpense),
          )
        : null;
    if (view.isEmpty) {
      return SliverToBoxAdapter(
        child: EmptyState(
          key: const ValueKey('event-costs-empty'),
          icon: Symbols.receipt_long_rounded,
          title: l10n.eventsCostsEmptyTitle,
          body: l10n.eventsCostsEmptyBody,
          action: addButton,
        ),
      );
    }
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: _TotalsCard(
            income: view.income,
            spent: view.spent,
            language: language,
            action: addButton,
          ),
        ),
        if (view.planned.isNotEmpty) ...[
          const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.spaceMd)),
          SliverToBoxAdapter(
            child: _PlannedGroup(
              eventId: event.id,
              planned: view.planned,
              language: language,
              canWrite: canWrite,
            ),
          ),
        ],
        if (view.days.isNotEmpty)
          SliverList.builder(
            itemCount: view.days.length,
            findChildIndexCallback: (key) {
              if (key is! ValueKey<String>) return null;
              for (var i = 0; i < view.days.length; i++) {
                if ('event-costs-group-${view.days[i].day.iso}' == key.value) {
                  return i;
                }
              }
              return null;
            },
            itemBuilder: (context, index) {
              final day = view.days[index];
              return Padding(
                key: ValueKey('event-costs-group-${day.day.iso}'),
                padding: const EdgeInsets.only(top: DayGroup.dayGroupGap),
                child: DayGroup(
                  header: DayGroupHeader(
                    day: day.day,
                    today: today,
                    income: day.income,
                    expense: day.expense,
                    currency: currency,
                    language: language,
                    showMonth: true,
                  ),
                  rows: [
                    for (final entry in day.entries)
                      KeyedSubtree(
                        key: ValueKey(
                          'event-costs-row-${entry.transaction.id}',
                        ),
                        child: TransactionRow(
                          entry: entry,
                          moment: TransactionRowMoment.none,
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }
}

/// Thu and Chi of the event, one beside the other, with [action] under them.
class _TotalsCard extends StatelessWidget {
  const new({
    required this.income,
    required this.spent,
    required this.language,
    required this.action,
  });

  final Money income;
  final Money spent;
  final AppLanguage language;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    const radius = BorderRadius.all(Radius.circular(AppRadius.lg));
    Widget cell(String label, Money money, AmountTone tone, Key key) =>
        Expanded(
          child: Semantics(
            container: true,
            label: '$label, ${formatMoney(money, language)}',
            excludeSemantics: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AppTypography.labelMd.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                MoneyText(
                  money,
                  key: key,
                  language: language,
                  tone: tone,
                  style: AppTypography.currencyBody.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        borderRadius: radius,
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.spaceMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                cell(
                  l10n.eventsCostsIncomeLabel,
                  income,
                  AmountTone.income,
                  const ValueKey('event-costs-income'),
                ),
                const SizedBox(width: AppSpacing.spaceMd),
                cell(
                  l10n.eventsCostsSpentLabel,
                  spent,
                  AmountTone.expense,
                  const ValueKey('event-costs-spent'),
                ),
              ],
            ),
            if (action != null) ...[
              const SizedBox(height: AppSpacing.spaceMd),
              Align(alignment: AlignmentDirectional.centerStart, child: action),
            ],
          ],
        ),
      ),
    );
  }
}

/// The planned costs with no expense yet: dimmed rows "tên" and "Dự kiến ·
/// số tiền", with "Ghi vào sổ" for those who may record. A row has no
/// opacity layer: its text colours are dimmed.
class _PlannedGroup extends StatelessWidget {
  const new({
    required this.eventId,
    required this.planned,
    required this.language,
    required this.canWrite,
  });

  final String eventId;
  final List<PlannedEventCost> planned;
  final AppLanguage language;
  final bool canWrite;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    const radius = BorderRadius.all(Radius.circular(AppRadius.lg));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(
            start: GroupedListTokens.titleInset,
            bottom: AppSpacing.spaceSm,
          ),
          child: Semantics(
            header: true,
            child: Text(
              l10n.eventsCostsPlannedHeading,
              style: AppTypography.groupTitle.copyWith(
                color: colors.groupTitle,
              ),
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surfaceContainerLowest,
            borderRadius: radius,
          ),
          child: ClipRRect(
            borderRadius: radius,
            child: Column(
              children: [
                for (final (index, cost) in planned.indexed) ...[
                  if (index > 0)
                    Divider(
                      height: GroupedListTokens.dividerHeight,
                      thickness: GroupedListTokens.dividerHeight,
                      color: colors.outlineVariant,
                    ),
                  _PlannedRow(
                    key: ValueKey('event-planned-${cost.itemId}'),
                    eventId: eventId,
                    cost: cost,
                    language: language,
                    canWrite: canWrite,
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _PlannedRow extends StatelessWidget {
  const new({
    super.key,
    required this.eventId,
    required this.cost,
    required this.language,
    required this.canWrite,
  });

  final String eventId;
  final PlannedEventCost cost;
  final AppLanguage language;
  final bool canWrite;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final amount = formatMoney(cost.amount, language);
    // Dimmed by colour, not by an opacity layer.
    final dimmed = colors.onSurface.withValues(alpha: 0.6);
    final dimmedSecondary = colors.onSurfaceVariant.withValues(alpha: 0.8);
    final label = cost.label.trim().isEmpty
        ? l10n.eventsCostsPlannedHeading
        : cost.label;
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: TransactionRowTokens.minHeight,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: AppSpacing.spaceSmMd,
          horizontal: AppSpacing.spaceMd,
        ),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                container: true,
                label: l10n.eventsCostsPlannedSpoken(label, amount),
                excludeSemantics: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: AppTypography.labelLg.copyWith(color: dimmed),
                    ),
                    Text(
                      l10n.eventsCostsPlannedRow(amount),
                      style: AppTypography.bodySm.copyWith(
                        color: dimmedSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (canWrite) ...[
              const SizedBox(width: AppSpacing.spaceSm),
              TextButton(
                key: ValueKey('event-planned-record-${cost.itemId}'),
                onPressed: () => unawaited(
                  openRecordForm(
                    context,
                    kind: TransactionKind.expense,
                    eventId: eventId,
                    eventPrefill: EventCostPrefill(
                      note: cost.label.trim(),
                      categoryId: cost.categoryId,
                      amountMinor: cost.amount.minor,
                    ),
                  ),
                ),
                child: Semantics(
                  label: l10n.eventsCostsRecordPlannedLabel(label),
                  excludeSemantics: true,
                  child: Text(l10n.eventsCostsRecordPlanned),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
