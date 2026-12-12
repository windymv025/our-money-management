import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/events/event_list.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';

/// The name of the fixed kind [type] in the language of [l10n].
String eventTypeName(AppLocalizations l10n, EventType type) => switch (type) {
  EventType.wedding => l10n.eventsTypeWedding,
  EventType.engagement => l10n.eventsTypeEngagement,
  EventType.birthday => l10n.eventsTypeBirthday,
  EventType.firstMonth => l10n.eventsTypeFirstMonth,
  EventType.housewarming => l10n.eventsTypeHousewarming,
  EventType.funeral => l10n.eventsTypeFuneral,
  EventType.other => l10n.eventsTypeOther,
};

/// The kind of [event] as the user reads it: the label they typed for
/// [EventType.other], otherwise the name of the fixed kind.
String eventKindLabel(AppLocalizations l10n, Event event) {
  final label = event.eventTypeLabel;
  if (event.eventType == EventType.other && label != null && label.isNotEmpty) {
    return label;
  }
  return eventTypeName(l10n, event.eventType);
}

/// The icon of the kind [type].
IconData eventTypeIcon(EventType type) => switch (type) {
  EventType.wedding => Symbols.favorite_rounded,
  EventType.engagement => Symbols.diamond_rounded,
  EventType.birthday => Symbols.cake_rounded,
  EventType.firstMonth => Symbols.child_care_rounded,
  EventType.housewarming => Symbols.home_rounded,
  EventType.funeral => Symbols.local_florist_rounded,
  EventType.other => Symbols.celebration_rounded,
};

/// The text of the `row-tag` for [status].
String eventStatusLabel(AppLocalizations l10n, EventTimeStatus status) =>
    switch (status) {
      EventTimeStatus.upcoming => l10n.eventsTagUpcoming,
      EventTimeStatus.ongoing => l10n.eventsTagOngoing,
      EventTimeStatus.past => l10n.eventsTagPast,
      EventTimeStatus.done => l10n.eventsTagDone,
    };

String _day(CalendarDay day, AppLanguage language) =>
    formatDay(day.year, day.month, day.day, language);

/// The day of [event], or "start – end" when it lasts several days.
String eventDateText(AppLocalizations l10n, Event event, AppLanguage language) {
  final endsOn = event.endsOn;
  final start = _day(event.startsOn, language);
  if (endsOn == null || endsOn == event.startsOn) return start;
  return l10n.eventsDateRange(start, _day(endsOn, language));
}

/// The line under the name of a row: "kind · date · venue", without the
/// venue when there is none.
String eventSubtitle(
  AppLocalizations l10n,
  Event event,
  AppLanguage language,
) => [
  eventKindLabel(l10n, event),
  eventDateText(l10n, event, language),
  if (event.venue.isNotEmpty) event.venue,
].join(' · ');
