import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/templates/template.dart';
import 'package:our_money/domain/templates/template_layout.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/book/book_providers.dart'
    show ledgerNamesProvider;
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/grouped_list.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/templates/template_labels.dart';
import 'package:our_money/presentation/templates/templates_providers.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';

/// The content of S31, for `DestinationPage(body:)`.
Widget templatesBody(BuildContext context, EdgeInsets padding) =>
    TemplatesBody(padding: padding);

/// Minimum height of a template row.
const double templateRowMinHeight = 56;

/// S31, the transaction templates of the household (FR-16), in the order
/// of [liveTemplates]: one row per template with the round icon of its
/// kind, its name and its detail line ([templateDetail]).
///
/// A member who may record transactions (the owner and editors whose
/// writes are not locked) gets "Tạo Mẫu" and rows that open the template
/// form. Viewers and locked editors only read: no button, and a tap on a
/// row does nothing. With no template, an empty state says what templates
/// are for, with "Tạo Mẫu" when the member may record.
///
/// A progress ring shows until the ledger has loaded.
class TemplatesBody extends ConsumerWidget {
  /// Creates S31's content, keeping [padding] clear of the bars.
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
    final templates = ref.watch(templateListProvider).items;
    void openNew() => unawaited(context.push<void>(AppRoutes.newTemplate));

    if (templates.isEmpty) {
      return EmptyState(
        key: const ValueKey('templates-empty'),
        icon: AppDestination.templates.icon,
        title: l10n.templatesEmptyTitle,
        body: l10n.templatesEmptyBody,
        padding: padding,
        action: canWrite
            ? FilledButton(
                key: const ValueKey('templates-create'),
                onPressed: openNew,
                child: Text(l10n.templateCreate),
              )
            : null,
      );
    }

    final language = ref.watch(appLanguageProvider);
    final snapshot = ref.watch(ledgerNamesProvider).snapshot;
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
                        key: const ValueKey('templates-create'),
                        onPressed: openNew,
                        icon: const Icon(Symbols.add_rounded),
                        label: Text(l10n.templateCreate),
                      ),
                    ),
                  ),
                ),
              GroupedListSliver(
                dividerInsetStart:
                    GroupedListTokens.textInset + GroupedListTokens.leadingSlot,
                rowCount: templates.length,
                rowBuilder: (context, index) {
                  final template = templates[index];
                  return TemplateListRow(
                    key: ValueKey('template-row-${template.id}'),
                    template: template,
                    snapshot: snapshot,
                    language: language,
                    onTap: canWrite
                        ? () => unawaited(
                            context.push<void>(
                              AppRoutes.editTemplate(template.id),
                            ),
                          )
                        : null,
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// One template in the S31 list: the round icon of its kind, its name
/// (`body-lg`) and its detail line (`body-sm`, `on-surface-variant`), read
/// as one sentence. A tap calls [onTap]; with no [onTap] the row is plain.
class TemplateListRow extends StatelessWidget {
  /// Creates the row of [template].
  const new({
    super.key,
    required this.template,
    required this.snapshot,
    required this.language,
    this.onTap,
  });

  /// The template shown.
  final TransactionTemplate template;

  /// The ledger the account names come from.
  final LedgerSnapshot snapshot;

  /// The language of the amount.
  final AppLanguage language;

  /// Opens the template form, or `null`.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final detail = templateDetail(l10n, language, snapshot, template);
    const radius = BorderRadius.all(Radius.circular(AppRadius.base));
    final content = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: templateRowMinHeight),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.spaceMd,
          vertical: AppSpacing.spaceSm,
        ),
        child: Row(
          children: [
            TemplateKindIcon(template.kind),
            const SizedBox(width: AppSpacing.spaceSmMd),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    template.name,
                    style: AppTypography.bodyLg.copyWith(
                      color: colors.onSurface,
                    ),
                  ),
                  if (detail.isNotEmpty)
                    Text(
                      detail,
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
      label: templateSpokenLabel(l10n, language, snapshot, template),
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
