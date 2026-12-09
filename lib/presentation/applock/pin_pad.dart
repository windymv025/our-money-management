import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/applock/app_lock.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/field_error.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Size of a key of the [PinPad] (DESIGN `pin-pad` `keySize`).
const double pinPadKeySize = 64;

/// Size of a dot of the [PinPad] (DESIGN `pin-pad` `dotSize`).
const double pinPadDotSize = 12;

/// The PIN pad of S6 and of the setup of the app lock (DESIGN `pin-pad`,
/// UX-DR145, UX-DR272): a [title], a row of dots for the digits entered
/// (never the digits), round keys 0 to 9, a delete key, an optional
/// biometric key and a confirm button that works from [pinMinLength]
/// digits.
///
/// Screen readers hear "Đã nhập 3 trên 6" when a digit is added or deleted,
/// never the digits; each key is read by its digit. On the web a PIN field
/// is shown as well, which takes typing, pasting and the password manager
/// (UX-DR272, an assumption).
///
/// The pad empties itself once [onSubmit] has completed. [errorText] shows
/// under the dots with an icon, so an error never shows by colour alone.
class PinPad extends StatefulWidget {
  /// Creates a PIN pad.
  const new({
    super.key,
    required this.title,
    required this.onSubmit,
    this.errorText,
    this.onBiometric,
    this.enabled = true,
    this.confirmLabel,
  });

  /// What the user is asked to enter.
  final String title;

  /// Called with the 4 to 6 digits entered when the user confirms.
  final Future<void> Function(String pin) onSubmit;

  /// An error shown under the dots, or `null`.
  final String? errorText;

  /// Called when the biometric key is tapped; no key when `null`.
  final VoidCallback? onBiometric;

  /// Whether keys work; `false` while the lock makes the user wait.
  final bool enabled;

  /// The text of the confirm button, "Xác nhận" by default.
  final String? confirmLabel;

  @override
  State<PinPad> createState() => _PinPadState();
}

class _PinPadState extends State<PinPad> {
  final TextEditingController _controller = TextEditingController();
  bool _submitting = false;

  String get _pin => _controller.text;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_changed);
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_changed)
      ..dispose();
    super.dispose();
  }

  void _changed() => setState(() {});

  void _add(String digit) {
    if (!widget.enabled || _submitting || _pin.length >= pinMaxLength) return;
    _controller.text = _pin + digit;
  }

  void _delete() {
    if (!widget.enabled || _submitting || _pin.isEmpty) return;
    _controller.text = _pin.substring(0, _pin.length - 1);
  }

  Future<void> _submit() async {
    final pin = _pin;
    if (!widget.enabled || _submitting || !isValidPin(pin)) return;
    setState(() => _submitting = true);
    try {
      await widget.onSubmit(pin);
    } finally {
      if (mounted) {
        _controller.clear();
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final error = widget.errorText;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          header: true,
          child: Text(
            widget.title,
            textAlign: TextAlign.center,
            style: AppTypography.headlineSm.copyWith(color: colors.onSurface),
          ),
        ),
        const SizedBox(height: AppSpacing.spaceLg),
        Semantics(
          key: const ValueKey('pin-pad-count'),
          liveRegion: true,
          label: l10n.pinPadEntered(_pin.length, pinMaxLength),
          child: ExcludeSemantics(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < pinMaxLength; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.spaceXs,
                    ),
                    child: _Dot(filled: i < _pin.length),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.spaceSm),
        SizedBox(
          height: 40,
          child: error == null
              ? null
              : Semantics(
                  key: const ValueKey('pin-pad-error'),
                  liveRegion: true,
                  child: FieldError(message: error),
                ),
        ),
        if (kIsWeb)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.spaceMd),
            child: SizedBox(
              width: 240,
              child: TextField(
                key: const ValueKey('pin-pad-field'),
                controller: _controller,
                enabled: widget.enabled && !_submitting,
                obscureText: true,
                keyboardType: TextInputType.number,
                autofillHints: const [AutofillHints.password],
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(pinMaxLength),
                ],
                onSubmitted: (_) => _submit(),
                decoration: InputDecoration(labelText: l10n.pinPadFieldLabel),
              ),
            ),
          ),
        for (final row in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.spaceSmMd),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final digit in row)
                  _Key(
                    keyId: 'pin-key-$digit',
                    label: digit,
                    onTap: () => _add(digit),
                    child: Text(digit),
                  ),
              ],
            ),
          ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.onBiometric case final onBiometric?)
              _Key(
                keyId: 'pin-key-biometric',
                label: l10n.pinPadBiometricKey,
                onTap: onBiometric,
                child: const Icon(Symbols.fingerprint_rounded),
              )
            else
              const SizedBox.square(
                dimension: pinPadKeySize + 2 * AppSpacing.spaceXs,
              ),
            _Key(
              keyId: 'pin-key-0',
              label: '0',
              onTap: () => _add('0'),
              child: const Text('0'),
            ),
            _Key(
              keyId: 'pin-key-delete',
              label: l10n.pinPadDelete,
              onTap: _delete,
              child: const Icon(Symbols.backspace_rounded),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.spaceMd),
        FilledButton(
          key: const ValueKey('pin-pad-confirm'),
          onPressed: widget.enabled && !_submitting && isValidPin(_pin)
              ? _submit
              : null,
          child: Text(widget.confirmLabel ?? l10n.pinPadConfirm),
        ),
      ],
    );
  }
}

/// A dot of the row of entered digits: filled once a digit was entered,
/// an outline before.
class _Dot extends StatelessWidget {
  const new({required this.filled});

  final bool filled;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      width: pinPadDotSize,
      height: pinPadDotSize,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: filled ? colors.onSurface : null,
        border: Border.all(color: filled ? colors.onSurface : colors.outline),
      ),
    );
  }
}

/// A round key (DESIGN `pin-pad` `keyBackground`, `keyForeground`,
/// `keyTypography`), read by [label].
class _Key extends StatelessWidget {
  const new({
    required this.keyId,
    required this.label,
    required this.onTap,
    required this.child,
  });

  final String keyId;
  final String label;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.spaceXs),
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: Material(
          key: ValueKey(keyId),
          color: colors.surfaceContainer,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox.square(
              dimension: pinPadKeySize,
              child: Center(
                child: DefaultTextStyle.merge(
                  style: AppTypography.headlineMd.copyWith(
                    color: colors.onSurface,
                  ),
                  child: IconTheme.merge(
                    data: IconThemeData(color: colors.onSurface),
                    child: child,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
