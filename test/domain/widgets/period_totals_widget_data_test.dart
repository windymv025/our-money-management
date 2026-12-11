import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/widgets/period_totals_widget_data.dart';
import 'package:our_money/domain/widgets/quick_record_widget_data.dart';

const _palette = QuickRecordWidgetPalette(
  primary: 0xFF112233,
  onPrimary: 0xFFFFFFFF,
  outline: 0xFF445566,
  surface: 0xFFF0F0F0,
  onSurface: 0xFF101010,
);

PeriodTotalsWidgetData _data({bool figures = true}) => PeriodTotalsWidgetData(
  appName: 'OurMoney',
  note: 'Mở khoá để xem',
  period: 'Kỳ này · 01/11/2026 – 30/11/2026',
  incomeLabel: 'Thu',
  expenseLabel: 'Chi',
  remainingLabel: 'Còn lại',
  description: 'Thu kỳ này 5 đồng',
  light: _palette,
  dark: _palette,
  figures: figures
      ? const PeriodTotalsFigures(
          income: '5.000 ₫',
          expense: '1.200 ₫',
          remaining: '3.800 ₫',
        )
      : null,
);

void main() {
  group('PeriodTotalsWidgetData', () {
    test('survives a round trip through JSON', () {
      final data = _data();
      expect(PeriodTotalsWidgetData.fromJsonString(data.toJsonString()), data);
    });

    test('carries the opacity of the background, opaque by default', () {
      expect(_data().opacityPercent, 100);
      final json = _data().toJsonString();
      expect(json, contains('"opacity":100'));
      expect(
        PeriodTotalsWidgetData.fromJsonString(
          json.replaceFirst('"opacity":100', '"opacity":90'),
        )?.opacityPercent,
        90,
      );
      expect(
        PeriodTotalsWidgetData.fromJsonString(
          json.replaceFirst('"opacity":100', '"opacity":55'),
        )?.opacityPercent,
        100,
      );
      expect(
        PeriodTotalsWidgetData.fromJsonString(
          json.replaceFirst(',"opacity":100', ''),
        )?.opacityPercent,
        100,
      );
    });

    test('without figures stays without figures', () {
      final read = PeriodTotalsWidgetData.fromJsonString(
        _data(figures: false).toJsonString(),
      );
      expect(read, isNotNull);
      expect(read!.figures, isNull);
      expect(read.note, 'Mở khoá để xem');
    });

    for (final source in [null, '', 'not json', '[]', '{"app_name": 1}']) {
      test('reads $source as no data', () {
        expect(PeriodTotalsWidgetData.fromJsonString(source), isNull);
      });
    }

    test('a broken figures object is read as no figures', () {
      final json = _data().toJsonString().replaceFirst('"income"', '"other"');
      expect(PeriodTotalsWidgetData.fromJsonString(json)?.figures, isNull);
    });
  });
}
