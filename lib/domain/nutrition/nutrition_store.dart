import 'dart:async';

import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/nutrition/nutrition_repository.dart';
import 'package:our_money/domain/nutrition/nutrition_writer.dart';

/// The one store of a household's nutrition data (AD-35): the state a
/// [NutritionRepository] delivers, with the batches written on this device
/// shown at once until the server takes or refuses them (optimistic).
///
/// A shown batch yields to a stored document that is at least as new, so a
/// confirmed write and a later edit of another device both settle without
/// special cases. Nothing here touches the ledger.
final class NutritionStore {
  /// Creates the store and starts reading the repository.
  new(this._repository) {
    _subscription = _repository.watch().listen((source) {
      _source = source;
      _publish();
    });
  }

  final NutritionRepository _repository;
  late final StreamSubscription<NutritionState> _subscription;
  final StreamController<NutritionState> _controller =
      StreamController<NutritionState>.broadcast();
  final Map<String, NutritionBatch> _unconfirmed = {};
  NutritionState _source = const NutritionState();
  NutritionState _current = const NutritionState();
  bool _disposed = false;

  /// The state now.
  NutritionState get current => _current;

  /// The state now, then every change.
  Stream<NutritionState> watch() => Stream.multi((listener) {
    // Subscribed at once, so no change between the first state and the
    // first event is lost.
    listener.add(_current);
    final subscription = _controller.stream.listen(listener.add);
    listener.onCancel = subscription.cancel;
  });

  /// Shows [batch] at once. Once it is confirmed or refused it is dropped:
  /// the source holds the stored version then.
  void applyBatch(NutritionBatch batch) {
    if (_disposed) return;
    _unconfirmed[batch.writeId] = batch;
    _publish();
    unawaited(
      batch.confirmed.then((_) {
        if (_unconfirmed.remove(batch.writeId) != null) _publish();
      }),
    );
  }

  void _publish() {
    if (_disposed) return;
    var state = _source;
    for (final batch in _unconfirmed.values) {
      for (final change in batch.changes) {
        state = state.withChange(change);
      }
    }
    _current = state;
    _controller.add(state);
  }

  /// Stops the listeners; the store is not used afterwards.
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await _subscription.cancel();
    await _repository.close();
    await _controller.close();
  }
}

/// A [NutritionWriter] that shows every batch it writes in a
/// [NutritionStore] at once.
final class OptimisticNutritionWriter implements NutritionWriter {
  /// Creates the writer.
  const new(this._inner, this._store);

  final NutritionWriter _inner;
  final NutritionStore _store;

  @override
  Future<Result<List<NutritionBatch>, Failure>> write(
    List<NutritionChange> changes,
  ) async {
    final result = await _inner.write(changes);
    if (result case Ok(:final value)) {
      value.forEach(_store.applyBatch);
    }
    return result;
  }
}
