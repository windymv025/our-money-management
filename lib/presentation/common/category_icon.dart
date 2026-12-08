import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/categories/category_icons.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';

/// Size of the round icon of a category (DESIGN `picker-sheet`
/// `categoryIconSize`, `transaction-row` `leadingIconSize`).
const double categoryIconSize = 40;

/// Size of the glyph of a transfer in its round icon.
const double transferIconGlyphSize = 20;

/// Size of the glyph of a category icon in its round icon (UX-DR407).
const double categoryGlyphSize = 22;

/// A Phosphor duotone glyph: the lighter layer ([secondaryColor] at 0.20
/// opacity) under the main strokes in [color].
class DuotoneIcon extends StatelessWidget {
  /// Creates the icon.
  const new(
    this.glyph, {
    required this.size,
    required this.color,
    required this.secondaryColor,
    super.key,
  });

  /// The two layers.
  final DuotoneGlyph glyph;

  /// The size of the glyph.
  final double size;

  /// The colour of the main strokes.
  final Color color;

  /// The colour of the lighter layer.
  final Color secondaryColor;

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.center,
    children: [
      Opacity(
        opacity: duotoneSecondaryOpacity,
        child: Icon(glyph.secondary, size: size, color: secondaryColor),
      ),
      Icon(glyph.primary, size: size, color: color),
    ],
  );
}

/// The opacity of the lighter layer of a duotone icon (UX-DR407
/// `[ASSUMPTION]`).
const double duotoneSecondaryOpacity = 0.20;

/// The round icon of a category on `surface-container-high` (UX-DR407): its
/// Phosphor duotone glyph when [iconKey] is a key of the catalog, otherwise
/// (no icon, or a key this app does not know) the first letter of [name];
/// or, for a transfer ([CategoryIcon.transfer]), `swap_horiz` on
/// `surface-container-highest` (DESIGN `transaction-row`). Screen readers
/// skip it: the name is always next to it.
class CategoryIcon extends StatelessWidget {
  /// Creates the icon of the category named [name].
  const new(
    String this.name, {
    this.iconKey,
    this.size = categoryIconSize,
    super.key,
  });

  /// Creates the icon of a transfer, which has no category.
  const new transfer({this.size = categoryIconSize, super.key})
    : name = null,
      iconKey = null;

  /// The diameter of the round icon.
  final double size;

  /// The `icon` of the category, or `null`.
  final String? iconKey;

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
    } else if (categoryIconOf(iconKey) case final entry?) {
      glyph = DuotoneIcon(
        entry.glyph,
        size: categoryGlyphSize,
        color: colors.onSurfaceVariant,
        secondaryColor: colors.primary,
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
        width: size,
        height: size,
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
