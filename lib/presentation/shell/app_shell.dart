import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/ads/ad_banner_slot.dart';
import 'package:our_money/presentation/auth/sign_out_dialog.dart';
import 'package:our_money/presentation/book/book_providers.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/record/open_record_form.dart';
import 'package:our_money/presentation/shell/app_bottom_nav.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/app_sidebar_nav.dart';
import 'package:our_money/presentation/shell/keyboard_hub.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/sync/sync_issue_announcer.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The adaptive navigation frame around the four tab branches (Trang chủ,
/// Sổ, Báo cáo, Tài khoản).
///
/// Below [expandedMinWidth] it is a [Scaffold] with the [AppBottomNav] (the
/// body runs under the translucent bar); from [expandedMinWidth] the
/// [AppSidebarNav] sits on the left. Both layouts hold the same
/// [navigationShell], whose global key moves it from one to the other, so
/// crossing the breakpoint keeps the selected tab, every branch's stack and
/// the state of its screens.
///
/// The sidebar shows the household switcher and role chip at its head, and
/// its footer the pending-change count and the signed-in user with their
/// role, whose account menu opens S36. The bottom bar has the record button
/// only for a member who may record transactions (FR-5); it opens S11 on
/// the expense tab ([openRecordForm]) and gets the focus back when the form
/// closes. Around both layouts, the [SyncIssueAnnouncer] tells once about
/// each new change that could not sync or was not kept (Story 3.12).
class AppShell extends ConsumerStatefulWidget {
  /// Creates the frame around [navigationShell].
  const new({super.key, required this.navigationShell});

  /// The branch navigators of the [StatefulShellRoute].
  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  final FocusNode _recordFocus = FocusNode(debugLabel: 'FabRecord');

  StatefulNavigationShell get navigationShell => widget.navigationShell;

  @override
  void dispose() {
    _recordFocus.dispose();
    super.dispose();
  }

  /// Goes to tab [index]; tapping the selected tab returns to its root.
  void _goTab(int index) {
    clearBookFilterOutsideBook(ref, index);
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  void _goDestination(BuildContext context, AppDestination destination) {
    if (destination.isTabRoot) {
      _goTab(destination.branchIndex);
    } else {
      clearBookFilterOutsideBook(ref, destination.branchIndex);
      GoRouter.of(context).go(destination.path);
    }
  }

  @override
  Widget build(BuildContext context) =>
      SyncIssueAnnouncer(child: _layout(context));

  Widget _layout(BuildContext context) {
    // Record buttons only once the household is shown and the user may
    // record transactions (FR-5): never while it loads or cannot be read, so
    // a viewer never sees them flash by.
    final canRecord = ref.watch(canRecordProvider);
    if (windowClassOf(context) == WindowClass.expanded) {
      return SidebarFrame(
        onSelected: (destination) => _goDestination(context, destination),
        child: navigationShell,
      );
    }
    return KeyboardShortcutsLayer(
      onNewTransaction: canRecord
          ? () => unawaited(
              openRecordForm(
                context,
                kind: TransactionKind.expense,
                accountId: openAccountIdOf(context),
                returnFocus: _recordFocus,
              ),
            )
          : null,
      child: _compactLayout(canRecord),
    );
  }

  Widget _compactLayout(bool canRecord) {
    final location = GoRouterState.of(context).uri.path;
    return Scaffold(
      extendBody: true,
      body: navigationShell,
      // The ad banner (free plan, a few screens) sits right above the bar;
      // the Scaffold pads the body by the height of both.
      bottomNavigationBar: AdBannerSlot(
        location: location,
        builder: (context, banner) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ?banner,
            AppBottomNav(
              currentIndex: navigationShell.currentIndex,
              onTabSelected: _goTab,
              onRecord: canRecord
                  ? () => unawaited(
                      openRecordForm(
                        context,
                        kind: TransactionKind.expense,
                        accountId: openAccountIdOf(context),
                        returnFocus: _recordFocus,
                      ),
                    )
                  : null,
              recordFocusNode: _recordFocus,
              stripColor: banner == null
                  ? null
                  : context.appColors.surfaceContainerLow,
            ),
          ],
        ),
      ),
    );
  }
}

/// Whether the member may record transactions now (FR-5): `false` while the
/// household loads or cannot be read.
final canRecordProvider = Provider<bool>(
  (ref) => ref.watch(
    currentHouseholdProvider.select(
      (state) =>
          shownHouseholdOf(state)
              ?.can(HouseholdPermission.recordTransactions) ??
          false,
    ),
  ),
);

/// Clears the book's search and filters when the user goes to a destination
/// of branch [index] other than the book (EXPERIENCE: they are not kept once
/// the user leaves the book).
void clearBookFilterOutsideBook(WidgetRef ref, int index) {
  if (index != AppDestination.book.branchIndex) {
    ref.read(bookFilterProvider.notifier).clearAll();
  }
}

/// The account whose details (S26, S27) are open, for the form to start
/// with (Story 4.12); `null` anywhere else, even on S12 below it.
String? openAccountIdOf(BuildContext context) {
  final path = GoRouterState.of(context).uri.path;
  if (!AppRoutes.isAccountDetailPath(path)) return null;
  try {
    return Uri.decodeComponent(path.substring(path.lastIndexOf('/') + 1));
  } on FormatException {
    return null;
  }
}

