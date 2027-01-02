import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/flavor.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/admin/admin_failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/admin/admin_providers.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Key of the environment chip of the top bar.
const Key adminEnvChipKey = ValueKey('admin-env-chip');

/// Key of "Về app".
const Key adminBackToAppKey = ValueKey('admin-back-to-app');

/// Key of the navigation item of [section].
Key adminNavKey(AdminSection section) => ValueKey('admin-nav-${section.name}');

/// Width of the side list on expanded windows.
const double adminSideListWidth = 240;

/// A section of the admin console.
enum AdminSection {
  /// S56, "Tổng quan".
  overview(Symbols.dashboard_rounded),

  /// S57, "Người dùng".
  users(Symbols.group_rounded),

  /// S59, "Mã ưu đãi".
  promo(Symbols.sell_rounded),

  /// S60, "Dấu hiệu gian lận".
  fraud(Symbols.flag_rounded);

  new(this.icon);

  /// The icon of the navigation item.
  final IconData icon;

  /// The route of the section.
  String get path => switch (this) {
    overview => AppRoutes.admin,
    users => AppRoutes.adminUsers,
    promo => AppRoutes.adminPromo,
    fraud => AppRoutes.adminFraud,
  };

  /// The name of the section.
  String label(AppLocalizations l10n) => switch (this) {
    overview => l10n.adminNavOverview,
    users => l10n.adminNavUsers,
    promo => l10n.adminNavPromo,
    fraud => l10n.adminNavFraud,
  };

  /// The section that [location] belongs to.
  static AdminSection of(String location) {
    for (final section in values) {
      if (section != overview && location.startsWith(section.path)) {
        return section;
      }
    }
    return overview;
  }
}

/// The frame of the admin console (Story 18.3, AD-34), outside the household
/// shell: a top bar "Quản trị OurMoney" with the environment chip and "Về
/// app", the navigation (a side list on expanded windows, a row of tabs on
/// compact ones) and the page of the open section as [child].
///
/// It calls `adminGetSession` once when it opens; a server that refuses the
/// caller sends them to the book.
class AdminShell extends ConsumerWidget {
  /// Creates the frame around [child] for the open [location].
  const new({super.key, required this.location, required this.child});

  /// The path of the open page.
  final String location;

  /// The page of the open section.
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(adminSessionProvider, (_, next) {
      if (next.value case Err(error: AdminFailure.permissionDenied)) {
        context.go(AppRoutes.home);
      }
    });
    final colors = context.appColors;
    final expanded =
        WindowClass.fromWidth(MediaQuery.sizeOf(context).width) ==
        WindowClass.expanded;
    final nav = _AdminNav(
      selected: AdminSection.of(location),
      vertical: expanded,
      onSelected: (next) => context.go(next.path),
    );
    final scaffold = Scaffold(
      backgroundColor: colors.surface,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _AdminTopBar(),
            Divider(height: 1, color: colors.outlineVariant),
            if (!expanded) nav,
            Expanded(
              child: expanded
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(width: adminSideListWidth, child: nav),
                        VerticalDivider(width: 1, color: colors.outlineVariant),
                        Expanded(child: child),
                      ],
                    )
                  : child,
            ),
          ],
        ),
      ),
    );
    // The console opens with `go`, so nothing is below it: without this the
    // back button of Android would close the app.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.go(_parentOf(location));
      },
      child: scaffold,
    );
  }
}

/// Where Android's back button goes from [location]: a user's page to the
/// list, a section to the overview, the overview to the app.
String _parentOf(String location) {
  final section = AdminSection.of(location);
  if (location != section.path) return section.path;
  return section == AdminSection.overview ? AppRoutes.home : AppRoutes.admin;
}

class _AdminTopBar extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final flavor = ref.watch(flavorProvider);
    final prod = flavor == Flavor.prod;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.spaceMd,
        vertical: AppSpacing.spaceSm,
      ),
      child: Row(
        children: [
          Expanded(
            child: Wrap(
              spacing: AppSpacing.spaceSm,
              runSpacing: AppSpacing.spaceXs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    l10n.adminConsoleTitle,
                    style: AppTypography.headlineSm.copyWith(
                      color: colors.onSurface,
                    ),
                  ),
                ),
                Semantics(
                  label: l10n.adminEnvChipLabel(flavor.name),
                  excludeSemantics: true,
                  child: DecoratedBox(
                    key: adminEnvChipKey,
                    decoration: BoxDecoration(
                      color: prod
                          ? colors.errorContainer
                          : colors.surfaceContainerHigh,
                      borderRadius: const BorderRadius.all(
                        Radius.circular(AppRadius.full),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.spaceSm,
                        vertical: AppSpacing.space2xs,
                      ),
                      child: Text(
                        flavor.name,
                        style: AppTypography.labelMd.copyWith(
                          color: prod
                              ? colors.onErrorContainer
                              : colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.spaceSm),
          TextButton.icon(
            key: adminBackToAppKey,
            onPressed: () => context.go(AppRoutes.home),
            icon: const Icon(Symbols.arrow_back_rounded),
            label: Text(l10n.adminBackToApp),
          ),
        ],
      ),
    );
  }
}

class _AdminNav extends StatelessWidget {
  const new({
    required this.selected,
    required this.vertical,
    required this.onSelected,
  });

  final AdminSection selected;
  final bool vertical;
  final ValueChanged<AdminSection> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final items = [
      for (final section in AdminSection.values)
        _AdminNavItem(
          section: section,
          selected: section == selected,
          onTap: () => onSelected(section),
        ),
    ];
    return Semantics(
      container: true,
      explicitChildNodes: true,
      role: SemanticsRole.navigation,
      label: l10n.adminNavLabel,
      child: vertical
          ? Padding(
              padding: const EdgeInsets.all(AppSpacing.spaceSm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: items,
              ),
            )
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.spaceSm,
                vertical: AppSpacing.spaceXs,
              ),
              child: Row(children: items),
            ),
    );
  }
}

class _AdminNavItem extends StatelessWidget {
  const new({
    required this.section,
    required this.selected,
    required this.onTap,
  });

  final AdminSection section;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final label = section.label(AppLocalizations.of(context));
    final foreground = selected
        ? colors.onPrimaryContainer
        : colors.onSurfaceVariant;
    const radius = BorderRadius.all(Radius.circular(AppRadius.md));
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.space2xs),
      child: Semantics(
        container: true,
        button: true,
        selected: selected,
        label: label,
        child: Material(
          color: selected ? colors.primaryContainer : Colors.transparent,
          borderRadius: radius,
          child: InkWell(
            key: adminNavKey(section),
            onTap: onTap,
            borderRadius: radius,
            child: ExcludeSemantics(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: AppSpacing.minTouchTarget,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.spaceMd,
                    vertical: AppSpacing.spaceSm,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        section.icon,
                        fill: selected ? 1 : 0,
                        size: 20,
                        color: foreground,
                      ),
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
