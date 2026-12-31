import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/templates/template.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/templates/template_labels.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';

/// The templates on top of a new transaction (Story 24.15): one row of small
/// chips that scrolls sideways, each with the name of the template and read
/// in full ([templateSpokenLabel]). A tap fills the form.
class RecordTemplateRow extends StatelessWidget {
  /// Creates the row of [templates], in their order.
  const new({
    super.key,
    required this.templates,
    required this.snapshot,
    required this.language,
    required this.onPick,
  });

  /// The templates.
  final List<TransactionTemplate> templates;

  /// The ledger the names of the accounts come from.
  final LedgerSnapshot snapshot;

  /// The language of the amounts.
  final AppLanguage language;

  /// Fills the form from a template; `null` while the form is off.
  final ValueChanged<TransactionTemplate>? onPick;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    key: const ValueKey('record-templates'),
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final (index, template) in templates.indexed) ...[
          if (index > 0) const SizedBox(width: AppSpacing.spaceSm),
          _TemplateChip(
            key: ValueKey('template-chip-${template.id}'),
            name: template.name,
            spoken: templateSpokenLabel(
              AppLocalizations.of(context),
              language,
              snapshot,
              template,
            ),
            onPressed: onPick == null ? null : () => onPick!(template),
          ),
        ],
      ],
    ),
  );
}

class _TemplateChip extends StatelessWidget {
  const new({
    super.key,
    required this.name,
    required this.spoken,
    required this.onPressed,
  });

  final String name;
  final String spoken;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    const radius = BorderRadius.all(Radius.circular(AppRadius.full));
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: spoken,
      onTap: onPressed,
      excludeSemantics: true,
      child: FocusRing(
        borderRadius: radius,
        child: InkWell(
          onTap: onPressed,
          borderRadius: radius,
          // As tall as a touch target; the chip itself is smaller.
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppSpacing.minTouchTarget,
            ),
            child: Center(
              widthFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  borderRadius: radius,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.spaceSmMd,
                    vertical: AppSpacing.spaceXs,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Symbols.bolt_rounded,
                        size: 18,
                        color: colors.onPrimaryContainer,
                      ),
                      const SizedBox(width: AppSpacing.spaceXs),
                      Text(
                        name,
                        maxLines: 1,
                        style: AppTypography.labelMd.copyWith(
                          color: colors.onPrimaryContainer,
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
