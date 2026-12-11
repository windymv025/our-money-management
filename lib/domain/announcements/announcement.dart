import 'package:meta/meta.dart';
import 'package:our_money/domain/announcements/announcement_route.dart';
import 'package:our_money/domain/settings/user_settings.dart';

/// The Remote Config keys of the announcement banner (FR-61, AD-29).
abstract final class AnnouncementKeys {
  /// The announcement's ID (`[a-z0-9_-]{1,40}`); empty means no banner.
  static const String id = 'announcement_id';

  /// Title, Vietnamese.
  static const String titleVi = 'announcement_title_vi';

  /// Title, English.
  static const String titleEn = 'announcement_title_en';

  /// Body, Vietnamese.
  static const String bodyVi = 'announcement_body_vi';

  /// Body, English.
  static const String bodyEn = 'announcement_body_en';

  /// Label of the button, Vietnamese.
  static const String ctaLabelVi = 'announcement_cta_label_vi';

  /// Label of the button, English.
  static const String ctaLabelEn = 'announcement_cta_label_en';

  /// Where the button leads (see `parseAnnouncementRoute`).
  static const String route = 'announcement_route';

  /// The first moment it shows (ISO 8601 with a time zone); empty for no
  /// limit.
  static const String start = 'announcement_start';

  /// The moment it stops showing (ISO 8601 with a time zone); empty for no
  /// limit.
  static const String end = 'announcement_end';

  /// Who sees it: `all`, `free` or `paid`.
  static const String audience = 'announcement_audience';

  /// Every key.
  static const List<String> all = [
    id,
    titleVi,
    titleEn,
    bodyVi,
    bodyEn,
    ctaLabelVi,
    ctaLabelEn,
    route,
    start,
    end,
    audience,
  ];
}

/// The longest title, in characters.
const int announcementTitleMax = 60;

/// The longest body, in characters.
const int announcementBodyMax = 160;

/// The longest button label, in characters.
const int announcementCtaMax = 24;

/// Who sees an announcement.
enum AnnouncementAudience {
  /// Everybody.
  all,

  /// Households on the Free plan.
  free,

  /// Households on a paid plan.
  paid;

  /// The audience named [value], or `null` for an unknown one.
  static AnnouncementAudience? tryParse(String value) {
    for (final audience in values) {
      if (audience.name == value) return audience;
    }
    return null;
  }
}

/// The plan of a household, as far as announcements care (FR-33).
enum HouseholdPlanTier {
  /// The Free plan, the only one before P3.
  free,

  /// Any paid plan.
  paid,
}

/// An announcement that passed every check, in one language.
@immutable
final class Announcement {
  /// Creates the announcement.
  const new({
    required this.id,
    required this.title,
    required this.body,
    required this.audience,
    this.ctaLabel,
    this.route,
    this.start,
    this.end,
  });

  /// The ID, `[a-z0-9_-]{1,40}`.
  final String id;

  /// Plain-text title.
  final String title;

  /// Plain-text body.
  final String body;

  /// Plain-text label of the button; `null` for no button.
  final String? ctaLabel;

  /// The allowed route of the button (normal form); `null` for no button.
  final String? route;

  /// The first moment it shows, `null` for no limit.
  final DateTime? start;

  /// The moment it stops showing, `null` for no limit.
  final DateTime? end;

  /// Who sees it.
  final AnnouncementAudience audience;

  @override
  bool operator ==(Object other) =>
      other is Announcement &&
      other.id == id &&
      other.title == title &&
      other.body == body &&
      other.ctaLabel == ctaLabel &&
      other.route == route &&
      other.start == start &&
      other.end == end &&
      other.audience == audience;

  @override
  int get hashCode =>
      Object.hash(id, title, body, ctaLabel, route, start, end, audience);

  @override
  String toString() => 'Announcement($id)';
}

/// What the Remote Config values say about the banner.
@immutable
sealed class AnnouncementReading {
  const new();
}

/// No announcement: `announcement_id` is empty.
final class NoAnnouncement extends AnnouncementReading {
  /// Creates the reading.
  const new();
}

/// Values that cannot make a banner. Holds nothing of their content, so it
/// is safe to report.
final class InvalidAnnouncement extends AnnouncementReading {
  /// Creates the reading.
  const new();
}

/// A readable announcement.
final class ValidAnnouncement extends AnnouncementReading {
  /// Creates the reading.
  const new(this.announcement);

  /// The announcement.
  final Announcement announcement;
}

final RegExp _id = RegExp(r'^[a-z0-9_-]{1,40}$');

/// Whether [id] can be the ID of an announcement (`[a-z0-9_-]{1,40}`).
bool isAnnouncementId(String id) => _id.hasMatch(id);
final RegExp _controls = RegExp(
  r'[\u0000-\u001F\u007F-\u009F\u200B-\u200F\u202A-\u202E]',
);

/// A date and time with a time zone: `2026-12-20T00:00:00+07:00`, or `Z`.
final RegExp _zone = RegExp(
  r'^\d{4}-\d{2}-\d{2}[Tt ]\d{2}:\d{2}(:\d{2}(\.\d+)?)?'
  r'(Z|z|[+-]\d{2}(:?\d{2})?)$',
);

