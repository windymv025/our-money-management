import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/quick_record_location.dart';

void main() {
  group('allowedQuickRecordLocation', () {
    test('lets the three kinds of the record form through', () {
      for (final kind in ['expense', 'income', 'transfer']) {
        expect(
          allowedQuickRecordLocation('/transaction/new/$kind'),
          '/transaction/new/$kind',
        );
      }
    });

    test('keeps the template and the source', () {
      expect(
        allowedQuickRecordLocation(reminderRecordLocation),
        '/transaction/new/expense?source=reminder',
      );
      const template = '0190a0b0-0000-7000-8000-000000000001';
      expect(
        allowedQuickRecordLocation(
          '/transaction/new/income?template=$template&source=tile',
        ),
        '/transaction/new/income?template=$template&source=tile',
      );
    });

    test('anything else goes Home', () {
      for (final location in <String?>[
        null,
        '',
        '/',
        '/home',
        '/settings',
        '/household/settings',
        '//x',
        '//evil.example/transaction/new/expense',
        r'/\evil.example',
        'https://evil.example/transaction/new/expense',
        'transaction/new/expense',
        '/transaction/new',
        '/transaction/new/',
        '/transaction/new/debt',
        '/transaction/new/Expense',
        '/transaction/new/expense/extra',
        '/transaction/edit/abc',
        '/transaction/new/expense#frag',
        '/transaction/new/%65xpense',
      ]) {
        expect(
          allowedQuickRecordLocation(location),
          '/home',
          reason: '$location',
        );
      }
    });

    test('a parameter other than template and source goes Home', () {
      for (final location in [
        '/transaction/new/expense?amount=5000',
        '/transaction/new/expense?source=tile&from=a',
        '/transaction/new/expense?date=2026-12-09',
        '/transaction/new/expense?copy=abc',
      ]) {
        expect(allowedQuickRecordLocation(location), '/home', reason: location);
      }
    });

    test('a repeated or odd value goes Home', () {
      final tooLong = 'a' * 65;
      for (final location in [
        '/transaction/new/expense?source=a&source=b',
        '/transaction/new/expense?source=a%20b',
        '/transaction/new/expense?source=',
        '/transaction/new/expense?template=../x',
        '/transaction/new/expense?source=$tooLong',
      ]) {
        expect(allowedQuickRecordLocation(location), '/home', reason: location);
      }
    });
  });

  group('shortcutRecordLocation', () {
    test('builds the locations of the shortcuts, which pass the gate', () {
      for (final kind in ['expense', 'income', 'transfer']) {
        final location = shortcutRecordLocation(kind);
        expect(location, '/transaction/new/$kind?source=shortcut');
        expect(allowedQuickRecordLocation(location), location);
      }
    });

    test('the locations of the web manifest pass the gate', () {
      for (final kind in ['expense', 'income']) {
        final location = '/transaction/new/$kind?source=$pwaRecordSource';
        expect(allowedQuickRecordLocation(location), location);
      }
    });
  });
}
