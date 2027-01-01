import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/household/invite.dart';
import 'package:our_money/domain/household/join_household.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/auth/auth_page.dart';
import 'package:our_money/presentation/auth/password_field.dart'
    show fieldErrorBuilder;
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/common/field_error.dart';
import 'package:our_money/presentation/household/household_identity.dart';
import 'package:our_money/presentation/household/join_household_controller.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Key of the invite code field of S4.
const ValueKey<String> joinCodeFieldKey = ValueKey('join-code');

/// The message S4 shows when checking or using an invite failed with
/// [failure].
String joinFailureMessage(AppLocalizations l10n, Failure failure) =>
    switch (failure) {
      NetworkRequiredFailure() => l10n.joinNetworkRequired,
      NotFoundFailure() => l10n.joinCodeWrong,
      InviteExpiredFailure() ||
      InviteUsedFailure() ||
      InviteRevokedFailure() ||
      TooManyAttemptsFailure() => failureMessage(l10n, failure),
      _ => l10n.joinFailed,
    };

/// Whether S4 tells the user to ask the owner for a new invite after
/// [failure]: the invite expired, was used or was revoked.
bool asksForNewInvite(Failure failure) =>
    failure is InviteExpiredFailure ||
    failure is InviteUsedFailure ||
    failure is InviteRevokedFailure;

/// The text of the invite code field for the code of an invite link
/// [initialCode]: grouped ([formatInviteCode]) when it is a code, as given
/// otherwise, empty without one.
String initialCodeText(String? initialCode) {
  if (initialCode == null) return '';
  final code = normalizeInviteCode(initialCode);
  return code == null ? initialCode : formatInviteCode(code);
}

/// S4: join a household with an invite (FR-4), by code ("Tôi có mã mời" on
/// S3) or by an invite link `/join/<code>`, which fills in the code and
/// checks it once at once.
///
/// - "Tiếp tục" checks the code: the household and the role it gives show,
///   with "Vào Hộ" and "Dùng mã khác"; a user already in that household
///   gets "Mở Hộ".
/// - A wrong code shows "Mã không đúng hoặc đã hết hạn" under the field; an
///   invite that expired, was used or revoked says so and asks for a new
///   one; offline says "Cần mạng để nhận Lời mời" with "Thử lại".
/// - After joining (or "Mở Hộ"), the household becomes the one the app
///   opens, the pending invite code is cleared, and the book opens once the
///   app shows that household (never S3 while its membership arrives).
/// - The way out clears the pending code: "Tạo Hộ mới" (to S3) for a user
///   the server says has no household, "Huỷ" (to the book) otherwise, also
///   while the households load or cannot be read.
///
/// No top bar, like S3.
class JoinHouseholdScreen extends ConsumerStatefulWidget {
  /// Creates S4, with the code of an invite link [initialCode], if any.
  const new({super.key, this.initialCode});

  /// The code from the link, as it came; checked once when S4 opens.
  final String? initialCode;

  @override
  ConsumerState<JoinHouseholdScreen> createState() =>
      _JoinHouseholdScreenState();
}

class _JoinHouseholdScreenState extends ConsumerState<JoinHouseholdScreen> {
  late final TextEditingController _code = TextEditingController(
    text: initialCodeText(widget.initialCode),
  );
  ProviderSubscription<AsyncValue<String?>>? _opening;