/// [text] as plain text: control characters removed, then trimmed.
String announcementPlainText(String text) =>
    text.replaceAll(_controls, ' ').replaceAll(RegExp(' {2,}'), ' ').trim();

int _length(String text) => text.runes.length;

/// The moment written in [value]; `null` when it is empty. [onInvalid] runs
/// when it cannot be read or has no time zone.
DateTime? _moment(String value, {required void Function() onInvalid}) {
  final text = value.trim();
  if (text.isEmpty) return null;
  var parsed = _zone.hasMatch(text) ? DateTime.tryParse(text) : null;
  if (parsed != null) {
    // DateTime rolls 2026-02-30 over to March: the text must name a real day.
    final month = int.parse(text.substring(5, 7));
    final day = int.parse(text.substring(8, 10));
    final check = DateTime.utc(int.parse(text.substring(0, 4)), month, day);
    if (check.month != month || check.day != day) parsed = null;
  }
  if (parsed == null) onInvalid();
  return parsed;
}

/// Reads the announcement in [raw] (the values of [AnnouncementKeys]) in
/// [language]; the English texts fall back to the Vietnamese ones when they
/// are empty.
///
/// An empty `announcement_id` is [NoAnnouncement]. A bad ID, an empty or too
/// long title or body, a too long label, dates that cannot be read or have
/// no time zone, a start that is not before the end, or an unknown audience
/// is [InvalidAnnouncement]. A route that is not allowed only drops the
/// button. Texts are plain: control characters are removed.
AnnouncementReading readAnnouncement(
  Map<String, String> raw,
  AppLanguage language,
) {
  String value(String key) => raw[key]?.trim() ?? '';
  final id = value(AnnouncementKeys.id);
  if (id.isEmpty) return const NoAnnouncement();
  if (!_id.hasMatch(id)) return const InvalidAnnouncement();

  var invalid = false;
  String text(String vi, String en, int max, {required bool required}) {
    final viText = announcementPlainText(value(vi));
    final enText = announcementPlainText(value(en));
    // Both languages are checked, so a mistake shows before it is read.
    if (_length(viText) > max || _length(enText) > max) invalid = true;
    final shown = language == AppLanguage.en && enText.isNotEmpty
        ? enText
        : viText;
    if (required && shown.isEmpty) invalid = true;
    return shown;
  }

  final title = text(
    AnnouncementKeys.titleVi,
    AnnouncementKeys.titleEn,
    announcementTitleMax,
    required: true,
  );
  final body = text(
    AnnouncementKeys.bodyVi,
    AnnouncementKeys.bodyEn,
    announcementBodyMax,
    required: true,
  );
  final cta = text(
    AnnouncementKeys.ctaLabelVi,
    AnnouncementKeys.ctaLabelEn,
    announcementCtaMax,
    required: false,
  );
  final start = _moment(
    value(AnnouncementKeys.start),
    onInvalid: () => invalid = true,
  );
  final end = _moment(
    value(AnnouncementKeys.end),
    onInvalid: () => invalid = true,
  );
  if (start != null && end != null && !start.isBefore(end)) invalid = true;
  final audienceText = value(AnnouncementKeys.audience);
  final audience = AnnouncementAudience.tryParse(
    audienceText.isEmpty ? AnnouncementAudience.all.name : audienceText,
  );
  if (audience == null || invalid) return const InvalidAnnouncement();
  final route = parseAnnouncementRoute(value(AnnouncementKeys.route));
  final hasButton = cta.isNotEmpty && route != null;
  return ValidAnnouncement(
    Announcement(
      id: id,
      title: title,
      body: body,
      audience: audience,
      ctaLabel: hasButton ? cta : null,
      route: hasButton ? route : null,
      start: start,
      end: end,
    ),
  );
}

/// Whether [audience] includes a household on [plan].
bool audienceIncludes(AnnouncementAudience audience, HouseholdPlanTier plan) =>
    switch (audience) {
      AnnouncementAudience.all => true,
      AnnouncementAudience.free => plan == HouseholdPlanTier.free,
      AnnouncementAudience.paid => plan == HouseholdPlanTier.paid,
    };

/// The announcement the banner shows now, or `null`: [reading] is valid,
/// [now] is in `[start, end)`, [plan] is in its audience and its ID is not in
/// [dismissed].
Announcement? announcementToShow(
  AnnouncementReading reading, {
  required DateTime now,
  required HouseholdPlanTier plan,
  required Iterable<String> dismissed,
}) {
  if (reading is! ValidAnnouncement) return null;
  final announcement = reading.announcement;
  final start = announcement.start;
  final end = announcement.end;
  if (start != null && now.isBefore(start)) return null;
  if (end != null && !now.isBefore(end)) return null;
  if (!audienceIncludes(announcement.audience, plan)) return null;
  if (dismissed.contains(announcement.id)) return null;
  return announcement;
}

/// How many dismissed IDs a device keeps.
const int dismissedAnnouncementsMax = 20;

/// [current] with [id] added as the newest, at most
/// [dismissedAnnouncementsMax] long: the oldest go first.
List<String> withDismissedAnnouncement(List<String> current, String id) {
  final next = [
    for (final existing in current)
      if (existing != id) existing,
    id,
  ];
  return next.length <= dismissedAnnouncementsMax
      ? next
      : next.sublist(next.length - dismissedAnnouncementsMax);
}
