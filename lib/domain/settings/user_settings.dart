import 'package:meta/meta.dart';

/// A language the app is shown in (FR-43).
enum AppLanguage {
  /// Vietnamese, the default.
  vi,

  /// English.
  en;

  /// The ISO 639-1 code, also the value stored in `users/{uid}.locale`.
  String get code => name;

  /// The language with [code], or `null` when [code] is not one of them.
  static AppLanguage? fromCode(Object? code) {
    for (final language in values) {
      if (language.code == code) return language;
    }
    return null;
  }
}

/// The language to show: [chosen] when the user picked one, otherwise the
/// first of [deviceLanguageCodes] (the device's languages, in order) that
/// the app has, otherwise [AppLanguage.vi].
AppLanguage appLanguageFor({
  required List<String> deviceLanguageCodes,
  AppLanguage? chosen,
}) {
  if (chosen != null) return chosen;
  for (final code in deviceLanguageCodes) {
    final language = AppLanguage.fromCode(code);
    if (language != null) return language;
  }
  return AppLanguage.vi;
}

/// Light, dark, or as the system says.
enum ThemePreference {
  /// Follows the system brightness, the default.
  system,

  /// Always light.
  light,

  /// Always dark.
  dark;

  /// The value stored in `users/{uid}.theme_mode`.
  String get wireName => name;

  /// The preference stored as [value]; [system] when it is missing or
  /// unknown.
  static ThemePreference fromWire(Object? value) {
    for (final preference in values) {
      if (preference.wireName == value) return preference;
    }
    return system;
  }
}

/// The smallest text size the user can choose, in percent (asked for by the
/// owner of the product on 31/12/2026; 100 before).
const int minTextScalePercent = 50;

/// The largest text size the user can choose, in percent (NFR-11).
const int maxTextScalePercent = 200;

/// The step of the text size control, in percent.
const int textScalePercentStep = 10;

/// The text size stored as [value]: a whole number from
/// [minTextScalePercent] to [maxTextScalePercent], or `null` (follow the
/// system) for anything else.
int? textScalePercentFrom(Object? value) {
  // no-double-check: a stored number may arrive as a double; not money.
  if (value is! num || !value.isFinite || value != value.roundToDouble()) {
    return null;
  }
  final percent = value.toInt();
  if (percent < minTextScalePercent || percent > maxTextScalePercent) {
    return null;
  }
  return percent;
}

/// The view the Sổ tab opens on the first time in a session.
enum BookOpeningView {
  /// "Ngày", the default.
  day,

  /// "Lịch".
  calendar;

  /// The value stored in `users/{uid}.book_opening_view`.
  String get wireName => name;

  /// The view stored as [value]; [day] when it is missing or unknown.
  static BookOpeningView fromWire(Object? value) {
    for (final view in values) {
      if (view.wireName == value) return view;
    }
    return day;
  }
}

/// How the icon of a category is coloured (Story 4.21).
enum CategoryIconStyle {
  /// One colour family per icon, the default.
  byCategory('by_category'),

  /// Expense, Income and Transfer colours.
  byKind('by_kind'),

  /// No colour, high contrast.
  mono('mono');

  new(this.wireName);

  /// The value stored in `users/{uid}.category_icon_style`.
  final String wireName;

  /// The style stored as [value]; [byCategory] when it is missing or
  /// unknown. An unknown value is never written back: only a choice of the
  /// user saves.
  static CategoryIconStyle fromWire(Object? value) {
    for (final style in values) {
      if (style.wireName == value) return style;
    }
    return byCategory;
  }
}

/// The lowest widget opacity the user can choose, in percent: below it the
/// text on the widget background loses contrast on a bright or dark
/// wallpaper (`widget_opacity_contrast_test.dart` proves each level).
const int widgetMinOpacityPercent = 80;

/// The widget opacity when none was chosen: opaque.
const int widgetMaxOpacityPercent = 100;

/// The step of the widget opacity choices, in percent.
const int widgetOpacityPercentStep = 10;

