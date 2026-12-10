import 'package:our_money/domain/quick_notification/quick_notification_data.dart';
import 'package:our_money/services/quick_notification.dart';

/// A [QuickNotification] that keeps what the app shows and answers the
/// system as the test says.
class FakeQuickNotification implements QuickNotification {
  /// Creates a notification; [enabled] is the switch kept on the device and
  /// [allowed] what the system says now.
  new({this.supported = true, this.enabled = false, this.allowed = true});

  /// Whether [isSupported] is true.
  final bool supported;

  /// The on flag kept on the device.
  bool enabled;

  /// Whether the system lets the notification show.
  bool allowed;

  /// The notification shown now: `null` when none.
  QuickNotificationData? shown;

  /// Every [show], in order.
  final List<QuickNotificationData> shows = [];

  /// How many times [cancel] was called.
  int cancels = 0;

  /// How many times [openSystemSettings] was called.
  int settingsOpened = 0;

  @override
  bool get isSupported => supported;

  @override
  Future<bool> isEnabled() async => enabled;

  @override
  Future<bool> isAllowedBySystem() async => allowed;

  @override
  Future<void> show(QuickNotificationData data) async {
    enabled = true;
    shown = data;
    shows.add(data);
  }

  @override
  Future<void> cancel() async {
    cancels++;
    enabled = false;
    shown = null;
  }

  @override
  Future<void> openSystemSettings() async {
    settingsOpened++;
  }
}
