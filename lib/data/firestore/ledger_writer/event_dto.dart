import 'package:meta/meta.dart';
import 'package:our_money/data/firestore/ledger_writer/ledger_fields.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';

/// Field names of an `events` document.
abstract final class EventFields {
  /// `event_type`: see [EventType].
  static const String eventType = 'event_type';

  /// `event_type_label`: the type the user typed, with `other`.
  static const String eventTypeLabel = 'event_type_label';

  /// `name`.
  static const String name = 'name';

  /// `starts_on`: `YYYY-MM-DD`.
  static const String startsOn = 'starts_on';

  /// `ends_on`: `YYYY-MM-DD`, or `null`.
  static const String endsOn = 'ends_on';

  /// `venue`.
  static const String venue = 'venue';

  /// `vendor_notes`.
  static const String vendorNotes = 'vendor_notes';

  /// `notes`.
  static const String notes = 'notes';

  /// `budget_amount`: whole minor units, or `null`.
  static const String budgetAmount = 'budget_amount';

  /// `currency`: the ISO code of the budget and its items.
  static const String currency = 'currency';

  /// `budget_items`: a list of maps.
  static const String budgetItems = 'budget_items';

  /// `status`: see [EventStatus].
  static const String status = 'status';

  /// The keys of a budget item map: `id`, `label`, `category_id`, `amount`.
  static const String itemId = 'id';

  /// See [itemId].
  static const String itemLabel = 'label';

  /// See [itemId].
  static const String itemCategoryId = 'category_id';

  /// See [itemId].
  static const String itemAmount = 'amount';

  /// Every field this DTO knows, protocol fields included.
  static const List<String> all = [
    LedgerFields.id,
    eventType,
    eventTypeLabel,
    name,
    startsOn,
    endsOn,
    venue,
    vendorNotes,
    notes,
    budgetAmount,
    currency,
    budgetItems,
    status,
    LedgerFields.deletedAt,
    LedgerFields.createdBy,
    LedgerFields.createdAt,
    ...LedgerFields.protocol,
  ];
}

/// The one DTO of the `events` collection (AD-20, AD-30, Story 15.1), in the
/// shared book only.
///
/// [createdBy] and [createdAt] are set only when the writer creates the
/// document, and left out of the map otherwise. Unknown fields read from a
/// document stay in [extra] and are written back as they are.
@immutable
final class EventDto {
  /// Creates the DTO.
  const new({
    required this.event,
    required this.stamp,
    this.createdBy,
    this.createdAt,
    this.extra = const {},
  });

  /// The DTO of [event] with the protocol [stamp]; [createdBy] and
  /// [createdAt] only when the document is created.
  factory fromEvent(
    Event event, {
    required WriteStamp stamp,
    String? createdBy,
    DateTime? createdAt,
  }) => EventDto(
    event: event,
    stamp: stamp,
    createdBy: createdBy,
    createdAt: createdAt?.toUtc(),
  );

