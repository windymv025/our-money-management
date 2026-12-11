// The design tokens of DESIGN.md
// (`_bmad-output/planning-artifacts/ux-designs/ux-our-money-management-2026-11-24/DESIGN.md`),
// copied value by value from its frontmatter.
//
// This is the only file under `lib/` that may contain colour values. Dark
// values are the `-dark` tokens copied by hand, never computed in code.
// `test/presentation/theme/design_tokens_test.dart` compares every value with
// DESIGN.md, so a change there must be copied here.

import 'package:material_ui/material_ui.dart';

/// Opacity of the `scrim` colour behind dialogs and bottom sheets (DESIGN
/// `confirm-dialog` and `bottom-sheet` `scrimOpacity`).
const double scrimOpacity = 0.32;

/// Opacity of the `surface` background of the top app bar (DESIGN
/// `top-app-bar` `backgroundOpacity`). Solid under high contrast.
const double topAppBarOpacity = 0.85;

/// Opacity of the `surface` background of the bottom navigation bar (DESIGN
/// `bottom-nav` `backgroundOpacity`). Solid under high contrast.
const double bottomNavOpacity = 0.9;

/// Blur behind the top app bar and the bottom navigation bar, in logical
/// pixels (DESIGN `top-app-bar` and `bottom-nav` `backdropBlur`). Off under
/// high contrast.
const double barBackdropBlur = 24;

/// Light-mode colours, keyed by the DESIGN token name.
const Map<String, Color> lightColorTokens = {
  'primary': Color(0xFF0F766E),
  'on-primary': Color(0xFFFFFFFF),
  'primary-container': Color(0xFF0F766E),
  'on-primary-container': Color(0xFFA3FAEF),
  'primary-fixed': Color(0xFF9CF2E8),
  'on-primary-fixed-variant': Color(0xFF00504A),
  'secondary': Color(0xFFD97706),
  'income': Color(0xFF10B981),
  'expense': Color(0xFFF43F5E),
  'transfer': Color(0xFF131B2E),
  'pending': Color(0xFFD97706),
  'pending-container': Color(0xFFFEF3C7),
  'on-pending-container': Color(0xFF92400E),
  'surface': Color(0xFFFAF8FF),
  'surface-container-lowest': Color(0xFFFFFFFF),
  'surface-container-low': Color(0xFFF2F3FF),
  'surface-container': Color(0xFFEAEDFF),
  'surface-container-high': Color(0xFFE2E7FF),
  'surface-container-highest': Color(0xFFDAE2FD),
  'on-surface': Color(0xFF131B2E),
  'on-surface-variant': Color(0xFF3E4947),
  'outline': Color(0xFF6E7977),
  'outline-variant': Color(0xFFBDC9C6),
  'outline-field': Color(0xFF879290),
  'error': Color(0xFFBA1A1A),
  'on-error': Color(0xFFFFFFFF),
  'error-container': Color(0xFFFFDAD6),
  'on-error-container': Color(0xFF93000A),
  'income-text': Color(0xFF047857),
  'expense-text': Color(0xFFBE123C),
  'inverse-surface': Color(0xFF283044),
  'inverse-on-surface': Color(0xFFEEF0FF),
  'scrim': Color(0xFF000000),
  'chart-1': Color(0xFF6D28D9),
  'chart-2': Color(0xFF38BDF8),
  'chart-3': Color(0xFF2563EB),
  'chart-4': Color(0xFF84CC16),
  'chart-5': Color(0xFF0891B2),
  'chart-6': Color(0xFF312E81),
  'chart-7': Color(0xFFC026D3),
  'chart-8': Color(0xFFDB2777),
  'chart-line': Color(0xFF1E1B4B),
};

