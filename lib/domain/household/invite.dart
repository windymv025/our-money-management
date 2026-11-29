import 'dart:math';

import 'package:meta/meta.dart';
import 'package:our_money/domain/household/household.dart';

/// How long an invite can be used after it was made (`[ASSUMPTION]`). Its end
/// is always `created_at + inviteLifetime`, computed, never stored.
const Duration inviteLifetime = Duration(days: 7);

/// How long making or revoking an invite waits for the server to confirm
/// the write before telling the user it needs a connection.
const Duration inviteAckTimeout = Duration(seconds: 10);

/// The number of characters of an invite code: 28 Crockford base32
/// characters, 140 random bits (at least 128, AD-5).
const int inviteCodeLength = 28;

/// The characters of an invite code: Crockford base32 in upper case, with
/// no `I`, `L`, `O` or `U`, so a code read aloud or typed is not confused.
const String inviteCodeAlphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

/// The size of the groups [formatInviteCode] shows.
const int inviteCodeGroupLength = 4;

/// The path segment of an invite link: `<origin>/join/<code>`.
const String inviteLinkSegment = 'join';

/// A new invite code of [inviteCodeLength] characters of
/// [inviteCodeAlphabet], each one `random.nextInt(32)`. Pass
/// `Random.secure()` outside tests.
String generateInviteCode(Random random) {
  final buffer = StringBuffer();
  for (var i = 0; i < inviteCodeLength; i++) {
    buffer.write(inviteCodeAlphabet[random.nextInt(inviteCodeAlphabet.length)]);
  }
  return buffer.toString();
}

/// [code] as the user reads it: groups of [inviteCodeGroupLength]
/// characters joined by `-` (`ABCD-EFGH-…-2345`, 7 groups for a full code).
String formatInviteCode(String code) {
  final groups = <String>[];
  for (var i = 0; i < code.length; i += inviteCodeGroupLength) {
    groups.add(code.substring(i, min(i + inviteCodeGroupLength, code.length)));
  }
  return groups.join('-');
}

/// The link of the invite [code] on the web app at [origin]:
/// `<origin>/join/<code>`, with the code in its stored form (no dashes).
/// Only the scheme, host and port of [origin] are kept.
Uri inviteLink(Uri origin, String code) => Uri(
  scheme: origin.scheme,
  host: origin.host,
  port: origin.hasPort ? origin.port : null,
  pathSegments: [inviteLinkSegment, code],
);

/// Whether the server confirmed a write, or it waits in the device queue
/// to go up once there is a connection.
enum WriteAck {
  /// The server confirmed the write.
  confirmed,

  /// The write did not reach the server in time; it stays queued.
  queued,
}

/// What the owner sends to make an invite: the document
/// `households/{householdId}/invites/{id}`.
@immutable
final class NewInvite {
  /// Creates the invite.
  const new({
    required this.householdId,
    required this.id,
    required this.code,
    required this.role,
    required this.createdBy,
  });

  /// The household the invite leads to.
  final String householdId;

  /// The invite's ID, a UUID v7.
  final String id;

  /// The code, [inviteCodeLength] characters of [inviteCodeAlphabet]. A
  /// secret: never logged or reported.
  final String code;

  /// The role the invited person gets: [HouseholdRole.editor] or
  /// [HouseholdRole.viewer].
  final HouseholdRole role;

  /// The uid of the owner who makes it.
  final String createdBy;

  @override
  bool operator ==(Object other) =>
      other is NewInvite &&
      other.householdId == householdId &&
      other.id == id &&
      other.code == code &&
      other.role == role &&
      other.createdBy == createdBy;

  @override
  int get hashCode => Object.hash(householdId, id, code, role, createdBy);

  // The code is a secret: kept out of logs.
  @override
  String toString() => 'NewInvite($householdId, $id, ${role.wireName})';
}

