import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/events/event_link.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Size of the icon of an [EventChip].
const double eventChipIconSize = 14;

/// The text an [EventChip] shows for [label]: the name, "(đã xoá)" after it
/// when the event is deleted.
String eventChipText(AppLocalizations l10n, EventLabel label) =>
    label.deleted ? l10n.recordEventDeletedName(label.name) : label.name;

/// What a screen reader says for [label].
String eventChipSpokenText(AppLocalizations l10n, EventLabel label) =>
    label.deleted
    ? l10n.eventChipSpokenDeleted(label.name)
    : l10n.eventChipSpoken(label.name);

/// Opens S49, the event [id], over the current screen.
void openEventDetail(BuildContext context, String id) =>
    context.push<void>(AppRoutes.eventDetail(id));

/// DESIGN `event-chip` (Story 15.3): a pill with the `celebration` icon and
/// the name of the event a transaction is linked to, in a transaction row.
/// A tap opens the event (S49); the chip of a deleted event reads "tên (đã
/// xoá)" and cannot be tapped. It shows nothing else of the event.
class EventChip extends StatelessWidget {
  /// Creates the chip of [label].
  const new(this.label, {super.key});

  /// The event the transaction is linked to.
  final EventLabel label;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final color = colors.onSurfaceVariant;
    final pill = DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerHigh,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.full)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: AppSpacing.space2xs,
          horizontal: AppSpacing.spaceSm,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Symbols.celebration_rounded,
              size: eventChipIconSize,
              color: color,
            ),
            const SizedBox(width: AppSpacing.space2xs),
            Flexible(
              child: Text(
                eventChipText(l10n, label),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.labelSm.copyWith(color: color),
              ),
            ),
          ],
        ),
      ),
    );
    return Semantics(
      key: ValueKey('event-chip-${label.id}'),
      button: !label.deleted,
      label: eventChipSpokenText(l10n, label),
      excludeSemantics: true,
      onTap: label.deleted ? null : () => openEventDetail(context, label.id),
      child: label.deleted
          ? pill
          : InkWell(
              borderRadius: const BorderRadius.all(
                Radius.circular(AppRadius.full),
              ),
              onTap: () => openEventDetail(context, label.id),
              child: pill,
            ),
    );
  }
}
