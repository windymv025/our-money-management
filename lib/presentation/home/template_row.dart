import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/templates/template.dart';
import 'package:our_money/domain/templates/template_layout.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/record/open_record_form.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/templates/template_labels.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';

/// Minimum height of a template chip (DESIGN `template-chip` `minHeight`).
const double templateChipMinHeight = 56;

/// The widest a template chip gets, so the next one peeks in at the edge.
const double templateChipMaxWidth = 240;

/// Home's "Mẫu giao dịch" (Story 3.14, FR-16), right after "Ghi nhanh" and
/// shown only to a member who may record transactions: the heading with
/// "Sửa" (to S31) next to it, then one [TemplateChip] per template
/// ([liveTemplates]) in a row that scrolls sideways, 8 apart. On an
/// expanded window ‹ and › scroll it by one view, each off at its end.
/// With no template, one "Tạo Mẫu" button opens the template form.
///
/// A chip opens S11 filled from its template ([openRecordForm]); the focus
/// comes back to the chip when the form closes.
class HomeTemplates extends ConsumerStatefulWidget {
  /// Creates the section.
  const new({super.key});

  @override
  ConsumerState<HomeTemplates> createState() => _HomeTemplatesState();
}

class _HomeTemplatesState extends ConsumerState<HomeTemplates> {
  final ScrollController _scroll = ScrollController();
  final Map<String, FocusNode> _focusNodes = {};

  @override
  void dispose() {
    _scroll.dispose();
    for (final node in _focusNodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  /// The focus of the chip of template [id], kept while the chip shows.
  FocusNode _focusOf(String id) => _focusNodes.putIfAbsent(
    id,
    () => FocusNode(debugLabel: 'template-chip-$id'),
  );

  /// Drops the focus nodes of templates no longer shown.
  void _prune(Iterable<String> ids) {
    final shown = ids.toSet();
    final gone = [
      for (final id in _focusNodes.keys)
        if (!shown.contains(id)) id,
    ];
    for (final id in gone) {
      // Disposed after the frame: the chip that used it is still mounted.
      final node = _focusNodes.remove(id)!;
      WidgetsBinding.instance.addPostFrameCallback((_) => node.dispose());
    }
  }

  void _open(TransactionTemplate template) => unawaited(
    openRecordForm(
      context,
      kind: template.kind,
      templateId: template.id,
      returnFocus: _focusOf(template.id),
    ),
  );

  /// Scrolls by one view, back when [forward] is false.
  void _page({required bool forward}) {
    if (!_scroll.hasClients) return;
    final position = _scroll.position;
    final target =
        (position.pixels +
                (forward
                    ? position.viewportDimension
                    : -position.viewportDimension))
            .clamp(position.minScrollExtent, position.maxScrollExtent);
    _scroll.animateTo(
      target,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final ledger = ref.watch(ledgerStateProvider).value;
    // Until the ledger has loaded, the heading only: an empty snapshot
    // would flash "Tạo Mẫu" where the chips will be.
    final loaded = ledger != null && ledger.loaded;
    final snapshot = ledger?.snapshot ?? LedgerSnapshot();
    final language = ref.watch(appLanguageProvider);
    final templates = liveTemplates(snapshot);
    _prune(templates.map((template) => template.id));
    final expanded = windowClassOf(context) == WindowClass.expanded;

    final heading = Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.spaceSm,
      children: [
        Semantics(
          header: true,
          child: Text(
            l10n.navTemplates,
            style: AppTypography.labelLg.copyWith(color: colors.onSurface),
          ),
        ),
        TextButton(
          key: const ValueKey('home-templates-edit'),
          onPressed: () => context.go(AppRoutes.templates),
          child: Text(l10n.templatesEdit),
        ),
      ],
    );

    final Widget? content;
    if (!loaded) {
      content = null;
    } else if (templates.isEmpty) {
      content = Align(
        alignment: AlignmentDirectional.centerStart,
        child: TonalButton.icon(
          key: const ValueKey('home-templates-create'),
          onPressed: () => unawaited(context.push<void>(AppRoutes.newTemplate)),
          icon: const Icon(Symbols.add_rounded),
          label: Text(l10n.templateCreate),
        ),
      );
    } else {
      final row = SingleChildScrollView(
        key: const ValueKey('home-templates-row'),
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        // Room for the chips' shadow.
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.spaceXs),
        // Kept: a scroll view has no height to stretch the chips to.
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, template) in templates.indexed) ...[
                if (index > 0) const SizedBox(width: AppSpacing.spaceSm),
                TemplateChip(
                  key: ValueKey('template-chip-${template.id}'),
                  template: template,
                  snapshot: snapshot,
                  language: language,
                  focusNode: _focusOf(template.id),
                  onPressed: () => _open(template),
                ),
              ],
            ],
          ),
        ),
      );
      content = expanded
          ? _PagedRow(controller: _scroll, onPage: _page, child: row)
          : row;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        heading,
        if (content != null) ...[content],
      ],
    );
  }
}

