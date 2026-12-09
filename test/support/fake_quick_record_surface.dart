import 'dart:async';

import 'package:our_money/domain/widgets/period_totals_widget_data.dart';
import 'package:our_money/domain/widgets/quick_record_widget_data.dart';
import 'package:our_money/services/quick_record_surface.dart';

/// A [QuickRecordSurface] that keeps what the app writes to the widget store
/// and sends the locations a test gives it.
class FakeQuickRecordSurface implements QuickRecordSurface {
  /// Creates a surface; [launchLocation] is what [takeLaunchLocation]
  /// answers once.
  new({this.launchLocation});

  /// What [takeLaunchLocation] answers once.
  String? launchLocation;

  /// The store now: `null` when empty.
  QuickRecordWidgetData? stored;

  /// Every [write], in order.
  final List<QuickRecordWidgetData> writes = [];

  /// The store of the Period totals widget now: `null` when empty.
  PeriodTotalsWidgetData? storedTotals;

  /// Every [writePeriodTotals], in order.
  final List<PeriodTotalsWidgetData> totalsWrites = [];

  /// How many times [clear] was called.
  int clears = 0;

  final StreamController<String> _taps = StreamController.broadcast();

  @override
  bool get isSupported => true;

  @override
  Future<void> write(QuickRecordWidgetData data) async {
    writes.add(data);
    stored = data;
  }

  @override
  Future<void> writePeriodTotals(PeriodTotalsWidgetData data) async {
    totalsWrites.add(data);
    storedTotals = data;
  }

  @override
  Future<void> clear() async {
    clears++;
    stored = null;
    storedTotals = null;
  }

  @override
  Stream<String> get taps => _taps.stream;

  /// Sends [location] as a tap on the widget while the app runs.
  void tap(String location) => _taps.add(location);

  @override
  Future<String?> takeLaunchLocation() async {
    final location = launchLocation;
    launchLocation = null;
    return location;
  }
}
