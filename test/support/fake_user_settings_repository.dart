import 'dart:async';

import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/settings/user_settings_repository.dart';

/// Which [UserSettingsRepository] save a [FakeSettingsCall] went to.
enum FakeSettingsMethod {
  /// [UserSettingsRepository.saveLanguage].
  language,

  /// [UserSettingsRepository.saveTheme].
  theme,

  /// [UserSettingsRepository.saveTextScale].
  textScale,

  /// [UserSettingsRepository.saveThemeScheme].
  themeScheme,

  /// [UserSettingsRepository.saveIncomeExpenseColors].
  incomeExpenseColors,

  /// [UserSettingsRepository.saveBookOpeningView].
  bookOpeningView,

  /// [UserSettingsRepository.saveWidgetOpacity].
  widgetOpacity,

  /// [UserSettingsRepository.saveCategoryIconStyle].
  categoryIconStyle,

  /// [UserSettingsRepository.saveLastHousehold].
  lastHousehold,
}

/// One save on a [FakeUserSettingsRepository].
typedef FakeSettingsCall = ({
  FakeSettingsMethod method,
  String uid,
  Object? value,
});

/// An error of the settings stream, carried as an event so it reaches the
/// listeners whatever zone they listen in: an error added in the test body
/// does not cross into the zone of a provider built during a pump.
final class _SettingsError {
  const new(this.error);

  final Object error;
}

/// A [UserSettingsRepository] for tests, shared by every user.
///
/// The settings are set by hand ([emit], [emitError]), as another device or
/// the server would. A save first emits the new settings, as the Firestore
/// local snapshot does, then answers with [resultFor] (success by default);
/// a failed save emits the settings from before again, as Firestore rolls
/// back a refused write. Every save is kept in [calls].
class FakeUserSettingsRepository implements UserSettingsRepository {
  /// A repository whose settings are [settings] (by default, all following
  /// the device).
  new([UserSettings settings = UserSettings.defaults]) {
    _settings = settings;
  }

  /// A repository whose settings have not answered yet (loading), until
  /// [emit].
  new loading();

  final StreamController<Object> _changes =
      StreamController<Object>.broadcast();
  UserSettings? _settings;
  Object? _error;

  /// The settings emitted last.
  UserSettings? get settings => _settings;

  /// Called when the listener of a [watch] stream cancels it.
  void Function()? onWatchCancel;

  /// The uids [watch] was called for, in order.
  final List<String> watchedUids = [];

  /// Every save, in order.
  final List<FakeSettingsCall> calls = [];

  /// The answer of a save.
  Result<void, Failure> Function(FakeSettingsCall call) resultFor = (_) =>
      const Ok(null);

  /// Sets the settings and tells the listeners.
  void emit(UserSettings settings) {
    _settings = settings;
    _error = null;
    _changes.add(settings);
  }

  /// Fails the settings stream with [error].
  void emitError(Object error) {
    _error = error;
    _changes.add(_SettingsError(error));
  }

  @override
  Stream<UserSettings> watch(String uid) {
    watchedUids.add(uid);
    StreamSubscription<Object>? source;
    late final StreamController<UserSettings> controller;
    controller = StreamController<UserSettings>(
      onListen: () => source = _watch().listen(
        (event) => switch (event) {
          _SettingsError(:final error) => controller.addError(error),
          final UserSettings settings => controller.add(settings),
          _ => null,
        },
        onDone: controller.close,
      ),
      onPause: () => source?.pause(),
      onResume: () => source?.resume(),
      onCancel: () {
        onWatchCancel?.call();
        return source?.cancel();
      },
    );
    return controller.stream;
  }

  Stream<Object> _watch() async* {
    final error = _error;
    if (error != null) {
      yield _SettingsError(error);
      return;
    }
    final settings = _settings;
    if (settings != null) yield settings;
    yield* _changes.stream;
  }

  @override
  Future<Result<void, Failure>> saveLanguage(
    String uid,
    AppLanguage language,
  ) => _save(
    (method: FakeSettingsMethod.language, uid: uid, value: language),
    (s) => UserSettings(
      language: language,
      theme: s.theme,
      textScalePercent: s.textScalePercent,
      lastHouseholdId: s.lastHouseholdId,
      themeScheme: s.themeScheme,
      incomeExpenseColors: s.incomeExpenseColors,
      bookOpeningView: s.bookOpeningView,
      widgetOpacityPercent: s.widgetOpacityPercent,
      categoryIconStyle: s.categoryIconStyle,
    ),
  );

  @override
  Future<Result<void, Failure>> saveTheme(String uid, ThemePreference theme) =>
      _save(
        (method: FakeSettingsMethod.theme, uid: uid, value: theme),
        (s) => UserSettings(
          language: s.language,
          theme: theme,
          textScalePercent: s.textScalePercent,
          lastHouseholdId: s.lastHouseholdId,
          themeScheme: s.themeScheme,
          incomeExpenseColors: s.incomeExpenseColors,
          bookOpeningView: s.bookOpeningView,
          widgetOpacityPercent: s.widgetOpacityPercent,
          categoryIconStyle: s.categoryIconStyle,
        ),
      );

