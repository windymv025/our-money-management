import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/quick_record_location.dart';
import 'package:our_money/domain/quick_tile/quick_tile_data.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/presentation/widgets/quick_record_widget_sync.dart';

void main() {
  test('the data survives its JSON', () {
    final data = quickTileData(language: AppLanguage.vi, canRecord: true);
    expect(QuickTileData.fromJsonString(data.toJsonString()), data);
  });

  test('a store that is missing or broken reads as nothing', () {
    expect(QuickTileData.fromJsonString(null), isNull);
    expect(QuickTileData.fromJsonString(''), isNull);
    expect(QuickTileData.fromJsonString('{'), isNull);
    expect(QuickTileData.fromJsonString('[]'), isNull);
    expect(QuickTileData.fromJsonString('{"label":"a"}'), isNull);
  });

  group('quickTileData', () {
    test('has the label and "Chỉ xem" in Vietnamese', () {
      final data = quickTileData(language: AppLanguage.vi, canRecord: false);
      expect(data.label, 'Ghi Chi');
      expect(data.viewOnly, 'Chỉ xem');
      expect(data.canRecord, isFalse);
    });

    test('follows the language', () {
      final data = quickTileData(language: AppLanguage.en, canRecord: true);
      expect(data.label, 'Add expense');
      expect(data.viewOnly, 'View only');
      expect(data.canRecord, isTrue);
    });

    test('sends the expense form with source=tile through the gate', () {
      final data = quickTileData(language: AppLanguage.vi, canRecord: true);
      expect(data.location, '/transaction/new/expense?source=tile');
      expect(allowedQuickRecordLocation(data.location), data.location);
    });

    test('holds only words, a flag and a location', () {
      final json = quickTileData(
        language: AppLanguage.vi,
        canRecord: true,
      ).toJsonString();
      expect(json, isNot(contains('amount')));
      expect(json, isNot(contains('minor')));
      expect(QuickTileData.fromJsonString(json)!.toJsonString(), json);
    });
  });
}
