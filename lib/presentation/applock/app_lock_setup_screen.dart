import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/applock/app_lock.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/applock/app_lock_controller.dart';
import 'package:our_money/presentation/applock/pin_pad.dart';
import 'package:our_money/presentation/settings/settings_choice_row.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The timeout shown first when the lock is set up.
const AppLockTimeout defaultAppLockTimeout = AppLockTimeout.fiveMinutes;

/// The name of [timeout] in the language of [l10n].
String appLockTimeoutLabel(AppLocalizations l10n, AppLockTimeout timeout) =>
    switch (timeout) {
      AppLockTimeout.immediately => l10n.appLockTimeoutImmediately,
      AppLockTimeout.oneMinute => l10n.appLockTimeoutOneMinute,
      AppLockTimeout.fiveMinutes => l10n.appLockTimeoutFiveMinutes,
      AppLockTimeout.fifteenMinutes => l10n.appLockTimeoutFifteenMinutes,
      AppLockTimeout.oneHour => l10n.appLockTimeoutOneHour,
      AppLockTimeout.fourHours => l10n.appLockTimeoutFourHours,
      AppLockTimeout.onlyWhenLeaving => l10n.appLockTimeoutOnlyWhenLeaving,
    };

/// Opens the setup of the app lock from S34 (FR-2, UX-DR346): a new PIN, the
/// same PIN again, how long away asks again and, when the device has them,
/// biometrics. Completes with `true` once the lock is on.
Future<bool> showAppLockSetup(BuildContext context) async {
  final done = await Navigator.of(context, rootNavigator: true).push<bool>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => const AppLockSetupScreen(),
    ),
  );
  return done ?? false;
}

/// Opens the screen that asks for the PIN before the lock is turned off.
/// Completes with `true` once the lock is off.
Future<bool> showAppLockDisable(BuildContext context) async {
  final done = await Navigator.of(context, rootNavigator: true).push<bool>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => const AppLockDisableScreen(),
    ),
  );
  return done ?? false;
}

enum _Step { enter, confirm, timeout, biometric }

/// The setup of the app lock, in steps (see [showAppLockSetup]).
class AppLockSetupScreen extends ConsumerStatefulWidget {
  /// Creates the setup.
  const new({super.key});

  @override
  ConsumerState<AppLockSetupScreen> createState() => _AppLockSetupState();
}

