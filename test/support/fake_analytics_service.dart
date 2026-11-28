import 'package:our_money/services/analytics_service.dart';

/// An [AnalyticsService] that keeps the collection switch in
/// [isCollectionEnabled] and every change in [changes].
class FakeAnalyticsService implements AnalyticsService {
  /// Every value passed to [setCollectionEnabled], in order.
  final List<bool> changes = [];

  /// Whether collection is on now; off at start.
  bool get isCollectionEnabled => changes.isNotEmpty && changes.last;

  @override
  Future<void> setCollectionEnabled({required bool enabled}) async {
    changes.add(enabled);
  }
}
