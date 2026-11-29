import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/invite.dart';
import 'package:our_money/domain/household/join_household.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';

const String _code = 'ABCDEFGH23456789JKMNPQRSTVWX';

void main() {
  group('normalizeInviteCode', () {
    test('a stored code stays as it is', () {
      expect(_code, hasLength(inviteCodeLength));
      expect(normalizeInviteCode(_code), _code);
    });

    test('drops dashes and spaces, the grouped form included', () {
      expect(normalizeInviteCode(formatInviteCode(_code)), _code);
      expect(
        normalizeInviteCode('  ABCD EFGH-2345 6789-JKMN PQRS TVWX \n'),
        _code,
      );
      expect(normalizeInviteCode('ABCD\tEFGH2345678 9JKMNPQRSTVWX'), _code);
    });

    test('reads lower case as upper case', () {
      expect(normalizeInviteCode(_code.toLowerCase()), _code);
      expect(normalizeInviteCode('abcd-efgh-2345-6789-jkmn-pqrs-tvwx'), _code);
    });

    test('reads O as 0 and I or L as 1', () {
      const typed = 'OOOOIIIILLLLoooiiilll0123456';
      expect(normalizeInviteCode(typed), '0000111111110001111110123456');
    });

    test('takes the code out of a pasted invite link', () {
      expect(
        normalizeInviteCode('https://ourmoney.example/join/$_code'),
        _code,
      );
      expect(
        normalizeInviteCode(
          'Mở link: https://ourmoney.example/join/${_code.toLowerCase()}',
        ),
        _code,
      );
      expect(
        normalizeInviteCode('https://x.example/join/$_code?ref=zalo'),
        _code,
      );
      expect(normalizeInviteCode('https://x.example/join/$_code#top'), _code);
      expect(normalizeInviteCode('https://x.example/join/$_code/'), _code);
      expect(normalizeInviteCode('/join/$_code'), _code);
    });

    test('takes the code out of the whole invite message pasted', () async {
      for (final locale in const [Locale('vi'), Locale('en')]) {
        final l10n = await AppLocalizations.delegate.load(locale);
        final link = inviteLink(Uri.parse('https://ourmoney.example'), _code);
        final message = l10n.inviteShareMessage(
          'Nhà Minh',
          l10n.roleEditor,
          '$link',
          formatInviteCode(_code),
          7,
        );
        expect(message, contains('\n'));
        expect(normalizeInviteCode(message), _code, reason: '$locale');
      }
    });

    test('takes the code out of the whole invite message without a link '
        'pasted', () async {
      for (final locale in const [Locale('vi'), Locale('en')]) {
        final l10n = await AppLocalizations.delegate.load(locale);
        final message = l10n.inviteShareMessageNoLink(
          'Nhà Minh',
          l10n.roleEditor,
          formatInviteCode(_code),
          7,
        );
        expect(message, contains('\n'));
        expect(normalizeInviteCode(message), _code, reason: '$locale');
      }
      expect(normalizeInviteCode('${formatInviteCode(_code)}-ABCD'), isNull);
    });

    test('a link without a code is no code', () {
      expect(normalizeInviteCode('https://ourmoney.example/join/'), isNull);
      expect(normalizeInviteCode('https://ourmoney.example/join/abc'), isNull);
    });

    test('a wrong length is no code', () {
      expect(normalizeInviteCode(''), isNull);
      expect(normalizeInviteCode('   '), isNull);
      expect(normalizeInviteCode(_code.substring(1)), isNull);
      expect(normalizeInviteCode('${_code}A'), isNull);
    });

    test('U and other characters outside the alphabet are no code', () {
      expect(normalizeInviteCode('U${_code.substring(1)}'), isNull);
      expect(normalizeInviteCode('u${_code.substring(1)}'), isNull);
      expect(normalizeInviteCode('!${_code.substring(1)}'), isNull);
      expect(normalizeInviteCode('Ạ${_code.substring(1)}'), isNull);
      expect(normalizeInviteCode('_${_code.substring(1)}'), isNull);
    });
  });

  group('JoinStatus', () {
    test('reads the wire names of the Command', () {
      expect(JoinStatus.fromWire('invited'), JoinStatus.invited);
      expect(JoinStatus.fromWire('joined'), JoinStatus.joined);
      expect(JoinStatus.fromWire('already_member'), JoinStatus.alreadyMember);
      expect(JoinStatus.fromWire('alreadyMember'), isNull);
      expect(JoinStatus.fromWire(null), isNull);
    });
  });

  group('JoinAnswer', () {
    const answer = JoinAnswer(
      status: JoinStatus.invited,
      householdId: 'h1',
      householdName: 'Nhà Minh',
      role: HouseholdRole.editor,
    );

    test('two answers with the same fields are equal', () {
      expect(
        answer,
        const JoinAnswer(
          status: JoinStatus.invited,
          householdId: 'h1',
          householdName: 'Nhà Minh',
          role: HouseholdRole.editor,
        ),
      );
      expect(
        answer,
        isNot(
          const JoinAnswer(
            status: JoinStatus.joined,
            householdId: 'h1',
            householdName: 'Nhà Minh',
            role: HouseholdRole.editor,
          ),
        ),
      );
    });

    test('toString keeps the household name out', () {
      expect('$answer', 'JoinAnswer(invited, h1, editor)');
      expect('$answer', isNot(contains('Minh')));
    });
  });
}
