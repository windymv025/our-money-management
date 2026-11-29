import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/invite.dart';

/// A [Random] that answers [values] in turn, then 0.
class _ScriptedRandom implements Random {
  new(this.values);

  final List<int> values;
  final List<int> maxes = [];
  int _next = 0;

  @override
  int nextInt(int max) {
    maxes.add(max);
    return _next < values.length ? values[_next++] : 0;
  }

  @override
  bool nextBool() => throw UnimplementedError();

  @override
  double nextDouble() => throw UnimplementedError();
}

final DateTime _made = DateTime.utc(2026, 11, 24, 10);

Invite _invite({
  String id = 'i1',
  DateTime? createdAt,
  DateTime? revokedAt,
  DateTime? usedAt,
  bool noCreatedAt = false,
}) => Invite(
  id: id,
  role: HouseholdRole.editor,
  createdAt: noCreatedAt ? null : createdAt ?? _made,
  revokedAt: revokedAt,
  usedAt: usedAt,
);

void main() {
  group('constants', () {
    test('an invite lasts 7 days, the server is awaited 10 seconds', () {
      expect(inviteLifetime, const Duration(days: 7));
      expect(inviteAckTimeout, const Duration(seconds: 10));
    });

    test('28 characters of 32 make at least 128 bits', () {
      expect(inviteCodeLength, 28);
      expect(inviteCodeAlphabet, hasLength(32));
      expect(inviteCodeAlphabet.split('').toSet(), hasLength(32));
      expect(inviteCodeLength * 5, greaterThanOrEqualTo(128));
      for (final letter in ['I', 'L', 'O', 'U']) {
        expect(inviteCodeAlphabet, isNot(contains(letter)));
      }
    });
  });

  group('generateInviteCode', () {
    test('takes each character from the given Random, out of 32', () {
      final random = _ScriptedRandom([0, 1, 9, 10, 17, 18, 31]);
      final code = generateInviteCode(random);
      expect(code, hasLength(inviteCodeLength));
      expect(code.substring(0, 7), '019AHJZ');
      expect(code.substring(7), '0' * 21);
      expect(random.maxes, List.filled(inviteCodeLength, 32));
    });

    test('is 28 upper-case Crockford characters, as the rules expect', () {
      final rulesPattern = RegExp(r'^[0-9A-HJKMNP-TV-Z]{28}$');
      final random = Random.secure();
      for (var i = 0; i < 200; i++) {
        expect(generateInviteCode(random), matches(rulesPattern));
      }
    });

    test('1,000 codes are all different', () {
      final random = Random.secure();
      final codes = {for (var i = 0; i < 1000; i++) generateInviteCode(random)};
      expect(codes, hasLength(1000));
    });

    test('the same seed gives the same code', () {
      expect(generateInviteCode(Random(7)), generateInviteCode(Random(7)));
    });
  });

  group('formatInviteCode', () {
    test('shows a full code as 7 groups of 4', () {
      expect(
        formatInviteCode('ABCDEFGHJKMNPQRSTVWXYZ012345'),
        'ABCD-EFGH-JKMN-PQRS-TVWX-YZ01-2345',
      );
    });

    test('keeps a short last group and an empty code', () {
      expect(formatInviteCode('ABCDEF'), 'ABCD-EF');
      expect(formatInviteCode('ABCD'), 'ABCD');
      expect(formatInviteCode(''), '');
    });
  });

  group('inviteLink', () {
    test('is <origin>/join/<code>', () {
      expect(
        inviteLink(Uri.parse('https://ourmoney.test'), 'ABCD').toString(),
        'https://ourmoney.test/join/ABCD',
      );
    });

    test('keeps the port and drops any path, query or fragment', () {
      expect(
        inviteLink(
          Uri.parse('http://localhost:8080/home?x=1#y'),
          'AB',
        ).toString(),
        'http://localhost:8080/join/AB',
      );
      expect(
        inviteLink(Uri.parse('https://ourmoney.test/'), 'AB').toString(),
        'https://ourmoney.test/join/AB',
      );
    });
  });

  group('Invite', () {
    test('expires 7 days after it was made', () {
      expect(_invite().expiresAt, _made.add(const Duration(days: 7)));
      expect(_invite(noCreatedAt: true).expiresAt, isNull);
    });

    test('is pending until the exact 7-day mark, which counts as expired', () {
      final invite = _invite();
      final end = _made.add(inviteLifetime);
      expect(invite.isPendingAt(_made), isTrue);
      expect(
        invite.isPendingAt(end.subtract(const Duration(microseconds: 1))),
        isTrue,
      );
      expect(invite.isPendingAt(end), isFalse);
      expect(invite.isPendingAt(end.add(const Duration(hours: 1))), isFalse);
    });

    test('is not pending once used or revoked, or without created_at', () {
      expect(_invite(usedAt: _made).isPendingAt(_made), isFalse);
      expect(_invite(revokedAt: _made).isPendingAt(_made), isFalse);
      expect(_invite(noCreatedAt: true).isPendingAt(_made), isFalse);
    });

    test('equality and a log line without secrets', () {
      expect(_invite(), _invite());
      expect(_invite(), isNot(_invite(id: 'i2')));
      expect(_invite().toString(), contains('editor'));
    });
  });

  group('pendingInvites', () {
    test('leaves out used, revoked, expired and undated invites', () {
      final now = _made.add(const Duration(days: 1));
      final list = pendingInvites([
        _invite(id: 'used', usedAt: _made),
        _invite(id: 'revoked', revokedAt: _made),
        _invite(id: 'expired', createdAt: now.subtract(inviteLifetime)),
        _invite(id: 'undated', noCreatedAt: true),
        _invite(id: 'pending'),
      ], now);
      expect(list.map((invite) => invite.id), ['pending']);
    });

    test('sorts the newest first', () {
      final list = pendingInvites([
        _invite(id: 'old'),
        _invite(id: 'new', createdAt: _made.add(const Duration(hours: 2))),
        _invite(id: 'mid', createdAt: _made.add(const Duration(hours: 1))),
      ], _made.add(const Duration(hours: 3)));
      expect(list.map((invite) => invite.id), ['new', 'mid', 'old']);
    });
  });

  group('InviteRemaining', () {
    final end = _made.add(inviteLifetime);

    InviteRemaining left(Duration duration) =>
        InviteRemaining.of(end, end.subtract(duration));

    test('a new invite has 7 days', () {
      expect(InviteRemaining.of(end, _made), const InviteRemainingDays(7));
      expect(
        left(inviteLifetime - const Duration(seconds: 3)),
        const InviteRemainingDays(7),
      );
    });

    test('a device clock behind the server still shows 7 days, not 8', () {
      expect(
        InviteRemaining.of(end, _made.subtract(const Duration(seconds: 2))),
        const InviteRemainingDays(7),
      );
      expect(
        InviteRemaining.of(end, _made.subtract(const Duration(days: 3))),
        const InviteRemainingDays(7),
      );
    });

    test('24 hours or more: whole days, rounded up', () {
      expect(left(const Duration(hours: 24)), const InviteRemainingDays(1));
      expect(
        left(const Duration(hours: 24, minutes: 1)),
        const InviteRemainingDays(2),
      );
      expect(left(const Duration(days: 3)), const InviteRemainingDays(3));
    });

    test('under 24 hours: whole hours, rounded up, at least 1', () {
      expect(
        left(const Duration(hours: 23, minutes: 59)),
        const InviteRemainingHours(24),
      );
      expect(left(const Duration(hours: 5)), const InviteRemainingHours(5));
      expect(
        left(const Duration(hours: 4, seconds: 1)),
        const InviteRemainingHours(5),
      );
      expect(left(const Duration(minutes: 1)), const InviteRemainingHours(1));
      expect(left(Duration.zero), const InviteRemainingHours(1));
    });
  });

  test('NewInvite never shows its code in a log line', () {
    const invite = NewInvite(
      householdId: 'h1',
      id: 'i1',
      code: 'ABCDEFGHJKMNPQRSTVWXYZ012345',
      role: HouseholdRole.viewer,
      createdBy: 'u1',
    );
    expect(invite.toString(), isNot(contains('ABCD')));
    expect(invite, isNot(equals(const Object())));
  });
}
