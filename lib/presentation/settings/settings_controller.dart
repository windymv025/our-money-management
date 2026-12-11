import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/settings/user_settings_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'settings_controller.g.dart';

/// Saves the choices made on the settings screen (S34) to the signed-in
/// user's settings. Its state is the failure of the last save, if any.
///
/// The app changes at once: the repository's local snapshot reaches
/// [currentUserSettingsProvider] before the server answers. Each method
/// returns the [Failure] when the server refused the change, so the screen
/// can tell the user; offline it waits for the sync and returns nothing
/// until then. A refused save is reported by the repository adapter, with
/// its error code only, not here.
@riverpod
class SettingsController extends _$SettingsController {
  @override
  Failure? build() => null;

  /// Saves the app language.
  Future<Failure?> setLanguage(AppLanguage language) =>
      _save((repository, uid) => repository.saveLanguage(uid, language));

  /// Saves light, dark or system.
  Future<Failure?> setTheme(ThemePreference theme) =>
      _save((repository, uid) => repository.saveTheme(uid, theme));

  /// Saves the colour theme by its name (`theme_scheme`).
  Future<Failure?> setThemeScheme(String name) =>
      _save((repository, uid) => repository.saveThemeScheme(uid, name));

  /// Saves the Income and Expense colour pair by its id
  /// (`income_expense_colors`).
  Future<Failure?> setIncomeExpenseColors(String id) =>
      _save((repository, uid) => repository.saveIncomeExpenseColors(uid, id));

  /// Saves the opening view of the Sổ tab (`book_opening_view`).
  Future<Failure?> setBookOpeningView(BookOpeningView view) =>
      _save((repository, uid) => repository.saveBookOpeningView(uid, view));

  /// Saves the colour style of category icons (`category_icon_style`).
  Future<Failure?> setCategoryIconStyle(CategoryIconStyle style) => _save(
    (repository, uid) => repository.saveCategoryIconStyle(uid, style),
  );

  /// Saves the widget opacity in percent (`widget_opacity`).
  Future<Failure?> setWidgetOpacity(int percent) =>
      _save((repository, uid) => repository.saveWidgetOpacity(uid, percent));

  /// Clears the signed-in user's note suggestions (Story 13.4): only their
  /// own, never notes on transactions. [now] is the cut-off the harvester
  /// respects.
  Future<Failure?> clearNoteSuggestions({DateTime? now}) async {
    final uid = ref.read(authStateProvider).value?.uid;
    if (uid == null) return null;
    final result = await ref
        .read(noteSuggestionRepositoryProvider)
        .clear(uid, (now ?? DateTime.now()).toUtc());
    final failure = switch (result) {
      Ok() => null,
      Err(:final error) => error,
    };
    if (ref.mounted) state = failure;
    return failure;
  }

  /// Saves the text size in percent; `null` follows the system text size.
  Future<Failure?> setTextScale(int? percent) =>
      _save((repository, uid) => repository.saveTextScale(uid, percent));

  Future<Failure?> _save(
    Future<Result<void, Failure>> Function(
      UserSettingsRepository repository,
      String uid,
    )
    save,
  ) async {
    final uid = ref.read(authStateProvider).value?.uid;
    if (uid == null) return null;
    final result = await save(ref.read(userSettingsRepositoryProvider), uid);
    final failure = switch (result) {
      Ok() => null,
      Err(:final error) => error,
    };
    if (ref.mounted) state = failure;
    return failure;
  }
}
