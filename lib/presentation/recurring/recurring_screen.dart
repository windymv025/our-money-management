import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/recurring/recurring_rule.dart';
import 'package:our_money/domain/recurring/recurring_use_cases.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/recurring/recurring_labels.dart';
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
    final canWrite =
        shownHouseholdOf(household)
            ?.can(HouseholdPermission.recordTransactions) ??
        false;
    final snapshot = state?.snapshot ?? LedgerSnapshot();
    final rules = liveRecurringRules(snapshot);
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
    return SingleChildScrollView(
      padding: padding.copyWith(
        top: padding.top + AppSpacing.spaceSmMd,
        bottom: padding.bottom + AppSpacing.spaceXl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (canWrite) ...[
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilledButton.icon(
                key: const ValueKey('recurring-create'),
                onPressed: openNew,
                icon: const Icon(Symbols.add_rounded),
                label: Text(l10n.recurringCreate),
              ),
            ),
            const SizedBox(height: AppSpacing.spaceSm),
          ],
          for (final rule in rules)
            RecurringListRow(
              key: ValueKey('recurring-row-${rule.id}'),
              rule: rule,
              snapshot: snapshot,
              language: language,
              onTap: canWrite
                  ? () => unawaited(
                      context.push<void>(AppRoutes.editRecurring(rule.id)),
                    )
                  : null,
            ),
        ],
      ),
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
          horizontal: AppSpacing.spaceXs,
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
