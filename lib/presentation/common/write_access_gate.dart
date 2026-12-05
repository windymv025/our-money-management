import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Builds a form that may write: [canWrite] tells whether the user still
/// has the permission, so the form turns its save button off when not.
typedef WriteAccessBuilder = Widget Function(
  BuildContext context,
  bool canWrite,
);

/// Keeps an open form on screen when the user loses the right to write
/// (UX-DR271), such as when the owner makes them a viewer while they type.
///
/// It reads the current household (`currentHouseholdProvider`): `canWrite`
/// is whether the user has [permission] there, `false` while there is no
/// household. When `false`, a band at the top says "Bạn không còn quyền ghi
/// — không lưu được" (`edit_off` icon on `surface-container-high`,
/// announced to screen readers); the form built by [builder] stays where it
/// is, so what the user typed is kept until they close it, and the form
/// turns its save button off. When the right comes back, the band goes.
///
/// The form fills the height the gate is given, under the band.
class WriteAccessGate extends ConsumerWidget {
  /// Creates the gate of [permission] around the form [builder] builds.
  const new({super.key, required this.permission, required this.builder});

  /// The permission the form needs to save.
  final HouseholdPermission permission;

  /// Builds the form, with whether it may save.
  final WriteAccessBuilder builder;

  static const Key _formKey = ValueKey('write-access-form');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canWrite = ref.watch(
      currentHouseholdProvider.select(
        (state) => state.value?.can(permission) ?? false,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!canWrite) const WriteAccessLostBand(),
        // Keyed, so the form keeps its element and state (text fields,
        // focus) whether the band shows or not.
        Expanded(key: _formKey, child: builder(context, canWrite)),
      ],
    );
  }
}

/// The band of a [WriteAccessGate] once the user cannot write: an
/// `edit_off` icon and "Bạn không còn quyền ghi — không lưu được"
/// (`body-md`, `on-surface`) on `surface-container-high`, announced to
/// screen readers when it appears.
class WriteAccessLostBand extends StatelessWidget {
  /// Creates the band.
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Semantics(
      liveRegion: true,
      container: true,
      child: ColoredBox(
        color: colors.surfaceContainerHigh,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.spaceMd,
            vertical: AppSpacing.spaceSm,
          ),
          child: Row(
            children: [
              ExcludeSemantics(
                child: Icon(
                  Symbols.edit_off_rounded,
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: AppSpacing.spaceSm),
              Expanded(
                child: Text(
                  AppLocalizations.of(context).writeAccessLost,
                  style: AppTypography.bodyMd.copyWith(color: colors.onSurface),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
