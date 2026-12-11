import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/quick_record_location.dart';
import 'package:our_money/domain/quick_notification/quick_notification_data.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/presentation/quick_notification/quick_notification_controller.dart';

void main() {
  test('the data survives its JSON', () {
    final data = quickNotificationDataFor(AppLanguage.vi);
    expect(QuickNotificationData.fromJsonString(data.toJsonString()), data);
  });

  test('a store that is missing or broken reads as nothing', () {
    expect(QuickNotificationData.fromJsonString(null), isNull);
    expect(QuickNotificationData.fromJsonString(''), isNull);
    expect(QuickNotificationData.fromJsonString('{'), isNull);
    expect(QuickNotificationData.fromJsonString('[]'), isNull);
    expect(QuickNotificationData.fromJsonString('{"title":"a"}'), isNull);
  });

  group('quickNotificationDataFor', () {
    test('has the app name, the line and three buttons in Vietnamese', () {
      final data = quickNotificationDataFor(AppLanguage.vi);
      expect(data.title, 'OurMoney');
      expect(data.body, 'Chạm để ghi một khoản');
      expect(data.expense.text, 'Chi');
      expect(data.income.text, 'Thu');
      expect(data.transfer.text, 'Chuyển khoản');
    });

    test('follows the language', () {
      final data = quickNotificationDataFor(AppLanguage.en);
      expect(data.body, 'Tap to record a transaction');
      expect(data.expense.text, 'Expense');
    });

    test('sends the buttons through the gate with source=notification', () {
      final data = quickNotificationDataFor(AppLanguage.vi);
      expect(
        data.expense.location,
        '/transaction/new/expense?source=notification',
      );
      expect(
        data.income.location,
        '/transaction/new/income?source=notification',
      );
      expect(
        data.transfer.location,
        '/transaction/new/transfer?source=notification',
      );
      for (final button in [data.expense, data.income, data.transfer]) {
        expect(allowedQuickRecordLocation(button.location), button.location);
      }
    });

    test('holds the three buttons and the words only, no ledger data', () {
      final json = quickNotificationDataFor(AppLanguage.vi).toJsonString();
      expect(jsonDecode(json), {
        'title': 'OurMoney',
        'body': 'Chạm để ghi một khoản',
        'expense': {
          'text': 'Chi',
          'description': 'Ghi Chi',
          'location': '/transaction/new/expense?source=notification',
        },
        'income': {
          'text': 'Thu',
          'description': 'Ghi Thu',
          'location': '/transaction/new/income?source=notification',
        },
        'transfer': {
          'text': 'Chuyển khoản',
          'description': 'Ghi Chuyển khoản',
          'location': '/transaction/new/transfer?source=notification',
        },
      });
    });
  });
}