/// Dark-mode colours, keyed by the DESIGN token name (light name + `-dark`).
const Map<String, Color> darkColorTokens = {
  'primary-dark': Color(0xFF4FD1C0),
  'on-primary-dark': Color(0xFF00302B),
  'primary-container-dark': Color(0xFF00504A),
  'on-primary-container-dark': Color(0xFFA3FAEF),
  'primary-fixed-dark': Color(0xFF9CF2E8),
  'on-primary-fixed-variant-dark': Color(0xFF00504A),
  'secondary-dark': Color(0xFFF59E0B),
  'income-dark': Color(0xFF34D399),
  'expense-dark': Color(0xFFFB7185),
  'transfer-dark': Color(0xFFE2F2EF),
  'pending-dark': Color(0xFFF59E0B),
  'pending-container-dark': Color(0xFF3B2A07),
  'on-pending-container-dark': Color(0xFFFCD34D),
  'surface-dark': Color(0xFF061E1C),
  'surface-container-lowest-dark': Color(0xFF0C2A27),
  'surface-container-low-dark': Color(0xFF0F2522),
  'surface-container-dark': Color(0xFF173835),
  'surface-container-high-dark': Color(0xFF1E423F),
  'surface-container-highest-dark': Color(0xFF264C49),
  'on-surface-dark': Color(0xFFE2F2EF),
  'on-surface-variant-dark': Color(0xFFA9C2BD),
  'outline-dark': Color(0xFF7F9894),
  'outline-variant-dark': Color(0xFF3F5A56),
  'outline-field-dark': Color(0xFF5E7A76),
  'error-dark': Color(0xFFFFB4AB),
  'on-error-dark': Color(0xFF690005),
  'error-container-dark': Color(0xFF93000A),
  'on-error-container-dark': Color(0xFFFFDAD6),
  'income-text-dark': Color(0xFF6EE7B7),
  'expense-text-dark': Color(0xFFFDA4AF),
  'inverse-surface-dark': Color(0xFFD2E7E3),
  'inverse-on-surface-dark': Color(0xFF0C2A27),
  'scrim-dark': Color(0xFF000000),
  'chart-1-dark': Color(0xFF8B5CF6),
  'chart-2-dark': Color(0xFFBAE6FD),
  'chart-3-dark': Color(0xFF3B82F6),
  'chart-4-dark': Color(0xFFBEF264),
  'chart-5-dark': Color(0xFF22D3EE),
  'chart-6-dark': Color(0xFF6366F1),
  'chart-7-dark': Color(0xFFF0ABFC),
  'chart-8-dark': Color(0xFFEC4899),
  'chart-line-dark': Color(0xFFF5F3FF),
};

/// The four Income and Expense colours of one mode (Story 13.1): the icon
/// tones (`income`, `expense`) and the text tones (`income-text`,
/// `expense-text`).
@immutable
class IncomeExpenseTones {
  /// Creates the tones.
  const new({
    required this.income,
    required this.incomeText,
    required this.expense,
    required this.expenseText,
  });

  /// `income`: icons, dots and tints.
  final Color income;

  /// `income-text`: amount text.
  final Color incomeText;

  /// `expense`: icons, dots and tints.
  final Color expense;

  /// `expense-text`: amount text.
  final Color expenseText;

  /// The tones keyed by the base token name.
  Map<String, Color> get tokens => {
    'income': income,
    'income-text': incomeText,
    'expense': expense,
    'expense-text': expenseText,
  };
}

/// One pair of Income and Expense colours the user can choose (Story 13.1).
@immutable
class IncomeExpensePair {
  /// Creates a pair.
  const new({required this.id, required this.light, required this.dark});

  /// The id stored in `users/{uid}.income_expense_colors`.
  final String id;

  /// The tones in light mode.
  final IncomeExpenseTones light;

  /// The tones in dark mode.
  final IncomeExpenseTones dark;
}

/// The id of the default pair: green Income, red Expense, the DESIGN tokens.
const String defaultIncomeExpensePairId = 'green_red';