class _AppLockSetupState extends ConsumerState<AppLockSetupScreen> {
  _Step _step = _Step.enter;
  String _pin = '';
  bool _mismatch = false;
  AppLockTimeout _timeout = defaultAppLockTimeout;
  bool? _biometricAvailable;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_checkBiometric());
  }

  Future<void> _checkBiometric() async {
    final available = await ref
        .read(biometricAuthenticatorProvider)
        .isAvailable();
    if (mounted) setState(() => _biometricAvailable = available);
  }

  Future<void> _enter(String pin) async {
    setState(() {
      _pin = pin;
      _mismatch = false;
      _step = _Step.confirm;
    });
  }

  Future<void> _confirm(String pin) async {
    setState(() {
      if (pin == _pin) {
        _step = _Step.timeout;
      } else {
        _pin = '';
        _mismatch = true;
        _step = _Step.enter;
      }
    });
  }

  Future<void> _finish({required bool biometric}) async {
    if (_busy) return;
    _busy = true;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final l10n = AppLocalizations.of(context);
    var useBiometric = false;
    if (biometric) {
      useBiometric = await ref.read(biometricAuthenticatorProvider).enroll();
      if (!useBiometric) {
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.appLockBiometricFailed)),
        );
      }
    }
    final saved = await ref
        .read(appLockControllerProvider.notifier)
        .enable(_pin, timeout: _timeout, biometric: useBiometric);
    if (saved) {
      if (navigator.mounted) navigator.pop(true);
      return;
    }
    // The device kept nothing: the lock is not on, so the screen stays.
    _busy = false;
    messenger.showSnackBar(SnackBar(content: Text(l10n.settingsSaveFailed)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final body = switch (_step) {
      _Step.enter => PinPad(
        key: const ValueKey('setup-enter'),
        title: l10n.appLockSetupEnterPin,
        errorText: _mismatch ? l10n.appLockSetupMismatch : null,
        confirmLabel: l10n.appLockSetupContinue,
        onSubmit: _enter,
      ),
      _Step.confirm => PinPad(
        key: const ValueKey('setup-confirm'),
        title: l10n.appLockSetupConfirmPin,
        confirmLabel: l10n.appLockSetupContinue,
        onSubmit: _confirm,
      ),
      _Step.timeout => _StepColumn(
        title: l10n.appLockSetupTimeoutTitle,
        children: [
          for (final timeout in AppLockTimeout.values)
            SettingsChoiceRow(
              key: ValueKey('setup-timeout-${timeout.code}'),
              label: appLockTimeoutLabel(l10n, timeout),
              selected: timeout == _timeout,
              onSelected: () => setState(() => _timeout = timeout),
            ),
          const SizedBox(height: AppSpacing.spaceLg),
          if (_biometricAvailable ?? false)
            FilledButton(
              key: const ValueKey('setup-timeout-continue'),
              onPressed: () => setState(() => _step = _Step.biometric),
              child: Text(l10n.appLockSetupContinue),
            )
          else
            FilledButton(
              key: const ValueKey('setup-turn-on'),
              onPressed: () => unawaited(_finish(biometric: false)),
              child: Text(l10n.appLockSetupTurnOn),
            ),
        ],
      ),
      _Step.biometric => _StepColumn(
        title: l10n.appLockSetupBiometricTitle,
        children: [
          Text(
            l10n.appLockSetupBiometricBody,
            style: AppTypography.bodyLg.copyWith(color: colors.onSurface),
          ),
          const SizedBox(height: AppSpacing.spaceLg),
          FilledButton(
            key: const ValueKey('setup-use-biometric'),
            onPressed: () => unawaited(_finish(biometric: true)),
            child: Text(l10n.appLockSetupUseBiometric),
          ),
          const SizedBox(height: AppSpacing.spaceSm),
          TextButton(
            key: const ValueKey('setup-skip-biometric'),
            onPressed: () => unawaited(_finish(biometric: false)),
            child: Text(l10n.appLockSetupSkipBiometric),
          ),
        ],
      ),
    };
    return Scaffold(
      appBar: AppBar(title: Text(l10n.appLockSetupTitle)),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.spaceLg),
            child: body,
          ),
        ),
      ),
    );
  }
}

class _StepColumn extends StatelessWidget {
  const new({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 400),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: AppTypography.headlineSm.copyWith(
              color: context.appColors.onSurface,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.spaceMd),
        ...children,
      ],
    ),
  );
}

/// Asks for the PIN, then turns the app lock off.
class AppLockDisableScreen extends ConsumerStatefulWidget {
  /// Creates the screen.
  const new({super.key});

  @override
  ConsumerState<AppLockDisableScreen> createState() => _AppLockDisableState();
}

class _AppLockDisableState extends ConsumerState<AppLockDisableScreen> {
  PinCheck? _check;

  Future<void> _submit(String pin) async {
    final navigator = Navigator.of(context);
    final controller = ref.read(appLockControllerProvider.notifier);
    final check = await controller.disable(pin);
    if (!mounted) return;
    if (check == PinCheck.correct) {
      navigator.pop(true);
    } else {
      setState(() => _check = check);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.appLockDisableTitle)),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.spaceLg),
            child: PinPad(
              title: l10n.appLockDisablePrompt,
              errorText: switch (_check) {
                PinCheck.wrong => l10n.pinWrong,
                PinCheck.waiting => l10n.pinWaiting(
                  pinWaitAfterFailures.inSeconds,
                ),
                _ => null,
              },
              onSubmit: _submit,
            ),
          ),
        ),
      ),
    );
  }
}
