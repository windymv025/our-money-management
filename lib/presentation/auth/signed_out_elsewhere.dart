import 'package:our_money/app/providers.dart';
import 'package:our_money/presentation/auth/sign_out_controller.dart';
import 'package:our_money/presentation/household/household_exit_controller.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'signed_out_elsewhere.g.dart';

/// On web, reloads the page when the user was signed out by something else
/// than this tab's own sign-out, such as sign-out in another tab of the app
/// (AD-15, Story 2.8).
///
/// The Firestore web cache is shared by every tab, and the tab that signs
/// out can only clear it once no other tab holds it. So this tab lets go:
/// after the reload it shows S1, which does not use Firestore, and the next
/// start clears what is left (`LocalDataRepository.clearLeftovers`).
///
/// It reloads ([pageReloaderProvider]) only when all of these hold:
///
/// - the app runs on web ([isWebProvider]);
/// - [authStateProvider] goes from a user to `null`;
/// - [signOutControllerProvider] is neither [SignOutPhase.signingOut] nor
///   [SignOutPhase.waitingForSync] (this tab is not signing out itself; a
///   sign-out of its own that failed does not hold the reload back);
/// - [householdExitControllerProvider] is not
///   [HouseholdExitPhase.cleaning] (this tab is not clearing the device).
///
/// Watched by the root widget, so it lives as long as the app.
@Riverpod(keepAlive: true)
void signedOutElsewhere(Ref ref) {
  if (!ref.watch(isWebProvider)) return;
  ref.listen(authStateProvider, (previous, next) {
    final wasSignedIn = previous?.value != null;
    final signedOut = next.hasValue && next.value == null;
    if (!wasSignedIn || !signedOut) return;
    final phase = ref.read(signOutControllerProvider);
    if (phase == SignOutPhase.signingOut ||
        phase == SignOutPhase.waitingForSync) {
      return;
    }
    if (ref.read(householdExitControllerProvider).phase ==
        HouseholdExitPhase.cleaning) {
      return;
    }
    ref.read(pageReloaderProvider)();
  });
}