/// One invite of a household, as the owner sees it in the list. The code is
/// not kept: the list never shows it.
@immutable
final class Invite {
  /// Creates an invite.
  const new({
    required this.id,
    required this.role,
    this.createdAt,
    this.revokedAt,
    this.usedAt,
  });

  /// The invite's ID.
  final String id;

  /// The role the invited person gets.
  final HouseholdRole role;

  /// When the server took it, or `null` when not known.
  final DateTime? createdAt;

  /// When the owner revoked it, or `null`.
  final DateTime? revokedAt;

  /// When it was used to join, or `null`.
  final DateTime? usedAt;

  /// When it stops working: [createdAt] plus [inviteLifetime]; `null`
  /// without [createdAt].
  DateTime? get expiresAt => createdAt?.add(inviteLifetime);

  /// Whether it can still be used at [now]: made, not used, not revoked,
  /// and [now] before [expiresAt] (at [expiresAt] exactly it has expired).
  bool isPendingAt(DateTime now) {
    final expires = expiresAt;
    return expires != null &&
        usedAt == null &&
        revokedAt == null &&
        now.isBefore(expires);
  }

  @override
  bool operator ==(Object other) =>
      other is Invite &&
      other.id == id &&
      other.role == role &&
      other.createdAt == createdAt &&
      other.revokedAt == revokedAt &&
      other.usedAt == usedAt;

  @override
  int get hashCode => Object.hash(id, role, createdAt, revokedAt, usedAt);

  @override
  String toString() => 'Invite($id, ${role.wireName}, $createdAt)';
}

/// The invites of [invites] still pending at [now] ([Invite.isPendingAt]),
/// newest first.
List<Invite> pendingInvites(Iterable<Invite> invites, DateTime now) =>
    [
      for (final invite in invites)
        if (invite.isPendingAt(now)) invite,
    ]..sort((a, b) {
      final byTime = b.createdAt!.compareTo(a.createdAt!);
      return byTime != 0 ? byTime : b.id.compareTo(a.id);
    });

/// How long an invite still works, as the list shows it.
@immutable
sealed class InviteRemaining {
  const new();

  /// The time left at [now] before [expiresAt], at most [inviteLifetime]
  /// (a device clock behind the server must not show a day more than an
  /// invite ever has): whole [InviteRemainingDays] (rounded up) from 24
  /// hours on, otherwise [InviteRemainingHours] (rounded up, at least 1).
  factory of(DateTime expiresAt, DateTime now) {
    final until = expiresAt.difference(now);
    final left = until > inviteLifetime ? inviteLifetime : until;
    if (left >= const Duration(days: 1)) {
      return InviteRemainingDays(_ceilDiv(left, const Duration(days: 1)));
    }
    return InviteRemainingHours(
      max(1, _ceilDiv(left, const Duration(hours: 1))),
    );
  }

  static int _ceilDiv(Duration value, Duration unit) {
    final micros = value.inMicroseconds;
    final size = unit.inMicroseconds;
    if (micros <= 0) return 0;
    return (micros + size - 1) ~/ size;
  }
}

/// Some days left.
final class InviteRemainingDays extends InviteRemaining {
  /// Creates the value.
  const new(this.days);

  /// Whole days left, rounded up.
  final int days;

  @override
  bool operator ==(Object other) =>
      other is InviteRemainingDays && other.days == days;

  @override
  int get hashCode => Object.hash(InviteRemainingDays, days);

  @override
  String toString() => 'InviteRemainingDays($days)';
}

/// Less than a day left.
final class InviteRemainingHours extends InviteRemaining {
  /// Creates the value.
  const new(this.hours);

  /// Whole hours left, rounded up, at least 1.
  final int hours;

  @override
  bool operator ==(Object other) =>
      other is InviteRemainingHours && other.hours == hours;

  @override
  int get hashCode => Object.hash(InviteRemainingHours, hours);

  @override
  String toString() => 'InviteRemainingHours($hours)';
}
