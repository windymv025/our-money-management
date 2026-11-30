import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';

/// Tells screen readers, once each time, that the device went offline
/// ("Offline · sẽ đồng bộ khi có mạng", the `offline-banner` text) or is
/// online again ("Đã có mạng"), from [isOnlineProvider].
///
/// The first value is announced only when it is offline; after that, every
/// change is announced exactly once, and a repeated value never. Visible
/// to nobody: [child] is shown as it is.
///
/// Placed once, in the `builder` of the app, so the announcement does not
/// depend on which screen shows the banner.
class ConnectivityAnnouncer extends ConsumerStatefulWidget {
  /// Creates the announcer around [child].
  const new({super.key, required this.child});

  /// The rest of the app.
  final Widget child;

  @override
  ConsumerState<ConnectivityAnnouncer> createState() =>
      _ConnectivityAnnouncerState();
}

class _ConnectivityAnnouncerState extends ConsumerState<ConnectivityAnnouncer> {
  /// The last value seen, `null` before the first.
  bool? _online;

  @override
  void initState() {
    super.initState();
    var starting = true;
    ref.listenManual(isOnlineProvider, (_, next) {
      final online = next.value;
      if (online == null) return;
      final previous = _online;
      _online = online;
      if (online == previous || (previous == null && online)) return;
      if (starting) {
        // Not built yet: no view or text direction to announce with.
        WidgetsBinding.instance.addPostFrameCallback((_) => _announce(online));
      } else {
        _announce(online);
      }
    }, fireImmediately: true);
    starting = false;
  }

  void _announce(bool online) {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    unawaited(
      SemanticsService.sendAnnouncement(
        View.of(context),
        online ? l10n.onlineAgainAnnouncement : l10n.offlineBanner,
        Directionality.of(context),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
