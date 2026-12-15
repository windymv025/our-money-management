import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/categories/category.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/transaction.dart';
import 'package:our_money/presentation/categories/category_icons.dart';
import 'package:our_money/presentation/theme/app_colors.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Size of the round icon of a category (DESIGN `picker-sheet`
/// `categoryIconSize`, `transaction-row` `leadingIconSize`).
const double categoryIconSize = 40;

/// Size of the glyph of a transfer in its round icon.
const double transferIconGlyphSize = 20;

/// Size of the glyph of a category icon in its round icon (UX-DR407).
const double categoryGlyphSize = CategoryIconTokens.glyphSize;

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
      // The opacity is baked into the colour: no layer per icon.
      Icon(
        glyph.secondary,
        size: size,
        color: secondaryColor.withValues(
          alpha: secondaryColor.a * duotoneSecondaryOpacity,
        ),
      ),
      Icon(glyph.primary, size: size, color: color),
    ],
  );
}

/// The opacity of the lighter layer of a duotone icon (UX-DR407
/// `[ASSUMPTION]`).
const double duotoneSecondaryOpacity = CategoryIconTokens.duotoneLayerOpacity;

/// The transaction kind a category of [kind] is drawn as.
TransactionKind transactionKindOfCategory(CategoryKind kind) => switch (kind) {
  CategoryKind.expense => TransactionKind.expense,
  CategoryKind.income => TransactionKind.income,
};

/// The two colours of a round category icon: the glyph (also the lighter
/// layer of a duotone glyph, and the initial letter) and the circle.
typedef CategoryIconPaint = ({Color glyph, Color fill});

/// The family of an initial letter: no icon, or a key this app does not know
/// (DESIGN `category-icon` `noIconFamily`).
const CategoryIconFamily noIconFamily = CategoryIconFamily.slate;

/// The family of a transfer (DESIGN `category-icon` `transferFamily`).
const CategoryIconFamily transferIconFamily = CategoryIconFamily.slate;

/// The family drawn for an expense category whose icon is in the green
/// family: green is for income only (DESIGN `category-icon`
/// `expenseOnGreen`).
const CategoryIconFamily expenseOnGreenFamily = CategoryIconFamily.slate;

/// The colours of a category icon in [style] (Story 4.21, DESIGN
/// `category-icon`).
///
/// [kind] is the kind of the transaction or category the icon stands for.
/// [family] is the family of the icon in the catalog, `null` for an initial
/// letter (no icon, or a key this app does not know). A transfer has no
/// family. [dark] picks the `-dark` tokens and the 16% circle. The tokens of
/// the three kinds and of `mono` come from [colors], so they follow the
/// colour theme and the Income and Expense pair the user chose.
CategoryIconPaint categoryIconPaint({
  required CategoryIconStyle style,
  required TransactionKind kind,
  required CategoryIconFamily? family,
  required AppColors colors,
  required bool dark,
}) {
  final fillOpacity = dark
      ? CategoryIconTokens.fillOpacityDark
      : CategoryIconTokens.fillOpacity;
  switch (style) {
    case CategoryIconStyle.byCategory:
      final CategoryIconFamily used;
      if (kind == TransactionKind.transfer) {
        used = transferIconFamily;
      } else if (family == null) {
        used = noIconFamily;
      } else if (kind == TransactionKind.expense &&
          family == CategoryIconFamily.green) {
        used = expenseOnGreenFamily;
      } else {
        used = family;
      }
      final glyph = categoryFamilyColor(used, dark: dark);
      return (glyph: glyph, fill: glyph.withValues(alpha: fillOpacity));
    case CategoryIconStyle.byKind:
      final (glyph, fill) = switch (kind) {
        TransactionKind.expense => (colors.expenseText, colors.expense),
        TransactionKind.income => (colors.incomeText, colors.income),
        TransactionKind.transfer => (colors.primary, colors.primary),
      };
      return (glyph: glyph, fill: fill.withValues(alpha: fillOpacity));
    case CategoryIconStyle.mono:
      return (glyph: colors.onSurface, fill: colors.surfaceContainerHighest);
  }
}

/// The colour of [family] in light mode, or its `-dark` colour when [dark].
Color categoryFamilyColor(CategoryIconFamily family, {required bool dark}) =>
    dark
    ? darkCategoryColorTokens['${family.name}$darkTokenSuffix']!
    : lightCategoryColorTokens[family.name]!;

/// The round icon of a category (UX-DR407, UX-DR452, UX-DR453): its Phosphor
/// duotone glyph when [iconKey] is a key of the catalog, otherwise (no icon,
/// or a key this app does not know) the first letter of [name]; or, for a
/// transfer ([CategoryIcon.transfer]), `swap_horiz`. The colours follow the
/// user's `category_icon_style` ([categoryIconPaint]); [kind] is the kind of
/// the category or transaction the icon stands for. Screen readers skip it:
/// the name is always next to it.
class CategoryIcon extends ConsumerWidget {
  /// Creates the icon of the category named [name], of kind [kind].
  const new(
    String this.name, {
    required this.kind,
    this.iconKey,
    this.size = categoryIconSize,
    this.style,
    super.key,
  });

  /// Creates the icon of a transfer, which has no category.
  const new transfer({this.size = categoryIconSize, this.style, super.key})
    : name = null,
      iconKey = null,
      kind = TransactionKind.transfer;

  /// Draws the icon in this style, for the preview of the style on the
  /// settings screen; `null` follows the user's `category_icon_style`.
  final CategoryIconStyle? style;

  /// The diameter of the round icon.
  final double size;

  /// The `icon` of the category, or `null`.
  final String? iconKey;

  /// The category name, or `null` for a transfer.
  final String? name;

  /// The kind the icon stands for.
  final TransactionKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final name = this.name?.trim();
    final entry = name == null ? null : categoryIconOf(iconKey);
    final paint = categoryIconPaint(
      style: style ?? ref.watch(categoryIconStyleProvider),
      kind: kind,
      family: entry == null ? null : categoryIconFamilyOf(iconKey),
      colors: colors,
      dark: Theme.brightnessOf(context) == Brightness.dark,
    );
    final Widget glyph;
    if (name == null) {
      glyph = Icon(
        Symbols.swap_horiz_rounded,
        weight: 400,
        size: transferIconGlyphSize,
        color: paint.glyph,
      );
    } else if (entry != null) {
      glyph = DuotoneIcon(
        entry.glyph,
        size: categoryGlyphSize,
        color: paint.glyph,
        secondaryColor: paint.glyph,
      );
    } else {
      glyph = Text(
        name.isEmpty ? '' : name.characters.first.toUpperCase(),
        textScaler: TextScaler.noScaling,
        style: AppTypography.labelLg.copyWith(color: paint.glyph),
      );
    }
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: paint.fill, shape: BoxShape.circle),
        child: glyph,
      ),
    );
  }
}
