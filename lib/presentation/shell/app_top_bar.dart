import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/sync/offline_banner.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Minimum height of the top app bar below the status bar (DESIGN
/// `top-app-bar` `minHeight`).
const double topAppBarMinHeight = 64;

/// What the top app bar shows before its title.
enum AppTopBarLeading {
  /// Nothing: the root screen of a tab.
  none,

  /// A back button: a child screen inside a tab.
  back,

  /// A close (✕) button: a full-screen edit screen.
  close,
}

/// DESIGN `top-app-bar`: [title] in `headline-sm`, after a back or close
/// button when [leading] asks for one. A tab root shows [titleWidget] (the
/// household switcher and role chip) instead of the [title] text when
/// given. [actions], when given, sit at the end of the bar.
///
/// While the device is offline, the [OfflineBanner] shows right under the
/// bar, on the same background, and the bar grows by its height.
///
/// The background is `surface` at [topAppBarOpacity] with a
/// [barBackdropBlur] blur, solid and unblurred under high contrast, with the
/// `bar-top` shadow. The bar is at least [topAppBarMinHeight] tall and grows
/// with large text: [preferredSize] only caps how tall the [Scaffold] lets it
/// get (the whole view), and the [Scaffold] lays the body out under the
/// bar's real height.
class AppTopBar extends StatelessWidget implements PreferredSizeWidget {
  /// Creates a top app bar.
  const new({
    super.key,
    required this.title,
    this.leading = AppTopBarLeading.none,
    this.titleWidget,
    this.onLeadingPressed,
    this.actions,
  });

  /// The title.
  final String title;

  /// Shown instead of the [title] text when not `null`.
  final Widget? titleWidget;

  /// The button before the title.
  final AppTopBarLeading leading;

  /// What the back or close button does; `null` pops the route.
  final VoidCallback? onLeadingPressed;

  /// The buttons at the end of the bar, or `null` for none.
  final List<Widget>? actions;

  @override
  Size get preferredSize => const Size.fromHeight(double.maxFinite);

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final highContrast = MediaQuery.highContrastOf(context);
    final trailing = actions;
    final button = switch (leading) {
      AppTopBarLeading.none => null,
      AppTopBarLeading.back => BackButton(onPressed: onLeadingPressed),
      AppTopBarLeading.close => CloseButton(onPressed: onLeadingPressed),
    };
    final bar = SafeArea(
      bottom: false,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: topAppBarMinHeight),
        child: Padding(
          padding: EdgeInsetsDirectional.only(
            start: button == null ? AppSpacing.margin : AppSpacing.spaceXs,
            end: trailing == null || trailing.isEmpty
                ? AppSpacing.margin
                : AppSpacing.spaceXs,
            top: AppSpacing.spaceSm,
            bottom: AppSpacing.spaceSm,
          ),
          child: Row(
            children: [
              if (button != null) ...[
                IconTheme.merge(
                  data: IconThemeData(color: colors.onSurface),
                  child: button,
                ),
                const SizedBox(width: AppSpacing.spaceXs),
              ],
              Expanded(
                // The title widget stays the page heading for screen
                // readers, like the title text.
                child: Semantics(
                  header: true,
                  container: titleWidget != null,
                  child:
                      titleWidget ??
                      Text(
                        title,
                        style: AppTypography.headlineSm.copyWith(
                          color: colors.onSurface,
                        ),
                      ),
                ),
              ),
              if (trailing != null && trailing.isNotEmpty)
                IconTheme.merge(
                  data: IconThemeData(color: colors.onSurface),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: trailing,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(boxShadow: context.appElevation.barTop),
      child: ClipRect(
        child: BackdropFilter(
          enabled: !highContrast,
          filter: ImageFilter.blur(
            sigmaX: barBackdropBlur,
            sigmaY: barBackdropBlur,
          ),
          child: ColoredBox(
            color: highContrast
                ? colors.surface
                : colors.surface.withValues(alpha: topAppBarOpacity),
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [bar, const OfflineBanner()],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
