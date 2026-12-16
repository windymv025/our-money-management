import 'dart:math' as math;

/// The day blocks of the Book's day list after which a native ad card goes:
/// the 1-based counts [everyDays], 2 × [everyDays] and so on, at most
/// [maxPerPeriod] of them. A card sits between two blocks, so a count only
/// qualifies while a block follows it: a period of fewer than [everyDays] + 1
/// blocks gets none. Pure.
List<int> bookAdSlots(
  int dayBlocks, {
  required int everyDays,
  required int maxPerPeriod,
}) {
  if (everyDays < 1 || maxPerPeriod < 1) return const [];
  final slots = <int>[];
  for (
    var count = everyDays;
    count < dayBlocks && slots.length < maxPerPeriod;
    count += everyDays
  ) {
    slots.add(count);
  }
  return slots;
}

/// Whether native ad cards may show on this device: when the user has not
/// hidden them ([dismissedAt] is `null`), or [dismissHours] hours have
/// passed since [now]. A [dismissedAt] in the future (a clock set back) does
/// not hide the cards for good. Pure; [now] is the injected clock.
bool nativeAdVisible({
  required DateTime? dismissedAt,
  required DateTime now,
  required int dismissHours,
}) {
  if (dismissedAt == null) return true;
  final hidden = now.difference(dismissedAt);
  if (hidden.isNegative) return true;
  return hidden >= Duration(hours: math.max(dismissHours, 0));
}
