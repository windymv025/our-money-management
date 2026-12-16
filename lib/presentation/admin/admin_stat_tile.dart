import 'package:material_ui/material_ui.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// DESIGN `admin-stat-tile` (S56, Story 18.4, UX-DR477): one aggregate
/// number, with a label above it and an optional caption under it. The label
/// is `label-md`, the number `headline-sm` with digits of equal width, the
/// caption `body-sm`; the tile is `surface-container-low` with `rounded.md`
/// corners, no shadow, and at least [AdminStatTileTokens.minHeight] tall.
///
/// A screen reader reads it as one item, "label: value", with the caption
/// after it.
class AdminStatTile extends StatelessWidget {
  /// Creates a tile.
  const new({
    super.key,
    required this.label,
    required this.value,
    this.caption,
  });

  /// What the number counts.
  final String label;

  /// The number, already formatted.
  final String value;

  /// A short note under the number, or `null`.
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final spoken = AppLocalizations.of(context).adminTileSpoken(label, value);
    return Semantics(
      container: true,
      label: caption == null ? spoken : '$spoken, $caption',
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainerLow,
          borderRadius: const BorderRadius.all(Radius.circular(AppRadius.md)),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AdminStatTileTokens.minHeight,
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.spaceMd),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: AppTypography.labelMd.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.spaceXs),
                Text(
                  value,
                  style: AppTypography.headlineSm.copyWith(
                    color: colors.onSurface,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (caption case final text?) ...[
                  const SizedBox(height: AppSpacing.spaceXs),
                  Text(
                    text,
                    style: AppTypography.bodySm.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
