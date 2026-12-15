import 'dart:async';

import 'package:flutter/services.dart' show SystemNavigator;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/auth/auth_user.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/auth/account_deletion_controller.dart';
import 'package:our_money/presentation/auth/auth_error_banner.dart';
import 'package:our_money/presentation/auth/auth_page.dart';
import 'package:our_money/presentation/auth/delete_account_flow.dart';
import 'package:our_money/presentation/auth/email_sign_in_screen.dart'
    show looksLikeEmail;
import 'package:our_money/presentation/auth/password_field.dart';
import 'package:our_money/presentation/auth/sign_in_controller.dart';
import 'package:our_money/presentation/auth/sign_out_controller.dart';
import 'package:our_money/presentation/auth/sign_out_dialog.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/consent/consent_screen.dart'
    show openPrivacyPolicy;
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// S8, the public account deletion page (Story 5.5, CR-10, FR-31): one page
/// of the web app at [AppRoutes.deleteAccount], outside the navigation
/// shell and every sign-in, consent or household redirect, so someone who
/// removed the app can still delete their account.
///
/// Under the title, the intro (until deleted: the steps, what is deleted and
/// what is kept) and the privacy policy link, it shows, in this order of
/// priority:
///
/// 1. **Deleted**, once this page saw the deletion reach
///    [AccountDeletionPhase.cleaning], or at [AppRoutes.deleteAccountDone]
///    ([doneLink]) while nobody is signed in: "Tài khoản này đã được xoá",
///    what stays and when the server backups expire. No delete button;
///    once nobody is signed in, "Xoá một tài khoản khác" opens the sign-in
///    again at [AppRoutes.deleteAccount].
/// 2. A progress ring while the sign-in state loads or a deletion runs.
/// 3. **Signed out**: "Tiếp tục với Google", then the email form (no account
///    creation). On web the session stays in memory only (the shared-device
///    choice), so a borrowed computer keeps nothing.
/// 4. **Signed in**: who is signed in, "Xoá tài khoản" (the two steps of
///    S37, [showDeleteAccountFlow]) and "Dùng tài khoản khác" (S36).
///
/// A Google sign-in that creates an account (a deleted or unknown Google
/// account) is deleted at once, without the dialogs. If that fails, the
/// user stays signed in on S8 with the error ("Thử lại" when offline) and
/// can still tap "Xoá tài khoản".
///
/// Once deleted, on web, the address becomes [AppRoutes.deleteAccountDone]
/// without a navigation (the step 2 dialog may still be open), so the page
/// reload that ends the sign-out opens it.
class PublicDeleteAccountScreen extends ConsumerStatefulWidget {
  /// Creates S8; [doneLink] for [AppRoutes.deleteAccountDone].
  const new({super.key, this.doneLink = false});

  /// Whether the page is [AppRoutes.deleteAccountDone].
  final bool doneLink;

  @override
  ConsumerState<PublicDeleteAccountScreen> createState() =>
      _PublicDeleteAccountScreenState();
}