/// The widget opacity stored as [value]: a whole number in the closed list
/// from [widgetMinOpacityPercent] to [widgetMaxOpacityPercent] in steps of
/// [widgetOpacityPercentStep], otherwise [widgetMaxOpacityPercent].
int widgetOpacityPercentFrom(Object? value) {
  if (value is int &&
      value >= widgetMinOpacityPercent &&
      value <= widgetMaxOpacityPercent &&
      (value - widgetMinOpacityPercent) % widgetOpacityPercentStep == 0) {
    return value;
  }
  return widgetMaxOpacityPercent;
}

/// The settings of one user, kept in `users/{uid}` and shared by all their
/// devices (FR-43, FR-44, NFR-11), with the household they used last.
@immutable
final class UserSettings {
  /// Creates settings; by default everything follows the device.
  const new({
    this.language,
    this.theme = ThemePreference.system,
    this.textScalePercent,
    this.lastHouseholdId,
    this.themeScheme,
    this.incomeExpenseColors,
    this.bookOpeningView = BookOpeningView.day,
    this.widgetOpacityPercent = widgetMaxOpacityPercent,
    this.categoryIconStyle = CategoryIconStyle.byCategory,
  });

  /// Settings that follow the device in everything.
  static const UserSettings defaults = UserSettings();

  /// The language the user chose, or `null` to follow the device.
  final AppLanguage? language;

  /// Light, dark or system.
  final ThemePreference theme;

  /// The text size in percent, or `null` to follow the system text size.
  final int? textScalePercent;

  /// The household the user used last (`last_household_id`), or `null` when
  /// none was saved. Read once when a session starts to choose the household
  /// the app opens; not checked against the user's memberships.
  final String? lastHouseholdId;

  /// The colour theme the user chose (`theme_scheme`), as the name stored,
  /// or `null` when none was chosen (the default theme shows). Kept as
  /// stored, even when it is unknown or no longer available: the app maps it
  /// to a theme when it builds the theme, never rewrites it.
  final String? themeScheme;

  /// The id of the Income and Expense colour pair the user chose
  /// (`income_expense_colors`), as stored, or `null` when none was chosen
  /// (the default pair shows). Kept as stored, even when unknown: the app
  /// maps it to a pair when it builds the theme, never rewrites it.
  final String? incomeExpenseColors;

  /// The view the Sổ tab opens on (`book_opening_view`); [BookOpeningView.day]
  /// when none was chosen or the stored value is unknown.
  final BookOpeningView bookOpeningView;

  /// The opacity of the widget background in percent (`widget_opacity`);
  /// [widgetMaxOpacityPercent] when none was chosen or the stored value is
  /// not one of the choices.
  final int widgetOpacityPercent;

  /// How category icons are coloured (`category_icon_style`);
  /// [CategoryIconStyle.byCategory] when none was chosen or the stored value
  /// is unknown.
  final CategoryIconStyle categoryIconStyle;

  @override
  bool operator ==(Object other) =>
      other is UserSettings &&
      other.language == language &&
      other.theme == theme &&
      other.textScalePercent == textScalePercent &&
      other.lastHouseholdId == lastHouseholdId &&
      other.themeScheme == themeScheme &&
      other.incomeExpenseColors == incomeExpenseColors &&
      other.bookOpeningView == bookOpeningView &&
      other.widgetOpacityPercent == widgetOpacityPercent &&
      other.categoryIconStyle == categoryIconStyle;

  @override
  int get hashCode => Object.hash(
    language,
    theme,
    textScalePercent,
    lastHouseholdId,
    themeScheme,
    incomeExpenseColors,
    bookOpeningView,
    widgetOpacityPercent,
    categoryIconStyle,
  );

  @override
  String toString() =>
      'UserSettings(${language?.code}, ${theme.wireName}, $textScalePercent'
      '${lastHouseholdId == null ? '' : ', $lastHouseholdId'}'
      '${themeScheme == null ? '' : ', $themeScheme'}'
      '${incomeExpenseColors == null ? '' : ', $incomeExpenseColors'}'
      '${bookOpeningView == BookOpeningView.day ? '' : ', '
                '${bookOpeningView.name}'}'
      '${widgetOpacityPercent == widgetMaxOpacityPercent ? '' : ', '
                '$widgetOpacityPercent%'}'
      '${categoryIconStyle == CategoryIconStyle.byCategory ? '' : ', '
                '${categoryIconStyle.wireName}'})';
}
