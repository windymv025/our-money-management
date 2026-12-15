import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:our_money/domain/period/calendar_day.dart';

part 'weight_entry.freezed.dart';

/// One weighing of a profile (nhật ký cân, FR-77, AD-35).
///
/// [toString] shows the ID only: the weight and note are health data
/// (AD-15).
@freezed
abstract class WeightEntry with _$WeightEntry {
  /// Creates a weight entry.
  const factory({
    required String id,
    required String profileId,
    required CalendarDay occurredOn,
    required double weightKg,
    required DateTime editedAt,
    String? note,
    String? importBatchId,

    /// The user who created the entry; the writer stamps it on create.
    @Default('') String createdBy,

    /// When the entry was deleted (soft delete), or `null`.
    DateTime? deletedAt,
  }) = _WeightEntry;

  const new _();

  @override
  String toString() => 'WeightEntry($id)';
}
