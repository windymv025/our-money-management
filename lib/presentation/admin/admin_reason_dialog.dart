import 'package:material_ui/material_ui.dart';
import 'package:our_money/domain/admin/admin_user.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/confirm_dialog.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The longest reason an admin action takes (the server's limit).
const int adminReasonMaxLength = 200;

/// Key of the reason field.
const Key adminReasonFieldKey = ValueKey('admin-reason-field');

/// Key of the confirm button.
const Key adminReasonConfirmKey = ValueKey('admin-reason-confirm');

/// Key of the cancel button.
const Key adminReasonCancelKey = ValueKey('admin-reason-cancel');

/// Key of the duration choice [duration].
Key adminGrantDurationKey(AdminGrantDuration duration) =>
    ValueKey('admin-grant-duration-${duration.name}');

/// What the admin typed in an [AdminReasonDialog].
typedef AdminReasonInput = ({String reason, AdminGrantDuration? duration});

/// Whether [reason] can be sent: not only spaces, 200 characters at most.
bool isUsableAdminReason(String reason) =>
    reason.trim().isNotEmpty &&
    reason.trim().runes.length <= adminReasonMaxLength;

/// The `confirm-dialog` of an admin action (UX-DR478): the [title], the
/// [body], a required reason (200 characters at most) and, with
/// [askDuration], the choices 1, 3, 12 months or lifetime. Confirming is off
/// until the reason is usable. Pops an [AdminReasonInput], or `null` on
/// cancel.
class AdminReasonDialog extends StatefulWidget {
  /// Creates the dialog.
  const new({
    super.key,
    required this.title,
    required this.body,
    this.askDuration = false,
  });

  /// The action, for example "Khoá tài khoản".
  final String title;

  /// What the action does.
  final String body;

  /// Whether to ask for a [AdminGrantDuration] too.
  final bool askDuration;

  @override
  State<AdminReasonDialog> createState() => _AdminReasonDialogState();
}

class _AdminReasonDialogState extends State<AdminReasonDialog> {
  final TextEditingController _reason = TextEditingController();
  AdminGrantDuration _duration = AdminGrantDuration.month1;

  @override
  void initState() {
    super.initState();
    _reason.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  String _durationLabel(AppLocalizations l10n, AdminGrantDuration value) =>
      switch (value) {
        AdminGrantDuration.month1 => l10n.adminGrantMonths(1),
        AdminGrantDuration.month3 => l10n.adminGrantMonths(3),
        AdminGrantDuration.month12 => l10n.adminGrantMonths(12),
        AdminGrantDuration.lifetime => l10n.adminGrantLifetime,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ConfirmDialog(
      title: widget.title,
      body: widget.body,
      status: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.askDuration) ...[
            Text(l10n.adminDurationLabel),
            const SizedBox(height: AppSpacing.spaceSm),
            Wrap(
              spacing: AppSpacing.spaceSm,
              runSpacing: AppSpacing.spaceSm,
              children: [
                for (final value in AdminGrantDuration.values)
                  ChoiceChip(
                    key: adminGrantDurationKey(value),
                    label: Text(_durationLabel(l10n, value)),
                    selected: _duration == value,
                    onSelected: (_) => setState(() => _duration = value),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.spaceMd),
          ],
          TextField(
            key: adminReasonFieldKey,
            controller: _reason,
            autofocus: true,
            maxLength: adminReasonMaxLength,
            maxLines: 3,
            minLines: 1,
            decoration: InputDecoration(labelText: l10n.adminReasonLabel),
          ),
        ],
      ),
      actions: [
        TextButton(
          key: adminReasonCancelKey,
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          key: adminReasonConfirmKey,
          onPressed: isUsableAdminReason(_reason.text)
              ? () => Navigator.of(context).pop<AdminReasonInput>((
                  reason: _reason.text.trim(),
                  duration: widget.askDuration ? _duration : null,
                ))
              : null,
          child: Text(widget.title),
        ),
      ],
    );
  }
}
