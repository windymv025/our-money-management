import 'dart:async';

import 'package:flutter/services.dart';
import 'package:our_money/domain/widgets/period_totals_widget_data.dart';
import 'package:our_money/domain/widgets/quick_record_widget_data.dart';
import 'package:our_money/services/quick_record_surface.dart';

/// The channel `MainActivity` listens on.
const MethodChannel quickRecordChannel = MethodChannel(
  'com.ourmoney.app/quick_record',
);

/// [QuickRecordSurface] on Android: `MainActivity` keeps the store the
/// widget reads (`SharedPreferences` `quick_record_widget`), redraws the
/// widget, and hands over the location a tap sent.
class MethodChannelQuickRecordSurface implements QuickRecordSurface {
  /// Creates the surface over the channel to `MainActivity`.
  new({this._channel = quickRecordChannel}) {
    _channel.setMethodCallHandler((call) async {
      final arguments = call.arguments;
      if (call.method == 'onLocation' &&
          arguments is String &&
          arguments.isNotEmpty &&
          !_taps.isClosed) {
        _taps.add(arguments);
      }
    });
  }

  final MethodChannel _channel;
  final StreamController<String> _taps = StreamController.broadcast();

  @override
  bool get isSupported => true;

  @override
  Future<void> write(QuickRecordWidgetData data) async {
    try {
      await _channel.invokeMethod<void>('write', data.toJsonString());
    } on Object {
      // No native side: no widget to update.
    }
  }

  @override
  Future<void> writePeriodTotals(PeriodTotalsWidgetData data) async {
    try {
      await _channel.invokeMethod<void>(
        'writePeriodTotals',
        data.toJsonString(),
      );
    } on Object {
      // No native side: no widget to update.
    }
  }

  @override
  Future<void> clear() async {
    try {
      await _channel.invokeMethod<void>('clear');
    } on Object {
      // No native side: nothing to clear.
    }
  }

  @override
  Stream<String> get taps => _taps.stream;

  @override
  Future<String?> takeLaunchLocation() async {
    try {
      final location = await _channel.invokeMethod<String>(
        'takeLaunchLocation',
      );
      return location == null || location.isEmpty ? null : location;
    } on Object {
      return null;
    }
  }
}
