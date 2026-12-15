// A meal plan an external AI proposed (Story 23.3, FR-79, AD-36): stored by
// the `mcp` function under the member's private zone, previewed in S68 and
// applied or dismissed by the member. The AI never writes the meal plan.

import 'package:meta/meta.dart';
import 'package:our_money/domain/nutrition/meal_plan_item.dart';
import 'package:our_money/domain/period/calendar_day.dart';

/// The `action` stored for a meal plan proposal.
const String mealPlanActionWire = 'meal_plan';

/// How a proposal meets the meals already planned.
enum MealPlanMode {
  /// Thêm vào thực đơn.
  add('add'),

  /// Thay các món chưa đánh dấu.
  replace('replace');

  new(this.wireName);

  /// The value stored in the payload `mode`.
  final String wireName;

  /// The mode stored as [value], or `null`.
  static MealPlanMode? fromWire(Object? value) {
    for (final mode in values) {
      if (mode.wireName == value) return mode;
    }
    return null;
  }
}

/// One food the AI proposes for one meal of one day.
@immutable
final class ProposedMealItem {
  /// Creates an item.
  const new({
    required this.day,
    required this.meal,
    required this.foodId,
    required this.quantity,
    this.cooking,
    this.note,
  });

  /// The day.
  final CalendarDay day;

  /// The meal.
  final MealType meal;

  /// The food.
  final String foodId;

  /// The quantity in the unit of the food.
  final double quantity;

  /// How it is cooked, or `null`.
  final String? cooking;

  /// A note, or `null`.
  final String? note;

  @override
  bool operator ==(Object other) =>
      other is ProposedMealItem &&
      other.day == day &&
      other.meal == meal &&
      other.foodId == foodId &&
      other.quantity == quantity &&
      other.cooking == cooking &&
      other.note == note;

  @override
  int get hashCode => Object.hash(day, meal, foodId, quantity, cooking, note);

  // Meal data: never printed.
  @override
  String toString() => 'ProposedMealItem()';
}

/// One pending meal plan proposal of the signed-in member.
@immutable
final class MealPlanProposal {
  /// Creates a proposal.
  const new({
    required this.id,
    required this.profileId,
    required this.mode,
    required this.items,
    required this.clientName,
    required this.createdAt,
    required this.expiresAt,
    this.note,
  });

  /// The proposal ID (a UUID v7), also the `proposal_id` of the items it
  /// creates.
  final String id;

  /// The profile the plan is for.
  final String profileId;

  /// How it meets the meals already planned.
  final MealPlanMode mode;

  /// The proposed items, in the order the AI sent them.
  final List<ProposedMealItem> items;

  /// The note of the AI, or `null`.
  final String? note;

  /// The name of the AI app (user data: never logged).
  final String clientName;

  /// When it was proposed.
  final DateTime createdAt;

  /// When it expires.
  final DateTime expiresAt;

  /// The different days of the items, in order.
  List<CalendarDay> get days =>
      ({for (final item in items) item.day}.toList()..sort());

  /// Whether it has expired at [now].
  bool isExpiredAt(DateTime now) => !expiresAt.isAfter(now);

  // Meal data: never printed.
  @override
  String toString() => 'MealPlanProposal($id)';
}