/// The pairs the user can choose, the default first. The default pair is the
/// DESIGN tokens (`design_tokens_test` checks it); the others are tuned so
/// text tones reach 4.5:1 and icon tones 3:1 on `surface` and
/// `surface-container-lowest` in every colour theme (`contrast_test`).
const List<IncomeExpensePair> incomeExpensePairs = [
  IncomeExpensePair(
    id: defaultIncomeExpensePairId,
    light: IncomeExpenseTones(
      income: Color(0xFF10B981),
      incomeText: Color(0xFF047857),
      expense: Color(0xFFF43F5E),
      expenseText: Color(0xFFBE123C),
    ),
    dark: IncomeExpenseTones(
      income: Color(0xFF34D399),
      incomeText: Color(0xFF6EE7B7),
      expense: Color(0xFFFB7185),
      expenseText: Color(0xFFFDA4AF),
    ),
  ),
  IncomeExpensePair(
    id: 'blue_red',
    light: IncomeExpenseTones(
      income: Color(0xFF2563EB),
      incomeText: Color(0xFF1D4ED8),
      expense: Color(0xFFE11D48),
      expenseText: Color(0xFFBE123C),
    ),
    dark: IncomeExpenseTones(
      income: Color(0xFF60A5FA),
      incomeText: Color(0xFF93C5FD),
      expense: Color(0xFFFB7185),
      expenseText: Color(0xFFFDA4AF),
    ),
  ),
  IncomeExpensePair(
    id: 'red_green',
    light: IncomeExpenseTones(
      income: Color(0xFFE11D48),
      incomeText: Color(0xFFBE123C),
      expense: Color(0xFF059669),
      expenseText: Color(0xFF047857),
    ),
    dark: IncomeExpenseTones(
      income: Color(0xFFFB7185),
      incomeText: Color(0xFFFDA4AF),
      expense: Color(0xFF34D399),
      expenseText: Color(0xFF6EE7B7),
    ),
  ),
  IncomeExpensePair(
    id: 'teal_orange',
    light: IncomeExpenseTones(
      income: Color(0xFF0D9488),
      incomeText: Color(0xFF0F766E),
      expense: Color(0xFFEA580C),
      expenseText: Color(0xFFC2410C),
    ),
    dark: IncomeExpenseTones(
      income: Color(0xFF2DD4BF),
      incomeText: Color(0xFF5EEAD4),
      expense: Color(0xFFFB923C),
      expenseText: Color(0xFFFDBA74),
    ),
  ),
  IncomeExpensePair(
    id: 'blue_orange',
    light: IncomeExpenseTones(
      income: Color(0xFF2563EB),
      incomeText: Color(0xFF1D4ED8),
      expense: Color(0xFFEA580C),
      expenseText: Color(0xFFC2410C),
    ),
    dark: IncomeExpenseTones(
      income: Color(0xFF60A5FA),
      incomeText: Color(0xFF93C5FD),
      expense: Color(0xFFFB923C),
      expenseText: Color(0xFFFDBA74),
    ),
  ),
];

/// The default pair, the first of [incomeExpensePairs].
IncomeExpensePair get defaultIncomeExpensePair => incomeExpensePairs.first;

/// The pair with [id], or `null` when there is none.
IncomeExpensePair? incomeExpensePairNamed(String? id) {
  for (final pair in incomeExpensePairs) {
    if (pair.id == id) return pair;
  }
  return null;
}

/// The pair to show for the stored [id]: the default for a missing or unknown
/// one. The stored value is never changed.
IncomeExpensePair resolveIncomeExpensePair(String? id) =>
    incomeExpensePairNamed(id) ?? defaultIncomeExpensePair;

/// Suffix of the dark-mode twin of a colour or elevation token.
const String darkTokenSuffix = '-dark';

/// The font family bundled from `assets/fonts/` (Plus Jakarta Sans).
const String appFontFamily = 'PlusJakartaSans';

/// One DESIGN typography token, in DESIGN units.
@immutable
class TypographyToken {
  /// Creates a typography token.
  const new({
    required this.fontSize,
    required this.fontWeight,
    required this.lineHeight,
    this.letterSpacingEm = 0,
  });

  /// Font size in logical pixels.
  final double fontSize;

  /// Font weight.
  final FontWeight fontWeight;

  /// Line height in logical pixels.
  final double lineHeight;

  /// Letter spacing in em (multiples of [fontSize]).
  final double letterSpacingEm;
}

