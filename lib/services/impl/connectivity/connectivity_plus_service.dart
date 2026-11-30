import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/services.dart' show MissingPluginException;
import 'package:our_money/services/connectivity_service.dart';

/// Whether [results] (of `connectivity_plus`) mean the device is online:
/// `false` only when the list is not empty and holds nothing but
/// [ConnectivityResult.none]. An empty list (not known) counts as online.
bool isOnlineFrom(List<ConnectivityResult> results) =>
    results.isEmpty ||
    results.any((result) => result != ConnectivityResult.none);

/// [ConnectivityService] on `connectivity_plus`: the network interfaces on
/// Android, `navigator.onLine` and the `online`/`offline` events on web.
///
/// Any plugin error counts as online. Where the plugin does not exist (such
/// as widget tests), [watchOnline] gives `true` once and listens to
/// nothing more. [watchOnline] gives each value once ([Stream.distinct]).
class ConnectivityPlusService implements ConnectivityService {
  /// Creates the service; [connectivity] defaults to the plugin's single
  /// instance.
  new({Connectivity? connectivity}) : _connectivityOverride = connectivity;

  final Connectivity? _connectivityOverride;

  Connectivity get _connectivity => _connectivityOverride ?? Connectivity();

  @override
  Future<bool> isOnline() async {
    try {
      return isOnlineFrom(await _connectivity.checkConnectivity());
    } on Object {
      return true;
    }
  }

  @override
  Stream<bool> watchOnline() => _watch().distinct();

  Stream<bool> _watch() async* {
    bool online;
    try {
      online = isOnlineFrom(await _connectivity.checkConnectivity());
    } on MissingPluginException {
      // No plugin on this platform: nothing will ever change.
      yield true;
      return;
    } on Object {
      online = true;
    }
    yield online;
    Stream<List<ConnectivityResult>> changes;
    try {
      changes = _connectivity.onConnectivityChanged;
    } on Object {
      return;
    }
    yield* changes.transform(
      StreamTransformer<List<ConnectivityResult>, bool>.fromHandlers(
        handleData: (results, sink) => sink.add(isOnlineFrom(results)),
        // Not known any more: online, so nothing is blocked by mistake.
        handleError: (_, _, sink) => sink.add(true),
      ),
    );
  }
}
