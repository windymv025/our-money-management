import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/grouped_list.dart';
import 'package:our_money/presentation/record/record_pickers.dart'
    show PickerSheetFrame, pickerSheetConstraintsOf, pickerSheetMaxWidth;
import 'package:our_money/presentation/settings/settings_choice_row.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';
import 'package:our_money/presentation/theme/motion.dart';

/// Minimum height of a [SettingsRow] (DESIGN `settings-row` `minHeight`); it
/// grows with the text.
const double settingsRowMinHeight = 56;

/// Size of the leading icon of a [SettingsRow] (DESIGN `settings-row`
/// `leadingIconSize`).
const double settingsRowIconSize = 24;

/// A row of a settings list (DESIGN `settings-row`, UX-DR441): an optional
/// leading [icon], the [label] in `body-lg`, under it the current [value]
/// in `body-md` `on-surface-variant` and, with [helper], one more line.
///
/// With [onTap] and no switch, it is a button with a chevron; with
/// [switchValue], a switch ends the row, no chevron, and a tap anywhere on
/// the row calls [onSwitchChanged] with the opposite value (a row with a
/// switch but no [onSwitchChanged] only shows the value). Without any of
/// them it is read only. Screen readers hear one item: "name, value,
/// button".
class SettingsRow extends StatefulWidget {
  /// Creates a row.
  const new({
    super.key,
    required this.label,
    this.value,
    this.valueKey,
    this.helper,
    this.footer,
    this.icon,
    this.iconColor,
    this.labelColor,
    this.onTap,
    this.link = false,
    this.trailingIcon,
    this.switchValue,
    this.onSwitchChanged,
  });

  /// The name of the setting.
  final String label;

  /// The current value, or `null` for none.
  final String? value;

  /// The key of the [value] text.
  final Key? valueKey;

  /// A line under the value, or `null`.
  final String? helper;

  /// A widget under [helper], or `null`: the price line of a currency.
  final Widget? footer;

  /// The leading icon, or `null`.
  final IconData? icon;

  /// The colour of [icon]; by default `on-surface-variant`.
  final Color? iconColor;

  /// The colour of [label]; by default `on-surface`.
  final Color? labelColor;

  /// Called when the row is tapped; `null` for a read-only row.
  final VoidCallback? onTap;

  /// Whether the row opens a page outside the app (read as a link).
  final bool link;

  /// The icon at the end; by default a chevron when [onTap] is set.
  final IconData? trailingIcon;

  /// The state of the switch at the end of the row, or `null` for no switch.
  final bool? switchValue;

  /// Called with the new state when the switch or the row is tapped.
  final ValueChanged<bool>? onSwitchChanged;

  @override
  State<SettingsRow> createState() => _SettingsRowState();
}