  /// Reads a stored document, or returns [InvalidDataFailure] when a known
  /// field is missing or has the wrong type, or the event is not valid
  /// ([validateEvent]).
  static Result<EventDto, Failure> fromMap(Map<String, Object?> map) {
    final stamp = WriteStamp.fromMap(map);
    final reader = FieldReader(map);
    final id = reader.string(LedgerFields.id);
    final type = EventType.fromWire(map[EventFields.eventType]);
    final status = EventStatus.fromWire(map[EventFields.status]);
    final startsOn = CalendarDay.tryParse(reader.string(EventFields.startsOn));
    final endsOnText = reader.optionalString(EventFields.endsOn);
    final endsOn = endsOnText == null ? null : CalendarDay.tryParse(endsOnText);
    final budgetAmount = reader.optionalInteger(EventFields.budgetAmount);
    final currency = reader.optionalString(EventFields.currency);
    final items = _readItems(map[EventFields.budgetItems], currency);
    final event = Event(
      id: id,
      eventType: type ?? EventType.other,
      eventTypeLabel: reader.optionalString(EventFields.eventTypeLabel),
      name: reader.string(EventFields.name),
      startsOn: startsOn ?? CalendarDay(1970, 1, 1),
      endsOn: endsOn,
      venue: reader.string(EventFields.venue),
      vendorNotes: reader.string(EventFields.vendorNotes),
      notes: reader.string(EventFields.notes),
      budget: budgetAmount == null || currency == null
          ? null
          : Money(budgetAmount, currency),
      budgetItems: items ?? const [],
      status: status ?? EventStatus.planned,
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
        type != null &&
        status != null &&
        startsOn != null &&
        (endsOnText == null || endsOn != null) &&
        items != null &&
        (budgetAmount == null || currency != null) &&
        validateEvent(event).isOk;
    if (!valid) return const Err(InvalidDataFailure());
    return Ok(
      EventDto(
        event: event,
        stamp: (stamp as Ok<WriteStamp, Failure>).value,
        createdBy: reader.optionalString(LedgerFields.createdBy),
        createdAt: createdAt,
        extra: reader.extra(EventFields.all),
      ),
    );
  }

  /// The budget items of a stored list, or `null` when it is not a list;
  /// items that are not well formed are left out. [currency] is the currency
  /// of the document.
  static List<EventBudgetItem>? _readItems(Object? value, String? currency) {
    if (value is! List<Object?>) return null;
    final items = <EventBudgetItem>[];
    for (final raw in value) {
      if (raw is! Map<Object?, Object?>) continue;
      final id = raw[EventFields.itemId];
      final label = raw[EventFields.itemLabel];
      final categoryId = raw[EventFields.itemCategoryId];
      final amount = raw[EventFields.itemAmount];
      if (id is! String ||
          label is! String ||
          amount is! int ||
          currency == null ||
          (categoryId != null && categoryId is! String)) {
        // The rules do not look inside an item: one bad item is left out, so
        // it cannot hide the whole event from the household.
        continue;
      }
      items.add(
        EventBudgetItem(
          id: id,
          label: label,
          amount: Money(amount, currency),
          categoryId: categoryId as String?,
        ),
      );
    }
    return items;
  }

  /// The event this document stores, with the creator.
  final Event event;

  /// The uid of the creator, set only on create.
  final String? createdBy;

  /// When the event was created, set only on create.
  final DateTime? createdAt;

  /// The protocol fields.
  final WriteStamp stamp;

  /// Fields this DTO does not know, kept as read.
  final Map<String, Object?> extra;

  /// The whole document; `created_by` and `created_at` are left out when
  /// unknown, so a merge keeps the stored ones. Optional fields are written
  /// as `null` when there is none, so an update can clear them. The currency
  /// is the budget's, else that of the first budget item, else `null`.
  Map<String, Object?> toMap() {
    final budget = event.budget;
    final items = event.budgetItems;
    return {
      ...extra,
      LedgerFields.id: event.id,
      EventFields.eventType: event.eventType.wireName,
      EventFields.eventTypeLabel: event.eventTypeLabel,
      EventFields.name: event.name,
      EventFields.startsOn: event.startsOn.iso,
      EventFields.endsOn: event.endsOn?.iso,
      EventFields.venue: event.venue,
      EventFields.vendorNotes: event.vendorNotes,
      EventFields.notes: event.notes,
      EventFields.budgetAmount: budget?.minor,
      EventFields.currency:
          budget?.currency ??
          (items.isEmpty ? null : items.first.amount.currency),
      EventFields.budgetItems: [
        for (final item in items)
          {
            EventFields.itemId: item.id,
            EventFields.itemLabel: item.label,
            EventFields.itemCategoryId: item.categoryId,
            EventFields.itemAmount: item.amount.minor,
          },
      ],
      EventFields.status: event.status.wireName,
      LedgerFields.deletedAt: event.deletedAt?.toUtc(),
      LedgerFields.createdBy: ?createdBy,
      LedgerFields.createdAt: ?createdAt?.toUtc(),
      ...stamp.toMap(),
    };
  }

  /// The event this document stores.
  Event toEvent() => event;
}
