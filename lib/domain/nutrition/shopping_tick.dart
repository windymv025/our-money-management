import 'package:freezed_annotation/freezed_annotation.dart';

part 'shopping_tick.freezed.dart';

/// The "Đã mua" mark of one food in one shopping range (FR-76, AD-35).
///
/// [rangeKey] is `<first meal code>-<last meal code>`, a meal code being
/// `YYYYMMDD` plus the meal number. The ID is a UUID v5, so two devices that
/// tick the same row write the same document.
@freezed
abstract class ShoppingTick with _$ShoppingTick {
  /// Creates a shopping tick.
  const factory({
    required String id,
    required String rangeKey,
    required String foodId,
    required bool bought,
    required DateTime editedAt,

    /// The user who created the tick; the writer stamps it on create.
    @Default('') String createdBy,

    /// When the tick was deleted (soft delete), or `null`.
    DateTime? deletedAt,
  }) = _ShoppingTick;

  const new _();

  @override
  String toString() => 'ShoppingTick($id)';
}
