import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/quick_tile/quick_tile_data.dart';
import 'package:our_money/domain/widgets/period_totals_widget_data.dart';
import 'package:our_money/domain/widgets/quick_record_widget_data.dart';
import 'package:our_money/services/impl/widgets/method_channel_quick_record_surface.dart';
import 'package:our_money/services/quick_record_surface.dart';

const _channel = MethodChannel('test/quick_record');

const _palette = QuickRecordWidgetPalette(
  primary: 1,
  onPrimary: 2,
  outline: 3,
  surface: 4,
  onSurface: 5,
);

const _data = QuickRecordWidgetData(
  appName: 'OurMoney',
  viewOnly: 'Chỉ xem',
  canRecord: false,
  light: _palette,
  dark: _palette,
);

const _tile = QuickTileData(
  label: 'Ghi Chi',
  viewOnly: 'Chỉ xem',
  canRecord: true,
  location: '/transaction/new/expense?source=tile',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final calls = <MethodCall>[];
  String? launch;
  var fail = false;
  String? addAnswer;

  setUp(() {
    calls.clear();
    launch = null;
    fail = false;
    addAnswer = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
          calls.add(call);
          if (fail) throw PlatformException(code: 'boom');
          if (call.method == 'requestAddTile') return addAnswer;
          return call.method == 'takeLaunchLocation' ? launch : null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  test('write sends the JSON of the data', () async {
    final surface = MethodChannelQuickRecordSurface(channel: _channel);
    await surface.write(_data);
    expect(calls.single.method, 'write');
    expect(calls.single.arguments, _data.toJsonString());
  });

  test('writePeriodTotals hands the JSON to the native side', () async {
    final surface = MethodChannelQuickRecordSurface(channel: _channel);
    const totals = PeriodTotalsWidgetData(
      appName: 'OurMoney',
      note: 'Mở khoá để xem',
      period: 'Kỳ này',
      incomeLabel: 'Thu',
      expenseLabel: 'Chi',
      remainingLabel: 'Còn lại',
      description: 'Mở khoá để xem',
      light: _palette,
      dark: _palette,
    );
    await surface.writePeriodTotals(totals);
    expect(calls.single.method, 'writePeriodTotals');
    expect(calls.single.arguments, totals.toJsonString());
  });

  test('clear asks the native side to empty the store', () async {
    final surface = MethodChannelQuickRecordSurface(channel: _channel);
    await surface.clear();
    expect(calls.single.method, 'clear');
  });

  test('takeLaunchLocation gives the location, none when empty', () async {
    final surface = MethodChannelQuickRecordSurface(channel: _channel);
    launch = '/transaction/new/expense?source=widget';
    expect(
      await surface.takeLaunchLocation(),
      '/transaction/new/expense?source=widget',
    );
    launch = null;
    expect(await surface.takeLaunchLocation(), isNull);
    launch = '';
    expect(await surface.takeLaunchLocation(), isNull);
  });

  test('a native tap while the app runs reaches taps', () async {
    final surface = MethodChannelQuickRecordSurface(channel: _channel);
    final received = <String>[];
    final subscription = surface.taps.listen(received.add);
    for (final call in [
      const MethodCall('onLocation', '/transaction/new/income?source=widget'),
      const MethodCall('onLocation', ''),
      const MethodCall('other', '/x'),
    ]) {
      await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(
            _channel.name,
            _channel.codec.encodeMethodCall(call),
            (_) {},
          );
    }
    await Future<void>.delayed(Duration.zero);
    expect(received, ['/transaction/new/income?source=widget']);
    await subscription.cancel();
  });

  test('writeTile sends the JSON of the tile', () async {
    final surface = MethodChannelQuickRecordSurface(channel: _channel);
    await surface.writeTile(_tile);
    expect(calls.single.method, 'writeTile');
    expect(calls.single.arguments, _tile.toJsonString());
  });

  test('requestAddTile maps the answer of the native side', () async {
    final surface = MethodChannelQuickRecordSurface(channel: _channel);
    for (final (answer, outcome) in [
      ('added', QuickTileAddOutcome.added),
      ('already_added', QuickTileAddOutcome.alreadyAdded),
      ('declined', QuickTileAddOutcome.declined),
      ('manual', QuickTileAddOutcome.needsManual),
      ('failed', QuickTileAddOutcome.failed),
      (null, QuickTileAddOutcome.failed),
    ]) {
      addAnswer = answer;
      expect(await surface.requestAddTile(), outcome, reason: '$answer');
    }
  });

  test('a failing native side does nothing and never throws', () async {
    final surface = MethodChannelQuickRecordSurface(channel: _channel);
    fail = true;
    await surface.write(_data);
    await surface.clear();
    await surface.writeTile(_tile);
    expect(await surface.requestAddTile(), QuickTileAddOutcome.failed);
    await surface.writePeriodTotals(
      const PeriodTotalsWidgetData(
        appName: 'OurMoney',
        note: '',
        period: '',
        incomeLabel: '',
        expenseLabel: '',
        remainingLabel: '',
        description: '',
        light: _palette,
        dark: _palette,
      ),
    );
    expect(await surface.takeLaunchLocation(), isNull);
  });
}
