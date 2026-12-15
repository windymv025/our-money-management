import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/calendar_day.dart';

part 'event.freezed.dart';

/// The longest name of an event, in characters.
const int eventNameMaxLength = 80;

/// The longest free-text type label of an event, in characters.
const int eventTypeLabelMaxLength = 40;

/// The longest venue of an event, in characters.
const int eventVenueMaxLength = 200;

/// The longest vendor notes or notes of an event, in characters.
const int eventNotesMaxLength = 1000;

/// The most budget items of an event.
const int eventBudgetItemsMax = 50;

/// The longest label of a budget item, in characters.
const int eventBudgetItemLabelMaxLength = 80;

/// The fixed kinds of event (AD-30). A kind the user types is
/// [EventType.other] plus an `eventTypeLabel`.
enum EventType {
  /// Đám cưới.
  wedding('wedding'),

  /// Đám hỏi.
  engagement('engagement'),

  /// Sinh nhật.
  birthday('birthday'),

  /// Đầy tháng.
  firstMonth('first_month'),

  /// Tân gia.
  housewarming('housewarming'),

  /// Đám tang.
  funeral('funeral'),

  /// Any other kind.
  other('other');

  new(this.wireName);

  /// The value stored in the `event_type` field.
  final String wireName;

  /// The type stored as [value], or `null` when [value] is not one.
  static EventType? fromWire(Object? value) {
    for (final type in values) {
      if (type.wireName == value) return type;
    }
    return null;
  }
}

/// Where an event stands.
enum EventStatus {
  /// Not over yet.
  planned('planned'),

  /// Marked done.
  done('done');

  new(this.wireName);

  /// The value stored in the `status` field.
  final String wireName;

  /// The status stored as [value], or `null` when [value] is not one.
  static EventStatus? fromWire(Object? value) {
    for (final status in values) {
      if (status.wireName == value) return status;
    }
    return null;
  }
}

/// One planned cost of an event: a label, an optional category and an amount.
@freezed
abstract class EventBudgetItem with _$EventBudgetItem {
  /// Creates a budget item.
  const factory({
    required String id,
    required String label,
    required Money amount,
    String? categoryId,
  }) = _EventBudgetItem;

  const new _();

  @override
  String toString() => 'EventBudgetItem($id)';
}

/// An event (Đám tiệc, Story 15.1, AD-30): a wedding, birthday or other
/// gathering with a planned budget. It lives in the shared book only.
///
/// It stores no total: Thu, Chi and the rest come from `eventTotals`.
/// [toString] shows the ID only, so a name, venue or note never reaches a log
/// (AD-15).
@freezed
abstract class Event with _$Event {
  /// Creates an event.
  const factory({
    required String id,
    required EventType eventType,
    required String name,
    required CalendarDay startsOn,
    required DateTime editedAt,

    /// The type the user typed, only with [EventType.other].
    String? eventTypeLabel,
    CalendarDay? endsOn,
    @Default('') String venue,
    @Default('') String vendorNotes,
    @Default('') String notes,

    /// The planned budget, in an ISO 4217 currency, or `null`.
    Money? budget,
    @Default(<EventBudgetItem>[]) List<EventBudgetItem> budgetItems,
    @Default(EventStatus.planned) EventStatus status,

    /// The user who created the event; the writer stamps it on create.
    @Default('') String createdBy,

    /// When the event was deleted (soft delete), or `null`.
    DateTime? deletedAt,
  }) = _Event;

  const new _();

  @override
  String toString() => 'Event($id)';
}

final RegExp _isoCurrency = RegExp(r'^[A-Z]{3}$');

/// Whether [currency] is an ISO 4217 code (three capital letters), not a
/// gold code.
bool isPlainCurrency(String currency) => _isoCurrency.hasMatch(currency);

/// [InvalidDataFailure] unless [event] is valid (AD-30): a name that is not
/// blank and at most [eventNameMaxLength] characters; a type label only with
/// [EventType.other], at most [eventTypeLabelMaxLength]; `endsOn` not before
/// `startsOn`; text limits; a budget and budget items of one ISO currency,
/// none negative; at most [eventBudgetItemsMax] items, each with a unique ID.
Result<Event, Failure> validateEvent(Event event) {
  final label = event.eventTypeLabel;
  if (event.name.trim().isEmpty || event.name.length > eventNameMaxLength) {
    return const Err(InvalidDataFailure());
  }
  if (label != null &&
      (event.eventType != EventType.other ||
          label.length > eventTypeLabelMaxLength)) {
    return const Err(InvalidDataFailure());
  }
  final endsOn = event.endsOn;
  if (endsOn != null && endsOn.isBefore(event.startsOn)) {
    return const Err(InvalidDataFailure());
  }
  if (event.venue.length > eventVenueMaxLength ||
      event.vendorNotes.length > eventNotesMaxLength ||
      event.notes.length > eventNotesMaxLength) {
    return const Err(InvalidDataFailure());
  }
  final items = event.budgetItems;
  if (items.length > eventBudgetItemsMax) {
    return const Err(InvalidDataFailure());
  }
  final budget = event.budget;
  String? currency;
  if (budget != null) {
    if (!_isPlainAmount(budget)) return const Err(InvalidDataFailure());
    currency = budget.currency;
  }
  final ids = <String>{};
  for (final item in items) {
    final itemCategory = item.categoryId;
    if (item.id.isEmpty ||
        !ids.add(item.id) ||
        item.label.length > eventBudgetItemLabelMaxLength ||
        (itemCategory != null && itemCategory.trim().isEmpty) ||
        !_isPlainAmount(item.amount)) {
      return const Err(InvalidDataFailure());
    }
    currency ??= item.amount.currency;
    if (item.amount.currency != currency) {
      return const Err(InvalidDataFailure());
    }
  }
  return Ok(event);
}

bool _isPlainAmount(Money money) =>
    money.minor >= 0 &&
    money.minor <= maxMinorAmount &&
    isPlainCurrency(money.currency);
