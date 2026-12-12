import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';

/// The two looks of a [RecordButton].
enum RecordButtonStyle {
  /// `primary` background, `on-primary` label and icon, no shadow.
  primary,

  /// DESIGN `button-tonal`: `primary` at 10% over the card (dark
  /// `primary-container`), `primary` label and icon (dark
  /// `on-primary-container`), no border.
  secondary,
}

/// A button that adds a transaction, shared by Home's "Ghi nhanh" (DESIGN
/// `quick-record-button`), the sidebar (`sidebar-record-button`) and the
/// header of the Book (`book-header-actions`): an icon and a [label] in
/// `label-lg`, `lg` corners, as wide as its label (never stretched), at
/// least [minHeight] tall, with the label wrapping when the text is large.
///
/// Colours come from the colour theme only (never income or expense). The
/// focus shows only the `focus-ring`; the fill does not change with focus
/// and the button has no selected state. Screen readers read
/// [semanticLabel] (by default [label]) as a button.
class RecordButton extends RecordButtonBase {
  /// Creates a record button.
  const new({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.style = RecordButtonStyle.primary,
    this.semanticLabel,
    this.focusNode,
    this.minHeight = RecordButtonTokens.minHeight,
    this.iconSize = RecordButtonTokens.iconSize,
    this.horizontalPadding = AppSpacing.spaceMd,
  });

  /// The visible name.
  final String label;

  /// The icon before the label.
  final IconData icon;

  /// Called on tap, Enter or Space.
  final VoidCallback onPressed;

  /// Primary or secondary look.
  final RecordButtonStyle style;

  /// What a screen reader reads, or `null` to read [label].
  final String? semanticLabel;

  /// The focus of the button, given back when the form it opens closes.
  final FocusNode? focusNode;

  /// Minimum height.
  final double minHeight;

  /// Size of the icon.
  final double iconSize;

  /// Space between the button edge and its content, at both ends.
  final double horizontalPadding;

  static const BorderRadius _radius = BorderRadius.all(
    Radius.circular(AppRadius.lg),
  );

  /// The width the button takes with the label on one line, at the current
  /// text scale.
  @override
  double naturalWidth(BuildContext context) {
    final painter = TextPainter(
      text: TextSpan(text: label, style: AppTypography.labelLg),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = painter.width;
    painter.dispose();
    return 2 * horizontalPadding +
        iconSize +
        AppSpacing.spaceSm +
        width.ceilToDouble();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final primary = style == RecordButtonStyle.primary;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final foreground = primary
        ? colors.onPrimary
        : (dark ? colors.onPrimaryContainer : colors.primary);
    final background = primary
        ? colors.primary
        : (dark
              ? colors.primaryContainer
              : Color.alphaBlend(
                  colors.primary.withValues(
                    alpha: ButtonTonalTokens.backgroundOpacity,
                  ),
                  colors.surfaceContainerLowest,
                ));
    const shape = RoundedRectangleBorder(borderRadius: _radius);
    return Semantics(
      container: true,
      button: true,
      label: semanticLabel ?? label,
      child: FocusRing(
        borderRadius: _radius,
        child: Material(
          color: background,
          shape: shape,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            focusNode: focusNode,
            customBorder: shape,
            focusColor: Colors.transparent,
            hoverColor: foreground.withValues(alpha: 0.08),
            highlightColor: foreground.withValues(alpha: 0.10),
            splashColor: foreground.withValues(alpha: 0.10),
            child: ExcludeSemantics(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: minHeight),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: horizontalPadding,
                    vertical: AppSpacing.spaceSm,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(icon, size: iconSize, color: foreground),
                      const SizedBox(width: AppSpacing.spaceSm),
                      Flexible(
                        child: Text(
                          label,
                          style: AppTypography.labelLg.copyWith(
                            color: foreground,
                          ),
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

/// Lays out [buttons] start-aligned with `space-sm` between them: all on
/// one line when they fit, otherwise the first alone on line 1 and the rest
/// on line 2 (a line still too narrow wraps further).
class RecordButtonRow extends StatelessWidget {
  /// Creates the row of [buttons].
  const new({super.key, required this.buttons});

  /// The buttons, the main one first.
  final List<RecordButtonBase> buttons;

  @override
  Widget build(BuildContext context) {
    if (buttons.length < 2) {
      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: Wrap(children: buttons),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final total =
            buttons.fold<double>(
              0,
              (sum, button) => sum + button.naturalWidth(context),
            ) +
            AppSpacing.spaceSm * (buttons.length - 1);
        final oneLine = total <= constraints.maxWidth;
        Widget line(List<RecordButtonBase> row) => Wrap(
          spacing: AppSpacing.spaceSm,
          runSpacing: AppSpacing.spaceSm,
          children: row,
        );
        return Align(
          alignment: AlignmentDirectional.centerStart,
          child: oneLine
              ? line(buttons)
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    line(buttons.sublist(0, 1)),
                    const SizedBox(height: AppSpacing.spaceSm),
                    line(buttons.sublist(1)),
                  ],
                ),
        );
      },
    );
  }
}

/// A button that [RecordButtonRow] can lay out: it knows how wide it is on
/// one line.
abstract class RecordButtonBase extends StatelessWidget {
  /// Creates the base.
  const new({super.key});

  /// The width the button takes with its label on one line, at the current
  /// text scale.
  double naturalWidth(BuildContext context);
}
