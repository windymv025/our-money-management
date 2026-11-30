import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/services.dart'
    show MissingPluginException, PlatformException;
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/services/connectivity_service.dart';
import 'package:our_money/services/impl/connectivity/connectivity_plus_service.dart';

/// Answers [checkConnectivity] with [current] (or throws [checkError]) and
/// sends what is added to [changes].
class _FakeConnectivity implements Connectivity {
  List<ConnectivityResult> current = const [ConnectivityResult.wifi];
  Exception? checkError;
  final StreamController<List<ConnectivityResult>> changes =
      StreamController.broadcast();
  int listens = 0;

  @override
  Future<List<ConnectivityResult>> checkConnectivity() async {
    final error = checkError;
    if (error != null) throw error;
    return current;
  }

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged {
    listens++;
    return changes.stream;
  }
}

void main() {
  group('isOnlineFrom', () {
    final cases = <List<ConnectivityResult>, bool>{
      const [ConnectivityResult.wifi]: true,
      const [ConnectivityResult.mobile]: true,
      const [ConnectivityResult.vpn]: true,
      const [ConnectivityResult.ethernet]: true,
      const [ConnectivityResult.none]: false,
      const [ConnectivityResult.none, ConnectivityResult.none]: false,
      const <ConnectivityResult>[]: true,
      const [ConnectivityResult.none, ConnectivityResult.wifi]: true,
    };
    for (final MapEntry(key: results, value: online) in cases.entries) {
      test('$results is ${online ? 'online' : 'offline'}', () {
        expect(isOnlineFrom(results), online);
      });
    }
  });

  group('ConnectivityPlusService', () {
    late _FakeConnectivity connectivity;
    late ConnectivityService service;

    setUp(() {
      connectivity = _FakeConnectivity();
      service = ConnectivityPlusService(connectivity: connectivity);
    });

    test('isOnline follows the plugin', () async {
      expect(await service.isOnline(), isTrue);
      connectivity.current = const [ConnectivityResult.none];
      expect(await service.isOnline(), isFalse);
    });

    test('isOnline is true when the plugin fails', () async {
      connectivity.checkError = PlatformException(code: 'broken');
      expect(await service.isOnline(), isTrue);
    });

    test(
      'watchOnline gives the current value first, then each change once',
      () async {
        connectivity.current = const [ConnectivityResult.none];
        final values = <bool>[];
        final subscription = service.watchOnline().listen(values.add);
        await pumpEventQueue();
        connectivity.changes
          ..add(const [ConnectivityResult.none])
          ..add(const [ConnectivityResult.wifi])
          ..add(const [ConnectivityResult.mobile])
          ..add(const [ConnectivityResult.none]);
        await pumpEventQueue();
        await subscription.cancel();

        expect(values, [false, true, false]);
      },
    );

    test('watchOnline never fails: a plugin error counts as online', () async {
      connectivity.current = const [ConnectivityResult.none];
      final values = <bool>[];
      Object? failure;
      final subscription = service.watchOnline().listen(
        values.add,
        onError: (Object error) => failure = error,
      );
      await pumpEventQueue();
      connectivity.changes.addError(PlatformException(code: 'broken'));
      await pumpEventQueue();
      await subscription.cancel();

      expect(values, [false, true]);
      expect(failure, isNull);
    });

    test('watchOnline starts online when the first check fails', () async {
      connectivity.checkError = PlatformException(code: 'broken');
      final values = <bool>[];
      final subscription = service.watchOnline().listen(values.add);
      await pumpEventQueue();
      connectivity.changes.add(const [ConnectivityResult.none]);
      await pumpEventQueue();
      await subscription.cancel();

      expect(values, [true, false]);
    });

    test('without the plugin, watchOnline gives true once and listens to '
        'nothing', () async {
      connectivity.checkError = MissingPluginException();

      expect(await service.watchOnline().toList(), [true]);
      expect(connectivity.listens, 0);
    });
  });

  test('AlwaysOnlineConnectivityService is always online', () async {
    const service = AlwaysOnlineConnectivityService();
    expect(await service.isOnline(), isTrue);
    expect(await service.watchOnline().toList(), [true]);
  });
}