/// The template row of an expanded window: ‹ before it and › after it,
/// each scrolling one view and off at its end of [controller].
class _PagedRow extends StatefulWidget {
  const new({
    required this.controller,
    required this.onPage,
    required this.child,
  });

  final ScrollController controller;
  final void Function({required bool forward}) onPage;
  final Widget child;

  @override
  State<_PagedRow> createState() => _PagedRowState();
}

class _PagedRowState extends State<_PagedRow> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
    // The extent is known only once the row is laid out.
    WidgetsBinding.instance.addPostFrameCallback((_) => _changed());
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = widget.controller;
    final position = controller.hasClients ? controller.position : null;
    final ready = position != null && position.hasContentDimensions;
    final canBack = ready && position.pixels > position.minScrollExtent;
    final canForward = ready && position.pixels < position.maxScrollExtent;
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (_) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _changed());
        return false;
      },
      child: Row(
        children: [
          IconButton(
            key: const ValueKey('home-templates-prev'),
            tooltip: l10n.templatesPrevious,
            onPressed: canBack ? () => widget.onPage(forward: false) : null,
            icon: const Icon(Symbols.chevron_left_rounded),
          ),
          Expanded(child: widget.child),
          IconButton(
            key: const ValueKey('home-templates-next'),
            tooltip: l10n.templatesNext,
            onPressed: canForward ? () => widget.onPage(forward: true) : null,
            icon: const Icon(Symbols.chevron_right_rounded),
          ),
        ],
      ),
    );
  }
}

/// DESIGN `template-chip`: on `surface-container-lowest` with `md` corners
/// and the `level-1` shadow (none in dark mode), at least
/// [templateChipMinHeight] tall, the round icon of the template's kind
/// ([TemplateKindIcon]), its name (`label-lg`) and its detail line
/// (`label-md`, `on-surface-variant`, [templateDetail]). One button, read
/// as one sentence ([templateSpokenLabel]).
class TemplateChip extends StatelessWidget {
  /// Creates the chip of [template].
  const new({
    super.key,
    required this.template,
    required this.snapshot,
    required this.language,
    required this.onPressed,
    this.focusNode,
  });

  /// The template.
  final TransactionTemplate template;

  /// The ledger the account names come from.
  final LedgerSnapshot snapshot;

  /// The language of the amount.
  final AppLanguage language;

  /// Opens S11 from the template.
  final VoidCallback onPressed;

  /// The focus of the chip, given back when the form closes.
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final detail = templateDetail(l10n, language, snapshot, template);
    const radius = BorderRadius.all(Radius.circular(AppRadius.md));
    return Semantics(
      label: templateSpokenLabel(l10n, language, snapshot, template),
      button: true,
      onTap: onPressed,
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: templateChipMinHeight,
          maxWidth: templateChipMaxWidth,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            boxShadow: context.appElevation.level1,
          ),
          child: FocusRing(
            borderRadius: radius,
            child: Material(
              color: colors.surfaceContainerLowest,
              borderRadius: radius,
              child: InkWell(
                onTap: onPressed,
                focusNode: focusNode,
                borderRadius: radius,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.spaceMd,
                    vertical: AppSpacing.spaceSm,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TemplateKindIcon(template.kind),
                      const SizedBox(width: AppSpacing.spaceSmMd),
                      Flexible(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              template.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.labelLg.copyWith(
                                color: colors.onSurface,
                              ),
                            ),
                            if (detail.isNotEmpty)
                              Text(
                                detail,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.labelMd.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
