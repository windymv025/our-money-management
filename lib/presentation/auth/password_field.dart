import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/field_error.dart';

/// Shows [message] as a DESIGN `field-error` under a text field.
Widget fieldErrorBuilder(BuildContext context, String message) =>
    FieldError(message: message);

/// The email field of the sign-in screens (DESIGN `text-field`): email
/// keyboard, autofill and paste allowed, no autocorrect or suggestions.
class EmailField extends StatelessWidget {
  /// Creates the email field.
  const new({
    super.key,
    required this.controller,
    this.enabled = true,
    this.validator,
    this.forceErrorText,
    this.onChanged,
    this.onSubmitted,
    this.textInputAction = TextInputAction.next,
  });

  /// Holds the typed email.
  final TextEditingController controller;

  /// Whether the field takes input.
  final bool enabled;

  /// Checks the email before it is sent.
  final FormFieldValidator<String>? validator;

  /// An error from the server to show under the field.
  final String? forceErrorText;

  /// Called on every change.
  final ValueChanged<String>? onChanged;

  /// Called when the keyboard action is pressed.
  final ValueChanged<String>? onSubmitted;

  /// The keyboard action.
  final TextInputAction textInputAction;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      enabled: enabled,
      decoration: InputDecoration(
        labelText: AppLocalizations.of(context).authEmailLabel,
      ),
      keyboardType: TextInputType.emailAddress,
      textInputAction: textInputAction,
      autofillHints: const [AutofillHints.email],
      autocorrect: false,
      enableSuggestions: false,
      validator: validator,
      forceErrorText: forceErrorText,
      errorBuilder: fieldErrorBuilder,
      onChanged: onChanged,
      onFieldSubmitted: onSubmitted,
    );
  }
}

/// A password field (DESIGN `text-field`) with a show/hide button.
///
/// Autofill and paste stay on, so a password manager works; autocorrect and
/// suggestions are off. [newPassword] asks the password manager for a new
/// password instead of a saved one.
class PasswordField extends StatefulWidget {
  /// Creates the password field.
  const new({
    super.key,
    required this.controller,
    this.newPassword = false,
    this.enabled = true,
    this.helperText,
    this.validator,
    this.forceErrorText,
    this.onChanged,
    this.onSubmitted,
  });

  /// Holds the typed password.
  final TextEditingController controller;

  /// Whether this is a new password (create account).
  final bool newPassword;

  /// Whether the field takes input.
  final bool enabled;

  /// Shown under the field before typing, such as the length rule.
  final String? helperText;

  /// Checks the password before it is sent.
  final FormFieldValidator<String>? validator;

  /// An error from the server to show under the field.
  final String? forceErrorText;

  /// Called on every change.
  final ValueChanged<String>? onChanged;

  /// Called when the keyboard action is pressed.
  final ValueChanged<String>? onSubmitted;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _obscured = true;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return TextFormField(
      controller: widget.controller,
      enabled: widget.enabled,
      obscureText: _obscured,
      decoration: InputDecoration(
        labelText: l10n.authPasswordLabel,
        helperText: widget.helperText,
        suffixIcon: IconButton(
          onPressed: () => setState(() => _obscured = !_obscured),
          tooltip: _obscured ? l10n.authShowPassword : l10n.authHidePassword,
          icon: Icon(
            _obscured
                ? Symbols.visibility_rounded
                : Symbols.visibility_off_rounded,
          ),
        ),
      ),
      textInputAction: TextInputAction.done,
      autofillHints: [
        if (widget.newPassword)
          AutofillHints.newPassword
        else
          AutofillHints.password,
      ],
      autocorrect: false,
      enableSuggestions: false,
      validator: widget.validator,
      forceErrorText: widget.forceErrorText,
      errorBuilder: fieldErrorBuilder,
      onChanged: widget.onChanged,
      onFieldSubmitted: widget.onSubmitted,
    );
  }
}
