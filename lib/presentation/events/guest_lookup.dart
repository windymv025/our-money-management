import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/events/guest_list.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/events/events_providers.dart';
import 'package:our_money/presentation/events/grouped_rows_sliver.dart';
import 'package:our_money/presentation/events/guest_labels.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';
import 'package:our_money/presentation/theme/focus_ring.dart';

/// The guest lookup box of S48 (Story 15.4): a name typed here, without case
/// or diacritics, finds the guests of every event that is not deleted, to
/// see what they gave before when it is time to give back.
class GuestLookupBox extends ConsumerStatefulWidget {
  /// Creates the box.
  const new({super.key});

  @override
  ConsumerState<GuestLookupBox> createState() => _GuestLookupBoxState();
}

class _GuestLookupBoxState extends ConsumerState<GuestLookupBox> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: ref.read(guestLookupQueryProvider),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final query = ref.watch(guestLookupQueryProvider);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.spaceSm),
      child: TextField(
        key: const ValueKey('events-lookup'),
        controller: _controller,
        onChanged: (text) =>
            ref.read(guestLookupQueryProvider.notifier).set(text),
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          labelText: l10n.eventsLookupHint,
          prefixIcon: const Icon(Symbols.person_search_rounded),
          suffixIcon: query.isEmpty
              ? null
              : IconButton(
                  key: const ValueKey('events-lookup-clear'),
                  tooltip: l10n.eventsLookupClear,
                  onPressed: () {
                    _controller.clear();
                    ref.read(guestLookupQueryProvider.notifier).set('');
                  },
                  icon: const Icon(Symbols.close_rounded),
                ),
        ),
      ),
    );
  }
}

/// The results of the guest lookup as a lazy group; a line says so when
/// nothing matches.
class GuestLookupResults extends ConsumerWidget {
  /// Creates the results.
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final hits = ref.watch(guestLookupHitsProvider);
    final language = ref.watch(appLanguageProvider);
    final goldNames = ref.watch(householdGoldNamesProvider);
    if (hits.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.spaceMd),
          child: Text(
            l10n.eventsLookupEmpty,
            key: const ValueKey('events-lookup-empty'),
            style: AppTypography.bodyMd.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
      );
    }
    return GroupedRowsSliver(
      count: hits.length,
      idOf: (index) => hits[index].guest.id,
      rowBuilder: (context, index) => GuestLookupRow(
        key: ValueKey('events-lookup-hit-${hits[index].guest.id}'),
        hit: hits[index],
        language: language,
        goldNames: goldNames,
      ),
    );
  }
}

/// One result of the lookup: "Nguyễn Văn An · Bạn chú rể — mừng 500.000 ₫ ở
/// Cưới Hà (20/03/2027)". A tap opens S49 on the Khách mời tab filtered by
/// the name.
class GuestLookupRow extends StatelessWidget {
  /// Creates the row of [hit].
  const new({
    super.key,
    required this.hit,
    required this.language,
    this.goldNames = const {},
  });

  /// The names of the Household gold types by code.
  final Map<String, String> goldNames;

  /// The guest and its event.
  final GuestLookupHit hit;

  /// The language of the amounts and dates.
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final guest = hit.guest;
    final event = hit.event;
    final inKind = guest.giftInKind;
    final money = formatMoney(guest.gift, language);
    final gold = guest.giftGold;
    final withGold = gold == null
        ? money
        : l10n.eventsLookupInKind(
            money,
            guestGoldText(l10n, language, gold, goldNames[gold.currency]),
          );
    final gift = inKind == null || inKind.isEmpty
        ? withGold
        : l10n.eventsLookupInKind(withGold, inKind);
    final date = formatDay(
      event.startsOn.year,
      event.startsOn.month,
      event.startsOn.day,
      language,
    );
    final text = guest.relation.isEmpty
        ? l10n.eventsLookupHitNoRelation(guest.name, gift, event.name, date)
        : l10n.eventsLookupHit(
            guest.name,
            guest.relation,
            gift,
            event.name,
            date,
          );
    const radius = BorderRadius.all(Radius.circular(AppRadius.base));
    void open() => unawaited(
      context.push<void>(
        AppRoutes.eventDetail(event.id, guestQuery: guest.name),
      ),
    );
    return Semantics(
      button: true,
      label: text,
      onTap: open,
      excludeSemantics: true,
      child: FocusRing(
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: open,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppSpacing.minTouchTarget,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.spaceMd,
                vertical: AppSpacing.spaceSm,
              ),
              child: Text(
                text,
                style: AppTypography.bodyMd.copyWith(color: colors.onSurface),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
