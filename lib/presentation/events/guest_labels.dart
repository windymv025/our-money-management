import 'package:our_money/domain/events/event_guest.dart';
import 'package:our_money/domain/events/guest_list.dart';
import 'package:our_money/domain/money/gold_type.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/gold/gold_labels.dart';

/// The text of the fixed relation [relation] in the language of [l10n]; this
/// text is what a guest stores.
String fixedRelationLabel(AppLocalizations l10n, FixedRelation relation) =>
    switch (relation) {
      FixedRelation.relative => l10n.eventsRelationRelative,
      FixedRelation.friend => l10n.eventsRelationFriend,
      FixedRelation.colleague => l10n.eventsRelationColleague,
      FixedRelation.neighbor => l10n.eventsRelationNeighbor,
      FixedRelation.brideFriend => l10n.eventsRelationBrideFriend,
      FixedRelation.groomFriend => l10n.eventsRelationGroomFriend,
    };

/// The short name of [attendance], for the segments of the guest sheet.
String guestAttendanceLabel(
  AppLocalizations l10n,
  GuestAttendance attendance,
) => switch (attendance) {
  GuestAttendance.yes => l10n.eventsGuestAttendanceYes,
  GuestAttendance.no => l10n.eventsGuestAttendanceNo,
  GuestAttendance.unknown => l10n.eventsGuestAttendanceUnknown,
};

/// The name of [attendance] in a row and a menu.
String guestAttendanceLongLabel(
  AppLocalizations l10n,
  GuestAttendance attendance,
) => switch (attendance) {
  GuestAttendance.yes => l10n.eventsGuestAttendanceYesLong,
  GuestAttendance.no => l10n.eventsGuestAttendanceNoLong,
  GuestAttendance.unknown => l10n.eventsGuestAttendanceUnknownLong,
};

/// The name of the way [via] a gift came.
String giftViaLabel(AppLocalizations l10n, GiftVia via) => switch (via) {
  GiftVia.cash => l10n.eventsGuestViaCash,
  GiftVia.transfer => l10n.eventsGuestViaTransfer,
};

/// The name of the sort [sort].
String guestSortLabel(AppLocalizations l10n, GuestSort sort) => switch (sort) {
  GuestSort.name => l10n.eventsGuestsSortName,
  GuestSort.gift => l10n.eventsGuestsSortGift,
  GuestSort.relation => l10n.eventsGuestsSortRelation,
  GuestSort.newest => l10n.eventsGuestsSortNewest,
};

/// The gold of a guest as a row reads it: "2 chỉ SJC miếng" (the quantity
/// with its unit, then the name of the gold type, left out when it is not
/// known).
String guestGoldText(
  AppLocalizations l10n,
  AppLanguage language,
  Money gold,
  String? typeName,
) {
  final quantity = goldQuantityLine(gold, language);
  return typeName == null
      ? quantity
      : l10n.eventsGuestGoldLine(quantity, typeName);
}

/// The same gold for a screen reader: the quantity with the unit spoken in
/// full, then the type name.
String guestGoldSpoken(
  AppLocalizations l10n,
  AppLanguage language,
  Money gold,
  String? typeName,
) {
  final quantity = spokenGoldQuantity(l10n, language, gold);
  return typeName == null
      ? quantity
      : l10n.eventsGuestGoldLine(quantity, typeName);
}

/// The names of the gold types by code, for the rows of a list: built once
/// by the list from the Household gold types.
Map<String, String> goldTypeNamesOf(Iterable<GoldType> types) => {
  for (final type in types) type.code: type.label,
};
