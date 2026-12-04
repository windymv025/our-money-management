import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';

/// Returns the user-facing message for [failure] in the language of [l10n].
///
/// The switch is exhaustive: adding a [Failure] kind fails compilation here
/// until it gets a message.
String failureMessage(AppLocalizations l10n, Failure failure) {
  return switch (failure) {
    NetworkRequiredFailure() => l10n.failureNetworkRequired,
    PermissionDeniedFailure() => l10n.failurePermissionDenied,
    NotFoundFailure() => l10n.failureNotFound,
    ConflictFailure() => l10n.failureConflict,
    SyncRejectedFailure() => l10n.failureSyncRejected,
    InvalidDataFailure() => l10n.failureInvalidData,
    ConsentRequiredFailure() => l10n.failureConsentRequired,
    InviteExpiredFailure() => l10n.failureInviteExpired,
    InviteUsedFailure() => l10n.failureInviteUsed,
    InviteRevokedFailure() => l10n.failureInviteRevoked,
    TooManyAttemptsFailure() => l10n.failureTooManyAttempts,
    RecentSignInRequiredFailure() => l10n.failureRecentSignInRequired,
  };
}
