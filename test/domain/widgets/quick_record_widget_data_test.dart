import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/widgets/quick_record_widget_data.dart';

import '../../support/ledger_fixtures.dart';

const _palette = QuickRecordWidgetPalette(
  primary: 0xFF112233,
  onPrimary: 0xFFFFFFFF,
  outline: 0xFF445566,
  surface: 0xFFF0F0F0,
  onSurface: 0xFF101010,
);

const _dark = QuickRecordWidgetPalette(
  primary: 0xFFAABBCC,
  onPrimary: 0xFF000000,
  outline: 0xFF778899,
  surface: 0xFF181818,
  onSurface: 0xFFEEEEEE,
);

QuickRecordWidgetData _data({bool canRecord = true}) => QuickRecordWidgetData(
  appName: 'OurMoney',
  viewOnly: 'Chỉ xem',
  canRecord: canRecord,
  light: _palette,
  dark: _dark,
  expense: const QuickRecordWidgetButton(
    text: 'Chi',
    description: 'Ghi Chi',
    location: '/transaction/new/expense?source=widget',
  ),
  templates: const [
    QuickRecordWidgetButton(
      text: 'Cà phê',
      description: 'Ghi theo Mẫu Cà phê',
      location: '/transaction/new/expense?template=t1&source=widget',
    ),
  ],
);

void main() {
  group('quickRecordWidgetTemplates', () {
    test('keeps the first four, in the order given', () {
      final all = [for (var i = 0; i < 6; i++) template('t$i', sortOrder: i)];
      final shown = quickRecordWidgetTemplates(all);
      expect(shown.map((t) => t.id), ['t0', 't1', 't2', 't3']);
    });

    test('keeps fewer than four as they are', () {
      expect(quickRecordWidgetTemplates([template('a')]), hasLength(1));
      expect(quickRecordWidgetTemplates(const []), isEmpty);
    });
  });

  group('QuickRecordWidgetData JSON', () {
    test('reads back what it wrote', () {
      final data = _data();
      expect(QuickRecordWidgetData.fromJsonString(data.toJsonString()), data);
    });

    test('carries the opacity of the background, opaque by default', () {
      expect(_data().opacityPercent, 100);
      final json = _data().toJsonString();
      expect(json, contains('"opacity":100'));
      final clear = QuickRecordWidgetData.fromJsonString(
        json.replaceFirst('"opacity":100', '"opacity":80'),
      );
      expect(clear?.opacityPercent, 80);
      for (final bad in ['70', '85', '"x"', 'null']) {
        final read = QuickRecordWidgetData.fromJsonString(
          json.replaceFirst('"opacity":100', '"opacity":$bad'),
        );
        expect(read?.opacityPercent, 100, reason: bad);
      }
    });

    test('a store without an opacity is read as opaque', () {
      final without = _data().toJsonString().replaceFirst(',"opacity":100', '');
      expect(without, isNot(contains('opacity')));
      expect(
        QuickRecordWidgetData.fromJsonString(without)?.opacityPercent,
        100,
      );
    });

    test('a view-only store carries no button', () {
      final data = _data(canRecord: false);
      final read = QuickRecordWidgetData.fromJsonString(data.toJsonString());
      expect(read?.canRecord, isFalse);
      expect(read?.viewOnly, 'Chỉ xem');
    });

    test('carries no amount', () {
      expect(_data().toJsonString(), isNot(contains('amount')));
    });

    test('an empty, missing or broken store reads as none', () {
      for (final source in <String?>[
        null,
        '',
        '{',
        '[]',
        '{"app_name": "x"}',
        '{"app_name":"x","view_only":"y","can_record":"yes"}',
      ]) {
        expect(
          QuickRecordWidgetData.fromJsonString(source),
          isNull,
          reason: '$source',
        );
      }
    });

    test('a palette with a missing colour reads as none', () {
      final broken = _data().toJsonString().replaceFirst('"on_surface"', '"x"');
      expect(QuickRecordWidgetData.fromJsonString(broken), isNull);
    });

    test('reads at most four templates', () {
      final many = QuickRecordWidgetData(
        appName: 'a',
        viewOnly: 'b',
        canRecord: true,
        light: _palette,
        dark: _dark,
        templates: [
          for (var i = 0; i < 6; i++)
            QuickRecordWidgetButton(
              text: 't$i',
              description: 'd$i',
              location: '/transaction/new/expense',
            ),
        ],
      );
      final read = QuickRecordWidgetData.fromJsonString(many.toJsonString());
      expect(read?.templates, hasLength(4));
    });
  });
}
