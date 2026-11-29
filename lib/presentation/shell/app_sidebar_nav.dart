import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';

/// Width of the sidebar (DESIGN `sidebar-nav` `width`).
const double sidebarNavWidth = 288;

/// Minimum height of a sidebar item (DESIGN `sidebar-nav` `itemMinHeight`).
const double sidebarItemMinHeight = 48;

/// Padding of a sidebar item (DESIGN `sidebar-nav` `itemPadding`:
/// `space-sm` vertical, `space-md` horizontal).
const EdgeInsets sidebarItemPadding = EdgeInsets.symmetric(
  vertical: AppSpacing.spaceSm,
  horizontal: AppSpacing.spaceMd,
);

/// Corner radius of a sidebar item (DESIGN `sidebar-nav` `itemRadius`).
const double sidebarItemRadius = AppRadius.md;

/// Size of a sidebar icon (the expanded mockup).
const double sidebarIconSize = 20;

/// Size of the sync icon in the pending pill (DESIGN `pending-pill`
/// `iconSize`).
const double pendingPillIconSize = 12;

/// Diameter of the initial circle of the signed-in user (the expanded
/// mockup).
const double sidebarAvatarSize = 36;

/// DESIGN `sidebar-nav` on expanded windows: the app name, the [household]
/// switcher and role chip under it, the eight
/// [AppDestination.sidebarItems] and the [SidebarFooter].
///
/// The [selected] item has the `primary-container` background, an
/// `on-primary-container` filled icon and label.
class AppSidebarNav extends StatelessWidget {
  /// Creates the sidebar.
  const new({
    super.key,
    required this.selected,
    required this.onSelected,
    this.pendingCount = 0,
    this.account,
    this.onSignOut,
    this.household,
  });

  /// The household switcher and role chip shown under the app name, or
  /// `null` for none (while the household loads).
  final Widget? household;

  /// The selected item, or `null` for none.
  final AppDestination? selected;

  /// Called with a tapped item, also when it is already selected.
  final ValueChanged<AppDestination> onSelected;

  /// Number of changes waiting to sync, shown in the footer when above 0.
  final int pendingCount;

  /// The signed-in user shown in the footer, or `null` for none.
  final SidebarAccount? account;

