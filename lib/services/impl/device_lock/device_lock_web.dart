import 'dart:js_interop';

import 'package:our_money/domain/sync/background_tasks.dart';

/// The [DeviceLock] of this platform: [WebLocksDeviceLock], shared by every
/// tab of the app, or [InProcessDeviceLock] when the browser has no Web
/// Locks (an old browser, or a page that is not a secure context).
DeviceLock createDeviceLock() {
  final locks = _lockManager;
  return locks == null ? InProcessDeviceLock() : WebLocksDeviceLock._(locks);
}

/// The browser's `navigator.locks`, or `null` when it has none.
@JS('navigator.locks')
external _LockManager? get _lockManager;

extension type _LockManager._(JSObject _) implements JSObject {
  external JSPromise<JSAny?> request(
    String name,
    _LockOptions options,
    JSFunction callback,
  );
}

extension type _LockOptions._(JSObject _) implements JSObject {
  external factory({bool ifAvailable});
}

/// [DeviceLock] on the Web Locks API: `navigator.locks.request(name,
/// {ifAvailable: true}, callback)`. The browser calls the callback with
/// `null` when another tab holds the lock; otherwise it holds the lock
/// until the promise the callback returns settles, that is until the
/// action finished.
final class WebLocksDeviceLock implements DeviceLock {
  const new _(this._locks);

  final _LockManager _locks;

  @override
  Future<bool> tryRun(String name, Future<void> Function() action) async {
    var acquired = false;
    Object? failure;
    StackTrace? failureStack;
    JSPromise<JSAny?>? callback(JSAny? lock) {
      if (lock == null) return null;
      acquired = true;
      Future<void> guarded() async {
        try {
          await action();
        } on Object catch (error, stack) {
          failure = error;
          failureStack = stack;
        }
      }

      return guarded().toJS;
    }

    await _locks
        .request(name, _LockOptions(ifAvailable: true), callback.toJS)
        .toDart;
    final error = failure;
    if (error != null) Error.throwWithStackTrace(error, failureStack!);
    return acquired;
  }
}
