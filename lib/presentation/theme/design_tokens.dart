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
  'primary': Color(0xFF223A5E),
  'on-primary': Color(0xFFFFFFFF),
  'primary-container': Color(0xFFD6E3FF),
  'on-primary-container': Color(0xFF254777),
  'primary-fixed': Color(0xFFD6E3FF),
  'on-primary-fixed-variant': Color(0xFF254777),
  'secondary': Color(0xFFD97706),
  'income': Color(0xFF10B981),
  'expense': Color(0xFFF43F5E),
  'transfer': Color(0xFF131B2E),
  'pending': Color(0xFFD97706),
  'pending-container': Color(0xFFFEF3C7),
  'on-pending-container': Color(0xFF92400E),
  'surface': Color(0xFFF2F2F5),
  'surface-container-lowest': Color(0xFFFFFFFF),
  'surface-container-low': Color(0xFFF2F2F5),
  'surface-container': Color(0xFFEBEBF0),
  'surface-container-high': Color(0xFFE4E4EA),
  'surface-container-highest': Color(0xFFDCDCE3),
  'on-surface': Color(0xFF141A24),
  'on-surface-variant': Color(0xFF3C3C44),
  'on-surface-muted': Color(0xFF5C5C66),
  'group-title': Color(0xFF3A3A42),
  'outline': Color(0xFF75757F),
  'outline-variant': Color(0xFFE9E9EE),
  'outline-field': Color(0xFF8A8A94),
  'error': Color(0xFFBA1A1A),
  'on-error': Color(0xFFFFFFFF),
  'error-container': Color(0xFFFFDAD6),
  'on-error-container': Color(0xFF93000A),
  'danger-tonal': Color(0xFFFCE8EC),
  'on-danger-tonal': Color(0xFFAD2045),
  'hero-accent': Color(0xFFC8A96A),
  'income-text': Color(0xFF047857),
  'expense-text': Color(0xFFBE123C),
  'inverse-surface': Color(0xFF2C2D33),
  'inverse-on-surface': Color(0xFFF2F2F5),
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
  'primary-dark': Color(0xFFA8C8FF),
  'on-primary-dark': Color(0xFF07305F),
  'primary-container-dark': Color(0xFF254777),
  'on-primary-container-dark': Color(0xFFD6E3FF),
  'primary-fixed-dark': Color(0xFFD6E3FF),
  'on-primary-fixed-variant-dark': Color(0xFF254777),
  'secondary-dark': Color(0xFFF59E0B),
  'income-dark': Color(0xFF34D399),
  'expense-dark': Color(0xFFFB7185),
  'transfer-dark': Color(0xFFE2F2EF),
  'pending-dark': Color(0xFFF59E0B),
  'pending-container-dark': Color(0xFF3B2A07),
  'on-pending-container-dark': Color(0xFFFCD34D),
  'surface-dark': Color(0xFF111214),
  'surface-container-lowest-dark': Color(0xFF1C1D21),
  'surface-container-low-dark': Color(0xFF26282D),
  'surface-container-dark': Color(0xFF2A2C31),
  'surface-container-high-dark': Color(0xFF303238),
  'surface-container-highest-dark': Color(0xFF3A3C43),
  'on-surface-dark': Color(0xFFEEF1F5),
  'on-surface-variant-dark': Color(0xFFC4CCD7),
  'on-surface-muted-dark': Color(0xFFA7B0BE),
  'group-title-dark': Color(0xFFC9D1DC),
  'outline-dark': Color(0xFF8E9099),
  'outline-variant-dark': Color(0xFF2B2D33),
  'outline-field-dark': Color(0xFF73767F),
  'error-dark': Color(0xFFFFB4AB),
  'on-error-dark': Color(0xFF690005),
  'error-container-dark': Color(0xFF93000A),
  'on-error-container-dark': Color(0xFFFFDAD6),
  'danger-tonal-dark': Color(0xFF3A1C25),
  'on-danger-tonal-dark': Color(0xFFFDA4AF),
  'hero-accent-dark': Color(0xFFC8A96A),
  'income-text-dark': Color(0xFF6EE7B7),
  'expense-text-dark': Color(0xFFFDA4AF),
  'inverse-surface-dark': Color(0xFFE4E5EA),
  'inverse-on-surface-dark': Color(0xFF1C1D21),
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

/// White and black the hero gradient mixes into `on-primary-fixed-variant`
/// (DESIGN `hero-card` `gradientStart` / `gradientEnd`).
const Color heroMixWhite = Color(0xFFFFFFFF);

/// See [heroMixWhite].
const Color heroMixBlack = Color(0xFF000000);

/// DESIGN `hero-card` `foreground`: white in both modes, because the hero is a
/// dark surface everywhere.
const Color heroForeground = Color(0xFFFFFFFF);

/// Share of [heroMixWhite] in the start stop of the hero gradient.
const double heroStartWhiteShare = 0.12;