  /// Called by "Đăng xuất" in the footer's account menu; `null` hides the
  /// menu.
  final VoidCallback? onSignOut;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final l10n = AppLocalizations.of(context);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      role: SemanticsRole.navigation,
      label: l10n.mainNavigation,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainerLowest,
          boxShadow: context.appElevation.barTop,
        ),
        child: SizedBox(
          width: sidebarNavWidth,
          child: SafeArea(
            right: false,
            child: Material(
              type: MaterialType.transparency,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.spaceMd,
                  AppSpacing.spaceLg,
                  AppSpacing.spaceMd,
                  AppSpacing.spaceMd,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                AppSpacing.spaceSm,
                                0,
                                AppSpacing.spaceSm,
                                AppSpacing.spaceMd,
                              ),
                              child: Text(
                                l10n.appTitle,
                                style: AppTypography.headlineSm.copyWith(
                                  color: colors.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (household case final identity?)
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  AppSpacing.spaceXs,
                                  0,
                                  AppSpacing.spaceXs,
                                  AppSpacing.spaceMd,
                                ),
                                child: identity,
                              ),
                            for (final destination
                                in AppDestination.sidebarItems)
                              Padding(
                                padding: const EdgeInsets.only(
                                  bottom: AppSpacing.space2xs,
                                ),
                                child: _SidebarItem(
                                  destination: destination,
                                  selected: destination == selected,
                                  onTap: () => onSelected(destination),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    SidebarFooter(
                      pendingCount: pendingCount,
                      account: account,
                      onSignOut: onSignOut,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  const new({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final AppDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final label = destination.label(AppLocalizations.of(context));
    final foreground = selected
        ? colors.onPrimaryContainer
        : colors.onSurfaceVariant;
    const radius = BorderRadius.all(Radius.circular(sidebarItemRadius));
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: label,
      child: FocusRing(
        borderRadius: radius,
        child: Material(
          color: selected ? colors.primaryContainer : Colors.transparent,
          borderRadius: radius,
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            hoverColor: selected ? null : colors.surfaceContainerLow,
            focusColor: Colors.transparent,
            child: ExcludeSemantics(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: sidebarItemMinHeight,
                ),
                child: Padding(
                  padding: sidebarItemPadding,
                  child: Row(
                    children: [
                      Icon(
                        selected ? destination.selectedIcon : destination.icon,
                        size: sidebarIconSize,
                        color: foreground,
                      ),
                      const SizedBox(width: AppSpacing.spaceSmMd),
                      Expanded(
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

/// The signed-in user shown at the foot of the sidebar.
@immutable
class SidebarAccount {
  /// Creates the user entry.
  const new({required this.name, this.role});

  /// Display name; its first letter fills the initial circle.
  final String name;

  /// Role in the current household ("Chủ hộ"), or `null` for none.
  final String? role;
}

/// The foot of the sidebar: a `pending-pill` style line "N thay đổi chờ đồng
/// bộ", hidden when [pendingCount] is 0, and the signed-in user (initial in
/// a `surface-container-high` circle, name and optional role), hidden when
/// [account] is `null`. With [onSignOut], the user row ends with a
/// `more_vert` button opening the account menu, whose one item is
/// "Đăng xuất".
///
/// The frame passes the pending-change count and the signed-in user.
class SidebarFooter extends StatelessWidget {
  /// Creates the footer.
  const new({
    super.key,
    required this.pendingCount,
    required this.account,
    this.onSignOut,
  });

  /// Number of changes waiting to sync.
  final int pendingCount;

  /// The signed-in user, or `null` for none.
  final SidebarAccount? account;

  /// Called by "Đăng xuất" in the account menu; `null` hides the menu
  /// button.
  final VoidCallback? onSignOut;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final l10n = AppLocalizations.of(context);
    final account = this.account;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (pendingCount > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.spaceSm,
              AppSpacing.spaceSm,
              AppSpacing.spaceSm,
              0,
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.pendingContainer,
                borderRadius: const BorderRadius.all(
                  Radius.circular(AppRadius.full),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: AppSpacing.space2xs,
                  horizontal: AppSpacing.spaceSm,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.sync,
                      size: pendingPillIconSize,
                      color: colors.pending,
                    ),
                    const SizedBox(width: AppSpacing.spaceXs),
                    Flexible(
                      child: Text(
                        l10n.pendingSyncCount(pendingCount),
                        style: AppTypography.labelSm.copyWith(
                          color: colors.onPendingContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (account != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.spaceSm),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppSpacing.minTouchTarget,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: AppSpacing.spaceXs,
                  horizontal: AppSpacing.spaceSm,
                ),
                child: Row(
                  children: [
                    ExcludeSemantics(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.surfaceContainerHigh,
                          shape: BoxShape.circle,
                        ),
                        child: SizedBox.square(
                          dimension: sidebarAvatarSize,
                          child: Center(
                            child: Text(
                              _initialOf(account.name),
                              style: AppTypography.labelLg.copyWith(
                                color: colors.onSurface,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.spaceSmMd),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            account.name,
                            style: AppTypography.labelLg.copyWith(
                              color: colors.onSurface,
                            ),
                          ),
                          if (account.role case final role?)
                            Text(
                              role,
                              style: AppTypography.bodySm.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (onSignOut case final signOut?)
                      _AccountMenuButton(onSignOut: signOut),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The `more_vert` button of the footer's user row, at least 48 square,
/// labelled "Menu tài khoản" (also its tooltip). It opens the account menu,
/// whose one item is "Đăng xuất".
class _AccountMenuButton extends StatelessWidget {
  const new({required this.onSignOut});

  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final l10n = AppLocalizations.of(context);
    const shape = CircleBorder();
    return MenuAnchor(
      menuChildren: [
        MenuItemButton(
          leadingIcon: Icon(Icons.logout, color: colors.onSurfaceVariant),
          onPressed: onSignOut,
          child: Text(
            l10n.signOutAction,
            style: AppTypography.bodyLg.copyWith(color: colors.onSurface),
          ),
        ),
      ],
      builder: (context, controller, _) => Tooltip(
        message: l10n.accountMenuLabel,
        excludeFromSemantics: true,
        child: Semantics(
          container: true,
          button: true,
          label: l10n.accountMenuLabel,
          child: FocusRing(
            borderRadius: BorderRadius.circular(AppRadius.full),
            child: Material(
              type: MaterialType.transparency,
              shape: shape,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () =>
                    controller.isOpen ? controller.close() : controller.open(),
                customBorder: shape,
                focusColor: Colors.transparent,
                child: SizedBox.square(
                  dimension: AppSpacing.minTouchTarget,
                  child: Icon(Icons.more_vert, color: colors.onSurfaceVariant),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The first character of [name], upper-cased; empty for an empty name.
String _initialOf(String name) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) return '';
  return trimmed.characters.first.toUpperCase();
}
