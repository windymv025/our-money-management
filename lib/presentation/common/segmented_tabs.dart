import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/common/segmented_control.dart';

/// DESIGN `segmented-tabs` (Tài khoản tiền · Quỹ, S16 breakdown, Ngày /
/// Tháng / Năm, Chi · Thu on Categories): the one [SegmentedControl] style
/// over an enum. Each segment is keyed `<keyPrefix>-<value name>`, in a group
/// read [label].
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
  Widget build(BuildContext context) => SegmentedControl<T>(
    label: label,
    keyPrefix: keyPrefix,
    values: values,
    selected: selected,
    labelOf: labelOf,
    onSelected: onSelected,
  );
}
