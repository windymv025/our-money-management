import 'package:flutter/semantics.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/record_button.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/sync/pending_sync_pill.dart';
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

/// Diameter of the initial circle of the signed-in user (the expanded
/// mockup).
const double sidebarAvatarSize = 36;

/// DESIGN `sidebar-nav` on expanded windows: the app name, the [household]
/// switcher and role chip under it, the five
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
    this.onRecord,
    this.recordFocusNode,
    this.onShowShortcuts,
    this.onAdmin,
  });

  /// Called by "Quản trị OurMoney", the last item (`admin-entry-sidebar`);
  /// `null` hides it (not the web, or no `admin` claim; Story 18.3).
  final VoidCallback? onAdmin;

  /// Called by "Phím tắt" in the account menu; `null` hides the item.
  final VoidCallback? onShowShortcuts;

  /// The household switcher and role chip shown under the app name, or
  /// `null` for none (while the household loads).
  final Widget? household;

  /// Called by "+ Ghi giao dịch" (`sidebar-record-button`), or `null` to
  /// hide the button (a member who may not record transactions).
  final VoidCallback? onRecord;

  /// The focus of "+ Ghi giao dịch", given back when the form closes.
  final FocusNode? recordFocusNode;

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
      child: SizedBox(
        width: sidebarNavWidth,
        child: SafeArea(
          right: false,
          child: Padding(
            // The sidebar is a white card on the screen background.
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.spaceSmMd,
              AppSpacing.spaceSmMd,
              0,
              AppSpacing.spaceSmMd,
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.surfaceContainerLowest,
                borderRadius: const BorderRadius.all(
                  Radius.circular(AppRadius.lg),
                ),
                border: Border.all(color: colors.outlineVariant),
                boxShadow: context.appElevation.level1,
              ),
              child: ClipRRect(
                borderRadius: const BorderRadius.all(
                  Radius.circular(AppRadius.lg),
                ),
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
                                if (onRecord case final record?)
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      AppSpacing.spaceSm,
                                      0,
                                      AppSpacing.spaceSm,
                                      AppSpacing.spaceMd,
                                    ),
                                    child: Align(
                                      alignment:
                                          AlignmentDirectional.centerStart,
                                      child: RecordButton(
                                        key: const ValueKey('sidebar-record'),
                                        label: l10n.sidebarRecordTransaction,
                                        icon: Symbols.add_rounded,
                                        onPressed: record,
                                        focusNode: recordFocusNode,
                                        minHeight:
                                            RecordButtonTokens.sidebarHeight,
                                        iconSize:
                                            RecordButtonTokens.sidebarIconSize,
                                        horizontalPadding: AppSpacing.spaceLg,
                                      ),
                                    ),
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
                                if (onAdmin case final admin?)
                                  _SidebarAdminItem(onTap: admin),
                              ],
                            ),
                          ),
                        ),
                        SidebarFooter(
                          pendingCount: pendingCount,
                          account: account,
                          onSignOut: onSignOut,
                          onShowShortcuts: onShowShortcuts,
                        ),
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
                        destination.icon,
                        fill: selected ? 1 : 0,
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

/// The last item of the sidebar, "Quản trị OurMoney" (Story 18.3): it opens
/// the admin console, which is outside the household shell, so it is never
/// selected here.
class _SidebarAdminItem extends StatelessWidget {
  const new({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final label = AppLocalizations.of(context).adminEntryLabel;
    const radius = BorderRadius.all(Radius.circular(sidebarItemRadius));
    return Semantics(
      container: true,
      button: true,
      label: label,
      child: FocusRing(
        borderRadius: radius,
        child: Material(
          color: Colors.transparent,
          borderRadius: radius,
          child: InkWell(
            key: const ValueKey('admin-entry-sidebar'),
            onTap: onTap,
            borderRadius: radius,
            hoverColor: colors.surfaceContainerLow,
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
                        Symbols.admin_panel_settings_rounded,
                        size: sidebarIconSize,
                        color: colors.onSurfaceVariant,
                      ),
                      const SizedBox(width: AppSpacing.spaceSmMd),
                      Expanded(
                        child: Text(
                          label,
                          style: AppTypography.labelLg.copyWith(
                            color: colors.onSurfaceVariant,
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

/// The foot of the sidebar: a [PendingSyncPill] "N thay đổi chờ đồng bộ",
/// hidden when [pendingCount] is 0, and the signed-in user (initial in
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
    this.onShowShortcuts,
  });

  /// Called by "Phím tắt" in the account menu; `null` hides the item.
  final VoidCallback? onShowShortcuts;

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
            child: PendingSyncPill(l10n.pendingSyncCount(pendingCount)),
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
                      _AccountMenuButton(
                        onSignOut: signOut,
                        onShowShortcuts: onShowShortcuts,
                      ),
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
  const new({required this.onSignOut, this.onShowShortcuts});

  final VoidCallback onSignOut;
  final VoidCallback? onShowShortcuts;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final l10n = AppLocalizations.of(context);
    const shape = CircleBorder();
    return MenuAnchor(
      menuChildren: [
        if (onShowShortcuts case final showShortcuts?)
          MenuItemButton(
            key: const ValueKey('account-menu-shortcuts'),
            leadingIcon: Icon(
              Symbols.keyboard_rounded,
              color: colors.onSurfaceVariant,
            ),
            onPressed: showShortcuts,
            child: Text(
              l10n.shortcutsMenuItem,
              style: AppTypography.bodyLg.copyWith(color: colors.onSurface),
            ),
          ),
        MenuItemButton(
          leadingIcon: Icon(
            Symbols.logout_rounded,
            color: colors.onSurfaceVariant,
          ),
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
                  child: Icon(
                    Symbols.more_vert_rounded,
                    color: colors.onSurfaceVariant,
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

/// The first character of [name], upper-cased; empty for an empty name.
String _initialOf(String name) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) return '';
  return trimmed.characters.first.toUpperCase();
}
