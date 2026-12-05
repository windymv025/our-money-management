import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/household/household_switcher_sheet.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';

/// Minimum height of the [HouseholdSwitcher] (DESIGN `household-switcher`
/// `minHeight`).
const double householdSwitcherMinHeight = 48;

/// Size of the house icon of the [HouseholdSwitcher].
const double householdSwitcherIconSize = 18;

/// Size of the chevron of the [HouseholdSwitcher].
const double householdSwitcherChevronSize = 20;

/// The household the shell and Home show for the [state] of
/// `currentHouseholdProvider`: its value, or `null` while it loads (even
/// when an earlier value is kept, such as `null` before the household ID
/// was known), when there is none and when it cannot be read. An error
/// never keeps the household that was shown before it.
CurrentHousehold? shownHouseholdOf(AsyncValue<CurrentHousehold?> state) =>
    state.isLoading || state.hasError ? null : state.value;

/// The label of [role] in the language of [l10n]: "Chủ hộ", "Người ghi",
/// "Người xem".
String roleLabel(AppLocalizations l10n, HouseholdRole role) => switch (role) {
  HouseholdRole.owner => l10n.roleOwner,
  HouseholdRole.editor => l10n.roleEditor,
  HouseholdRole.viewer => l10n.roleViewer,
};

/// DESIGN `household-switcher`: a `surface-container-low` capsule with a
/// `primary` house icon, the household [name] in `label-lg` and, when it
/// can be tapped ([onTap]), an `expand_more` chevron; at least
/// [householdSwitcherMinHeight] tall. Screen readers hear "Hộ: {name}", as
/// a button with the hint "Đổi Hộ" when it can be tapped.
///
/// The app has only one; tapping it opens the household list (S9) through
/// [HouseholdIdentity].
class HouseholdSwitcher extends StatelessWidget {
  /// Creates the switcher of the household [name].
  const new({super.key, required this.name, this.onTap});

  /// The household name, user data.
  final String name;

  /// Opens the household list; `null` for a switcher that cannot be
  /// tapped (no chevron).
  final VoidCallback? onTap;

  static const BorderRadius _radius = BorderRadius.all(
    Radius.circular(AppRadius.full),
  );

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final l10n = AppLocalizations.of(context);
    final onTap = this.onTap;
    final capsule = Material(
      color: colors.surfaceContainerLow,
      borderRadius: _radius,
      child: InkWell(
        onTap: onTap,
        borderRadius: _radius,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: householdSwitcherMinHeight,
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.only(
              start: AppSpacing.spaceMd,
              end: AppSpacing.spaceMd,
              top: AppSpacing.spaceXs,
              bottom: AppSpacing.spaceXs,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Symbols.house_rounded,
                  size: householdSwitcherIconSize,
                  color: colors.primary,
                ),
                const SizedBox(width: AppSpacing.spaceSm),
                Flexible(
                  child: Text(
                    name,
                    style: AppTypography.labelLg.copyWith(
                      color: colors.onSurface,
                    ),
                  ),
                ),
                if (onTap != null) ...[
                  const SizedBox(width: AppSpacing.spaceXs),
                  Icon(
                    Symbols.expand_more_rounded,
                    size: householdSwitcherChevronSize,
                    color: colors.onSurfaceVariant,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
    return Semantics(
      container: true,
      button: onTap != null,
      label: l10n.householdSwitcherLabel(name),
      hint: onTap == null ? null : l10n.householdSwitcherHint,
      onTap: onTap,
      child: ExcludeSemantics(
        child: onTap == null
            ? capsule
            : FocusRing(borderRadius: _radius, child: capsule),
      ),
    );
  }
}

/// DESIGN `role-chip`: the user's [role] in the household, read only, in
/// `label-md` `on-surface-variant` on `surface-container-high`. Screen
/// readers hear "Vai trò của bạn: {role}".
class RoleChip extends StatelessWidget {
  /// Creates the chip of [role].
  const new({super.key, required this.role});

  /// The user's role.
  final HouseholdRole role;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final l10n = AppLocalizations.of(context);
    final label = roleLabel(l10n, role);
    return Semantics(
      container: true,
      label: l10n.roleChipLabel(label),
      child: ExcludeSemantics(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surfaceContainerHigh,
            borderRadius: const BorderRadius.all(
              Radius.circular(AppRadius.full),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              vertical: AppSpacing.space2xs,
              horizontal: AppSpacing.spaceSm,
            ),
            child: Text(
              label,
              style: AppTypography.labelMd.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The [HouseholdSwitcher] and [RoleChip] of [household] side by side, the
/// chip moving under the switcher when large text leaves no room. Tapping
/// the switcher opens the household list (S9, [showHouseholdSwitcherSheet]),
/// on the top bar and in the sidebar alike.
class HouseholdIdentity extends StatelessWidget {
  /// Creates the pair for [household].
  const new({super.key, required this.household});

  /// The household shown.
  final CurrentHousehold household;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: AppSpacing.spaceSm,
    runSpacing: AppSpacing.spaceXs,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      HouseholdSwitcher(
        name: household.name,
        onTap: () => showHouseholdSwitcherSheet(context),
      ),
      RoleChip(role: household.role),
    ],
  );
}
