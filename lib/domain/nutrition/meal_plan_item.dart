import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:our_money/domain/period/calendar_day.dart';

part 'meal_plan_item.freezed.dart';

/// A meal of the day, in the order of the Excel workbook (FR-75).
enum MealType {
  /// Bữa sáng.
  breakfast('breakfast', 1),

  /// Bữa trưa.
  lunch('lunch', 2),

  /// Bữa phụ.
  snack('snack', 3),

  /// Bữa tối.
  dinner('dinner', 4);

  new(this.wireName, this.number);

  /// The value stored in the `meal` field.
  final String wireName;

  /// The meal number in a shopping range key: 1 morning to 4 evening.
  final int number;

  /// The value stored as [value], or `null` when [value] is not one.
  static MealType? fromWire(Object? value) {
    for (final meal in values) {
      if (meal.wireName == value) return meal;
    }
    return null;
  }
}

/// Whether a planned item was eaten (FR-75).
enum ItemStatus {
  /// Chưa đánh dấu.
  open('open'),

  /// Đã ăn.
  eaten('eaten'),

  /// Không ăn.
  skipped('skipped');

  new(this.wireName);

  /// The value stored in the `status` field.
  final String wireName;

  /// The value stored as [value], or `null` when [value] is not one.
  static ItemStatus? fromWire(Object? value) {
    for (final status in values) {
      if (status.wireName == value) return status;
    }
    return null;
  }
}

/// Where a meal plan item came from.
enum ItemOrigin {
  /// Typed in the app.
  manual('manual'),

  /// Read from an Excel file.
  import('import'),

  /// Applied from an AI proposal.
  ai('ai');

  new(this.wireName);

  /// The value stored in the `origin` field.
  final String wireName;

  /// The value stored as [value], or `null` when [value] is not one.
  static ItemOrigin? fromWire(Object? value) {
    for (final origin in values) {
      if (origin.wireName == value) return origin;
    }
    return null;
  }
}

/// One food in one person's meal on one day (Thực đơn, FR-75, AD-35).
///
/// [quantity] is in the unit of the food. An [unplanned] item is always
/// [ItemStatus.eaten]. [toString] shows the ID only: the quantity, cooking and
/// note are meal data (AD-15).
@freezed
abstract class MealPlanItem with _$MealPlanItem {
  /// Creates a meal plan item.
  const factory({
    required String id,
    required String profileId,
    required CalendarDay occurredOn,
    required MealType meal,
    required String foodId,
    required double quantity,
    required DateTime editedAt,
    @Default(ItemStatus.open) ItemStatus status,
    @Default(false) bool unplanned,
    String? cooking,
    String? note,
    int? sortOrder,
    @Default(ItemOrigin.manual) ItemOrigin origin,
    String? proposalId,
    String? importBatchId,

    /// The user who created the item; the writer stamps it on create.
    @Default('') String createdBy,

    /// When the item was deleted (soft delete), or `null`.
    DateTime? deletedAt,
  }) = _MealPlanItem;

  const new _();

  @override
  String toString() => 'MealPlanItem($id)';
}
