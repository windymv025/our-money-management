import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:our_money/app/page_reload.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/presentation/theme/app_colors.dart';

/// The app's `ProviderScope` with [overrides] around [child], which it can
/// throw away and build again: it overrides [appRestarterProvider] (an
/// [AppRestarter]), so the app can be restarted once a membership ended
/// and the Firestore cache must be cleared (AD-15, Story 2.7).
///
/// A restart, in order:
///
/// 1. drops the `ProviderScope`, so every provider is disposed and every
///    listener closes, and paints only a plain background (the `surface`
///    colour of the device's brightness);
/// 2. waits for a frame, then awaits `whileStopped` (such as
///    `LocalDataRepository.clear`: `terminate`, then `clearPersistence`);
/// 3. on web ([isWeb]) calls [reload], since a terminated Firestore web
///    instance cannot be used again; elsewhere builds a new `ProviderScope`
///    (a new key, the same [overrides]).
///
/// One restart runs at a time: a call while one runs waits for it and
/// does nothing more. A `whileStopped` that throws does not stop the
/// restart.
class AppRestartScope extends StatefulWidget {
  /// Creates the scope of [child] with [overrides]; [isWeb] defaults to
  /// [kIsWeb] and [reload] to [reloadPage].
  const new({
    super.key,
    required this.overrides,
    required this.child,
    this.isWeb = kIsWeb,
    this.reload = reloadPage,
  });

  /// The overrides of every `ProviderScope` it builds.
  final List<Override> overrides;

  /// The app, below the `ProviderScope`.
  final Widget child;

  /// Whether the app runs on web, where a restart reloads the page.
  final bool isWeb;

  /// Reloads the web page.
  final void Function() reload;

  @override
  State<AppRestartScope> createState() => _AppRestartScopeState();
}

class _AppRestartScopeState extends State<AppRestartScope> {
  Key _scopeKey = UniqueKey();
  bool _stopped = false;
  Future<void>? _running;

  Future<void> _restart(Future<void> Function() whileStopped) {
    final running = _running;
    if (running != null) return running;
    final restart = _run(whileStopped);
    _running = restart;
    return restart.whenComplete(() {
      if (identical(_running, restart)) _running = null;
    });
  }

  Future<void> _run(Future<void> Function() whileStopped) async {
    if (!mounted) return;
    setState(() => _stopped = true);
    // The frame that drops the scope, and with it every listener.
    await WidgetsBinding.instance.endOfFrame;
    try {
      await whileStopped();
    } on Object {
      // `LocalDataRepository.clear` never throws by contract; the app
      // starts again whatever happens.
    }
    if (widget.isWeb) {
      widget.reload();
      return;
    }
    if (!mounted) return;
    setState(() {
      _stopped = false;
      _scopeKey = UniqueKey();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_stopped) {
      final dark =
          MediaQuery.maybePlatformBrightnessOf(context) == Brightness.dark;
      return ColoredBox(
        color: (dark ? AppColors.defaultDark : AppColors.defaultLight).surface,
        child: const SizedBox.expand(),
      );
    }
    return ProviderScope(
      key: _scopeKey,
      overrides: [
        ...widget.overrides,
        appRestarterProvider.overrideWithValue(_restart),
      ],
      child: widget.child,
    );
  }
}
