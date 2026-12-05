import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';

/// Minimum height of a [SettingsChoiceRow] (DESIGN `picker-sheet`
/// `rowMinHeight`); it grows with the text.
const double settingsChoiceRowMinHeight = 56;

/// One choice of a group where exactly one is chosen, as a DESIGN
/// `picker-sheet` row: [label] in `body-lg` over an optional [subtitle]
/// (`body-sm`, `on-surface-variant`), and when [selected] a `primary`
/// check mark and bold text (the selection is never shown by colour alone).
///
/// Screen readers hear it as a checked or unchecked item of a group where
/// only one can be checked. With [labelLocale], the label is read in that
/// language's voice (a language name, such as "English", in English).
class SettingsChoiceRow extends StatelessWidget {
  /// Creates a row.
  const new({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
    this.labelLocale,
    this.subtitle,
    this.onReselected,
  });

  /// The text of the choice.
  final String label;

  /// Whether this is the chosen one.
  final bool selected;

  /// Called when the row is tapped while not [selected].
  final VoidCallback onSelected;

  /// The language [label] is written in, when it differs from the app's.
  final Locale? labelLocale;

  /// A line under [label], or `null` for none.
  final String? subtitle;

  /// Called when the row is tapped while [selected]; by default a tap on
  /// the chosen row does nothing.
  final VoidCallback? onReselected;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final style = AppTypography.bodyLg.copyWith(
      color: colors.onSurface,
      fontWeight: selected ? FontWeight.w700 : null,
    );
    const radius = BorderRadius.all(Radius.circular(AppRadius.base));
    // One node: the label, the tap and the checked state, read in the voice
    // of [labelLocale].
    return Semantics(
      localeForSubtree: labelLocale,
      child: MergeSemantics(
        child: Semantics(
          inMutuallyExclusiveGroup: true,
          checked: selected,
          child: Material(
            type: MaterialType.transparency,
            child: FocusRing(
              borderRadius: radius,
              child: InkWell(
                onTap: selected ? (onReselected ?? () {}) : onSelected,
                borderRadius: radius,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: settingsChoiceRowMinHeight,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.spaceSm),
                    child: Row(
                      children: [
                        Expanded(
                          child: subtitle == null
                              ? Text(label, style: style)
                              : Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(label, style: style),
                                    Text(
                                      subtitle!,
                                      style: AppTypography.bodySm.copyWith(
                                        color: colors.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                        const SizedBox(width: AppSpacing.spaceMd),
                        if (selected)
                          Icon(Symbols.check_rounded, color: colors.primary)
                        else
                          const SizedBox.square(dimension: 24),
                      ],
                    ),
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
