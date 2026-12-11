import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Smallest window width of the medium class, in logical pixels (DESIGN
/// Layout & Spacing, Material 3 window size classes).
const double mediumMinWidth = 600;

/// Smallest window width of the expanded class, in logical pixels.
const double expandedMinWidth = 840;

/// Widest the content column gets on a medium window; it is centred.
const double mediumMaxContentWidth = 680;

/// DESIGN `page-layout` `expandedMaxWidth`: widest the content gets on an
/// expanded window; it is centred.
const double expandedMaxContentWidth = 1200;

/// DESIGN `page-layout` `homeTwoColumnsFrom`: Home has two columns from this
/// content width, in logical pixels.
const double homeTwoColumnsFromWidth = 960;

/// DESIGN `page-layout` `homeColumns` (`7fr 5fr`): the share of the left
/// column (the period, record buttons, templates, recent rows).
const int homeLeftColumnFlex = 7;

/// DESIGN `page-layout` `homeColumns` (`7fr 5fr`): the share of the right
/// column (the balances).
const int homeRightColumnFlex = 5;

/// Narrowest the right column of Home gets; narrower, Home has one column
/// (large text).
const double homeRightColumnMinWidth = 320;

/// The Material 3 window size class of the current window width.
enum WindowClass {
  /// Narrower than [mediumMinWidth]: top app bar and bottom navigation.
  compact,

  /// From [mediumMinWidth] to below [expandedMinWidth]: the compact frame
  /// with the content limited to [mediumMaxContentWidth].
  medium,

  /// From [expandedMinWidth]: the sidebar on the left.
  expanded;

  /// The class of a window [width] logical pixels wide.
  static WindowClass fromWidth(double width) {
    if (width < mediumMinWidth) return compact;
    if (width < expandedMinWidth) return medium;
    return expanded;
  }

  /// The screen margin of this class (DESIGN `margin`, `margin-tablet`,
  /// `margin-desktop`).
  double get margin => switch (this) {
    compact => AppSpacing.margin,
    medium => AppSpacing.marginTablet,
    expanded => AppSpacing.marginDesktop,
  };
}

/// The window class of the current window, read on every build so it
/// follows rotation and window resizing.
WindowClass windowClassOf(BuildContext context) =>
    WindowClass.fromWidth(MediaQuery.sizeOf(context).width);
