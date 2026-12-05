import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';
import 'package:our_money/presentation/theme/motion.dart';

/// Diameter of the record button (DESIGN `fab-record` `size`).
const double fabRecordSize = 56;

/// Size of its `[+]` icon (DESIGN `fab-record` `iconSize`).
const double fabRecordIconSize = 28;

/// How far the record button rises above the top of the bottom bar's items
/// (DESIGN `fab-record` `offsetY`).
const double fabRecordOffsetY = -20;

/// DESIGN `fab-record`: the round `[+]` button in the middle of the bottom bar,
/// `primary` with an `on-primary` icon and the `level-2` shadow.
///
/// Its accessible label and tooltip are "Ghi Giao dịch". It scales down
/// slightly while pressed ([PressScale]) and shows the [FocusRing] when it
/// has keyboard focus.
class FabRecord extends StatelessWidget {
  /// Creates the record button.
  const new({super.key, required this.onPressed, this.focusNode});

  /// Called when the button is pressed.
  final VoidCallback onPressed;

  /// The focus of the button, or `null` for its own: the record form gives
  /// the focus back to it when it closes.
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final label = AppLocalizations.of(context).recordTransaction;
    const shape = CircleBorder();
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: Semantics(
        container: true,
        button: true,
        label: label,
        child: PressScale(
          child: FocusRing(
            borderRadius: BorderRadius.circular(AppRadius.full),
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: context.appElevation.level2,
              ),
              child: Material(
                color: colors.primary,
                shape: shape,
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onPressed,
                  focusNode: focusNode,
                  customBorder: shape,
                  focusColor: Colors.transparent,
                  child: SizedBox.square(
                    dimension: fabRecordSize,
                    child: Icon(
                      Symbols.add_rounded,
                      size: fabRecordIconSize,
                      color: colors.onPrimary,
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
