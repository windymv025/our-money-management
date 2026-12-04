import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/failure_message.dart';

const _allFailures = <Failure>[
  NetworkRequiredFailure(),
  PermissionDeniedFailure(),
  NotFoundFailure(),
  ConflictFailure(),
  SyncRejectedFailure(),
  InvalidDataFailure(),
  ConsentRequiredFailure(),
  InviteExpiredFailure(),
  InviteUsedFailure(),
  InviteRevokedFailure(),
  TooManyAttemptsFailure(),
  RecentSignInRequiredFailure(),
];

void main() {
  group('failureMessage', () {
    test('maps every failure to its Vietnamese ARB string', () async {
      final l10n = await AppLocalizations.delegate.load(const Locale('vi'));

      expect(_allFailures.map((f) => failureMessage(l10n, f)).toList(), [
        l10n.failureNetworkRequired,
        l10n.failurePermissionDenied,
        l10n.failureNotFound,
        l10n.failureConflict,
        l10n.failureSyncRejected,
        l10n.failureInvalidData,
        l10n.failureConsentRequired,
        l10n.failureInviteExpired,
        l10n.failureInviteUsed,
        l10n.failureInviteRevoked,
        l10n.failureTooManyAttempts,
        l10n.failureRecentSignInRequired,
      ]);
      expect(
        failureMessage(l10n, const NetworkRequiredFailure()),
        startsWith('Cần mạng'),
      );
    });

    test('maps every failure to its English ARB string', () async {
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));

      expect(
        failureMessage(l10n, const NetworkRequiredFailure()),
        'Needs internet. Connect and try again.',
      );
      expect(_allFailures.map((f) => failureMessage(l10n, f)).toList(), [
        l10n.failureNetworkRequired,
        l10n.failurePermissionDenied,
        l10n.failureNotFound,
        l10n.failureConflict,
        l10n.failureSyncRejected,
        l10n.failureInvalidData,
        l10n.failureConsentRequired,
        l10n.failureInviteExpired,
        l10n.failureInviteUsed,
        l10n.failureInviteRevoked,
        l10n.failureTooManyAttempts,
        l10n.failureRecentSignInRequired,
      ]);
    });

    test('gives each failure a different, non-empty message', () async {
      for (final locale in AppLocalizations.supportedLocales) {
        final l10n = await AppLocalizations.delegate.load(locale);
        final messages = _allFailures.map((f) => failureMessage(l10n, f));

        expect(messages.every((m) => m.isNotEmpty), isTrue, reason: '$locale');
        expect(
          messages.toSet(),
          hasLength(_allFailures.length),
          reason: '$locale',
        );
      }
    });

    test('Vietnamese and English messages differ', () async {
      final vi = await AppLocalizations.delegate.load(const Locale('vi'));
      final en = await AppLocalizations.delegate.load(const Locale('en'));

      for (final failure in _allFailures) {
        expect(failureMessage(vi, failure), isNot(failureMessage(en, failure)));
      }
    });
  });
}
