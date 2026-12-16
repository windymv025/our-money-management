import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/ads/ads_config.dart';
import 'package:our_money/domain/ads/ads_state_store.dart';
import 'package:our_money/domain/ads/interstitial_rules.dart';

/// A household created long before every test moment.
final DateTime _old = DateTime.utc(2026);

/// 12:00 on 10 December 2026 in Vietnam.
final DateTime _noon = DateTime.utc(2026, 12, 10, 5);

const SaveEvent _valid = SaveEvent(
  isNew: true,
  source: SaveSource.inAppForm,
  online: true,
);

InterstitialOutcome _decide(
  AdsState state,
  SaveEvent event, {
  AdsConfig config = const AdsConfig(enabled: true),
  DateTime? now,
  DateTime? created,
}) => interstitialDecision(
  state,
  event,
  config,
  now ?? _noon,
  householdCreatedAt: created ?? _old,
);

bool _shows(InterstitialOutcome outcome) =>
    outcome.decision is InterstitialShow;

InterstitialSkipReason? _reason(InterstitialOutcome outcome) =>
    switch (outcome.decision) {
      InterstitialSkip(:final reason) => reason,
      InterstitialShow() => null,
    };

void main() {
  group('valid saves', () {
    test('the 1st to 3rd skip and count, the 4th shows', () {
      var state = AdsState.empty;
      for (var i = 1; i <= 3; i++) {
        final outcome = _decide(state, _valid);
        expect(_reason(outcome), InterstitialSkipReason.tooFewSaves);
        expect(outcome.state.saveCount, i);
        state = outcome.state;
      }
      final fourth = _decide(state, _valid);
      expect(_shows(fourth), isTrue);
      expect(fourth.state.saveCount, 4);
    });

    test('the decision alone never records a show', () {
      final outcome = _decide(const AdsState(saveCount: 3), _valid);
      expect(_shows(outcome), isTrue);
      expect(outcome.state.lastInterstitialAt, isNull);
      expect(outcome.state.interstitialsToday, 0);
    });

    test('interstitialShown restarts the count and records the show', () {
      final after = interstitialShown(
        AdsState(
          saveCount: 5,
          nativeDismissedAt: _old,
          interstitialDay: '2026-12-10',
          interstitialsToday: 1,
        ),
        _noon,
      );
      expect(after.saveCount, 0);
      expect(after.lastInterstitialAt, _noon);
      expect(after.interstitialDay, '2026-12-10');
      expect(after.interstitialsToday, 2);
      expect(after.nativeDismissedAt, _old);
    });

    test('a video that was not loaded leaves the count for the next save', () {
      // The caller wrote only outcome.state: the next save still shows.
      final first = _decide(const AdsState(saveCount: 3), _valid);
      final next = _decide(first.state, _valid);
      expect(_shows(next), isTrue);
      expect(next.state.saveCount, 5);
    });
  });

  group('interval', () {
    AdsState lastAt(DateTime time) => AdsState(
      saveCount: 7,
      lastInterstitialAt: time,
      interstitialDay: vietnamDayOf(time),
      interstitialsToday: 1,
    );

    test('9 minutes 59 seconds skips, 10 minutes shows', () {
      final soon = _decide(
        lastAt(_noon.subtract(const Duration(minutes: 9, seconds: 59))),
        _valid,
      );
      expect(_reason(soon), InterstitialSkipReason.tooSoon);
      expect(soon.state.saveCount, 8);

      final enough = _decide(
        lastAt(_noon.subtract(const Duration(minutes: 10))),
        _valid,
      );
      expect(_shows(enough), isTrue);
    });

    test('a clock set back does not block for good', () {
      final outcome = _decide(
        lastAt(_noon.add(const Duration(hours: 5))),
        _valid,
      );
      expect(_shows(outcome), isTrue);
    });
  });

  group('per day, in Vietnam time', () {
    AdsState today(DateTime time, int count) => AdsState(
      saveCount: 9,
      lastInterstitialAt: time.subtract(const Duration(hours: 3)),
      interstitialDay: vietnamDayOf(time),
      interstitialsToday: count,
    );

    test('the 5th of a day is blocked, 4 are allowed', () {
      expect(_shows(_decide(today(_noon, 3), _valid)), isTrue);
      final blocked = _decide(today(_noon, 4), _valid);
      expect(_reason(blocked), InterstitialSkipReason.dailyLimit);
    });

    test('23:59 and 00:00 Vietnam, whatever the device zone', () {
      // 16:59 UTC is 23:59 in Vietnam, 17:00 UTC is 00:00 the next day.
      final before = DateTime.utc(2026, 12, 10, 16, 59);
      final after = DateTime.utc(2026, 12, 10, 17);
      final state = today(before, 4);
      expect(
        _reason(_decide(state, _valid, now: before)),
        InterstitialSkipReason.dailyLimit,
      );
      expect(_shows(_decide(state, _valid, now: after)), isTrue);
      expect(vietnamDayOf(before), '2026-12-10');
      expect(vietnamDayOf(after), '2026-12-11');
      // The same moments written on a device clock in another zone.
      expect(
        vietnamDayOf(DateTime.parse('2026-12-10T12:59:00-04:00')),
        '2026-12-10',
      );
      expect(
        vietnamDayOf(DateTime.parse('2026-12-10T13:00:00-04:00')),
        '2026-12-11',
      );
    });
  });

  group('household age', () {
    const ready = AdsState(saveCount: 3);

    test('2 days 23 hours skips, 3 days shows', () {
      final young = _decide(
        ready,
        _valid,
        created: _noon.subtract(const Duration(days: 2, hours: 23)),
      );
      expect(_reason(young), InterstitialSkipReason.grace);
      expect(young.state.saveCount, 4);

      final enough = _decide(
        ready,
        _valid,
        created: _noon.subtract(const Duration(days: 3)),
      );
      expect(_shows(enough), isTrue);
    });

    test('an unknown creation time skips', () {
      final outcome = interstitialDecision(
        ready,
        _valid,
        const AdsConfig(enabled: true),
        _noon,
        householdCreatedAt: null,
      );
      expect(_reason(outcome), InterstitialSkipReason.grace);
    });
  });

  group('saves that never count or show', () {
    const ready = AdsState(saveCount: 9);

    void never(String name, SaveEvent event) {
      test(name, () {
        final outcome = _decide(ready, event);
        expect(_reason(outcome), InterstitialSkipReason.notValidSave);
        expect(outcome.state, ready);
      });
    }

    never(
      'an edit, a delete or a bulk edit',
      const SaveEvent(isNew: false, source: SaveSource.inAppForm, online: true),
    );
    never(
      'a widget, notification, tile or shortcut',
      const SaveEvent(
        isNew: true,
        source: SaveSource.outsideEntry,
        online: true,
      ),
    );
    never(
      'an import',
      const SaveEvent(isNew: true, source: SaveSource.import, online: true),
    );
    never(
      'a confirmed AI proposal',
      const SaveEvent(isNew: true, source: SaveSource.proposal, online: true),
    );
    never(
      'offline',
      const SaveEvent(isNew: true, source: SaveSource.inAppForm, online: false),
    );
    never(
      'the app in the background',
      const SaveEvent(
        isNew: true,
        source: SaveSource.inAppForm,
        online: true,
        inForeground: false,
      ),
    );
    never(
      'save and continue',
      const SaveEvent(
        isNew: true,
        source: SaveSource.inAppForm,
        online: true,
        saveAndContinue: true,
      ),
    );
  });

  group('settings', () {
    test('off switches skip and leave the state', () {
      const state = AdsState(saveCount: 3);
      for (final config in const [
        AdsConfig.defaults,
        AdsConfig(enabled: true, interstitialEnabled: false),
      ]) {
        final outcome = _decide(state, _valid, config: config);
        expect(_reason(outcome), InterstitialSkipReason.disabled);
        expect(outcome.state, state);
      }
    });

    test('min saves 1 shows at the first valid save', () {
      final outcome = _decide(
        AdsState.empty,
        _valid,
        config: parseAdsConfig({
          'ads_enabled': 'true',
          'ads_interstitial_min_saves': '1',
        }),
      );
      expect(_shows(outcome), isTrue);
    });

    test('max per day 0 never shows', () {
      final outcome = _decide(
        const AdsState(saveCount: 3),
        _valid,
        config: parseAdsConfig({
          'ads_enabled': 'true',
          'ads_interstitial_max_per_day': '0',
        }),
      );
      expect(_reason(outcome), InterstitialSkipReason.dailyLimit);
    });

    test('a value out of range falls back to the default', () {
      final config = parseAdsConfig({
        'ads_enabled': 'true',
        'ads_interstitial_min_saves': '0',
      });
      expect(config.interstitialMinSaves, 4);
      expect(
        _reason(_decide(AdsState.empty, _valid, config: config)),
        InterstitialSkipReason.tooFewSaves,
      );
    });
  });
}
