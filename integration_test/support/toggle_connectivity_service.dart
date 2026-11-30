import 'dart:async';

import 'package:our_money/services/connectivity_service.dart';

/// A [ConnectivityService] the automation test switches by hand ([online]),
/// so the app can be offline without turning off the device's network. The
/// test also calls `FirebaseFirestore.instance.disableNetwork()`, so the
/// reads come from the cache alone, as on a device without a network.
class ToggleConnectivityService implements ConnectivityService {
  final StreamController<bool> _changes = StreamController<bool>.broadcast();
  bool _online = true;

  /// Whether the app is told it is online.
  bool get online => _online;

  /// Tells the app it is online or not; a value that did not change is not
  /// sent again.
  set online(bool value) {
    if (value == _online) return;
    _online = value;
    _changes.add(value);
  }

  @override
  Stream<bool> watchOnline() async* {
    yield _online;
    yield* _changes.stream;
  }

  @override
  Future<bool> isOnline() async => _online;

  /// Closes the change stream.
  Future<void> close() => _changes.close();
}