class _PublicDeleteAccountScreenState
    extends ConsumerState<PublicDeleteAccountScreen> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();

  /// Whether this page saw the account deleted.
  bool _deleted = false;

  @override
  void initState() {
    super.initState();
    if (ref.read(isWebProvider)) {
      // After the first frame: no provider may change while the tree builds.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref
            .read(signInControllerProvider.notifier)
            .setSharedDevice(value: true);
      });
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  SignInController get _signIn => ref.read(signInControllerProvider.notifier);

  void _onDeletion(AccountDeletionPhase? _, AccountDeletionPhase next) {
    if (next != AccountDeletionPhase.cleaning || _deleted) return;
    setState(() => _deleted = true);
    if (ref.read(isWebProvider)) {
      // Only the browser address: a navigation would close the step 2
      // dialog before it lets the router go on.
      unawaited(
        SystemNavigator.routeInformationUpdated(
          uri: Uri.parse(AppRoutes.deleteAccountDone),
          replace: true,
        ),
      );
    }
  }

  /// "Xoá một tài khoản khác": the sign-in again, at
  /// [AppRoutes.deleteAccount].
  void _deleteAnother() {
    setState(() => _deleted = false);
    context.go(AppRoutes.deleteAccount);
  }

  Future<void> _google() async {
    final ok = await _signIn.signInWithGoogle();
    await _afterGoogle(ok);
  }

  /// Deletes at once an account the Google sign-in just created.
  Future<void> _afterGoogle(bool ok) async {
    if (!ok || !mounted) return;
    if (!ref.read(signInControllerProvider).createdAccount) return;
    await _deleteNewAccount(
      ScaffoldMessenger.of(context),
      ref.read(accountDeletionControllerProvider.notifier),
      ref.read(signOutControllerProvider.notifier),
    );
  }

  Future<void> _submitEmail() async {
    if (ref.read(signInControllerProvider).busy) return;
    if (!(_form.currentState?.validate() ?? false)) return;
    _afterEmail(
      await _signIn.signInWithEmail(
        email: _email.text.trim(),
        password: _password.text,
      ),
    );
  }

  Future<void> _retry() async {
    final failed = ref.read(signInControllerProvider).failedAction;
    final ok = await _signIn.retry();
    if (failed == SignInAction.google) {
      await _afterGoogle(ok);
    } else {
      _afterEmail(ok);
    }
  }

  /// Clears the password after a wrong one; the email stays.
  void _afterEmail(bool ok) {
    if (!mounted || ok) return;
    final error = ref
        .read(signInControllerProvider)
        .errorOf(SignInAction.email);
    if (error == AuthError.wrongCredentials) _password.clear();
  }

  /// A change to a field clears the error of the last email attempt.
  void _onChanged(String _) {
    if (ref.read(signInControllerProvider).errorOf(SignInAction.email) !=
        null) {
      _signIn.clearError();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    ref.listen(accountDeletionControllerProvider, _onDeletion);
    final auth = ref.watch(authStateProvider);
    final phase = ref.watch(accountDeletionControllerProvider);
    // Watched in every state, so the shared-computer choice set at the
    // start stays while the sign-in state loads.
    final signIn = ref.watch(signInControllerProvider);
    final loading = !auth.hasValue && !auth.hasError;
    // A failed state stream counts as signed out.
    final user = auth.hasValue ? auth.value : null;
    final deleted = _deleted || (widget.doneLink && !loading && user == null);

    final List<Widget> content;
    if (deleted) {
      content = [
        _DeletedNotice(l10n: l10n),
        if (!loading && user == null) ...[
          const SizedBox(height: AppSpacing.spaceMd),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              key: const ValueKey('public-delete-account-again'),
              onPressed: _deleteAnother,
              child: Text(l10n.deleteAccountPageDeleteAnother),
            ),
          ),
        ],
      ];
    } else if (loading || phase != AccountDeletionPhase.idle) {
      content = const [
        Padding(
          padding: EdgeInsets.symmetric(vertical: AppSpacing.spaceLg),
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    } else if (user == null) {
      content = _signInForm(l10n, signIn);
    } else {
      content = _signedIn(l10n, user);
    }

    return AuthPage(
      key: const ValueKey('public-delete-account'),
      children: [
        Semantics(
          header: true,
          child: Text(
            l10n.deleteAccountPageTitle,
            style: AppTypography.headlineMd.copyWith(color: colors.onSurface),
          ),
        ),
        const SizedBox(height: AppSpacing.spaceMd),
        if (!deleted) ...[
          Text(
            l10n.deleteAccountPageIntro,
            style: AppTypography.bodyLg.copyWith(color: colors.onSurface),
          ),
          // The steps, what is deleted and what is kept, as Google Play asks
          // of this page, before anyone signs in.
          for (final text in [
            l10n.deleteAccountPageHowTo,
            l10n.deleteUserAccountDeletedBody,
            l10n.deleteUserAccountKeptBody,
          ]) ...[
            const SizedBox(height: AppSpacing.spaceSm),
            Text(
              text,
              style: AppTypography.bodyMd.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.spaceLg),
        ],
        ...content,
        const SizedBox(height: AppSpacing.spaceLg),
        Align(
          alignment: AlignmentDirectional.centerStart,
          // One node, announced as a link that opens outside the app.
          child: MergeSemantics(
            child: Semantics(
              link: true,
              child: TextButton.icon(
                key: const ValueKey('public-delete-account-policy'),
                onPressed: () => unawaited(openPrivacyPolicy(context, ref)),
                icon: const Icon(Symbols.open_in_new_rounded),
                label: Text(l10n.settingsAboutPrivacyPolicy),
              ),
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _signInForm(AppLocalizations l10n, SignInState state) {
    final colors = context.appColors;
    final busy = state.busy;
    final googleError = state.errorOf(SignInAction.google);
    final emailError = state.errorOf(SignInAction.email);
    return [
      FilledButton(
        key: const ValueKey('public-delete-account-google'),
        onPressed: busy ? null : () => unawaited(_google()),
        child: ButtonLabel(
          l10n.authContinueWithGoogle,
          busy: state.running == SignInAction.google,
        ),
      ),
      if (googleError != null) ...[
        const SizedBox(height: AppSpacing.spaceSm),
        AuthErrorBanner(error: googleError, onRetry: () => unawaited(_retry())),
      ],
      const SizedBox(height: AppSpacing.spaceLg),
      Semantics(
        header: true,
        child: Text(
          l10n.authSignInWithEmail,
          style: AppTypography.labelLg.copyWith(color: colors.onSurface),
        ),
      ),
      const SizedBox(height: AppSpacing.spaceSm),
      Form(
        key: _form,
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              EmailField(
                controller: _email,
                enabled: !busy,
                validator: (value) =>
                    looksLikeEmail(value ?? '') ? null : l10n.authEmailInvalid,
                onChanged: _onChanged,
              ),
              const SizedBox(height: AppSpacing.spaceMd),
              PasswordField(
                controller: _password,
                enabled: !busy,
                validator: (value) =>
                    (value ?? '').isEmpty ? l10n.authPasswordRequired : null,
                onChanged: _onChanged,
                onSubmitted: (_) => unawaited(_submitEmail()),
              ),
            ],
          ),
        ),
      ),
      Align(
        alignment: AlignmentDirectional.centerEnd,
        child: TextButton(
          onPressed: busy
              ? null
              : () {
                  _signIn.clearError();
                  context.go(AppRoutes.signInReset, extra: _email.text.trim());
                },
          child: Text(l10n.authForgotPasswordLink),
        ),
      ),
      if (emailError != null) ...[
        const SizedBox(height: AppSpacing.spaceSm),
        AuthErrorBanner(error: emailError, onRetry: () => unawaited(_retry())),
      ],
      const SizedBox(height: AppSpacing.spaceMd),
      TonalButton(
        key: const ValueKey('public-delete-account-sign-in'),
        expand: true,
        onPressed: busy ? null : () => unawaited(_submitEmail()),
        child: ButtonLabel(
          l10n.authSignIn,
          busy: state.running == SignInAction.email,
        ),
      ),
    ];
  }

  List<Widget> _signedIn(AppLocalizations l10n, AuthUser user) {
    final colors = context.appColors;
    final account = user.email ?? user.displayName;
    return [
      if (account != null) ...[
        Text(
          l10n.deleteAccountPageSignedInAs(account),
          style: AppTypography.bodyLg.copyWith(color: colors.onSurface),
        ),
        const SizedBox(height: AppSpacing.spaceLg),
      ],
      FilledButton(
        key: const ValueKey('public-delete-account-start'),
        onPressed: () => unawaited(showDeleteAccountFlow(context)),
        child: ButtonLabel(l10n.deleteUserAccountAction),
      ),
      const SizedBox(height: AppSpacing.spaceSmMd),
      TonalButton(
        key: const ValueKey('public-delete-account-other'),
        expand: true,
        onPressed: () => unawaited(showSignOutDialog(context)),
        child: ButtonLabel(l10n.deleteAccountPageOtherAccount),
      ),
    ];
  }
}

/// "Tài khoản này đã được xoá", announced when it appears, and when the
/// server backups expire.
class _DeletedNotice extends StatelessWidget {
  const new({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Column(
      key: const ValueKey('public-delete-account-done'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          header: true,
          child: Text(
            l10n.deleteAccountPageDeletedTitle,
            style: AppTypography.labelLg.copyWith(color: colors.onSurface),
          ),
        ),
        const SizedBox(height: AppSpacing.spaceSm),
        Text(
          l10n.deleteAccountPageDeletedBody,
          style: AppTypography.bodyLg.copyWith(color: colors.onSurface),
        ),
      ],
    );
  }
}

/// Deletes the account a Google sign-in on S8 just created, without the
/// dialogs. Done, the device is cleared ([SignOutController.finish]); a
/// failure leaves the user signed in on S8 and says so: "Cần mạng để xoá
/// tài khoản." with "Thử lại", or the failure's message.
Future<void> _deleteNewAccount(
  ScaffoldMessengerState messenger,
  AccountDeletionController deletion,
  SignOutController signOut,
) async {
  final result = await deletion.deleteAccount(const {});
  switch (result) {
    case null:
      return;
    case Ok():
      signOut.finish();
      return;
    case Err(:final error):
      if (!messenger.mounted) return;
      final strings = AppLocalizations.of(messenger.context);
      final network = error is NetworkRequiredFailure;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              network
                  ? strings.deleteUserAccountNetworkRequired
                  : failureMessage(strings, error),
            ),
            action: network
                ? SnackBarAction(
                    label: strings.authTryAgain,
                    onPressed: () => unawaited(
                      _deleteNewAccount(messenger, deletion, signOut),
                    ),
                  )
                : null,
          ),
        );
  }
}