  @override
  Future<Result<void, Failure>> saveTextScale(String uid, int? percent) =>
      _save(
        (method: FakeSettingsMethod.textScale, uid: uid, value: percent),
        (s) => UserSettings(
          language: s.language,
          theme: s.theme,
          textScalePercent: percent,
          lastHouseholdId: s.lastHouseholdId,
          themeScheme: s.themeScheme,
          incomeExpenseColors: s.incomeExpenseColors,
          bookOpeningView: s.bookOpeningView,
          widgetOpacityPercent: s.widgetOpacityPercent,
          categoryIconStyle: s.categoryIconStyle,
        ),
      );

  @override
  Future<Result<void, Failure>> saveThemeScheme(String uid, String name) =>
      _save(
        (method: FakeSettingsMethod.themeScheme, uid: uid, value: name),
        (s) => UserSettings(
          language: s.language,
          theme: s.theme,
          textScalePercent: s.textScalePercent,
          lastHouseholdId: s.lastHouseholdId,
          themeScheme: name,
          incomeExpenseColors: s.incomeExpenseColors,
          bookOpeningView: s.bookOpeningView,
          widgetOpacityPercent: s.widgetOpacityPercent,
          categoryIconStyle: s.categoryIconStyle,
        ),
      );

  @override
  Future<Result<void, Failure>> saveIncomeExpenseColors(
    String uid,
    String id,
  ) => _save(
    (method: FakeSettingsMethod.incomeExpenseColors, uid: uid, value: id),
    (s) => UserSettings(
      language: s.language,
      theme: s.theme,
      textScalePercent: s.textScalePercent,
      lastHouseholdId: s.lastHouseholdId,
      themeScheme: s.themeScheme,
      incomeExpenseColors: id,
      bookOpeningView: s.bookOpeningView,
      widgetOpacityPercent: s.widgetOpacityPercent,
      categoryIconStyle: s.categoryIconStyle,
    ),
  );

  @override
  Future<Result<void, Failure>> saveBookOpeningView(
    String uid,
    BookOpeningView view,
  ) => _save(
    (method: FakeSettingsMethod.bookOpeningView, uid: uid, value: view),
    (s) => UserSettings(
      language: s.language,
      theme: s.theme,
      textScalePercent: s.textScalePercent,
      lastHouseholdId: s.lastHouseholdId,
      themeScheme: s.themeScheme,
      incomeExpenseColors: s.incomeExpenseColors,
      bookOpeningView: view,
      widgetOpacityPercent: s.widgetOpacityPercent,
      categoryIconStyle: s.categoryIconStyle,
    ),
  );

  @override
  Future<Result<void, Failure>> saveWidgetOpacity(String uid, int percent) =>
      _save(
        (method: FakeSettingsMethod.widgetOpacity, uid: uid, value: percent),
        (s) => UserSettings(
          language: s.language,
          theme: s.theme,
          textScalePercent: s.textScalePercent,
          lastHouseholdId: s.lastHouseholdId,
          themeScheme: s.themeScheme,
          incomeExpenseColors: s.incomeExpenseColors,
          bookOpeningView: s.bookOpeningView,
          widgetOpacityPercent: percent,
          categoryIconStyle: s.categoryIconStyle,
        ),
      );

  @override
  Future<Result<void, Failure>> saveCategoryIconStyle(
    String uid,
    CategoryIconStyle style,
  ) => _save(
    (method: FakeSettingsMethod.categoryIconStyle, uid: uid, value: style),
    (s) => UserSettings(
      language: s.language,
      theme: s.theme,
      textScalePercent: s.textScalePercent,
      lastHouseholdId: s.lastHouseholdId,
      themeScheme: s.themeScheme,
      incomeExpenseColors: s.incomeExpenseColors,
      bookOpeningView: s.bookOpeningView,
      widgetOpacityPercent: s.widgetOpacityPercent,
      categoryIconStyle: style,
    ),
  );

  @override
  Future<Result<void, Failure>> saveLastHousehold(
    String uid,
    String householdId,
  ) => _save(
    (method: FakeSettingsMethod.lastHousehold, uid: uid, value: householdId),
    (s) => UserSettings(
      language: s.language,
      theme: s.theme,
      textScalePercent: s.textScalePercent,
      lastHouseholdId: householdId,
      themeScheme: s.themeScheme,
      incomeExpenseColors: s.incomeExpenseColors,
      bookOpeningView: s.bookOpeningView,
      widgetOpacityPercent: s.widgetOpacityPercent,
      categoryIconStyle: s.categoryIconStyle,
    ),
  );

  Future<Result<void, Failure>> _save(
    FakeSettingsCall call,
    UserSettings Function(UserSettings before) change,
  ) async {
    calls.add(call);
    final before = _settings ?? UserSettings.defaults;
    emit(change(before));
    await Future<void>.delayed(Duration.zero);
    final result = resultFor(call);
    if (result.isErr) emit(before);
    return result;
  }

  /// Closes the settings stream.
  Future<void> dispose() => _changes.close();
}
