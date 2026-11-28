import 'package:flutter/semantics.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/shell/app_bottom_nav.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/app_sidebar_nav.dart';
import 'package:our_money/presentation/shell/window_class.dart';

/// The adaptive navigation frame around the four tab branches.
///
/// Below [expandedMinWidth] it is a [Scaffold] with the [AppBottomNav] (the
/// body runs under the translucent bar); from [expandedMinWidth] the
/// [AppSidebarNav] sits on the left. Both layouts hold the same
/// [navigationShell], whose global key moves it from one to the other, so
/// crossing the breakpoint keeps the selected tab, every branch's stack and
/// the state of its screens.
class AppShell extends StatelessWidget {
  /// Creates the frame around [navigationShell].
  const new({super.key, required this.navigationShell});

  /// The branch navigators of the [StatefulShellRoute].
  final StatefulNavigationShell navigationShell;

  /// Goes to tab [index]; tapping the selected tab returns to its root.
  void _goTab(int index) => navigationShell.goBranch(
    index,
    initialLocation: index == navigationShell.currentIndex,
  );

  void _goDestination(BuildContext context, AppDestination destination) {
    if (destination.isTabRoot) {
      _goTab(destination.branchIndex);
    } else {
      GoRouter.of(context).go(destination.path);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (windowClassOf(context) == WindowClass.expanded) {
      final location = GoRouterState.of(context).uri.path;
      return Scaffold(
        body: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppSidebarNav(
              selected: sidebarDestinationFor(location),
              onSelected: (destination) => _goDestination(context, destination),
            ),
            // The sidebar already keeps clear of the left system inset.
            Expanded(
              child: Semantics(
                container: true,
                role: SemanticsRole.main,
                child: MediaQuery.removePadding(
                  context: context,
                  removeLeft: true,
                  child: navigationShell,
                ),
              ),
            ),
          ],
        ),
      );
    }
    return Scaffold(
      extendBody: true,
      body: navigationShell,
      bottomNavigationBar: AppBottomNav(
        currentIndex: navigationShell.currentIndex,
        onTabSelected: _goTab,
        // The record form (S11) arrives in Epic 3; until then [+] does
        // nothing.
        onRecord: () {},
      ),
    );
  }
}
