import 'package:our_money/domain/sync/background_tasks.dart';

/// The [DeviceLock] of this platform: one app instance, so a lock inside
/// the process is enough.
DeviceLock createDeviceLock() => InProcessDeviceLock();
