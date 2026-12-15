import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/nutrition/nutrition_writer.dart';
import 'package:our_money/domain/nutrition/weight_entry.dart';
import 'package:our_money/domain/nutrition/weight_rules.dart';
import 'package:our_money/domain/period/calendar_day.dart';

/// The use cases of the weight log (FR-77, AD-35). Every write goes through
/// [NutritionWriter]; nothing needs the network.
final class NutritionWeightUseCases {
  /// Creates the use cases over [writer].
  const new({required this.writer, this.newEntryId = newId});

  /// The gate every write goes through.
  final NutritionWriter writer;

  /// Makes the ID of a new entry (a UUID v7).
  final String Function() newEntryId;

  /// Records a weigh-in of [profileId] on [day]: [weightKg] rounded to one
  /// decimal, and the trimmed [note]. [InvalidDataFailure] when the weight is
  /// outside 20 to 300 kg or the note is over 200 characters.
  Future<Result<WeightEntry, Failure>> add({
    required String profileId,
    required CalendarDay day,
    required double weightKg,
    String? note,
  }) async {
    final cleaned = _clean(note);
    final rounded = roundWeightKg(weightKg);
    if (!_valid(rounded, cleaned)) return const Err(InvalidDataFailure());
    final entry = WeightEntry(
      id: newEntryId(),
      profileId: profileId,
      occurredOn: day,
      weightKg: rounded,
      note: cleaned,
      // The writer stamps the time.
      editedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    );
    return await _write(WeightChange.create(entry), entry);
  }

  /// Saves the day, weight and note over [stored]; the rest stays.
  Future<Result<WeightEntry, Failure>> edit(
    WeightEntry stored, {
    required CalendarDay day,
    required double weightKg,
    String? note,
  }) async {
    if (stored.deletedAt != null) return const Err(NotFoundFailure());
    final cleaned = _clean(note);
    final rounded = roundWeightKg(weightKg);
    if (!_valid(rounded, cleaned)) return const Err(InvalidDataFailure());
    final next = stored.copyWith(
      occurredOn: day,
      weightKg: rounded,
      note: cleaned,
    );
    return await _write(WeightChange.update(next), next);
  }

  /// Soft-deletes [stored]; it can be restored for 30 days.
  Future<Result<WeightEntry, Failure>> delete(WeightEntry stored) {
    if (stored.deletedAt != null) {
      return Future.value(const Err(NotFoundFailure()));
    }
    return _write(WeightChange.delete(stored), stored);
  }

  /// Undoes [delete] of [deleted] (the entry as it was stored).
  Future<Result<WeightEntry, Failure>> restore(WeightEntry deleted) {
    if (deleted.deletedAt == null) {
      return Future.value(const Err(InvalidDataFailure()));
    }
    return _write(WeightChange.restore(deleted), deleted);
  }

  String? _clean(String? note) {
    final trimmed = note?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }

  bool _valid(double kg, String? note) =>
      weightKgValid(kg) && (note?.length ?? 0) <= weightNoteMaxLength;

  Future<Result<WeightEntry, Failure>> _write(
    WeightChange change,
    WeightEntry entry,
  ) async {
    final written = await writer.write([change]);
    return switch (written) {
      Err(:final error) => Err(error),
      Ok(:final value) => Ok(_stamped(value) ?? entry),
    };
  }

  WeightEntry? _stamped(List<NutritionBatch> batches) {
    for (final batch in batches) {
      for (final change in batch.changes) {
        if (change is WeightChange) return change.entry;
      }
    }
    return null;
  }
}
