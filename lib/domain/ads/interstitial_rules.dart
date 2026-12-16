import 'package:meta/meta.dart';
import 'package:our_money/domain/ads/ads_config.dart';
import 'package:our_money/domain/ads/ads_state_store.dart';

/// Where a save came from (`SaveEvent.source`).
enum SaveSource {
  /// S11 opened inside the app: the plus button, quick record, a template
  /// row, a day heading, "+ Ghi giao dịch", the "Trả" button of S27.
  inAppForm,

  /// A surface outside the app: widget, quick notification, Quick Settings
  /// tile, app icon shortcut (`source = outside_entry`, AD-28).
  outsideEntry,

  /// A file import.
  import,

  /// The confirmation of a proposal from the AI assistant.
  proposal,
}

/// One save of a transaction, as [interstitialDecision] sees it.
@immutable
final class SaveEvent {
  /// Creates the event.
  const new({
    required this.isNew,
    required this.source,
    required this.online,
    this.saveAndContinue = false,
    this.inForeground = true,
  });

  /// Whether the save created a transaction (not an edit, a delete, a copy
  /// then edited, or a bulk edit).
  final bool isNew;

  /// Where the save came from.
  final SaveSource source;

  /// Whether the device is online.
  final bool online;

  /// Whether the "Lưu & tiếp" button was used.
  final bool saveAndContinue;

  /// Whether the app is in the foreground.
  final bool inForeground;

  /// Whether the save counts toward an interstitial.
  bool get isValid =>
      isNew &&
      source == SaveSource.inAppForm &&
      !saveAndContinue &&
      online &&
      inForeground;
}

/// Why [interstitialDecision] answers [InterstitialSkip].
enum InterstitialSkipReason {
  /// `ads_enabled` or `ads_interstitial_enabled` is off.
  disabled('disabled'),

  /// The save does not count (see [SaveEvent.isValid]).
  notValidSave('not_valid_save'),

  /// Fewer than `ads_interstitial_min_saves` valid saves since the last one.
  tooFewSaves('too_few_saves'),

  /// Less than `ads_interstitial_min_interval_minutes` since the last one.
  tooSoon('too_soon'),

  /// `ads_interstitial_max_per_day` reached today (Vietnam time).
  dailyLimit('daily_limit'),

  /// The household is younger than `ads_interstitial_grace_days`, or its
  /// age is unknown.
  grace('grace');

  new(this.key);

  /// The name used in logs.
  final String key;
}

/// What to do after a save.
sealed class InterstitialDecision {
  const new();
}

/// Show the video, if one is preloaded.
final class InterstitialShow extends InterstitialDecision {
  /// Creates the decision.
  const new();
}

/// Show nothing.
final class InterstitialSkip extends InterstitialDecision {
  /// Creates the decision.
  const new(this.reason);

  /// Why.
  final InterstitialSkipReason reason;
}

/// The answer of [interstitialDecision]: the [decision] and the [state] to
/// keep. The state only counts the valid save; it records an interstitial
/// as shown only through [interstitialShown], once a video really showed.
@immutable
final class InterstitialOutcome {
  /// Creates the outcome.
  const new(this.decision, this.state);

  /// Show or skip.
  final InterstitialDecision decision;

  /// The state after the save.
  final AdsState state;
}

/// Vietnam time is UTC+7 all year.
const Duration vietnamOffset = Duration(hours: 7);

/// The Vietnam day of [time] as `YYYY-MM-DD`, whatever the device's time
/// zone. Pure.
String vietnamDayOf(DateTime time) {
  final local = time.toUtc().add(vietnamOffset);
  final month = local.month.toString().padLeft(2, '0');
  final day = local.day.toString().padLeft(2, '0');
  return '${local.year.toString().padLeft(4, '0')}-$month-$day';
}

/// Whether to show an interstitial after [event] (AD-32, FR-35).
///
/// An invalid save (see [SaveEvent.isValid]) skips and leaves [state] as it
/// is. A valid one counts, then shows only when the count reached
/// `interstitialMinSaves`, `interstitialMinIntervalMinutes` have passed
/// since the last one, fewer than `interstitialMaxPerDay` showed on the
/// Vietnam day of [now], and the household (created at [householdCreatedAt])
/// is at least `interstitialGraceDays` old. Pure; [now] is the injected
/// clock.
InterstitialOutcome interstitialDecision(
  AdsState state,
  SaveEvent event,
  AdsConfig config,
  DateTime now, {
  required DateTime? householdCreatedAt,
}) {
  InterstitialOutcome skip(InterstitialSkipReason reason, [AdsState? next]) =>
      InterstitialOutcome(InterstitialSkip(reason), next ?? state);

  if (!config.enabled || !config.interstitialEnabled) {
    return skip(InterstitialSkipReason.disabled);
  }
  if (!event.isValid) return skip(InterstitialSkipReason.notValidSave);

  final counted = state.copyWith(saveCount: state.saveCount + 1);
  if (counted.saveCount < config.interstitialMinSaves) {
    return skip(InterstitialSkipReason.tooFewSaves, counted);
  }
  final last = state.lastInterstitialAt;
  if (last != null) {
    final since = now.difference(last);
    // A clock set back counts as long ago, so it never blocks for good.
    if (!since.isNegative &&
        since < Duration(minutes: config.interstitialMinIntervalMinutes)) {
      return skip(InterstitialSkipReason.tooSoon, counted);
    }
  }
  if (_shownOn(state, vietnamDayOf(now)) >= config.interstitialMaxPerDay) {
    return skip(InterstitialSkipReason.dailyLimit, counted);
  }
  if (householdCreatedAt == null ||
      now.difference(householdCreatedAt) <
          Duration(days: config.interstitialGraceDays)) {
    return skip(InterstitialSkipReason.grace, counted);
  }
  return InterstitialOutcome(const InterstitialShow(), counted);
}

int _shownOn(AdsState state, String day) =>
    state.interstitialDay == day ? state.interstitialsToday : 0;

/// The state after an interstitial really showed at [now]: the save count
/// starts again, the time is kept, and the day's count goes up. Pure.
AdsState interstitialShown(AdsState state, DateTime now) {
  final day = vietnamDayOf(now);
  return AdsState(
    lastInterstitialAt: now,
    interstitialDay: day,
    interstitialsToday: _shownOn(state, day) + 1,
    nativeDismissedAt: state.nativeDismissedAt,
  );
}
