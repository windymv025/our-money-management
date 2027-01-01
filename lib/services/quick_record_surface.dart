import 'package:our_money/domain/quick_tile/quick_tile_data.dart';
import 'package:our_money/domain/widgets/period_totals_widget_data.dart';
import 'package:our_money/domain/widgets/quick_record_widget_data.dart';

/// What came of asking the system to add the Quick Settings tile.
enum QuickTileAddOutcome {
  /// The user added the tile.
  added,

  /// The tile was there already.
  alreadyAdded,

  /// The user said no.
  declined,

  /// The system could not ask (an error): nothing more is shown.
  failed,

  /// The system has no such dialog (Android below 13): the app explains how
  /// to add the tile by hand.
  needsManual,
}

/// The surfaces outside the app that start a quick record (Story 12.4, the
/// Android widget): the store they read, and the locations they send. Also
/// the store of the Android Period totals widget (Story 12.5), which opens
/// The book through the same locations.
///
/// Every method never throws; one that cannot do its work does nothing.
abstract interface class QuickRecordSurface {
  /// Whether this platform has such a surface.
  bool get isSupported;

  /// Replaces the store the widget reads with [data].
  Future<void> write(QuickRecordWidgetData data);

  /// Replaces the store the Period totals widget reads with [data].
  Future<void> writePeriodTotals(PeriodTotalsWidgetData data);

  /// Replaces the store the Quick Settings tile reads with [data] (Story
  /// 12.7).
  Future<void> writeTile(QuickTileData data);

  /// Asks the system to add the Quick Settings tile (Android 13 and higher
  /// shows a dialog); [QuickTileAddOutcome.needsManual] when it cannot.
  Future<QuickTileAddOutcome> requestAddTile();

  /// Empties every store: the widgets and the tile show the app name only.
  Future<void> clear();

  /// The locations the surface sent while the app runs.
  Stream<String> get taps;

  /// The location that started the app, once; `null` when none did or it was
  /// taken already.
  Future<String?> takeLaunchLocation();
}

/// [QuickRecordSurface] of a platform that has none (web, iOS, tests until
/// they override it).
class NoQuickRecordSurface implements QuickRecordSurface {
  /// Creates the surface.
  const new();

  @override
  bool get isSupported => false;

  @override
  Future<void> write(QuickRecordWidgetData data) async {}

  @override
  Future<void> writePeriodTotals(PeriodTotalsWidgetData data) async {}

  @override
  Future<void> writeTile(QuickTileData data) async {}

  @override
  Future<QuickTileAddOutcome> requestAddTile() async =>
      QuickTileAddOutcome.needsManual;

  @override
  Future<void> clear() async {}

  @override
  Stream<String> get taps => const Stream.empty();

  @override
  Future<String?> takeLaunchLocation() async => null;
}
