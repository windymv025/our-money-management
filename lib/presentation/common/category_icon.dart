import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';

/// Size of the round icon of a category (DESIGN `picker-sheet`
/// `categoryIconSize`, `transaction-row` `leadingIconSize`).
const double categoryIconSize = 40;

/// Size of the glyph of a transfer in its round icon.
const double transferIconGlyphSize = 20;

/// The round icon of a category: the first letter of [name] on
/// `surface-container-high` (categories have no icon yet); or, for a
/// transfer ([CategoryIcon.transfer]), `swap_horiz` on
/// `surface-container-highest` (DESIGN `transaction-row`). Screen readers
/// skip it: the name is always next to it.
class CategoryIcon extends StatelessWidget {
  /// Creates the icon of the category named [name].
  const new(String this.name, {super.key});

  /// Creates the icon of a transfer, which has no category.
  const new transfer({super.key}) : name = null;

  /// The category name, or `null` for a transfer.
  final String? name;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final name = this.name?.trim();
    final Widget glyph;
    if (name == null) {
      glyph = Icon(
        Symbols.swap_horiz_rounded,
        size: transferIconGlyphSize,
        color: colors.onSurfaceVariant,
      );
    } else {
      glyph = Text(
        name.isEmpty ? '' : name.characters.first.toUpperCase(),
        textScaler: TextScaler.noScaling,
        style: AppTypography.labelLg.copyWith(color: colors.onSurface),
      );
    }
    return ExcludeSemantics(
      child: Container(
        width: categoryIconSize,
        height: categoryIconSize,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: name == null
              ? colors.surfaceContainerHighest
              : colors.surfaceContainerHigh,
          shape: BoxShape.circle,
        ),
        child: glyph,
      ),
    );
  }
}
