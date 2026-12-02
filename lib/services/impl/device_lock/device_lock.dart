/// `createDeviceLock()` makes the `DeviceLock` of this platform (AD-21):
/// Web Locks shared by every tab on web (`InProcessDeviceLock` when the
/// browser has none), `InProcessDeviceLock` elsewhere.
library;

export 'device_lock_stub.dart'
    if (dart.library.js_interop) 'device_lock_web.dart';