/// The 13 typography tokens, keyed by the DESIGN token name. Every token uses
/// [appFontFamily].
const Map<String, TypographyToken> typographyTokens = {
  'display-lg': TypographyToken(
    fontSize: 34,
    fontWeight: FontWeight.w700,
    lineHeight: 42,
    letterSpacingEm: -0.02,
  ),
  'display-lg-mobile': TypographyToken(
    fontSize: 28,
    fontWeight: FontWeight.w700,
    lineHeight: 36,
    letterSpacingEm: -0.015,
  ),
  'headline-lg': TypographyToken(
    fontSize: 24,
    fontWeight: FontWeight.w600,
    lineHeight: 32,
    letterSpacingEm: -0.01,
  ),
  'headline-md': TypographyToken(
    fontSize: 20,
    fontWeight: FontWeight.w600,
    lineHeight: 28,
  ),
  'headline-sm': TypographyToken(
    fontSize: 18,
    fontWeight: FontWeight.w600,
    lineHeight: 24,
  ),
  'body-lg': TypographyToken(
    fontSize: 16,
    fontWeight: FontWeight.w400,
    lineHeight: 24,
  ),
  'body-md': TypographyToken(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    lineHeight: 20,
  ),
  'body-sm': TypographyToken(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    lineHeight: 18,
  ),
  'label-lg': TypographyToken(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    lineHeight: 20,
    letterSpacingEm: 0.01,
  ),
  'label-md': TypographyToken(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    lineHeight: 18,
    letterSpacingEm: 0.02,
  ),
  'label-sm': TypographyToken(
    fontSize: 11,
    fontWeight: FontWeight.w600,
    lineHeight: 16,
    letterSpacingEm: 0.03,
  ),
  'currency-display': TypographyToken(
    fontSize: 32,
    fontWeight: FontWeight.w700,
    lineHeight: 42,
    letterSpacingEm: -0.02,
  ),
  'currency-body': TypographyToken(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    lineHeight: 22,
  ),
};

/// The spacing scale, in logical pixels.
abstract final class AppSpacing {
  /// `space-2xs`: vertical padding of pills and tags only.
  static const double space2xs = 2;

  /// `space-xs`.
  static const double spaceXs = 4;

  /// `space-sm`.
  static const double spaceSm = 8;

  /// `space-sm-md`.
  static const double spaceSmMd = 12;

  /// `space-md`.
  static const double spaceMd = 16;

  /// `space-lg`.
  static const double spaceLg = 24;

  /// `space-xl`.
  static const double spaceXl = 32;

  /// `margin`: screen margin on compact windows.
  static const double margin = 16;

  /// `margin-tablet`: screen margin on medium windows.
  static const double marginTablet = 24;

  /// `margin-desktop`: screen margin on expanded windows.
  static const double marginDesktop = 32;

  /// `gutter`.
  static const double gutter = 16;

  /// `gutter-sm`.
  static const double gutterSm = 12;

  /// `min-touch-target`: on Android and touch screens. A desktop pointer
  /// needs at least 24 (WCAG 2.5.8).
  static const double minTouchTarget = 48;
}

/// The spacing tokens, keyed by the DESIGN token name.
const Map<String, double> spacingTokens = {
  'space-2xs': AppSpacing.space2xs,
  'space-xs': AppSpacing.spaceXs,
  'space-sm': AppSpacing.spaceSm,
  'space-sm-md': AppSpacing.spaceSmMd,
  'space-md': AppSpacing.spaceMd,
  'space-lg': AppSpacing.spaceLg,
  'space-xl': AppSpacing.spaceXl,
  'margin': AppSpacing.margin,
  'margin-tablet': AppSpacing.marginTablet,
  'margin-desktop': AppSpacing.marginDesktop,
  'gutter': AppSpacing.gutter,
  'gutter-sm': AppSpacing.gutterSm,
  'min-touch-target': AppSpacing.minTouchTarget,
};

/// The corner radius scale ("roundness 8"), in logical pixels.
abstract final class AppRadius {
  /// `sm`: checkbox frame.
  static const double sm = 4;

  /// `DEFAULT`: inner tiles, text fields, snackbar.
  static const double base = 8;

  /// `md`: cards, transaction rows, keypad keys.
  static const double md = 12;

  /// `lg`: amount input, primary button, chart frame.
  static const double lg = 16;

  /// `xl`: dialogs and the top corners of bottom sheets.
  static const double xl = 24;

  /// `full`: chips, pills, text buttons.
  static const double full = 9999;
}

/// The radius tokens, keyed by the DESIGN token name.
const Map<String, double> radiusTokens = {
  'sm': AppRadius.sm,
  'DEFAULT': AppRadius.base,
  'md': AppRadius.md,
  'lg': AppRadius.lg,
  'xl': AppRadius.xl,
  'full': AppRadius.full,
};

