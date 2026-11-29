import 'package:meta/meta.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/invite.dart';

/// The invite code in [input], as the user typed or pasted it, in its
/// stored form ([inviteCodeLength] characters of [inviteCodeAlphabet]), or
/// `null` when it cannot be one; then S4 says the code is wrong without
/// asking the server.
///
/// - A pasted link, or the whole invite message, keeps only what follows
///   `/join/` (up to a `?`, `#`, `/` or white space).
/// - The whole invite message without a link keeps only the code in its
///   grouped form ([formatInviteCode]).
/// - Spaces and `-` go, letters become upper case.
/// - The Crockford look-alikes become what they stand for: `O` is `0`, `I`
///   and `L` are `1`. `U` is not a code character.
String? normalizeInviteCode(String input) {
  var text = input;
  const marker = '/$inviteLinkSegment/';
  final link = text.lastIndexOf(marker);
  if (link >= 0) {
    text = text.substring(link + marker.length);
    final end = text.indexOf(RegExp(r'[?#/\s]'));
    if (end >= 0) text = text.substring(0, end);
  } else {
    final grouped = _groupedCode.firstMatch(text);
    if (grouped != null) text = grouped[0]!;
  }
  final code = text
      .replaceAll(RegExp(r'[\s-]'), '')
      .toUpperCase()
      .replaceAll('O', '0')
      .replaceAll(RegExp('[IL]'), '1');
  if (code.length != inviteCodeLength) return null;
  for (final char in code.split('')) {
    if (!inviteCodeAlphabet.contains(char)) return null;
  }
  return code;
}

/// A code in the grouped form [formatInviteCode] shows, for example inside
/// the whole invite message, with no letter, digit or `-` around it.
final RegExp _groupedCode = RegExp(
  '(?<![0-9A-Za-z-])'
  '[0-9A-Za-z]{$inviteCodeGroupLength}'
  '(?:-[0-9A-Za-z]{$inviteCodeGroupLength})'
  '{${inviteCodeLength ~/ inviteCodeGroupLength - 1}}'
  '(?![0-9A-Za-z-])',
);

/// What the `redeemInvite` Command answered.
enum JoinStatus {
  /// The invite can be used; nothing was joined yet.
  invited('invited'),

  /// The user joined the household.
  joined('joined'),

  /// The user is already an active member of the household.
  alreadyMember('already_member');

  new(this.wireName);

  /// The `status` value of the answer.
  final String wireName;

  /// The status sent as [value], or `null` when [value] is not one.
  static JoinStatus? fromWire(Object? value) {
    for (final status in values) {
      if (status.wireName == value) return status;
    }
    return null;
  }
}

/// The answer of checking or using an invite: its [status], the household
/// it leads to and the role the user gets there (for
/// [JoinStatus.alreadyMember], the role the user has).
@immutable
final class JoinAnswer {
  /// Creates the answer.
  const new({
    required this.status,
    required this.householdId,
    required this.householdName,
    required this.role,
  });

  /// What happened.
  final JoinStatus status;

  /// The household (`hid`).
  final String householdId;

  /// The household's name, user data (never logged or reported, AD-15).
  final String householdName;

  /// The role in the household.
  final HouseholdRole role;

  @override
  bool operator ==(Object other) =>
      other is JoinAnswer &&
      other.status == status &&
      other.householdId == householdId &&
      other.householdName == householdName &&
      other.role == role;

  @override
  int get hashCode => Object.hash(status, householdId, householdName, role);

  // The name is user data: kept out of logs.
  @override
  String toString() =>
      'JoinAnswer(${status.wireName}, $householdId, ${role.wireName})';
}
