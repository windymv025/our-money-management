import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/settings/user_settings.dart';

/// Reads and saves the settings of the signed-in user (`users/{uid}`).
///
/// The Firestore adapter lives in `data/firestore/`. Settings are written
/// straight from the client (no Command) and work offline: a save shows at
/// once through [watch] and reaches the server when the device is online.
/// Nothing is kept on the device outside the Firestore cache.
abstract interface class UserSettingsRepository {
  /// The settings of [uid], then every change, including changes made on
  /// another device. A missing document gives [UserSettings.defaults]; a
  /// failure to read comes as a stream error.
  Stream<UserSettings> watch(String uid);

  /// Saves the language of [uid].
  ///
  /// Never throws. Completes once the server accepted the change (offline,
  /// it waits); fails with [SyncRejectedFailure] when the server refused it.
  Future<Result<void, Failure>> saveLanguage(String uid, AppLanguage language);

  /// Saves the light, dark or system choice of [uid]. Same contract as
  /// [saveLanguage].
  Future<Result<void, Failure>> saveTheme(String uid, ThemePreference theme);

  /// Saves the text size of [uid] in percent, `null` to follow the system.
  /// Same contract as [saveLanguage].
  Future<Result<void, Failure>> saveTextScale(String uid, int? percent);

  /// Saves the name of the colour theme of [uid] (`theme_scheme`, 1 to 32
  /// characters). Same contract as [saveLanguage].
  Future<Result<void, Failure>> saveThemeScheme(String uid, String name);

  /// Saves the id of the Income and Expense colour pair of [uid]
  /// (`income_expense_colors`). Same contract as [saveLanguage].
  Future<Result<void, Failure>> saveIncomeExpenseColors(String uid, String id);

  /// Saves the opening view of the Sổ tab of [uid] (`book_opening_view`).
  /// Same contract as [saveLanguage].
  Future<Result<void, Failure>> saveBookOpeningView(
    String uid,
    BookOpeningView view,
  );

  /// Saves the widget opacity in percent of [uid] (`widget_opacity`, one of
  /// the choices of [widgetOpacityPercentFrom]). Same contract as
  /// [saveLanguage].
  Future<Result<void, Failure>> saveWidgetOpacity(String uid, int percent);

  /// Saves the colour style of category icons of [uid]
  /// (`category_icon_style`). Same contract as [saveLanguage].
  Future<Result<void, Failure>> saveCategoryIconStyle(
    String uid,
    CategoryIconStyle style,
  );

  /// Saves [householdId] as the household [uid] used last
  /// (`last_household_id`), read when a session starts. Same contract as
  /// [saveLanguage].
  Future<Result<void, Failure>> saveLastHousehold(
    String uid,
    String householdId,
  );
}