/// Light-mode shadows, keyed by the DESIGN token name. Each CSS
/// `box-shadow` layer `x y blur rgba(...)` becomes a [BoxShadow] with the
/// same offset and blur and no spread; `none` is an empty list.
const Map<String, List<BoxShadow>> lightElevationTokens = {
  'level-0': [],
  'level-1': [
    BoxShadow(
      offset: Offset(0, 1),
      blurRadius: 3,
      color: Color.fromRGBO(15, 23, 42, 0.04),
    ),
    BoxShadow(
      offset: Offset(0, 6),
      blurRadius: 16,
      color: Color.fromRGBO(15, 118, 110, 0.05),
    ),
  ],
  'level-1-row': [
    BoxShadow(
      offset: Offset(0, 1),
      blurRadius: 2,
      color: Color.fromRGBO(0, 0, 0, 0.05),
    ),
  ],
  'bar-top': [
    BoxShadow(
      offset: Offset(0, 1),
      blurRadius: 8,
      color: Color.fromRGBO(0, 0, 0, 0.04),
    ),
  ],
  'bar-bottom': [
    BoxShadow(
      offset: Offset(0, -4),
      blurRadius: 20,
      color: Color.fromRGBO(15, 118, 110, 0.06),
    ),
  ],
  'level-2': [
    BoxShadow(
      offset: Offset(0, 8),
      blurRadius: 24,
      color: Color.fromRGBO(15, 118, 110, 0.24),
    ),
    BoxShadow(
      offset: Offset(0, 2),
      blurRadius: 6,
      color: Color.fromRGBO(15, 23, 42, 0.06),
    ),
  ],
  'level-3': [
    BoxShadow(
      offset: Offset(0, 12),
      blurRadius: 32,
      color: Color.fromRGBO(15, 23, 42, 0.18),
    ),
  ],
};

/// Dark-mode shadows, keyed by the DESIGN token name (light name + `-dark`).
/// Resting levels have no shadow in dark mode.
const Map<String, List<BoxShadow>> darkElevationTokens = {
  'level-0-dark': [],
  'level-1-dark': [],
  'level-1-row-dark': [],
  'bar-top-dark': [],
  'bar-bottom-dark': [],
  'level-2-dark': [
    BoxShadow(
      offset: Offset(0, 8),
      blurRadius: 24,
      color: Color.fromRGBO(0, 0, 0, 0.48),
    ),
  ],
  'level-3-dark': [
    BoxShadow(
      offset: Offset(0, 12),
      blurRadius: 32,
      color: Color.fromRGBO(0, 0, 0, 0.56),
    ),
  ],
};

/// Sizes of the record buttons (DESIGN `quick-record-button`,
/// `button-secondary`, `book-header-actions`, `sidebar-record-button`).
abstract final class RecordButtonTokens {
  /// Minimum height of a quick record or Book header button.
  static const double minHeight = 48;

  /// Size of the icon of a quick record or Book header button.
  static const double iconSize = 20;

  /// Border width of a secondary button.
  static const double secondaryBorderWidth = 1;

  /// Height of the sidebar record button.
  static const double sidebarHeight = 56;

  /// Size of the icon of the sidebar record button.
  static const double sidebarIconSize = 24;
}

/// Sizes and opacities of the tiles of Home's "Ghi nhanh" (DESIGN
/// `quick-entry-tile`).
abstract final class QuickEntryTileTokens {
  /// Minimum height of a tile on a compact or medium window.
  static const double minHeight = 88;

  /// Minimum height of a tile on an expanded window.
  static const double expandedMinHeight = 64;

  /// The three tiles together on an expanded window, at most this wide.
  static const double expandedMaxWidth = 640;

  /// Diameter of the round icon.
  static const double iconDiameter = 44;

  /// Size of the glyph on the round icon.
  static const double iconGlyphSize = 24;

  /// Weight of the glyph on the round icon.
  static const double iconGlyphWeight = 400;

  /// Opacity of the icon circles of Thu and Chuyển, light.
  static const double tintOpacity = 0.12;

  /// Opacity of the icon circles of Thu and Chuyển, dark.
  static const double tintOpacityDark = 0.16;

  /// Opacity of the tint over the whole Chi tile, light.
  static const double expenseTileBackgroundOpacity = 0.08;

  /// Opacity of the tint over the whole Chi tile, dark.
  static const double expenseTileBackgroundOpacityDark = 0.12;

  /// Opacity of the label colour on hover.
  static const double hoverOpacity = 0.08;

  /// Opacity of the label colour on press and splash.
  static const double pressedOpacity = 0.10;

  /// Opacity of the Chi tile border.
  static const double expenseTileBorderOpacity = 0.40;

