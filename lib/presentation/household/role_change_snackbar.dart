import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart' show recordBlockedNoticeProvider;
import 'package:our_money/domain/household/role_change.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/household/household_identity.dart'
    show roleLabel;

/// Tells the user, anywhere in the app, that their role in the household
/// shown changed while it was open: a snackbar `Vai trò của bạn giờ là
/// {role}` that replaces the one showing.
///
/// It listens to `currentHouseholdProvider` and asks [roleChangeOf] about
/// the household each state holds, kept through a reload or an error, or
/// `null` while there is none: only a new role in the same household
/// counts, whatever its reason (the owner changed it, or the user received
/// or handed over ownership), also when it arrives right after a reload.
/// Switching households and the first load say nothing. The screens follow
/// the new role by themselves. It also says "Vai trò Người xem không ghi
/// được Giao dịch" when the router refused the record form to a viewer or a
/// Recorder whose writes are locked.
///
/// Put it in `MaterialApp.router(builder:)`, under the app's
/// `ScaffoldMessenger`; [child] is shown as it is.
class RoleChangeSnackbar extends ConsumerWidget {
  /// Creates the listener around [child].
  const new({super.key, required this.child});

  /// The rest of the app.
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(currentHouseholdProvider, (previous, next) {
      final role = roleChangeOf(previous?.value, next.value);
      if (role == null) return;
      final messenger = ScaffoldMessenger.maybeOf(context);
      if (messenger == null) return;
      final l10n = AppLocalizations.of(context);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(l10n.yourRoleChanged(roleLabel(l10n, role)))),
        );
    });
    // The router sent a viewer from the record form to the book (Story 12.2).
    // ignore: cascade_invocations
    ref.listen(recordBlockedNoticeProvider, (_, _) {
      final messenger = ScaffoldMessenger.maybeOf(context);
      if (messenger == null) return;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).viewerCannotRecord),
          ),
        );
    });
    return child;
  }
}
