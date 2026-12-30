import 'dart:async';

import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/confirm_dialog.dart';
import 'package:our_money/presentation/record/record_pickers.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/motion.dart';

/// The sentences a scope note explains in its sheet, from the most to the
/// least important: what the figures leave out, then the fee rule and, while
/// adjustment transactions are left out, that too.
List<String> scopeNoteSentences(
  AppLocalizations l10n, {
  bool privateFundsOnly = false,
  bool adjustmentsExcluded = false,
}) => [
  if (privateFundsOnly)
    '${l10n.homePeriodScopePrivateFunds}.'
  else ...[
    l10n.scopeNoteSentence(
      l10n.homePeriodScopeTransfers,
      l10n.homePeriodScopePrivateFunds,
    ),
    l10n.scopeNoteFees,
  ],
  if (adjustmentsExcluded) l10n.scopeNoteAdjustmentsExcluded,
];

/// DESIGN `scope-note`: the one-line caption that every total with a scope
/// carries ("Không gồm Chuyển khoản, Tài khoản riêng người khác") and the
/// `info` button next to it. It always shows, also for a household without
/// private funds (FR-13). The caption wraps with larger text, never cut; screen
/// readers read the full sentence ([scopeNoteSentences]) instead of it.
///
/// The button ("Giải thích con số", 48 touch target) opens the sheet "Con số
/// này gồm gì" (a dialog on an expanded window) with the full sentences;
/// closing it gives the focus back to the button.
///
/// With [privateFundsOnly] (the budgets) the caption leaves out the
/// transfers. With [adjustmentsExcluded] a second line and the sheet say that
/// adjustment transactions are left out of the figures.
class ScopeNote extends StatefulWidget {
  /// Creates the note.
  const new({
    super.key,
    this.privateFundsOnly = false,
    this.adjustmentsExcluded = false,
    this.onHero = false,
  });

  /// Whether the note sits on a dark `HeroCard`: the caption and the button
  /// are white at 80% (DESIGN `hero-card`).
  final bool onHero;

  /// Whether the figures count transfers anyway, so only the private funds
  /// are left out (the budgets).
  final bool privateFundsOnly;

  /// Whether adjustment transactions are left out of the figures.
  final bool adjustmentsExcluded;

  @override
  State<ScopeNote> createState() => _ScopeNoteState();
}

class _ScopeNoteState extends State<ScopeNote> {
  final FocusNode _info = FocusNode(debugLabel: 'scope-note-info');
  bool _opening = false;

  @override
  void dispose() {
    _info.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    if (_opening) return;
    _opening = true;
    final l10n = AppLocalizations.of(context);
    final sentences = scopeNoteSentences(
      l10n,
      privateFundsOnly: widget.privateFundsOnly,
      adjustmentsExcluded: widget.adjustmentsExcluded,
    );
    try {
      if (windowClassOf(context) == WindowClass.expanded) {
        await showDialog<void>(
          context: context,
          builder: (dialogContext) => ConfirmDialog(
            title: l10n.scopeNoteSheetTitle,
            body: sentences.join('\n\n'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: Text(l10n.commonClose),
              ),
            ],
          ),
        );
      } else {
        await showAppModalBottomSheet<void>(
          context: context,
          useRootNavigator: true,
          isScrollControlled: true,
          useSafeArea: true,
          constraints: pickerSheetConstraintsOf(context),
          builder: (_) => _ScopeSheet(
            title: l10n.scopeNoteSheetTitle,
            sentences: sentences,
          ),
        );
      }
    } finally {
      _opening = false;
    }
    if (mounted) _info.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final color = widget.onHero
        ? heroForeground.withValues(alpha: HeroCardTokens.eyebrowOpacity)
        : colors.onSurfaceVariant;
    final style = AppTypography.bodySm.copyWith(color: color);
    final sentences = scopeNoteSentences(
      l10n,
      privateFundsOnly: widget.privateFundsOnly,
      adjustmentsExcluded: widget.adjustmentsExcluded,
    );
    return Row(
      key: const ValueKey('scope-note'),
      children: [
        Expanded(
          child: Semantics(
            container: true,
            label: [
              sentences.first,
              if (widget.adjustmentsExcluded) sentences.last,
            ].join(' '),
            excludeSemantics: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.privateFundsOnly
                      ? l10n.scopeNoteLinePrivateFunds
                      : l10n.scopeNoteLine,
                  key: const ValueKey('scope-note-line'),
                  style: style,
                ),
                if (widget.adjustmentsExcluded)
                  Text(
                    l10n.reportsAdjustmentsExcluded,
                    key: const ValueKey('period-card-note'),
                    style: style,
                  ),
              ],
            ),
          ),
        ),
        IconButton(
          key: const ValueKey('scope-note-info'),
          focusNode: _info,
          tooltip: l10n.scopeNoteInfoLabel,
          constraints: const BoxConstraints(
            minWidth: AppSpacing.minTouchTarget,
            minHeight: AppSpacing.minTouchTarget,
          ),
          icon: Icon(
            Symbols.info_rounded,
            size: ScopeNoteTokens.infoIconSize,
            color: color,
          ),
          onPressed: () => unawaited(_open()),
        ),
      ],
    );
  }
}

/// The body of the sheet "Con số này gồm gì".
class _ScopeSheet extends StatelessWidget {
  const new({required this.title, required this.sentences});

  final String title;
  final List<String> sentences;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return PickerSheetFrame(
      title: title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final sentence in sentences)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.spaceSm),
              child: Text(
                sentence,
                style: AppTypography.bodyMd.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