  /// Width of the tile border.
  static const double borderWidth = 1;
}

/// Sizes of the day heading of the book and of the money account details
/// (DESIGN `day-group-header`).
abstract final class DayGroupHeaderTokens {
  /// Minimum height of the heading (a touch target).
  static const double minHeight = 48;

  /// Size of the `add_circle` icon at the end of the left side.
  static const double addIconSize = 20;
}

/// Sizes of the rows of the transaction lists (DESIGN `transaction-row`).
abstract final class TransactionRowTokens {
  /// Minimum height of a row.
  static const double minHeight = 56;

  /// Diameter of the round icon at the start of a row.
  static const double leadingIconSize = 36;

  /// The text scale from which the note goes to a line of its own.
  static const double noteOwnLineScale = 1.3;

  /// The text scale from which the note shows all its lines.
  static const double noteAllLinesScale = 2;

  /// Lines the note keeps on its own line, below [noteAllLinesScale].
  static const int noteOwnLineMaxLines = 2;
}

/// Sizes of the block of one day (DESIGN `day-group`).
abstract final class DayGroupTokens {
  /// Width of the hairline between two rows.
  static const double dividerHeight = 1;

  /// Where the hairline starts: `space-md` + the icon + `space-sm-md`, so it
  /// starts under the text.
  static const double dividerInsetStart = 64;
}

/// Sizes of the totals strip (DESIGN `summary-strip`).
abstract final class SummaryStripTokens {
  /// Minimum height of the strip.
  static const double minHeight = 56;

  /// The text scale from which the three cells stack.
  static const double stackAtScale = 1.3;

  /// Height of the bar under the selected cell of a selectable strip.
  static const double selectableIndicatorHeight = 3;
}

/// Sizes of the pinned header of the book (DESIGN `book-toolbar`).
abstract final class BookToolbarTokens {
  /// Size of the search and filter buttons (`iconButtonSize`).
  static const double iconButtonSize = 48;

  /// Width of the search field on an expanded window
  /// (`searchFieldWidthExpanded`).
  static const double searchFieldWidthExpanded = 320;

  /// The share of the window height above which the header scrolls with the
  /// list instead of staying pinned.
  static const double maxPinnedShare = 0.4;

  /// Height of the hairline under the pinned header once the list scrolls
  /// under it.
  static const double dividerHeight = 1;
}

/// Sizes of the scope note (DESIGN `scope-note`).
abstract final class ScopeNoteTokens {
  /// Size of the `info` icon.
  static const double infoIconSize = 20;
}

/// Light-mode colours of the nine category icon families, keyed by the
/// DESIGN `category-colors` token name (Story 4.21).
const Map<String, Color> lightCategoryColorTokens = {
  'amber': Color(0xFF99600F),
  'sand': Color(0xFF8A5434),
  'teal': Color(0xFF11786C),
  'sky': Color(0xFF1D6E9E),
  'indigo': Color(0xFF3D56C4),
  'violet': Color(0xFF6646C2),
  'pink': Color(0xFFA33D7A),
  'green': Color(0xFF167A45),
  'slate': Color(0xFF55606F),
};

/// Dark-mode colours of the nine category icon families, keyed by the
/// DESIGN `category-colors` token name (family name + `-dark`), copied by
/// hand, never computed.
const Map<String, Color> darkCategoryColorTokens = {
  'amber-dark': Color(0xFFE9B46F),
  'sand-dark': Color(0xFFD9AC8E),
  'teal-dark': Color(0xFF6FCABE),
  'sky-dark': Color(0xFF7FBFE4),
  'indigo-dark': Color(0xFF9CADF2),
  'violet-dark': Color(0xFFBBA6EC),
  'pink-dark': Color(0xFFE6A3C9),
  'green-dark': Color(0xFF7FD6A2),
  'slate-dark': Color(0xFFB0B8C6),
};

/// Sizes and opacities of the round icon of a category (DESIGN
/// `category-icon`).
abstract final class CategoryIconTokens {
  /// Size of the Phosphor glyph.
  static const double glyphSize = 22;

  /// Opacity of the tinted circle over the card, light.
  static const double fillOpacity = 0.12;

  /// Opacity of the tinted circle over the card, dark.
  static const double fillOpacityDark = 0.16;

  /// Opacity of the lighter layer of the duotone glyph.
  static const double duotoneLayerOpacity = 0.20;
}
