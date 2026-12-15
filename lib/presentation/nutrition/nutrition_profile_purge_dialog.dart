import 'package:material_ui/material_ui.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/confirm_dialog.dart';
import 'package:our_money/presentation/theme/app_theme.dart';

/// Key of the field where the profile name is typed.
const ValueKey<String> mealsProfilePurgeNameKey = ValueKey(
  'meals-profile-purge-name',
);

/// Key of the confirm button of the purge dialog.
const ValueKey<String> mealsProfilePurgeConfirmKey = ValueKey(
  'meals-profile-purge-confirm',
);

/// Whether [typed] confirms the purge of the profile named [name]: the same
/// name, spaces at the ends ignored. An empty name never matches.
bool purgeNameMatches(String typed, String name) =>
    name.trim().isNotEmpty && typed.trim() == name.trim();

/// S66: asks for the exact name of the profile before it is deleted for good
/// (Story 23.4). "Huỷ" pops `false`; the confirm button stays off until the
/// name matches, then pops `true`.
class NutritionProfilePurgeDialog extends StatefulWidget {
  /// Creates the dialog for the profile named [profileName].
  const new({super.key, required this.profileName});

  /// The name to type.
  final String profileName;

  @override
  State<NutritionProfilePurgeDialog> createState() =>
      _NutritionProfilePurgeDialogState();
}

class _NutritionProfilePurgeDialogState
    extends State<NutritionProfilePurgeDialog> {
  final TextEditingController _typed = TextEditingController();

  @override
  void initState() {
    super.initState();
    _typed.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final matches = purgeNameMatches(_typed.text, widget.profileName);
    return ConfirmDialog(
      title: l10n.mealsProfilePurgeTitle,
      body: l10n.mealsProfilePurgeBody,
      status: TextField(
        key: mealsProfilePurgeNameKey,
        controller: _typed,
        autofocus: true,
        decoration: InputDecoration(labelText: l10n.mealsProfilePurgeNameLabel),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.commonCancel),
        ),
        TextButton(
          key: mealsProfilePurgeConfirmKey,
          style: TextButton.styleFrom(foregroundColor: colors.error),
          onPressed: matches ? () => Navigator.of(context).pop(true) : null,
          child: Text(l10n.mealsProfilePurgeConfirm),
        ),
      ],
    );
  }
}
