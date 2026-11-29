import 'dart:async';

import 'package:our_money/services/push_service.dart';

/// A [PushService] for tests: counts [removeDeviceToken] calls, optionally
/// waits for [hold] or throws [error], and adds `removeDeviceToken` to
/// [log].
class FakePushService implements PushService {
  /// Creates the fake, adding its calls to [log] when given.
  new({this.log});

  /// A list shared with other fakes, to check the order of calls.
  final List<String>? log;

  /// How many times [removeDeviceToken] was called.
  int removals = 0;

  /// When set, [removeDeviceToken] waits for it.
  Completer<void>? hold;

  /// When set, [removeDeviceToken] throws it (a broken adapter: the port
  /// never throws).
  Exception? error;

  @override
  Future<void> removeDeviceToken() async {
    removals++;
    log?.add('removeDeviceToken');
    await hold?.future;
    final failure = error;
    if (failure != null) throw failure;
  }
}