/// Share of [heroMixBlack] in the end stop of the hero gradient.
const double heroEndBlackShare = 0.35;

/// Suffix of the dark-mode twin of a colour or elevation token.
const String darkTokenSuffix = '-dark';

/// The font family bundled from `assets/fonts/` (Inter).
const String appFontFamily = 'Inter';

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

/// The 14 typography tokens, keyed by the DESIGN token name. Every token uses
/// [appFontFamily].
const Map<String, TypographyToken> typographyTokens = {
  'display-lg': TypographyToken(
    fontSize: 34,
    fontWeight: FontWeight.w800,
    lineHeight: 44,
    letterSpacingEm: -0.02,
  ),
  'display-lg-mobile': TypographyToken(
    fontSize: 28,
    fontWeight: FontWeight.w800,
    lineHeight: 36,
    letterSpacingEm: -0.015,
  ),
  'headline-lg': TypographyToken(
    fontSize: 24,
    fontWeight: FontWeight.w700,
    lineHeight: 32,
    letterSpacingEm: -0.01,
  ),
  'headline-md': TypographyToken(
    fontSize: 20,
    fontWeight: FontWeight.w700,
    lineHeight: 28,
    letterSpacingEm: -0.01,
  ),
  'headline-sm': TypographyToken(
    fontSize: 18,
    fontWeight: FontWeight.w600,
    lineHeight: 24,
  ),
  'body-lg': TypographyToken(
    fontSize: 15,
    fontWeight: FontWeight.w400,
    lineHeight: 22,
  ),
  'body-md': TypographyToken(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    lineHeight: 20,
  ),
  'body-sm': TypographyToken(
    fontSize: 12.5,
    fontWeight: FontWeight.w500,
    lineHeight: 18,
  ),
  'label-lg': TypographyToken(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    lineHeight: 20,
  ),
  'label-md': TypographyToken(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    lineHeight: 18,
    letterSpacingEm: 0.01,
  ),
  'label-sm': TypographyToken(
    fontSize: 11,
    fontWeight: FontWeight.w600,
    lineHeight: 16,
    letterSpacingEm: 0.02,
  ),
  'group-title': TypographyToken(
    fontSize: 13,
    fontWeight: FontWeight.w700,
    lineHeight: 18,
    letterSpacingEm: 0.01,
  ),
  'currency-display': TypographyToken(
    fontSize: 34,
    fontWeight: FontWeight.w800,
    lineHeight: 44,
    letterSpacingEm: -0.02,
  ),
  'currency-body': TypographyToken(
    fontSize: 15,
    fontWeight: FontWeight.w700,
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

/// The corner radius scale (Calm Layers), in logical pixels.
abstract final class AppRadius {
  /// `sm`: checkbox frame, weekday chip.
  static const double sm = 4;

  /// `DEFAULT`: inner tiles, segmented-control thumb, snackbar.
  static const double base = 10;

  /// `md`: text fields and buttons.
  static const double md = 14;

  /// `lg`: cards and every content group.
  static const double lg = 18;

  /// `xl`: hero card, dialogs and the top corners of bottom sheets.
  static const double xl = 22;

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
      blurRadius: 2,
      color: Color.fromRGBO(17, 24, 39, 0.05),
    ),
    BoxShadow(
      offset: Offset(0, 6),
      blurRadius: 18,
      color: Color.fromRGBO(17, 24, 39, 0.05),
    ),
  ],
  'level-1-row': [
    BoxShadow(
      offset: Offset(0, 1),
      blurRadius: 3,
      color: Color.fromRGBO(17, 24, 39, 0.12),
    ),
  ],
  'bar-top': [
    BoxShadow(
      offset: Offset(0, 1),
      blurRadius: 0,
      color: Color.fromRGBO(17, 24, 39, 0.06),
    ),
  ],
  'bar-bottom': [
    BoxShadow(
      offset: Offset(0, -1),
      blurRadius: 0,
      color: Color.fromRGBO(17, 24, 39, 0.06),
    ),
  ],
  'level-2': [
    BoxShadow(
      offset: Offset(0, 6),
      blurRadius: 16,
      color: Color.fromRGBO(17, 24, 39, 0.18),
    ),
    BoxShadow(
      offset: Offset(0, 2),
      blurRadius: 4,
      color: Color.fromRGBO(17, 24, 39, 0.08),
    ),
  ],
  'level-3': [
    BoxShadow(
      offset: Offset(0, 12),
      blurRadius: 32,
      color: Color.fromRGBO(17, 24, 39, 0.18),
    ),
  ],
  'level-hero': [
    BoxShadow(
      offset: Offset(0, 14),
      blurRadius: 30,
      color: Color.fromRGBO(17, 24, 39, 0.22),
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
  'level-hero-dark': [],
};

/// Sizes of the record buttons (DESIGN `quick-record-button`,
/// `button-secondary`, `book-header-actions`, `sidebar-record-button`).
abstract final class RecordButtonTokens {
  /// Minimum height of a quick record or Book header button.
  static const double minHeight = 48;

  /// Size of the icon of a quick record or Book header button.
  static const double iconSize = 20;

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
  /// Minimum height of the band (a touch target).
  static const double minHeight = 52;

  /// Side of the square tile with the day number.
  static const double tileSize = 36;

  /// Corner radius of the tile.
  static const double tileRadius = 9;

  /// Opacity of `primary-fixed` over the card: the band in light mode.
  static const double backgroundOpacity = 0.50;

  /// Opacity of `primary` over the card: the band in dark mode.
  static const double backgroundOpacityDark = 0.12;

  /// Opacity of `primary` over `primary-fixed`: the hairlines in light mode.
  static const double hairlineOpacity = 0.12;

  /// Opacity of `primary` over the card: the hairlines in dark mode.
  static const double hairlineOpacityDark = 0.24;

  /// Opacity of `primary` over the band on hover and press.
  static const double stateLayerOpacity = 0.06;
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

  /// Width of the search field in the title row (`searchFieldWidthTitle`).
  static const double searchFieldWidthTitle = 240;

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

/// DESIGN `button-tonal` and `button-danger-tonal` (Calm Layers).
abstract final class ButtonTonalTokens {
  /// `minHeight`.
  static const double minHeight = 48;

  /// Opacity of `primary` over the card in light mode (`backgroundOpacity`).
  static const double backgroundOpacity = 0.10;

  /// `disabledOpacity`: the whole button, fill and label.
  static const double disabledOpacity = 0.40;

  /// Size of the icon before the label.
  static const double iconSize = 20;

  /// Opacity of the hover and pressed state layer.
  static const double stateLayerOpacity = 0.10;
}

/// DESIGN `grouped-list` and `danger-zone`.
abstract final class GroupedListTokens {
  /// `borderWidth` of the card.
  static const double borderWidth = 1;

  /// Height of the hairline between two rows.
  static const double dividerHeight = 1;

  /// Least height of a row.
  static const double rowMinHeight = 56;

  /// Start inset of the divider and the row text when there is no icon.
  static const double textInset = 16;

  /// Width of a leading icon slot plus its gap, so a divider starts under the
  /// row text.
  static const double leadingSlot = 48;

  /// `groupGap`: between a card and the next group title.
  static const double groupGap = 24;

  /// `titlePadding` at the start (`space-xs`).
  static const double titleInset = 4;

  /// `danger-zone` `position`: the gap above the zone (`space-xl`).
  static const double dangerZoneGap = 32;

  /// `danger-zone` `actionStackAt`: the text scale from which the button
  /// moves under the text.
  static const double dangerActionStackAtScale = 1.3;
}

/// DESIGN `segmented-control`.
abstract final class SegmentedControlTokens {
  /// `itemMinHeight`: the visual height of a segment.
  static const double itemMinHeight = 36;

  /// `minTouchTarget`: the touch height of a segment.
  static const double minTouchTarget = AppSpacing.minTouchTarget;

  /// `trackPadding` (`space-xs`).
  static const double trackPadding = AppSpacing.spaceXs;

  /// `gap` (`space-2xs`).
  static const double gap = AppSpacing.space2xs;

  /// `selectedWeight`.
  static const FontWeight selectedWeight = FontWeight.w700;

  /// The weight of a segment that is not selected.
  static const FontWeight unselectedWeight = FontWeight.w600;

  /// `motion`: the thumb slides this long (none under reduced motion).
  static const Duration slideDuration = Duration(milliseconds: 200);
}

/// DESIGN `hero-card`.
abstract final class HeroCardTokens {
  /// `hairline` width.
  static const double hairlineWidth = 1;

  /// `eyebrowOpacity`.
  static const double eyebrowOpacity = 0.80;

  /// `progressHeight`.
  static const double progressHeight = 6;

  /// `progressTrack`: white at this opacity.
  static const double progressTrackOpacity = 0.14;

  /// `chipBackground`: white at this opacity.
  static const double chipOpacity = 0.10;

  /// `iconTile`: white at this opacity.
  static const double iconTileOpacity = 0.12;

  /// `iconTile` side.
  static const double iconTileSize = 56;

  /// The radial gradient radius, as a share of the card width (`120%`).
  static const double gradientRadius = 1.2;
}

/// DESIGN `bottom-action-bar`.
abstract final class BottomActionBarTokens {
  /// `backgroundOpacity`.
  static const double backgroundOpacity = 0.92;

  /// `backdropBlur`.
  static const double backdropBlur = 24;

  /// `stackAt`: the text scale from which both buttons stack.
  static const double stackAtScale = 2;
}

/// DESIGN `admin-stat-tile` (S56, Story 18.4): the other values are existing
/// tokens (`surface-container-low`, `rounded.md`, `space-md`, `label-md`,
/// `headline-sm`, `body-sm`).
abstract final class AdminStatTileTokens {
  /// `minHeight`.
  static const double minHeight = 88;
}
