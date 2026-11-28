import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/app_top_bar.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The screen of one [AppDestination], holding its [EmptyState] until the
/// feature exists.
///
/// On compact and medium windows it has the [AppTopBar]: the app name on a
/// tab root, a back button and the destination name on a child screen. The
/// content uses the window class margin and, on medium windows, is at most
/// [mediumMaxContentWidth] wide and centred. On expanded windows there is no
/// top bar (the sidebar navigates): the destination name is the page
/// heading, without a back button.
class DestinationPage extends StatelessWidget {
  /// Creates the screen of [destination].
  const new({super.key, required this.destination});

  /// The destination shown.
  final AppDestination destination;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final windowClass = windowClassOf(context);
    final emptyState = _emptyState(l10n);
    if (windowClass == WindowClass.expanded) {
      return Scaffold(
        body: SafeArea(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: windowClass.margin),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.spaceLg),
                  child: Semantics(
                    header: true,
                    child: Text(
                      destination.label(l10n),
                      style: AppTypography.headlineSm.copyWith(
                        color: context.appColors.onSurface,
                      ),
                    ),
                  ),
                ),
                Expanded(child: emptyState(EdgeInsets.zero)),
              ],
            ),
          ),
        ),
      );
    }
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppTopBar(
        title: destination.isTabRoot ? l10n.appTitle : destination.label(l10n),
        leading: destination.isTabRoot
            ? AppTopBarLeading.none
            : AppTopBarLeading.back,
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final insets = MediaQuery.paddingOf(context);
          final side = windowClass == WindowClass.medium
              ? math.max(
                  windowClass.margin,
                  (constraints.maxWidth -
                          insets.horizontal -
                          mediumMaxContentWidth) /
                      2,
                )
              : windowClass.margin;
          return emptyState(
            EdgeInsets.fromLTRB(
              insets.left + side,
              insets.top,
              insets.right + side,
              insets.bottom,
            ),
          );
        },
      ),
    );
  }

  EmptyState Function(EdgeInsets) _emptyState(AppLocalizations l10n) =>
      (padding) => EmptyState(
        icon: destination.icon,
        title: destination.emptyTitle(l10n),
        body: destination.emptyBody(l10n),
        padding: padding,
      );
}
