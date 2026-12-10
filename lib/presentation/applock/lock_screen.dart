import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/applock/app_lock_controller.dart';
import 'package:our_money/presentation/applock/pin_pad.dart';
import 'package:our_money/presentation/common/field_error.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// S6, the lock screen (FR-2, Story 12.1): covers every screen while the app
/// lock is on and the timeout has passed. A [PinPad] asks for the PIN; the
/// biometric prompt opens by itself when biometrics are on; "Quên PIN?"
/// leads to signing in again, which keeps the data on the device.
///
/// It is a cover, not encryption (AD-15). The screens below stay built, so
/// a form that was open is still there after the unlock.
///
/// It sits above the app's navigator, so it brings its own [Overlay] and
/// opens no dialog.
class LockScreen extends ConsumerStatefulWidget {
  /// Creates S6.
  const new({super.key});

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  bool _wrong = false;
  bool _forgetting = false;
  bool _signOutFailed = false;
  Timer? _wait;

  @override
  void initState() {
    super.initState();
    unawaited(Future.microtask(_askBiometric));
  }

  @override
  void dispose() {
    _wait?.cancel();
    super.dispose();
  }

  Future<void> _askBiometric() async {
    if (!mounted) return;
    final reason = AppLocalizations.of(context).appLockBiometricReason;
    await ref
        .read(appLockControllerProvider.notifier)
        .unlockWithBiometric(reason);
  }

  Future<void> _submit(String pin) async {
    final controller = ref.read(appLockControllerProvider.notifier);
    final check = controller.verify(pin);
    if (!mounted) return;
    setState(() => _wrong = check == PinCheck.wrong);
  }

  /// Rebuilds every second while the lock makes the user wait.
  void _scheduleRefresh() {
    _wait?.cancel();
    _wait = Timer.periodic(const Duration(seconds: 1), (timer) {
      final blockedUntil = ref.read(appLockControllerProvider).blockedUntil;
      final now = ref.read(appClockProvider)();
      final waiting = blockedUntil != null && now.isBefore(blockedUntil);
      if (!mounted || !waiting) timer.cancel();
      // Once the wait is over, the old "wrong PIN" line goes too.
      if (mounted) setState(() => _wrong = _wrong && waiting);
    });
  }

  Future<void> _forget() async {
    final ok = await ref.read(appLockControllerProvider.notifier).forgotPin();
    if (mounted && !ok) setState(() => _signOutFailed = true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final state = ref.watch(appLockControllerProvider);
    final now = ref.watch(appClockProvider)();
    final blockedUntil = state.blockedUntil;
    final waiting = blockedUntil != null && now.isBefore(blockedUntil);
    final seconds = waiting ? blockedUntil.difference(now).inSeconds + 1 : 0;
    // The wait may have started before this screen was built.
    if (waiting && !(_wait?.isActive ?? false)) _scheduleRefresh();
    final error = waiting
        ? l10n.pinWaiting(seconds)
        : _wrong
        ? l10n.pinWrong
        : null;
    return Overlay.wrap(
      child: Material(
        key: const ValueKey('lock-screen'),
        color: colors.surface,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.spaceLg),
              child: _forgetting
                  ? _ForgotPanel(
                      failed: _signOutFailed,
                      onConfirm: () => unawaited(_forget()),
                      onBack: () => setState(() {
                        _forgetting = false;
                        _signOutFailed = false;
                      }),
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ExcludeSemantics(
                          child: Icon(
                            Symbols.lock_rounded,
                            size: 40,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.spaceMd),
                        PinPad(
                          title: l10n.lockScreenTitle,
                          errorText: error,
                          enabled: !waiting,
                          onSubmit: _submit,
                          onBiometric: state.config?.biometric ?? false
                              ? () => unawaited(_askBiometric())
                              : null,
                        ),
                        const SizedBox(height: AppSpacing.spaceSm),
                        TextButton(
                          key: const ValueKey('lock-forgot-pin'),
                          onPressed: () => setState(() => _forgetting = true),
                          child: Text(l10n.lockForgotPin),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// What "Quên PIN?" does, and the button that does it.
class _ForgotPanel extends StatelessWidget {
  const new({
    required this.failed,
    required this.onConfirm,
    required this.onBack,
  });

  final bool failed;
  final VoidCallback onConfirm;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.lockForgotPin,
              style: AppTypography.headlineSm.copyWith(color: colors.onSurface),
            ),
          ),
          const SizedBox(height: AppSpacing.spaceSm),
          Text(
            l10n.lockForgotBody,
            style: AppTypography.bodyLg.copyWith(color: colors.onSurface),
          ),
          if (failed) ...[
            const SizedBox(height: AppSpacing.spaceSm),
            Semantics(
              liveRegion: true,
              child: FieldError(message: l10n.lockForgotFailed),
            ),
          ],
          const SizedBox(height: AppSpacing.spaceLg),
          FilledButton(
            key: const ValueKey('lock-forgot-confirm'),
            onPressed: onConfirm,
            child: Text(l10n.lockForgotConfirm),
          ),
          const SizedBox(height: AppSpacing.spaceSm),
          TextButton(
            key: const ValueKey('lock-forgot-back'),
            onPressed: onBack,
            child: Text(l10n.lockForgotBack),
          ),
        ],
      ),
    );
  }
}
