import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/announcement_location.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/services/announcement_messaging.dart';

void main() {
  group('allowedAnnouncementLocation', () {
    test('opens the allowed places of the app', () {
      expect(allowedAnnouncementLocation('/home'), AppRoutes.legacyHome);
      expect(allowedAnnouncementLocation('/book'), AppRoutes.book);
      expect(allowedAnnouncementLocation('/reports'), AppRoutes.reports);
      expect(allowedAnnouncementLocation('/accounts'), AppRoutes.accounts);
    });

    test('a missing, strange or outside route opens Home', () {
      for (final route in <String?>[
        null,
        '',
        '/x',
        '/book?x=1',
        'https://evil.test/book',
        '//evil.test',
        r'/\evil',
        '/transaction/new/expense',
        '/home#a',
        'javascript:alert(1)',
      ]) {
        expect(
          allowedAnnouncementLocation(route),
          AppRoutes.home,
          reason: '$route',
        );
      }
    });

    test('/plan opens Home while the paid-plan screen does not exist', () {
      expect(planScreenExists, isFalse);
      expect(allowedAnnouncementLocation('/plan'), AppRoutes.home);
      expect(
        allowedAnnouncementLocation('/plan?offering=flash_test'),
        AppRoutes.home,
      );
      expect(allowedAnnouncementLocation('/plan?offering=a b'), AppRoutes.home);
    });
  });

  group('the payload of a notification', () {
    test('keeps the id and route', () {
      final payload = announcementPayload(
        id: 'sale_1',
        route: '/plan?offering=x',
      );
      expect(parseAnnouncementPayload(payload), (
        id: 'sale_1',
        route: '/plan?offering=x',
      ));
      expect(parseAnnouncementPayload(announcementPayload(id: 'a')), (
        id: 'a',
        route: null,
      ));
    });

    test('is not read from a payload that is not an announcement', () {
      for (final payload in <String?>[
        null,
        '',
        '/transaction/new/expense?source=reminder',
        'announcement:',
        'announcement:{',
        'announcement:[]',
        'announcement:{"id":7}',
        'announcement:{"id":""}',
        'announcement:{"id":"Not An Id"}',
        'announcement:{"id":"${'a' * 41}"}',
      ]) {
        expect(parseAnnouncementPayload(payload), isNull, reason: '$payload');
      }
    });
  });

  group('announcementTapOf', () {
    test('reads the custom data of a push', () {
      expect(
        announcementTapOf({'announcement_id': 'a1', 'route': '/book'}),
        const AnnouncementTap(id: 'a1', route: '/book'),
      );
      expect(
        announcementTapOf({'announcement_id': 'a1'}),
        const AnnouncementTap(id: 'a1'),
      );
    });

    test('is nothing for a message without a usable id', () {
      expect(announcementTapOf(const {}), isNull);
      expect(announcementTapOf({'announcement_id': ''}), isNull);
      expect(announcementTapOf({'announcement_id': 7}), isNull);
      expect(announcementTapOf({'announcement_id': 'a' * 129}), isNull);
      for (final id in ['Sale', 'a b', 'a/b', 'a' * 41, '<b>', 'é']) {
        expect(announcementTapOf({'announcement_id': id}), isNull, reason: id);
      }
      expect(announcementTapOf({'announcement_id': 'a' * 40}), isNotNull);
    });
  });
}
