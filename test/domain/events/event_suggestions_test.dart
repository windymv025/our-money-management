import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/events/event.dart';
import 'package:our_money/domain/events/event_suggestions.dart';
import 'package:our_money/domain/ledger/ledger_rules.dart';

import '../../support/ledger_fixtures.dart';

void main() {
  final gone = DateTime.utc(2026, 12);

  group('eventTypeSuggestions', () {
    test('the fixed list first, then the labels in use, once each', () {
      final snapshot = LedgerSnapshot(
        events: [
          event('1', eventType: EventType.other, eventTypeLabel: 'Thôi nôi'),
          event('2', eventType: EventType.other, eventTypeLabel: ' thôi NÔI '),
          event('3', eventType: EventType.other, eventTypeLabel: 'Mừng thọ'),
          event('4', eventType: EventType.other, eventTypeLabel: 'Cưới'),
          event('5'),
        ],
      );
      expect(eventTypeSuggestions(snapshot, fixed: ['Cưới', 'Hỏi']), [
        'Cưới',
        'Hỏi',
        'Thôi nôi',
        'Mừng thọ',
      ]);
    });

    test('a deleted event adds nothing; no fixed list is fine', () {
      final snapshot = LedgerSnapshot(
        events: [
          event(
            '1',
            eventType: EventType.other,
            eventTypeLabel: 'Gone',
            deletedAt: gone,
          ),
          event('2', eventType: EventType.other, eventTypeLabel: 'Kept'),
        ],
      );
      expect(eventTypeSuggestions(snapshot), ['Kept']);
      expect(eventTypeSuggestions(LedgerSnapshot()), isEmpty);
    });
  });

  group('guestRelationSuggestions', () {
    test('the fixed list first, then the relations in use, once each', () {
      final snapshot = LedgerSnapshot(
        eventGuests: [
          eventGuest('1'),
          eventGuest('2', relation: 'HỌ HÀNG '),
          eventGuest('3', relation: 'Hàng xóm'),
          eventGuest('4', relation: ''),
          eventGuest('5', relation: 'Gone', deletedAt: gone),
        ],
      );
      expect(guestRelationSuggestions(snapshot, fixed: ['Bạn bè', 'họ hàng']), [
        'Bạn bè',
        'họ hàng',
        'Hàng xóm',
      ]);
    });
  });
}
