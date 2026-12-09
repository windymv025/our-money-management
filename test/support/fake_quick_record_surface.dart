import 'dart:async';

import 'package:our_money/domain/quick_tile/quick_tile_data.dart';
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

  /// The store of the Quick Settings tile now: `null` when empty.
  QuickTileData? storedTile;

  /// Every [writeTile], in order.
  final List<QuickTileData> tileWrites = [];

  /// What [requestAddTile] answers.
  QuickTileAddOutcome addTileOutcome = QuickTileAddOutcome.added;

  /// How many times [requestAddTile] was called.
  int addTileRequests = 0;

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
  Future<void> writeTile(QuickTileData data) async {
    tileWrites.add(data);
    storedTile = data;
  }

  @override
  Future<QuickTileAddOutcome> requestAddTile() async {
    addTileRequests++;
    return addTileOutcome;
  }

  @override
  Future<void> clear() async {
    clears++;
    storedTile = null;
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
