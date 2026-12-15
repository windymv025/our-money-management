import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/domain/recurring/recurring_rule.dart';
import 'package:our_money/domain/recurring/upcoming_occurrences.dart'
    show UpcomingOccurrence;
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/amount/amount_input.dart';
import 'package:our_money/presentation/amount/amount_input_controller.dart';
import 'package:our_money/presentation/amount/amount_keypad.dart';
import 'package:our_money/presentation/book/book_providers.dart'
    show ledgerNamesProvider;
import 'package:our_money/presentation/common/confirm_dialog.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/grouped_list.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/record/record_form_screen.dart'
    show amountToneOf;
import 'package:our_money/presentation/recurring/recurring_labels.dart';
import 'package:our_money/presentation/recurring/recurring_providers.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/templates/template_labels.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';

/// The content of S32, for `DestinationPage(body:)`.
Widget recurringBody(BuildContext context, EdgeInsets padding) =>
    RecurringBody(padding: padding);

/// Minimum height of a recurring rule row.
const double recurringRowMinHeight = 56;

/// S32, the recurring rules of the household (Story 8.1), in the order of
/// [liveRecurringRules]: one row per rule with the round icon of its kind,
/// what it is, its amount and account, and its schedule.
///
/// A member who may record transactions (the owner and editors whose writes
/// are not locked) gets "Tạo giao dịch định kỳ" and rows that open the
/// form. Viewers and locked editors only read: no button, and a tap on a
/// row does nothing. With no rule, an empty state says what the list is,
/// with the create button when the member may record.
///
/// A progress ring shows until the ledger has loaded.
class RecurringBody extends ConsumerWidget {
  /// Creates S32's content, keeping [padding] clear of the bars.
  const new({super.key, this.padding = EdgeInsets.zero});

  /// Space kept clear of the bars and the window edges.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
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
    final canWrite =
        shownHouseholdOf(household)
            ?.can(HouseholdPermission.recordTransactions) ??
        false;
    final rules = ref.watch(recurringRulesProvider).items;
    void openNew() => unawaited(context.push<void>(AppRoutes.newRecurring));

    if (rules.isEmpty) {
      return EmptyState(
        key: const ValueKey('recurring-empty'),
        icon: AppDestination.recurring.icon,
        title: l10n.recurringEmptyTitle,
        body: l10n.recurringEmptyBody,
        padding: padding,
        action: canWrite
            ? FilledButton(
                key: const ValueKey('recurring-create'),
                onPressed: openNew,
                child: Text(l10n.recurringCreate),
              )
            : null,
      );
    }

