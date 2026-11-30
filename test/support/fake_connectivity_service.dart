import 'dart:async';

import 'package:our_money/services/connectivity_service.dart';

/// A [ConnectivityService] for tests: [online] can be set at any time, and
/// every change goes to the listeners of [watchOnline]; counts [isOnline]
/// calls.
class FakeConnectivityService implements ConnectivityService {
  /// Creates the fake, online.
  new();

  /// Creates the fake, offline.
  new offline() {
    _online = false;
  }

  final StreamController<bool> _changes = StreamController<bool>.broadcast();
  bool _online = true;

  /// How many times [isOnline] was called.
  int checks = 0;

  /// Whether the device is online.
  bool get online => _online;

  /// Sets whether the device is online and tells the listeners, even when
  /// it did not change.
  set online(bool value) {
    _online = value;
    _changes.add(value);
  }

  @override
  Stream<bool> watchOnline() async* {
    yield _online;
    yield* _changes.stream;
  }

  @override
  Future<bool> isOnline() async {
    checks++;
    return _online;
  }
}