class _SettingsRowState extends State<SettingsRow> {
  /// The row takes the focus when it is tapped, so the focus comes back to it
  /// when the choice it opened closes.
  final FocusNode _focus = FocusNode(debugLabel: 'SettingsRow');

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final widget = this.widget;
    final switchValue = widget.switchValue;
    final onSwitchChanged = widget.onSwitchChanged;
    final tap = switchValue != null
        ? (onSwitchChanged == null ? null : () => onSwitchChanged(!switchValue))
        : widget.onTap;
    final trailingIcon =
        widget.trailingIcon ??
        (switchValue == null && widget.onTap != null
            ? Symbols.chevron_right_rounded
            : null);
    const radius = BorderRadius.all(Radius.circular(AppRadius.base));
    final content = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: settingsRowMinHeight),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.spaceMd,
          vertical: AppSpacing.spaceSm,
        ),
        child: Row(
          children: [
            if (widget.icon != null) ...[
              Icon(
                widget.icon,
                size: settingsRowIconSize,
                color: widget.iconColor ?? colors.onSurfaceVariant,
              ),
              const SizedBox(width: AppSpacing.spaceMd),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _LabelAndValue(
                    label: widget.label,
                    labelColor: widget.labelColor ?? colors.onSurface,
                    value: widget.value,
                    valueKey: widget.valueKey,
                    valueColor: colors.onSurfaceVariant,
                  ),
                  if (widget.helper != null)
                    Text(
                      widget.helper!,
                      style: AppTypography.bodySm.copyWith(
                        color: colors.onSurfaceMuted,
                      ),
                    ),
                  if (widget.footer != null) widget.footer!,
                ],
              ),
            ),
            if (switchValue != null) ...[
              const SizedBox(width: AppSpacing.spaceMd),
              // The row takes the tap; the switch only shows the state.
              ExcludeSemantics(
                child: IgnorePointer(
                  child: Switch(value: switchValue, onChanged: null),
                ),
              ),
            ] else if (trailingIcon != null) ...[
              const SizedBox(width: AppSpacing.spaceXs),
              Icon(trailingIcon, color: colors.onSurfaceVariant),
            ],
          ],
        ),
      ),
    );
    if (tap == null) return MergeSemantics(child: content);
    return MergeSemantics(
      child: Semantics(
        button: !widget.link && switchValue == null,
        link: widget.link,
        toggled: switchValue,
        child: Material(
          type: MaterialType.transparency,
          child: FocusRing(
            borderRadius: radius,
            child: InkWell(
              focusNode: _focus,
              onTap: () {
                _focus.requestFocus();
                tap();
              },
              borderRadius: radius,
              hoverColor: colors.surfaceContainerLow,
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}

/// The name of a [SettingsRow] in `label-lg` with its value in `body-md` at
/// the end of the same line; the value drops under the name when there is
/// no room and from a text scale of
/// `GroupedListTokens.dangerActionStackAtScale`.
class _LabelAndValue extends StatelessWidget {
  const new({
    required this.label,
    required this.labelColor,
    required this.value,
    required this.valueKey,
    required this.valueColor,
  });

  final String label;
  final Color labelColor;
  final String? value;
  final Key? valueKey;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    final name = Text(
      label,
      style: AppTypography.labelLg.copyWith(color: labelColor),
    );
    final value = this.value;
    if (value == null) return name;
    final valueText = Text(
      value,
      key: valueKey,
      style: AppTypography.bodyMd.copyWith(
        color: valueColor,
        fontWeight: FontWeight.w500,
      ),
    );
    final stack =
        MediaQuery.textScalerOf(context).scale(1) >=
        GroupedListTokens.dangerActionStackAtScale;
    if (stack) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [name, valueText],
      );
    }
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: AppSpacing.spaceSm,
        children: [name, valueText],
      ),
    );
  }
}

/// One settings group (DESIGN `grouped-list`): the [title] as a heading
/// outside a white card of [rows], an optional [footer] note, and the
/// `group-gap` below it.
class SettingsGroup extends StatelessWidget {
  /// Creates a group.
  const new({
    super.key,
    required this.rows,
    this.title,
    this.footer,
    this.action,
  });

  /// The title of the group, or `null` for none.
  final String? title;

  /// The rows of the card.
  final List<Widget> rows;

  /// A note under the card, or `null`.
  final String? footer;

  /// A tonal button shown inside the card after the last row, or `null`.
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: GroupedListTokens.groupGap),
    child: GroupedListSection(
      title: title,
      rows: rows,
      footer: footer,
      action: action,
    ),
  );
}

/// One choice of [showSettingsChoice].
class SettingsChoice<T> {
  /// Creates a choice.
  const new({
    required this.value,
    required this.label,
    this.labelLocale,
    this.subtitle,
  });

  /// What the choice stands for.
  final T value;

  /// The text of the choice.
  final String label;

  /// The language [label] is written in, when it differs from the app's.
  final Locale? labelLocale;

  /// A line under [label], or `null`.
  final String? subtitle;
}

/// Opens the choices of a pick-one setting: a bottom sheet on compact and
/// medium windows, a dialog on expanded ones, [title] on top, one radio row
/// per choice with [selected] checked. Choosing a row closes it with that
/// value, so the caller applies it at once; choosing the checked row, or
/// "Đóng", closes it with `null`.
Future<T?> showSettingsChoice<T>(
  BuildContext context, {
  required String title,
  required List<SettingsChoice<T>> choices,
  required T selected,
}) {
  Widget rows(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final choice in choices)
        SettingsChoiceRow(
          label: choice.label,
          labelLocale: choice.labelLocale,
          subtitle: choice.subtitle,
          selected: choice.value == selected,
          onSelected: () => Navigator.of(context).pop(choice.value),
          onReselected: () => Navigator.of(context).pop(),
        ),
    ],
  );
  if (windowClassOf(context) == WindowClass.expanded) {
    return showDialog<T>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: pickerSheetMaxWidth,
          child: SingleChildScrollView(child: rows(context)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(AppLocalizations.of(context).commonClose),
          ),
        ],
      ),
    );
  }
  return showAppModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: pickerSheetConstraintsOf(context),
    builder: (context) => PickerSheetFrame(title: title, child: rows(context)),
  );
}
