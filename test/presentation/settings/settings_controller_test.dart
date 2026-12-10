import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/data/memory/memory_note_suggestion_repository.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/transactions/note_suggestions.dart';
import 'package:our_money/presentation/settings/settings_controller.dart';

import '../../support/fake_auth_service.dart';
import '../../support/fake_user_settings_repository.dart';

Future<ProviderContainer> _container(
  FakeUserSettingsRepository settings, {
  bool signedIn = true,
  MemoryNoteSuggestionRepository? suggestions,
}) async {
  final container = ProviderContainer(
    overrides: [
      authStateProvider.overrideWith(
        (ref) => Stream.value(signedIn ? testUser : null),
      ),
      userSettingsRepositoryProvider.overrideWithValue(settings),
      if (suggestions != null)
        noteSuggestionRepositoryProvider.overrideWithValue(suggestions),
    ],
  );
  addTearDown(container.dispose);
  container
    ..listen(settingsControllerProvider, (_, _) {})
    ..listen(authStateProvider, (_, _) {});
  await pumpEventQueue();
  return container;
}

void main() {
  group('clearNoteSuggestions', () {
    test('clears the signed-in user only, with the cut-off', () async {
      final suggestions = MemoryNoteSuggestionRepository()
        ..seed(testUser.uid, [
          NoteSuggestion(
            id: 'a',
            householdId: 'h',
            text: 'Đi chợ',
            lastUsedAt: DateTime.utc(2026, 12),
          ),
        ])
        ..seed('someone-else', [
          NoteSuggestion(
            id: 'b',
            householdId: 'h',
            text: 'Của người khác',
            lastUsedAt: DateTime.utc(2026, 12),
          ),
        ]);
      final container = await _container(
        FakeUserSettingsRepository(),
        suggestions: suggestions,
      );
      final at = DateTime.utc(2026, 12, 11, 9);

      final failure = await container
          .read(settingsControllerProvider.notifier)
          .clearNoteSuggestions(now: at);

      expect(failure, isNull);
      expect(suggestions.clears.single, (uid: testUser.uid, at: at));
      expect(suggestions.storedOf(testUser.uid), isEmpty);
      expect(suggestions.storedOf('someone-else'), hasLength(1));
    });

    test('does nothing while signed out', () async {
      final suggestions = MemoryNoteSuggestionRepository();
      final container = await _container(
        FakeUserSettingsRepository(),
        signedIn: false,
        suggestions: suggestions,
      );
      final failure = await container
          .read(settingsControllerProvider.notifier)
          .clearNoteSuggestions();
      expect(failure, isNull);
      expect(suggestions.clears, isEmpty);
    });

    test('returns the failure when the write cannot be queued', () async {
      final suggestions = MemoryNoteSuggestionRepository()
        ..failSaves = const SyncRejectedFailure();
      final container = await _container(
        FakeUserSettingsRepository(),
        suggestions: suggestions,
      );
      final failure = await container
          .read(settingsControllerProvider.notifier)
          .clearNoteSuggestions();
      expect(failure, isA<SyncRejectedFailure>());
    });
  });

  group('setIncomeExpenseColors', () {
    test('saves the id for the signed-in user', () async {
      final settings = FakeUserSettingsRepository();
      final container = await _container(settings);

      final failure = await container
          .read(settingsControllerProvider.notifier)
          .setIncomeExpenseColors('red_green');

      expect(failure, isNull);
      expect(settings.calls.single, (
        method: FakeSettingsMethod.incomeExpenseColors,
        uid: testUser.uid,
        value: 'red_green',
      ));
      expect(settings.settings?.incomeExpenseColors, 'red_green');
    });

    test('returns the failure when the server refuses it', () async {
      final settings = FakeUserSettingsRepository()
        ..resultFor = (_) => const Err(SyncRejectedFailure());
      final container = await _container(settings);

      final failure = await container
          .read(settingsControllerProvider.notifier)
          .setIncomeExpenseColors('blue_red');

      expect(failure, const SyncRejectedFailure());
      expect(settings.settings?.incomeExpenseColors, isNull);
    });
  });

  group('setBookOpeningView', () {
    test('saves the view for the signed-in user', () async {
      final settings = FakeUserSettingsRepository();
      final container = await _container(settings);

      final failure = await container
          .read(settingsControllerProvider.notifier)
          .setBookOpeningView(BookOpeningView.calendar);

      expect(failure, isNull);
      expect(settings.calls.single, (
        method: FakeSettingsMethod.bookOpeningView,
        uid: testUser.uid,
        value: BookOpeningView.calendar,
      ));
      expect(settings.settings?.bookOpeningView, BookOpeningView.calendar);
    });

    test('returns the failure when the server refuses it', () async {
      final settings = FakeUserSettingsRepository()
        ..resultFor = (_) => const Err(SyncRejectedFailure());
      final container = await _container(settings);

      final failure = await container
          .read(settingsControllerProvider.notifier)
          .setBookOpeningView(BookOpeningView.calendar);

      expect(failure, const SyncRejectedFailure());
      expect(settings.settings?.bookOpeningView, BookOpeningView.day);
    });
  });

  group('setWidgetOpacity', () {
    test('saves the level for the signed-in user', () async {
      final settings = FakeUserSettingsRepository();
      final container = await _container(settings);

      final failure = await container
          .read(settingsControllerProvider.notifier)
          .setWidgetOpacity(80);

      expect(failure, isNull);
      expect(settings.calls.single, (
        method: FakeSettingsMethod.widgetOpacity,
        uid: testUser.uid,
        value: 80,
      ));
      expect(settings.settings?.widgetOpacityPercent, 80);
    });

    test('returns the failure when the server refuses it', () async {
      final settings = FakeUserSettingsRepository()
        ..resultFor = (_) => const Err(SyncRejectedFailure());
      final container = await _container(settings);

      final failure = await container
          .read(settingsControllerProvider.notifier)
          .setWidgetOpacity(80);

      expect(failure, const SyncRejectedFailure());
      expect(settings.settings?.widgetOpacityPercent, 100);
    });
  });

  group('setThemeScheme', () {
    test('saves the name for the signed-in user', () async {
      final settings = FakeUserSettingsRepository();
      final container = await _container(settings);

      final failure = await container
          .read(settingsControllerProvider.notifier)
          .setThemeScheme('bigStone');

      expect(failure, isNull);
      expect(settings.calls.single, (
        method: FakeSettingsMethod.themeScheme,
        uid: testUser.uid,
        value: 'bigStone',
      ));
      expect(settings.settings?.themeScheme, 'bigStone');
      expect(container.read(settingsControllerProvider), isNull);
    });

    test('returns the failure when the server refuses it', () async {
      final settings = FakeUserSettingsRepository()
        ..resultFor = (_) => const Err(SyncRejectedFailure());
      final container = await _container(settings);

      final failure = await container
          .read(settingsControllerProvider.notifier)
          .setThemeScheme('money');

      expect(failure, const SyncRejectedFailure());
      expect(container.read(settingsControllerProvider), failure);
      expect(settings.settings?.themeScheme, isNull);
    });

    test('does nothing while nobody is signed in', () async {
      final settings = FakeUserSettingsRepository();
      final container = await _container(settings, signedIn: false);

      final failure = await container
          .read(settingsControllerProvider.notifier)
          .setThemeScheme('money');

      expect(failure, isNull);
      expect(settings.calls, isEmpty);
    });
  });
}
