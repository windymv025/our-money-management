import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show immutable;
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/settings/user_settings_repository.dart';
import 'package:our_money/services/error_reporter.dart';

/// Root collection of the per-user documents.
const String usersCollection = 'users';

/// Field of `users/{uid}`: the chosen language, `vi` or `en`.
const String localeField = 'locale';

/// Field of `users/{uid}`: `system`, `light` or `dark`.
const String themeModeField = 'theme_mode';

/// Field of `users/{uid}`: the text size in percent (100 to 200), or `null`
/// to follow the system text size.
const String textScalePercentField = 'text_scale_percent';

/// Field of `users/{uid}`: the lowercase UUID v7 of the household the user
/// used last (Story 2.5).
const String lastHouseholdIdField = 'last_household_id';

/// Field of `users/{uid}`: the name of the chosen colour theme (a string of 1
/// to 32 characters).
const String themeSchemeField = 'theme_scheme';

/// Field of `users/{uid}`: the id of the chosen Income and Expense colour pair
/// (`green_red`, `blue_red`, `red_green`, `teal_orange` or `blue_orange`).
const String incomeExpenseColorsField = 'income_expense_colors';

/// Field of `users/{uid}`: the opening view of the Sổ tab (`day` or
/// `calendar`).
const String bookOpeningViewField = 'book_opening_view';

/// Field of `users/{uid}`: the opacity of the widget background in percent.
const String widgetOpacityField = 'widget_opacity';

/// Field of `users/{uid}`: how category icons are coloured (`by_category`,
/// `by_kind` or `mono`).
const String categoryIconStyleField = 'category_icon_style';

/// Fixed `reason` of every [SaveSettingsFailedError] report.
const String saveSettingsFailedReason = 'save settings failed';

/// Reported to the `ErrorReporter` when the server refuses a settings
/// change. Holds only the error [code], never the value (AD-15).
@immutable
final class SaveSettingsFailedError implements Exception {
  /// Creates the report for [code].
  const new(this.code);

  /// The `FirebaseException.code`, or [unexpectedCode].
  final String code;

  /// The [code] of an error that is not a `FirebaseException`.
  static const String unexpectedCode = 'unexpected';

  @override
  String toString() => 'SaveSettingsFailedError($code)';
}

/// The [UserSettings] in the data of `users/{uid}` (`null` when the document
/// does not exist). A missing or unknown value follows the device for that
/// field only. The household used last is a non-empty string, otherwise
/// `null`.
UserSettings userSettingsFrom(Map<String, Object?>? data) {
  final lastHouseholdId = data?[lastHouseholdIdField];
  final themeScheme = data?[themeSchemeField];
  final incomeExpenseColors = data?[incomeExpenseColorsField];
  return UserSettings(
    language: AppLanguage.fromCode(data?[localeField]),
    theme: ThemePreference.fromWire(data?[themeModeField]),
    textScalePercent: textScalePercentFrom(data?[textScalePercentField]),
    lastHouseholdId: lastHouseholdId is String && lastHouseholdId.isNotEmpty
        ? lastHouseholdId
        : null,
    themeScheme: themeScheme is String && themeScheme.isNotEmpty
        ? themeScheme
        : null,
    incomeExpenseColors:
        incomeExpenseColors is String && incomeExpenseColors.isNotEmpty
        ? incomeExpenseColors
        : null,
    bookOpeningView: BookOpeningView.fromWire(data?[bookOpeningViewField]),
    widgetOpacityPercent: widgetOpacityPercentFrom(data?[widgetOpacityField]),
    categoryIconStyle: CategoryIconStyle.fromWire(
      data?[categoryIconStyleField],
    ),
  );
}

/// [UserSettingsRepository] on the `users/{uid}` document.
///
/// - [watch] listens to the document; the local cache answers first, so a
///   change made on this device shows at once, and a change made on another
///   device arrives with the next snapshot. A read error goes on as a stream
///   error.
/// - Each save merges only the one field it changes (`set` with merge), so
///   fields written by the server stay. Offline, the write waits in the
///   Firestore queue and the returned future completes when it reaches the
///   server. A refused write (for example `permission-denied`) fails with
///   [SyncRejectedFailure] and goes to [reporter] as a
///   [SaveSettingsFailedError] with the error code only. Never throws.
class FirestoreUserSettingsRepository implements UserSettingsRepository {
  /// Creates the repository. [firestore] defaults to the instance of the
  /// default Firebase app, read only when needed.
  new({this.reporter, FirebaseFirestore? firestore})
    : _firestoreOverride = firestore;

  final FirebaseFirestore? _firestoreOverride;

  /// Receives a [SaveSettingsFailedError] for every refused save.
  final ErrorReporter? reporter;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> _doc(String uid) =>
      _firestore.collection(usersCollection).doc(uid);

  @override
  Stream<UserSettings> watch(String uid) {
    final Stream<DocumentSnapshot<Map<String, dynamic>>> snapshots;
    try {
      snapshots = _doc(uid).snapshots();
    } on Object catch (error, stack) {
      // Firebase did not start: the settings cannot be read.
      return Stream.error(error, stack);
    }
    return snapshots.map((snapshot) => userSettingsFrom(snapshot.data()));
  }

  @override
  Future<Result<void, Failure>> saveLanguage(
    String uid,
    AppLanguage language,
  ) => _save(uid, localeField, language.code);

  @override
  Future<Result<void, Failure>> saveTheme(String uid, ThemePreference theme) =>
      _save(uid, themeModeField, theme.wireName);

  @override
  Future<Result<void, Failure>> saveTextScale(String uid, int? percent) =>
      _save(uid, textScalePercentField, percent);

  @override
  Future<Result<void, Failure>> saveThemeScheme(String uid, String name) =>
      _save(uid, themeSchemeField, name);

  @override
  Future<Result<void, Failure>> saveIncomeExpenseColors(
    String uid,
    String id,
  ) => _save(uid, incomeExpenseColorsField, id);

  @override
  Future<Result<void, Failure>> saveBookOpeningView(
    String uid,
    BookOpeningView view,
  ) => _save(uid, bookOpeningViewField, view.wireName);

  @override
  Future<Result<void, Failure>> saveWidgetOpacity(String uid, int percent) =>
      _save(uid, widgetOpacityField, percent);

  @override
  Future<Result<void, Failure>> saveCategoryIconStyle(
    String uid,
    CategoryIconStyle style,
  ) => _save(uid, categoryIconStyleField, style.wireName);

  @override
  Future<Result<void, Failure>> saveLastHousehold(
    String uid,
    String householdId,
  ) => _save(uid, lastHouseholdIdField, householdId);

  Future<Result<void, Failure>> _save(
    String uid,
    String field,
    Object? value,
  ) async {
    try {
      await _doc(uid).set({field: value}, SetOptions(merge: true));
      return const Ok(null);
    } on FirebaseException catch (error) {
      _report(error.code);
      return const Err(SyncRejectedFailure());
    } on Object {
      _report(SaveSettingsFailedError.unexpectedCode);
      return const Err(SyncRejectedFailure());
    }
  }

  /// Reports a refused save with the error [code] only: never the
  /// exception, its message or the value (AD-15).
  void _report(String code) {
    final sink = reporter;
    if (sink == null) return;
    try {
      unawaited(
        sink
            .recordError(
              SaveSettingsFailedError(code),
              StackTrace.current,
              reason: saveSettingsFailedReason,
            )
            .catchError((Object _) {}),
      );
    } on Object {
      // Reporting must never break the settings screen.
    }
  }
}
