import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Size of the `field-error` icon (DESIGN `field-error` `iconSize`).
const double fieldErrorIconSize = 16;

/// DESIGN `field-error`: the `error` icon and the [message] in `error`
/// colour (`body-sm`), so an error never shows by colour alone.
///
/// Used under a text field (as its `errorBuilder`) and under a form.
class FieldError extends StatelessWidget {
  /// Creates the error line.
  const new({super.key, required this.message});

  /// The error text.
  final String message;

  @override
  Widget build(BuildContext context) {
    final color = context.appColors.error;
    final style = AppTypography.bodySm.copyWith(color: color);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          // Centres the icon on the first 18px line of `body-sm`.
          padding: const EdgeInsets.only(top: 1),
          child: ExcludeSemantics(
            child: Icon(
              Symbols.error_rounded,
              size: fieldErrorIconSize,
              color: color,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.spaceXs),
        Expanded(child: Text(message, style: style)),
      ],
    );
  }
}
