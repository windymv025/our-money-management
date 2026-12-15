import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';

/// DESIGN `button-tonal`: a secondary action. A `primary` fill at 10% over
/// the card (in dark mode `primary-container`), a `primary` label
/// (`on-primary-container` in dark mode), no border, no shadow, `rounded.md`
/// corners, at least 48 tall. It replaces every outlined button.
///
/// Give [onPressed] `null` to disable it: the same button at 40%. It keeps
/// the semantics, focus and keyboard activation of a button.
class TonalButton extends StatelessWidget {
  /// A tonal button with a [child] label.
  const new({
    super.key,
    required this.onPressed,
    required this.child,
    this.focusNode,
    this.autofocus = false,
    this.semanticLabel,
    this.expand = false,
  }) : icon = null;

  /// A tonal button with an [icon] before the [label].
  const new icon({
    super.key,
    required this.onPressed,
    required this.icon,
    required Widget label,
    this.focusNode,
    this.autofocus = false,
    this.semanticLabel,
    this.expand = false,
  }) : child = label;

  /// Called on tap, Enter or Space; `null` disables the button.
  final VoidCallback? onPressed;

  /// The label.
  final Widget child;

  /// The icon before the label, or `null`.
  final Widget? icon;

  /// The focus of the button, or `null`.
  final FocusNode? focusNode;

  /// Whether the button takes the focus when it is first built.
  final bool autofocus;

  /// What a screen reader reads instead of the label, or `null`.
  final String? semanticLabel;

  /// Whether the button fills the width it is given.
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return _TonalSurface(
      background: dark
          ? colors.primaryContainer
          : Color.alphaBlend(
              colors.primary.withValues(
                alpha: ButtonTonalTokens.backgroundOpacity,
              ),
              colors.surfaceContainerLowest,
            ),
      foreground: dark ? colors.onPrimaryContainer : colors.primary,
      onPressed: onPressed,
      focusNode: focusNode,
      autofocus: autofocus,
      semanticLabel: semanticLabel,
      expand: expand,
      icon: icon,
      child: child,
    );
  }
}

/// DESIGN `button-danger-tonal`: a destructive action shown as a button (Rời
/// Hộ, Xoá Hộ, Xoá Giao dịch, Xoá Tài khoản tiền). `danger-tonal` fill,
/// `on-danger-tonal` label, no border, no shadow. Never put it next to the
/// primary action of a group: it goes in a `danger-zone` or at the start of
/// a bottom action bar.
class DangerTonalButton extends StatelessWidget {
  /// A danger tonal button with a [child] label.
  const new({
    super.key,
    required this.onPressed,
    required this.child,
    this.focusNode,
    this.autofocus = false,
    this.semanticLabel,
    this.expand = false,
  }) : icon = null;

  /// A danger tonal button with an [icon] before the [label].
  const new icon({
    super.key,
    required this.onPressed,
    required this.icon,
    required Widget label,
    this.focusNode,
    this.autofocus = false,
    this.semanticLabel,
    this.expand = false,
  }) : child = label;

  /// Called on tap, Enter or Space; `null` disables the button.
  final VoidCallback? onPressed;

  /// The label.
  final Widget child;

  /// The icon before the label, or `null`.
  final Widget? icon;

  /// The focus of the button, or `null`.
  final FocusNode? focusNode;

  /// Whether the button takes the focus when it is first built.
  final bool autofocus;

  /// What a screen reader reads instead of the label, or `null`.
  final String? semanticLabel;

  /// Whether the button fills the width it is given.
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return _TonalSurface(
      background: colors.dangerTonal,
      foreground: colors.onDangerTonal,
      onPressed: onPressed,
      focusNode: focusNode,
      autofocus: autofocus,
      semanticLabel: semanticLabel,
      expand: expand,
      icon: icon,
      child: child,
    );
  }
}

/// The body both tonal buttons share.
class _TonalSurface extends StatelessWidget {
  const new({
    required this.background,
    required this.foreground,
    required this.onPressed,
    required this.focusNode,
    required this.autofocus,
    required this.semanticLabel,
    required this.expand,
    required this.icon,
    required this.child,
  });

  final Color background;
  final Color foreground;
  final VoidCallback? onPressed;
  final FocusNode? focusNode;
  final bool autofocus;
  final String? semanticLabel;
  final bool expand;
  final Widget? icon;
  final Widget child;

  static const BorderRadius _radius = BorderRadius.all(
    Radius.circular(AppRadius.md),
  );

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final stateLayer = foreground.withValues(
      alpha: ButtonTonalTokens.stateLayerOpacity,
    );
    final content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon case final icon?) ...[
          IconTheme.merge(
            data: IconThemeData(
              color: foreground,
              size: ButtonTonalTokens.iconSize,
            ),
            child: icon,
          ),
          const SizedBox(width: AppSpacing.spaceSm),
        ],
        Flexible(
          child: DefaultTextStyle.merge(
            style: AppTypography.labelLg.copyWith(color: foreground),
            textAlign: TextAlign.center,
            child: child,
          ),
        ),
      ],
    );
    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      label: semanticLabel,
      child: Opacity(
        opacity: enabled ? 1 : ButtonTonalTokens.disabledOpacity,
        child: FocusRing(
          borderRadius: _radius,
          child: Material(
            color: background,
            borderRadius: _radius,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onPressed,
              focusNode: focusNode,
              autofocus: autofocus,
              borderRadius: _radius,
              focusColor: Colors.transparent,
              hoverColor: stateLayer,
              highlightColor: stateLayer,
              splashColor: stateLayer,
              child: ExcludeSemantics(
                excluding: semanticLabel != null,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: ButtonTonalTokens.minHeight,
                    minWidth: ButtonTonalTokens.minHeight,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.spaceMd,
                      vertical: AppSpacing.spaceSm,
                    ),
                    child: content,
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