  @override
  void initState() {
    super.initState();
    if (widget.initialCode != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_check());
      });
    }
  }

  @override
  void dispose() {
    _opening?.close();
    _code.dispose();
    super.dispose();
  }

  JoinHouseholdController get _controller =>
      ref.read(joinHouseholdControllerProvider.notifier);

  Future<void> _check() => _controller.check(_code.text);

  Future<void> _join() async => _openIfJoined(await _controller.join());

  Future<void> _retry() async => _openIfJoined(await _controller.retry());

  /// Opens the household of [answer] when the user just joined it; a user
  /// already in it sees "Mở Hộ" first.
  void _openIfJoined(JoinAnswer? answer) {
    if (answer == null || answer.status != JoinStatus.joined || !mounted) {
      return;
    }
    _open(answer.householdId);
  }

  void _openExisting(String householdId) {
    _controller.opening();
    _open(householdId);
  }

  /// Makes [householdId] the household the app opens, clears the pending
  /// code, then goes to the book once the app shows that household.
  void _open(String householdId) {
    ref.read(preferredHouseholdIdProvider.notifier).set(householdId);
    ref.read(pendingInviteCodeProvider.notifier).clear();
    _opening?.close();
    if (ref.read(currentHouseholdIdProvider).value == householdId) {
      _goHome();
      return;
    }
    _opening = ref.listenManual(currentHouseholdIdProvider, (_, next) {
      if (next.value == householdId) _goHome();
    });
  }

  void _goHome() {
    _opening?.close();
    _opening = null;
    // After every listener of this change, the router's included, has run.
    scheduleMicrotask(() {
      if (mounted) context.go(AppRoutes.home);
    });
  }

  void _leave({required bool hasHousehold}) {
    ref.read(pendingInviteCodeProvider.notifier).clear();
    context.go(hasHousehold ? AppRoutes.home : AppRoutes.createHousehold);
  }

  void _useAnotherCode() {
    _code.clear();
    _controller.useAnotherCode();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final state = ref.watch(joinHouseholdControllerProvider);
    // Only the server's answer "no household" leads to S3: while the
    // households load or fail, "Huỷ" goes to the book and the router decides,
    // so an owner whose households cannot be read never creates a second one.
    final hasHousehold = ref.watch(
      currentHouseholdIdProvider.select(
        (id) => !(id.hasValue && !id.hasError && id.value == null),
      ),
    );
    final busy = state.busy;
    final answer = state.answer;
    final failure = state.failure;
    final codeError = answer == null && failure is NotFoundFailure;
    final bodyStyle = AppTypography.bodyLg.copyWith(
      color: colors.onSurfaceVariant,
    );

    final String lead;
    final String primaryLabel;
    final VoidCallback primary;
    switch (answer) {
      case null:
        lead = l10n.joinIntro;
        primaryLabel = l10n.joinContinue;
        primary = () => unawaited(_check());
      case JoinAnswer(status: JoinStatus.alreadyMember):
        lead = l10n.joinAlreadyMember(answer.householdName);
        primaryLabel = l10n.joinOpenHousehold;
        primary = () => _openExisting(answer.householdId);
      case JoinAnswer():
        lead = l10n.joinInvited(
          answer.householdName,
          roleLabel(l10n, answer.role),
        );
        primaryLabel = l10n.joinAction;
        primary = () => unawaited(_join());
    }

    return AuthPage(
      children: [
        Semantics(
          header: true,
          child: Text(
            l10n.joinTitle,
            style: AppTypography.headlineMd.copyWith(color: colors.onSurface),
          ),
        ),
        const SizedBox(height: AppSpacing.spaceSm),
        Semantics(
          liveRegion: answer != null,
          child: Text(
            lead,
            style: answer == null
                ? bodyStyle
                : AppTypography.bodyLg.copyWith(color: colors.onSurface),
          ),
        ),
        const SizedBox(height: AppSpacing.spaceLg),
        if (answer == null)
          TextFormField(
            key: joinCodeFieldKey,
            controller: _code,
            enabled: !busy,
            decoration: InputDecoration(
              labelText: l10n.inviteCodeLabel,
              helperText: l10n.joinCodeHelper,
            ),
            forceErrorText: codeError ? l10n.joinCodeWrong : null,
            errorBuilder: fieldErrorBuilder,
            autocorrect: false,
            enableSuggestions: false,
            textCapitalization: TextCapitalization.characters,
            keyboardType: TextInputType.visiblePassword,
            textInputAction: TextInputAction.go,
            onFieldSubmitted: (_) => unawaited(_check()),
          ),
        if (failure != null && !codeError) ...[
          const SizedBox(height: AppSpacing.spaceMd),
          JoinErrorBanner(failure: failure, onRetry: () => unawaited(_retry())),
        ],
        const SizedBox(height: AppSpacing.spaceLg),
        FilledButton(
          onPressed: busy ? null : primary,
          child: ButtonLabel(primaryLabel, busy: busy),
        ),
        const SizedBox(height: AppSpacing.spaceSm),
        if (answer != null)
          TextButton(
            onPressed: busy ? null : _useAnotherCode,
            child: Text(l10n.joinUseAnotherCode),
          ),
        TextButton(
          onPressed: busy ? null : () => _leave(hasHousehold: hasHousehold),
          child: Text(
            hasHousehold ? l10n.commonCancel : l10n.joinCreateHousehold,
          ),
        ),
      ],
    );
  }
}

/// A failure of S4 other than a wrong code, as a DESIGN `field-error`:
/// with "Hỏi Chủ hộ gửi Lời mời mới." for an invite that expired, was used
/// or revoked, and "Thử lại" ([onRetry]) when the device is offline.
/// Announced to screen readers when it appears.
class JoinErrorBanner extends StatelessWidget {
  /// Creates the banner for [failure].
  const new({super.key, required this.failure, this.onRetry});

  /// Why checking or joining failed.
  final Failure failure;

  /// Repeats the step that failed; shown for [NetworkRequiredFailure].
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final onRetry = this.onRetry;
    return Semantics(
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FieldError(message: joinFailureMessage(l10n, failure)),
          if (asksForNewInvite(failure)) ...[
            const SizedBox(height: AppSpacing.spaceXs),
            Text(
              l10n.joinAskOwner,
              style: AppTypography.bodyMd.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
          if (failure is NetworkRequiredFailure && onRetry != null) ...[
            const SizedBox(height: AppSpacing.spaceXs),
            Wrap(
              spacing: AppSpacing.spaceSm,
              children: [
                TextButton(onPressed: onRetry, child: Text(l10n.authTryAgain)),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
