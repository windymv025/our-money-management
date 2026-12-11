import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';

/// DESIGN `segmented-tabs` (and the Chi · Thu switch, `view-switcher`
/// style): a strip on `surface-container` that scrolls sideways when it does
/// not fit, a segment per value; the [selected] one on `primary`, in bold
/// `on-primary`. Each segment is a button at least
/// [AppSpacing.minTouchTarget] tall and wide, keyed
/// `<keyPrefix>-<value name>`, in a group read [label].
class SegmentedTabs<T extends Enum> extends StatelessWidget {
  /// Creates the strip.
  const new({
    super.key,
    required this.label,
    required this.keyPrefix,
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
  });

  /// The name of the group, read by screen readers.
  final String label;

  /// The start of each segment's key.
  final String keyPrefix;

  /// The segments, in order.
  final List<T> values;

  /// The selected segment.
  final T selected;

  /// The text of a segment.
  final String Function(T value) labelOf;

  /// Called with a segment that is not selected when it is tapped.
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    const radius = BorderRadius.all(Radius.circular(AppRadius.md));
    const itemRadius = BorderRadius.all(Radius.circular(AppRadius.base));
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: label,
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surfaceContainer,
            borderRadius: radius,
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(AppSpacing.spaceXs),
            child: Row(
              children: [
                for (final (index, value) in values.indexed) ...[
                  if (index > 0) const SizedBox(width: AppSpacing.spaceXs),
                  _segment(value, colors, itemRadius),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _segment(T value, AppColors colors, BorderRadius radius) {
    final isSelected = value == selected;
    return Semantics(
      button: true,
      selected: isSelected,
      child: Material(
        key: ValueKey('$keyPrefix-${value.name}'),
        color: isSelected ? colors.primary : Colors.transparent,
        borderRadius: radius,
        child: FocusRing(
          borderRadius: radius,
          child: InkWell(
            onTap: () {
              if (!isSelected) onSelected(value);
            },
            borderRadius: radius,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppSpacing.minTouchTarget,
                minWidth: AppSpacing.minTouchTarget,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.spaceSmMd,
                ),
                child: Center(
                  widthFactor: 1,
                  child: Text(
                    labelOf(value),
                    style: AppTypography.labelMd.copyWith(
                      color: isSelected
                          ? colors.onPrimary
                          : colors.onSurfaceVariant,
                      fontWeight: isSelected
                          ? FontWeight.w800
                          : FontWeight.w500,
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
