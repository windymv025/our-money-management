import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/money/currency_code.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';

part 'event_guest.freezed.dart';

/// The longest guest name, in characters.
const int eventGuestNameMaxLength = 100;

/// The longest relation of a guest, in characters.
const int eventGuestRelationMaxLength = 40;

/// The most companions of a guest.
const int eventGuestCompanionsMax = 99;

/// The longest in-kind gift text, in characters.
const int eventGuestGiftInKindMaxLength = 200;

/// The longest note of a guest, in characters.
const int eventGuestNoteMaxLength = 500;

/// The longest event ID of a guest, in characters.
const int eventGuestEventIdMaxLength = 36;

/// Whether a guest comes.
enum GuestAttendance {
  /// Comes.
  yes('yes'),

  /// Does not come.
  no('no'),

  /// Not known yet.
  unknown('unknown');

  new(this.wireName);

  /// The value stored in the `attendance` field.
  final String wireName;

  /// The attendance stored as [value], or `null` when [value] is not one.
  static GuestAttendance? fromWire(Object? value) {
    for (final attendance in values) {
      if (attendance.wireName == value) return attendance;
    }
    return null;
  }
}

/// How a guest gave the gift money.
enum GiftVia {
  /// Cash.
  cash('cash'),

  /// Bank transfer.
  transfer('transfer');

  new(this.wireName);

  /// The value stored in the `gift_via` field.
  final String wireName;

  /// The way stored as [value], or `null` when [value] is not one.
  static GiftVia? fromWire(Object? value) {
    for (final via in values) {
      if (via.wireName == value) return via;
    }
    return null;
  }
}

/// A guest of an event (Khách mời, Story 15.1, AD-30) with the gift money
/// (Tiền mừng) they gave. A guest is not a transaction: the money reaches the
/// balance through ordinary income. It lives in the shared book only.
///
/// [giftInKind] is a note and counts in no total. [toString] shows the ID
/// only, so a name, relation or amount never reaches a log (AD-15).
@freezed
abstract class EventGuest with _$EventGuest {
  /// Creates a guest.
  const factory({
    required String id,
    required String eventId,
    required String name,
    required Money gift,
    required DateTime editedAt,
    @Default('') String relation,
    @Default(0) int companions,
    @Default(GuestAttendance.unknown) GuestAttendance attendance,
    GiftVia? giftVia,

    /// The gold the guest gave (Story 16.5): a quantity of a household gold
    /// type, above zero, or `null`. Counts in no cash total.
    Money? giftGold,
    String? giftInKind,
    @Default('') String note,
    String? importBatchId,

    /// The user who created the guest; the writer stamps it on create.
    @Default('') String createdBy,

    /// When the guest was deleted (soft delete), or `null`.
    DateTime? deletedAt,
  }) = _EventGuest;

  const new _();

  @override
  String toString() => 'EventGuest($id)';
}

/// [InvalidDataFailure] unless [guest] is valid (AD-30): an event ID that is
/// not empty and at most 36 characters; a name that is not blank and at most
/// 100; limits on relation, in-kind text and note; a gift of an ISO currency
/// that is not negative; 0 to 99 companions.
Result<EventGuest, Failure> validateEventGuest(EventGuest guest) {
  final inKind = guest.giftInKind;
  final batch = guest.importBatchId;
  final gold = guest.giftGold;
  final valid =
      (gold == null ||
          (isGoldCode(gold.currency) &&
              gold.minor > 0 &&
              gold.minor <= maxMinorAmount)) &&
      guest.eventId.isNotEmpty &&
      guest.eventId.length <= eventGuestEventIdMaxLength &&
      guest.name.trim().isNotEmpty &&
      guest.name.length <= eventGuestNameMaxLength &&
      guest.relation.length <= eventGuestRelationMaxLength &&
      guest.gift.minor >= 0 &&
      guest.gift.minor <= maxMinorAmount &&
      isPlainCurrency(guest.gift.currency) &&
      guest.companions >= 0 &&
      guest.companions <= eventGuestCompanionsMax &&
      (inKind == null || inKind.length <= eventGuestGiftInKindMaxLength) &&
      guest.note.length <= eventGuestNoteMaxLength &&
      (batch == null || batch.isNotEmpty);
  return valid ? Ok(guest) : const Err(InvalidDataFailure());
}
