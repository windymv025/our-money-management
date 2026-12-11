import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/data/firestore/firestore_user_settings_repository.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/settings/user_settings.dart';

import '../../support/fake_error_reporter.dart';
import '../../support/fake_settings_firestore.dart';

({
  FirestoreUserSettingsRepository repository,
  FakeSettingsFirestore firestore,
  FakeSettingsDoc doc,
  RecordingErrorReporter reporter,
})
_setUp({Object? error}) {
  final doc = FakeSettingsDoc(error);
  final firestore = FakeSettingsFirestore(FakeSettingsCollection(doc));
  final reporter = RecordingErrorReporter();
  return (
    repository: FirestoreUserSettingsRepository(
      reporter: reporter,
      firestore: firestore,
    ),
    firestore: firestore,
    doc: doc,
    reporter: reporter,
  );
}

/// The parts of the Firestore adapter that need no Firebase: reading the
/// document and saving through a fake reference. The rules are tested in
/// `test/rules/`, and the real document in the automation test on the
/// Emulator.
void main() {
  group('userSettingsFrom', () {
    test('a missing document follows the device in everything', () {
      expect(userSettingsFrom(null), UserSettings.defaults);
      expect(userSettingsFrom(const {}), UserSettings.defaults);
    });

    test('reads valid values', () {
      expect(
        userSettingsFrom(const {
          'locale': 'en',
          'theme_mode': 'dark',
          'text_scale_percent': 200,
          'display_name': 'Lan',
        }),
        const UserSettings(
          language: AppLanguage.en,
          theme: ThemePreference.dark,
          textScalePercent: 200,
        ),
      );
    });

    test('a null text size follows the system', () {
      expect(
        userSettingsFrom(const {'locale': 'vi', 'text_scale_percent': null}),
        const UserSettings(language: AppLanguage.vi),
      );
    });

    test('reads the household used last', () {
      expect(
        userSettingsFrom(const {
          'locale': 'vi',
          'last_household_id': '019a0000-0000-7000-8000-000000000001',
        }),
        const UserSettings(
          language: AppLanguage.vi,
          lastHouseholdId: '019a0000-0000-7000-8000-000000000001',
        ),
      );
    });

    test('a household used last that is missing, empty or not a string is '
        'none', () {
      for (final value in <Object?>[
        null,
        '',
        12,
        true,
        const ['a'],
      ]) {
        expect(
          userSettingsFrom({'last_household_id': value}).lastHouseholdId,
          isNull,
          reason: '$value',
        );
      }
      expect(userSettingsFrom(const {'locale': 'en'}).lastHouseholdId, isNull);
    });

    test('reads the colour theme as stored, unknown names included', () {
      expect(
        userSettingsFrom(const {'theme_scheme': 'bigStone'}).themeScheme,
        'bigStone',
      );
      expect(
        userSettingsFrom(const {'theme_scheme': 'oldTheme'}).themeScheme,
        'oldTheme',
      );
      for (final value in <Object?>['', null, 1, true]) {
        expect(
          userSettingsFrom({'theme_scheme': value}).themeScheme,
          isNull,
          reason: '$value',
        );
      }
      expect(userSettingsFrom(const {'locale': 'en'}).themeScheme, isNull);
    });

    test('reads the Income and Expense colours as stored, unknown ids '
        'included', () {
      expect(
        userSettingsFrom(const {'income_expense_colors': 'blue_red'})
            .incomeExpenseColors,
        'blue_red',
      );
      expect(
        userSettingsFrom(const {'income_expense_colors': 'zzz'})
            .incomeExpenseColors,
        'zzz',
      );
      for (final value in <Object?>['', null, 1, true]) {
        expect(
          userSettingsFrom({'income_expense_colors': value})
              .incomeExpenseColors,
          isNull,
          reason: '$value',
        );
      }
      expect(
        userSettingsFrom(const {'locale': 'en'}).incomeExpenseColors,
        isNull,
      );
    });

    test('reads the widget opacity, 100 for a missing or unknown value', () {
      expect(
        userSettingsFrom(const {'widget_opacity': 80}).widgetOpacityPercent,
        80,
      );
      for (final value in <Object?>[70, 0, '80', null, true, 85]) {
        expect(
          userSettingsFrom({'widget_opacity': value}).widgetOpacityPercent,
          100,
          reason: '$value',
        );
      }
      expect(
        userSettingsFrom(const {'locale': 'en'}).widgetOpacityPercent,
        100,
      );
    });

    test('reads the opening view of the book, day for a missing or unknown '
        'value', () {
      expect(
        userSettingsFrom(const {'book_opening_view': 'calendar'})
            .bookOpeningView,
        BookOpeningView.calendar,
      );
      for (final value in <Object?>['zzz', '', null, 1, true]) {
        expect(
          userSettingsFrom({'book_opening_view': value}).bookOpeningView,
          BookOpeningView.day,
          reason: '$value',
        );
      }
      expect(
        userSettingsFrom(const {'locale': 'en'}).bookOpeningView,
        BookOpeningView.day,
      );
    });

    test('reads the category icon style, by_category for a missing or unknown '
        'value', () {
      expect(
        userSettingsFrom(const {
          'category_icon_style': 'mono',
        }).categoryIconStyle,
        CategoryIconStyle.mono,
      );
      expect(
        userSettingsFrom(const {
          'category_icon_style': 'by_kind',
        }).categoryIconStyle,
        CategoryIconStyle.byKind,
      );
      for (final value in <Object?>['zzz', '', null, 1, true]) {
        expect(
          userSettingsFrom({'category_icon_style': value}).categoryIconStyle,
          CategoryIconStyle.byCategory,
          reason: '$value',
        );
      }
      expect(
        userSettingsFrom(const {'locale': 'en'}).categoryIconStyle,
        CategoryIconStyle.byCategory,
      );
    });

    test('an unknown value falls back for that field only', () {
      expect(
        userSettingsFrom(const {
          'locale': 'fr',
          'theme_mode': 'light',
          'text_scale_percent': 250,
        }),
        const UserSettings(theme: ThemePreference.light),
      );
      expect(
        userSettingsFrom(const {
          'locale': 'en',
          'theme_mode': 'blue',
          'text_scale_percent': '150',
        }),
        const UserSettings(language: AppLanguage.en),
      );
    });
  });

  test('the field names are those of the rules', () {
    expect(usersCollection, 'users');
    expect(localeField, 'locale');
    expect(themeModeField, 'theme_mode');
    expect(textScalePercentField, 'text_scale_percent');
    expect(lastHouseholdIdField, 'last_household_id');
    expect(themeSchemeField, 'theme_scheme');
    expect(incomeExpenseColorsField, 'income_expense_colors');
    expect(bookOpeningViewField, 'book_opening_view');
    expect(widgetOpacityField, 'widget_opacity');
  });

  group('saving', () {
    test('merges only the one field into users/{uid}', () async {
      final (:repository, :firestore, :doc, :reporter) = _setUp();

      expect(
        await repository.saveLanguage('u1', AppLanguage.en),
        const Ok<void, Failure>(null),
      );
      await repository.saveTheme('u1', ThemePreference.dark);
      await repository.saveTextScale('u1', 150);
      await repository.saveTextScale('u1', null);
      await repository.saveLastHousehold(
        'u1',
        '019a0000-0000-7000-8000-000000000001',
      );
      await repository.saveThemeScheme('u1', 'bigStone');
      await repository.saveIncomeExpenseColors('u1', 'blue_red');
      await repository.saveBookOpeningView('u1', BookOpeningView.calendar);
      await repository.saveWidgetOpacity('u1', 80);

      expect(firestore.collections, everyElement('users'));
      expect(firestore.users.ids, everyElement('u1'));
      expect(doc.writes.map((w) => w.$1), [
        {'locale': 'en'},
        {'theme_mode': 'dark'},
        {'text_scale_percent': 150},
        {'text_scale_percent': null},
        {'last_household_id': '019a0000-0000-7000-8000-000000000001'},
        {'theme_scheme': 'bigStone'},
        {'income_expense_colors': 'blue_red'},
        {'book_opening_view': 'calendar'},
        {'widget_opacity': 80},
      ]);
      for (final (_, options) in doc.writes) {
        expect(options?.merge, isTrue);
      }
      expect(reporter.recorded, isEmpty);
    });

    test('a refused write fails as rejected and reports only the code, '
        'once', () async {
      final (:repository, doc: _, firestore: _, :reporter) = _setUp(
        error: FirebaseException(
          plugin: 'cloud_firestore',
          code: 'permission-denied',
          message: 'Missing or insufficient permissions: en',
        ),
      );

      final result = await repository.saveLanguage('u1', AppLanguage.en);
      await pumpEventQueue();

      expect(result, const Err<void, Failure>(SyncRejectedFailure()));
      expect(reporter.recorded, hasLength(1));
      final report = reporter.recorded.single;
      expect(report.error, isA<SaveSettingsFailedError>());
      expect('${report.error}', 'SaveSettingsFailedError(permission-denied)');
      expect(report.reason, saveSettingsFailedReason);
      expect(report.fatal, isFalse);
    });

    test('a refused save of the household used last reports only the '
        'code, never the household', () async {
      final (:repository, doc: _, firestore: _, :reporter) = _setUp(
        error: FirebaseException(
          plugin: 'cloud_firestore',
          code: 'permission-denied',
          message: '019a0000-0000-7000-8000-000000000001',
        ),
      );

      final result = await repository.saveLastHousehold(
        'u1',
        '019a0000-0000-7000-8000-000000000001',
      );
      await pumpEventQueue();

      expect(result, const Err<void, Failure>(SyncRejectedFailure()));
      final report = reporter.recorded.single;
      expect('${report.error}', 'SaveSettingsFailedError(permission-denied)');
      expect(report.reason, saveSettingsFailedReason);
      expect('${report.error} ${report.reason}', isNot(contains('019a')));
    });

    test('any other error is reported as unexpected', () async {
      final (:repository, doc: _, firestore: _, :reporter) = _setUp(
        error: StateError('boom 150'),
      );

      final result = await repository.saveTextScale('u1', 150);
      await pumpEventQueue();

      expect(result, const Err<void, Failure>(SyncRejectedFailure()));
      expect(
        '${reporter.recorded.single.error}',
        'SaveSettingsFailedError(unexpected)',
      );
    });
  });

  group('FirestoreUserSettingsRepository without Firebase', () {
    test('a save fails as rejected and reports only the code', () async {
      final reporter = RecordingErrorReporter();
      final repository = FirestoreUserSettingsRepository(reporter: reporter);

      final result = await repository.saveTheme('u1', ThemePreference.dark);
      await pumpEventQueue();

      expect(result, const Err<void, Failure>(SyncRejectedFailure()));
      expect(reporter.recorded.single.error, isA<SaveSettingsFailedError>());
    });

    test('watch fails as a stream error instead of throwing', () async {
      final repository = FirestoreUserSettingsRepository();

      await expectLater(repository.watch('u1'), emitsError(anything));
    });
  });
}
