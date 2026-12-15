import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/nutrition/nutrition_writer.dart';
import 'package:our_money/domain/nutrition/shopping_tick.dart';

/// The use cases of the shopping ticks, "Đã mua" (FR-76, AD-35). Every write
/// goes through [NutritionWriter]; nothing needs the network.
final class NutritionTickUseCases {
  /// Creates the use cases of household [householdId] over [writer].
  const new({required this.writer, required this.householdId});

  /// The gate every write goes through.
  final NutritionWriter writer;

  /// The open household.
  final String householdId;

  /// The ID of the tick of [foodId] in the range [rangeKey].
  String tickId(String rangeKey, String foodId) =>
      nutritionTickId(householdId, rangeKey, foodId);

  /// Flips "Đã mua" of [foodId] in the range [rangeKey]. [stored] is the tick
  /// as stored, or `null` when nobody ticked that row yet (it is created
  /// bought).
  Future<Result<ShoppingTick, Failure>> toggle({
    required String rangeKey,
    required String foodId,
    ShoppingTick? stored,
  }) async {
    final change = stored == null
        ? TickChange.create(
            ShoppingTick(
              id: tickId(rangeKey, foodId),
              rangeKey: rangeKey,
              foodId: foodId,
              bought: true,
              editedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
            ),
          )
        : TickChange.update(stored.copyWith(bought: !stored.bought));
    final written = await writer.write([change]);
    return switch (written) {
      Ok(:final value) => switch (value
          .expand((batch) => batch.changes)
          .whereType<TickChange>()
          .firstOrNull) {
        final TickChange written => Ok(written.tick),
        null => const Err(NotFoundFailure()),
      },
      Err(:final error) => Err(error),
    };
  }

  /// Sets every bought tick of [ticks] to not bought, in one write. The
  /// documents stay. Nothing is written when none is bought.
  Future<Result<int, Failure>> clearAll(Iterable<ShoppingTick> ticks) async {
    final bought = [
      for (final tick in ticks)
        if (tick.bought && tick.deletedAt == null) tick,
    ];
    if (bought.isEmpty) return const Ok(0);
    final written = await writer.write([
      for (final tick in bought)
        TickChange.update(tick.copyWith(bought: false)),
    ]);
    return switch (written) {
      Ok() => Ok(bought.length),
      Err(:final error) => Err(error),
    };
  }
}
