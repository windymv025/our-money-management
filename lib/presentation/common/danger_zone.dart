import 'package:material_ui/material_ui.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/grouped_list.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// One destructive action of a [DangerZone].
class DangerZoneAction {
  /// Creates an action.
  const new({
    required this.title,
    required this.buttonLabel,
    required this.onPressed,
    this.description,
    this.icon,
    this.buttonKey,
  });

  /// The name of the action.
  final String title;

  /// One line about what it does.
  final String? description;

  /// The label of the button.
  final String buttonLabel;

  /// Called when the button is pressed; `null` disables it.
  final VoidCallback? onPressed;

  /// The icon before the button label, or `null`.
  final Widget? icon;

  /// The key of the button, for tests.
  final Key? buttonKey;
}

/// DESIGN `danger-zone`: the last group of a screen that has destructive
/// actions, titled "Vùng nguy hiểm". Each row is a title and a one-line
/// consequence with a [DangerTonalButton] at the end; from a text scale of
/// [GroupedListTokens.dangerActionStackAtScale] the button moves under the
/// text, start-aligned. Put it after a gap of
/// `GroupedListTokens.dangerZoneGap`, never next to the primary action.
class DangerZone extends StatelessWidget {
  /// Creates the zone.
  const new({super.key, required this.actions});

  /// The destructive actions, top to bottom.
  final List<DangerZoneAction> actions;

  @override
  Widget build(BuildContext context) => GroupedListSection(
    title: AppLocalizations.of(context).dangerZoneTitle,
    rows: [for (final action in actions) _DangerZoneRow(action: action)],
  );
}

class _DangerZoneRow extends StatelessWidget {
  const new({required this.action});

  final DangerZoneAction action;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final stack =
        MediaQuery.textScalerOf(context).scale(1) >=
        GroupedListTokens.dangerActionStackAtScale;
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          action.title,
          style: AppTypography.labelLg.copyWith(color: colors.onSurface),
        ),
        if (action.description case final description?)
          Text(
            description,
            style: AppTypography.bodySm.copyWith(color: colors.onSurfaceMuted),
          ),
      ],
    );
    final label = Text(action.buttonLabel);
    final button = action.icon == null
        ? DangerTonalButton(
            key: action.buttonKey,
            onPressed: action.onPressed,
            child: label,
          )
        : DangerTonalButton.icon(
            key: action.buttonKey,
            onPressed: action.onPressed,
            icon: action.icon,
            label: label,
          );
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.spaceMd),
      child: stack
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                text,
                const SizedBox(height: AppSpacing.spaceSmMd),
                button,
              ],
            )
          : Row(
              children: [
                Expanded(child: text),
                const SizedBox(width: AppSpacing.spaceSmMd),
                button,
              ],
            ),
    );
  }
}