    final language = ref.watch(appLanguageProvider);
    final snapshot = ref.watch(ledgerNamesProvider).snapshot;
    final upcoming = ref.watch(upcomingRecurringProvider).items;
    const dividerInset =
        GroupedListTokens.textInset + GroupedListTokens.leadingSlot;
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: padding.copyWith(
            top: padding.top + AppSpacing.spaceSmMd,
            bottom: padding.bottom + AppSpacing.spaceXl,
          ),
          sliver: SliverMainAxisGroup(
            slivers: [
              if (canWrite)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.spaceSm),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: FilledButton.icon(
                        key: const ValueKey('recurring-create'),
                        onPressed: openNew,
                        icon: const Icon(Symbols.add_rounded),
                        label: Text(l10n.recurringCreate),
                      ),
                    ),
                  ),
                ),
              GroupedListSliver(
                dividerInsetStart: dividerInset,
                rowCount: rules.length,
                rowBuilder: (context, index) {
                  final rule = rules[index];
                  return RecurringListRow(
                    key: ValueKey('recurring-row-${rule.id}'),
                    rule: rule,
                    snapshot: snapshot,
                    language: language,
                    onTap: canWrite
                        ? () => unawaited(
                            context.push<void>(
                              AppRoutes.editRecurring(rule.id),
                            ),
                          )
                        : null,
                  );
                },
              ),
              if (upcoming.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(
                      top: GroupedListTokens.groupGap,
                    ),
                    child: GroupedListHeading(l10n.recurringUpcomingTitle),
                  ),
                ),
                GroupedListSliver(
                  dividerInsetStart: dividerInset,
                  rowCount: upcoming.length,
                  rowBuilder: (context, index) {
                    final occurrence = upcoming[index];
                    return _UpcomingRow(
                      key: ValueKey(
                        'recurring-upcoming-${occurrence.transactionId}',
                      ),
                      occurrence: occurrence,
                      snapshot: snapshot,
                      language: language,
                      canWrite: canWrite,
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// One coming occurrence: its day, what it is and its amount; members who
/// may record also get "Bỏ qua lần này" and "Sửa lần này".
class _UpcomingRow extends ConsumerWidget {
  const new({
    super.key,
    required this.occurrence,
    required this.snapshot,
    required this.language,
    required this.canWrite,
  });

  final UpcomingOccurrence occurrence;
  final LedgerSnapshot snapshot;
  final AppLanguage language;
  final bool canWrite;

  Future<Map<String, String>> _rates(WidgetRef ref) => ref
      .read(currencyRatesProvider.future)
      .timeout(const Duration(seconds: 5), onTimeout: () => const {})
      .catchError((Object _) => const <String, String>{});

  void _report(BuildContext context, bool ok, {String? done}) {
    final text = ok
        ? done
        : AppLocalizations.of(context).recurringOccurrenceError;
    if (text == null) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _skip(BuildContext context, WidgetRef ref) async {
    final useCases = ref.read(recurringOccurrenceUseCasesProvider);
    final current = ref.read(ledgerStateProvider).value?.snapshot ?? snapshot;
    final done = AppLocalizations.of(context).recurringOccurrenceSkipped;
    if (useCases == null) {
      _report(context, false);
      return;
    }
    final result = await useCases.skip(
      snapshot: current,
      ruleId: occurrence.rule.id,
      day: occurrence.day,
      rates: await _rates(ref),
    );
    if (!context.mounted) return;
    _report(context, result.isOk, done: done);
  }

  Future<void> _edit(BuildContext context, WidgetRef ref) async {
    final changed = await showDialog<({Money amount, String note})>(
      context: context,
      builder: (context) =>
          _EditOccurrenceDialog(rule: occurrence.rule, language: language),
    );
    if (changed == null || !context.mounted) return;
    final useCases = ref.read(recurringOccurrenceUseCasesProvider);
    final current = ref.read(ledgerStateProvider).value?.snapshot ?? snapshot;
    if (useCases == null) {
      _report(context, false);
      return;
    }
    final result = await useCases.edit(
      snapshot: current,
      ruleId: occurrence.rule.id,
      day: occurrence.day,
      amount: changed.amount,
      note: changed.note,
      rates: await _rates(ref),
    );
    if (!context.mounted) return;
    _report(context, result.isOk);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final rule = occurrence.rule;
    final day = occurrence.day;
    final dayText = formatDay(day.year, day.month, day.day, language);
    final title = recurringTitle(l10n, snapshot, rule);
    final amount = formatMoney(rule.amount, language);
    final suffix = '${rule.id}-${day.iso}';
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.spaceMd,
        vertical: AppSpacing.spaceXs,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            label: '$dayText, $title, $amount',
            excludeSemantics: true,
            child: Row(
              children: [
                TemplateKindIcon(rule.kind),
                const SizedBox(width: AppSpacing.spaceSmMd),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppTypography.bodyLg.copyWith(
                          color: colors.onSurface,
                        ),
                      ),
                      Text(
                        dayText,
                        style: AppTypography.bodySm.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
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
          if (canWrite)
            Wrap(
              alignment: WrapAlignment.end,
              children: [
                TextButton(
                  key: ValueKey('recurring-skip-$suffix'),
                  onPressed: () => unawaited(_skip(context, ref)),
                  child: Text(l10n.recurringSkipOccurrence),
                ),
                TextButton(
                  key: ValueKey('recurring-edit-occurrence-$suffix'),
                  onPressed: () => unawaited(_edit(context, ref)),
                  child: Text(l10n.recurringEditOccurrence),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// The dialog of "Sửa lần này": the amount (with its keypad) and the note of
/// one occurrence. Pops the new amount and note, or `null` on cancel.
class _EditOccurrenceDialog extends StatefulWidget {
  const new({required this.rule, required this.language});

  final RecurringRule rule;
  final AppLanguage language;

  @override
  State<_EditOccurrenceDialog> createState() => _EditOccurrenceDialogState();
}

class _EditOccurrenceDialogState extends State<_EditOccurrenceDialog> {
  late final AmountInputController _amount = AmountInputController(
    currency: widget.rule.amount.currency,
    initial: widget.rule.amount,
  );
  late final TextEditingController _note = TextEditingController(
    text: widget.rule.note,
  );
  final FocusNode _amountFocus = FocusNode(debugLabel: 'Occurrence amount');

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    _amountFocus.dispose();
    super.dispose();
  }

  void _save() {
    if (_amount.evaluation case Ok(:final value)) {
      Navigator.of(context).pop((amount: value.money, note: _note.text));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ConfirmDialog(
      title: l10n.recurringEditOccurrence,
      body: '',
      status: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AmountInput(
            key: const ValueKey('recurring-occurrence-amount'),
            controller: _amount,
            language: widget.language,
            tone: amountToneOf(widget.rule.kind),
            focusNode: _amountFocus,
            autofocus: true,
            label: l10n.recurringFormAmountLabel,
            onSubmitted: _save,
          ),
          const SizedBox(height: AppSpacing.spaceSm),
          TextField(
            key: const ValueKey('recurring-occurrence-note'),
            controller: _note,
            decoration: InputDecoration(labelText: l10n.recordNoteLabel),
          ),
          const SizedBox(height: AppSpacing.spaceSm),
          AmountKeypad(controller: _amount, language: widget.language),
        ],
      ),
      actions: [
        TextButton(
          key: const ValueKey('recurring-occurrence-cancel'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        ListenableBuilder(
          listenable: _amount,
          builder: (context, _) => TextButton(
            key: const ValueKey('recurring-occurrence-save'),
            onPressed: _amount.evaluation.isOk ? _save : null,
            child: Text(l10n.commonSave),
          ),
        ),
      ],
    );
  }
}

/// One rule in the S32 list: the round icon of its kind, what it is
/// (`body-lg`), its amount and account, and its schedule (`body-sm`,
/// `on-surface-variant`), read as one sentence. A tap calls [onTap]; with no
/// [onTap] the row is plain.
class RecurringListRow extends StatelessWidget {
  /// Creates the row of [rule].
  const new({
    super.key,
    required this.rule,
    required this.snapshot,
    required this.language,
    this.onTap,
  });

  /// The rule shown.
  final RecurringRule rule;

  /// The ledger the names come from.
  final LedgerSnapshot snapshot;

  /// The language of the amount and the day.
  final AppLanguage language;

  /// Opens the rule form, or `null`.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final title = recurringTitle(l10n, snapshot, rule);
    final detail = recurringDetail(l10n, language, snapshot, rule);
    final schedule = recurringScheduleText(l10n, language, rule);
    const radius = BorderRadius.all(Radius.circular(AppRadius.base));
    final content = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: recurringRowMinHeight),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.spaceMd,
          vertical: AppSpacing.spaceSm,
        ),
        child: Row(
          children: [
            TemplateKindIcon(rule.kind),
            const SizedBox(width: AppSpacing.spaceSmMd),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: AppTypography.bodyLg.copyWith(
                      color: colors.onSurface,
                    ),
                  ),
                  Text(
                    detail,
                    style: AppTypography.bodySm.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    schedule,
                    style: AppTypography.bodySm.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    final onTap = this.onTap;
    return Semantics(
      label: recurringSpokenLabel(l10n, language, snapshot, rule),
      button: onTap != null,
      onTap: onTap,
      excludeSemantics: true,
      child: onTap == null
          ? content
          : Material(
              type: MaterialType.transparency,
              child: FocusRing(
                borderRadius: radius,
                child: InkWell(
                  onTap: onTap,
                  borderRadius: radius,
                  child: content,
                ),
              ),
            ),
    );
  }
}