/// The expanded layout: the [AppSidebarNav] on the left and [child] in the
/// content area. It is the frame of the tab branches ([AppShell]) and of the
/// household hub and its screens (outside the shell), so the sidebar stays
/// when "Hộ và Cài đặt" opens. [onSelected] goes to the tapped item.
///
/// The sidebar shows the household switcher and role chip at its head, "+
/// Ghi giao dịch" for a member who may record, and its footer the
/// pending-change count and the signed-in user, whose account menu opens
/// S36.
class SidebarFrame extends ConsumerStatefulWidget {
  /// Creates the frame around [child].
  const new({super.key, required this.onSelected, required this.child});

  /// Called with the tapped sidebar item.
  final ValueChanged<AppDestination> onSelected;

  /// The content area.
  final Widget child;

  @override
  ConsumerState<SidebarFrame> createState() => _SidebarFrameState();
}

class _SidebarFrameState extends ConsumerState<SidebarFrame> {
  final FocusNode _sidebarRecordFocus = FocusNode(debugLabel: 'SidebarRecord');

  @override
  void dispose() {
    _sidebarRecordFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canRecord = ref.watch(canRecordProvider);
    final location = GoRouterState.of(context).uri.path;
    final account = ref.watch(
      authStateProvider.select((auth) {
        final user = auth.value;
        return user == null
            ? null
            : (name: user.displayName, email: user.email);
      }),
    );
    final pendingCount = ref.watch(pendingChangeCountProvider).value ?? 0;
    final household = shownHouseholdOf(ref.watch(currentHouseholdProvider));
    final l10n = AppLocalizations.of(context);
    // The console is web only and needs the claim (Story 18.3).
    final showAdmin =
        ref.watch(adminEnabledProvider) &&
        (ref.watch(adminClaimProvider).value ?? false);
    void recordNew() => unawaited(
      openRecordForm(
        context,
        kind: TransactionKind.expense,
        accountId: openAccountIdOf(context),
        returnFocus: _sidebarRecordFocus,
      ),
    );
    return KeyboardShortcutsLayer(
      onNewTransaction: canRecord ? recordNew : null,
      child: Scaffold(
        body: Stack(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppSidebarNav(
                  selected: sidebarDestinationFor(location),
                  onSelected: widget.onSelected,
                  pendingCount: pendingCount,
                  household: household == null
                      ? null
                      : HouseholdIdentity(household: household),
                  account: account == null
                      ? null
                      : sidebarAccountOf(
                          displayName: account.name,
                          email: account.email,
                          role: household == null
                              ? null
                              : roleLabel(l10n, household.role),
                        ),
                  onSignOut: () => unawaited(showSignOutDialog(context)),
                  onRecord: canRecord ? recordNew : null,
                  recordFocusNode: _sidebarRecordFocus,
                  onShowShortcuts: () =>
                      unawaited(showKeyboardShortcutsDialog(context)),
                  onAdmin: showAdmin ? () => context.go(AppRoutes.admin) : null,
                ),
                // The sidebar already keeps clear of the left system inset.
                Expanded(
                  // The ad banner, when one shows, is the bottom of the
                  // content area, not under the sidebar.
                  child: AdBannerSlot(
                    location: location,
                    builder: (context, banner) => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: Semantics(
                            container: true,
                            role: SemanticsRole.main,
                            child: MediaQuery.removePadding(
                              context: context,
                              removeLeft: true,
                              // The banner keeps clear of the bottom system
                              // inset, so the content does not pad it twice.
                              removeBottom: banner != null,
                              child: widget.child,
                            ),
                          ),
                        ),
                        if (banner != null)
                          ColoredBox(
                            color: context.appColors.surfaceContainerLow,
                            child: Padding(
                              padding: EdgeInsets.only(
                                bottom: MediaQuery.paddingOf(context).bottom,
                              ),
                              child: banner,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            // The first stop of the Tab order; it shows only with the focus.
            const Positioned(
              top: AppSpacing.spaceSm,
              left: AppSpacing.spaceSm,
              child: SkipToTableLink(),
            ),
          ],
        ),
      ),
    );
  }
}

/// The frame of the household hub and its screens (outside the tab
/// branches): on expanded windows the sidebar with the screen in its content
/// area ("Hộ và Cài đặt" selected); on compact and medium windows the screen
/// alone, full-screen with no bottom bar.
///
/// Both layouts have a [Scaffold] around [child], which shows the snackbars
/// for all the screens of the hub. Without one on compact windows, the
/// screen would show them itself and keep a copy next to the one of the
/// sidebar frame when the window becomes expanded: two snackbars with one
/// [Hero] tag, which fails the next route transition.
class HubFrame extends ConsumerWidget {
  /// Creates the frame around [child].
  const new({super.key, required this.child});

  /// The screen of the hub.
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (windowClassOf(context) != WindowClass.expanded) {
      return SyncIssueAnnouncer(child: Scaffold(body: child));
    }
    return SyncIssueAnnouncer(
      child: SidebarFrame(
        onSelected: (destination) {
          clearBookFilterOutsideBook(ref, destination.branchIndex);
          GoRouter.of(context).go(destination.path);
        },
        child: child,
      ),
    );
  }
}

/// The sidebar entry of the signed-in user: the [displayName], trimmed, or
/// the [email] when the name is empty, with their [role] label in the
/// current household (`null` while it loads).
SidebarAccount sidebarAccountOf({
  String? displayName,
  String? email,
  String? role,
}) {
  final name = displayName?.trim() ?? '';
  return SidebarAccount(
    name: name.isNotEmpty ? name : (email ?? ''),
    role: role,
  );
}
