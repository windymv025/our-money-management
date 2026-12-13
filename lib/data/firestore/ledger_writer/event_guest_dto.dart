import 'package:meta/meta.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/events/event_guest.dart';
import 'package:our_money/domain/money/money.dart';

/// Field names of an `event_guests` document.
abstract final class EventGuestFields {
  /// `event_id`: the event the guest is invited to.
  static const String eventId = 'event_id';

  /// `name`.
  static const String name = 'name';

  /// `relation`.
  static const String relation = 'relation';

  /// `gift_amount`: whole minor units, not negative.
  static const String giftAmount = 'gift_amount';

  /// `currency`: the ISO code of the gift.
  static const String currency = 'currency';

  /// `companions`: 0 to 99.
  static const String companions = 'companions';

  /// `attendance`: see [GuestAttendance].
  static const String attendance = 'attendance';

  /// `gift_via`: see [GiftVia], or `null`.
  static const String giftVia = 'gift_via';

  /// `gift_gold_amount`: whole minor units of the gold type, above zero, or
  /// `null`; set together with [giftGoldCurrency].
  static const String giftGoldAmount = 'gift_gold_amount';

  /// `gift_gold_currency`: the household gold code of the gift gold, or
  /// `null`.
  static const String giftGoldCurrency = 'gift_gold_currency';

  /// `gift_in_kind`: a note, or `null`.
  static const String giftInKind = 'gift_in_kind';

  /// `note`.
  static const String note = 'note';

  /// `import_batch_id`: the import that created the guest, or `null`.
  static const String importBatchId = 'import_batch_id';

  /// Every field this DTO knows, protocol fields included.
  static const List<String> all = [
    LedgerFields.id,
    eventId,
    name,
    relation,
    giftAmount,
    currency,
    companions,
    attendance,
    giftVia,
    giftGoldAmount,
    giftGoldCurrency,
    giftInKind,
    note,
    importBatchId,
    LedgerFields.deletedAt,
    LedgerFields.createdBy,
    LedgerFields.createdAt,
    ...LedgerFields.protocol,
  ];
}

/// The one DTO of the `event_guests` collection (AD-20, AD-30, Story 15.1),
/// in the shared book only.
///
/// [createdBy] and [createdAt] are set only when the writer creates the
/// document, and left out of the map otherwise. Unknown fields read from a
/// document stay in [extra] and are written back as they are.
@immutable
final class EventGuestDto {
  /// Creates the DTO.
  const new({
    required this.guest,
    required this.stamp,
    this.createdBy,
    this.createdAt,
    this.extra = const {},
  });

  /// The DTO of [guest] with the protocol [stamp]; [createdBy] and
  /// [createdAt] only when the document is created.
  factory fromGuest(
    EventGuest guest, {
    required WriteStamp stamp,
    String? createdBy,
    DateTime? createdAt,
  }) => EventGuestDto(
    guest: guest,
    stamp: stamp,
    createdBy: createdBy,
    createdAt: createdAt?.toUtc(),
  );

  /// Reads a stored document, or returns [InvalidDataFailure] when a known
  /// field is missing or has the wrong type, or the guest is not valid
  /// ([validateEventGuest]).
  static Result<EventGuestDto, Failure> fromMap(Map<String, Object?> map) {
    final stamp = WriteStamp.fromMap(map);
    final reader = FieldReader(map);
    final attendance = GuestAttendance.fromWire(
      map[EventGuestFields.attendance],
    );
    final viaText = reader.optionalString(EventGuestFields.giftVia);
    final via = GiftVia.fromWire(viaText);
    final goldAmount = reader.optionalInteger(EventGuestFields.giftGoldAmount);
    final goldCurrency = reader.optionalString(
      EventGuestFields.giftGoldCurrency,
    );
    final guest = EventGuest(
      id: reader.string(LedgerFields.id),
      eventId: reader.string(EventGuestFields.eventId),
      name: reader.string(EventGuestFields.name),
      relation: reader.string(EventGuestFields.relation),
      gift: Money(
        reader.integer(EventGuestFields.giftAmount),
        reader.string(EventGuestFields.currency),
      ),
      companions: reader.integer(EventGuestFields.companions),
      attendance: attendance ?? GuestAttendance.unknown,
      giftVia: via,
      giftGold: goldAmount == null || goldCurrency == null
          ? null
          : Money(goldAmount, goldCurrency),
      giftInKind: reader.optionalString(EventGuestFields.giftInKind),
      note: reader.string(EventGuestFields.note),
      importBatchId: reader.optionalString(EventGuestFields.importBatchId),
      createdBy: reader.optionalString(LedgerFields.createdBy) ?? '',
      editedAt: switch (stamp) {
        Ok(:final value) => value.editedAt,
        Err() => DateTime.utc(1970),
      },
      deletedAt: reader.optionalTime(LedgerFields.deletedAt),
    );
    final createdAt = reader.optionalTime(LedgerFields.createdAt);
    final valid =
        reader.ok &&
        stamp.isOk &&
        attendance != null &&
        (viaText == null || via != null) &&
        (goldAmount == null) == (goldCurrency == null) &&
        validateEventGuest(guest).isOk;
    if (!valid) return const Err(InvalidDataFailure());
    return Ok(
      EventGuestDto(
        guest: guest,
        stamp: (stamp as Ok<WriteStamp, Failure>).value,
        createdBy: reader.optionalString(LedgerFields.createdBy),
        createdAt: createdAt,
        extra: reader.extra(EventGuestFields.all),
      ),
    );
  }

  /// The guest this document stores, with the creator.
  final EventGuest guest;

  /// The uid of the creator, set only on create.
  final String? createdBy;

  /// When the guest was created, set only on create.
  final DateTime? createdAt;

  /// The protocol fields.
  final WriteStamp stamp;

  /// Fields this DTO does not know, kept as read.
  final Map<String, Object?> extra;

  /// The whole document; `created_by` and `created_at` are left out when
  /// unknown, so a merge keeps the stored ones. Optional fields are written
  /// as `null` when there is none, so an update can clear them.
  Map<String, Object?> toMap() => {
    ...extra,
    LedgerFields.id: guest.id,
    EventGuestFields.eventId: guest.eventId,
    EventGuestFields.name: guest.name,
    EventGuestFields.relation: guest.relation,
    EventGuestFields.giftAmount: guest.gift.minor,
    EventGuestFields.currency: guest.gift.currency,
    EventGuestFields.companions: guest.companions,
    EventGuestFields.attendance: guest.attendance.wireName,
    EventGuestFields.giftVia: guest.giftVia?.wireName,
    EventGuestFields.giftGoldAmount: guest.giftGold?.minor,
    EventGuestFields.giftGoldCurrency: guest.giftGold?.currency,
    EventGuestFields.giftInKind: guest.giftInKind,
    EventGuestFields.note: guest.note,
    EventGuestFields.importBatchId: guest.importBatchId,
    LedgerFields.deletedAt: guest.deletedAt?.toUtc(),
    LedgerFields.createdBy: ?createdBy,
    LedgerFields.createdAt: ?createdAt?.toUtc(),
    ...stamp.toMap(),
  };

  /// The guest this document stores.
  EventGuest toGuest() => guest;
}
