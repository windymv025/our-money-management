import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/app/flavor.dart';
import 'package:our_money/services/backend_target.dart';

void main() {
  group('resolveBackendTarget', () {
    BackendTarget resolve(
      Flavor flavor, {
      String? useEmulator,
      String? host,
      bool isWeb = false,
    }) => resolveBackendTarget(
      flavor: flavor,
      useEmulator: useEmulator,
      emulatorHost: host,
      isWeb: isWeb,
    );

    test('dev without the flag uses the dev project', () {
      final target = resolve(Flavor.dev);

      expect(target, const BackendTarget.project(Flavor.dev));
      expect(target.usesEmulator, isFalse);
      expect(target.emulatorHost, isNull);
    });

    test('prod without the flag uses the prod project', () {
      expect(resolve(Flavor.prod), const BackendTarget.project(Flavor.prod));
      expect(
        resolve(Flavor.prod, useEmulator: '', isWeb: true),
        const BackendTarget.project(Flavor.prod),
      );
    });

    test('USE_EMULATOR=false keeps the real project', () {
      expect(
        resolve(Flavor.dev, useEmulator: 'false'),
        const BackendTarget.project(Flavor.dev),
      );
      expect(
        resolve(Flavor.prod, useEmulator: ' FALSE '),
        const BackendTarget.project(Flavor.prod),
      );
    });

    test('dev with the flag uses the Emulator at 10.0.2.2 on Android', () {
      final target = resolve(Flavor.dev, useEmulator: 'true');

      expect(target.usesEmulator, isTrue);
      expect(target.flavor, Flavor.dev);
      expect(target.emulatorHost, '10.0.2.2');
    });

    test('dev with the flag uses the Emulator at localhost on web', () {
      expect(
        resolve(Flavor.dev, useEmulator: 'true', isWeb: true).emulatorHost,
        'localhost',
      );
    });

    test('EMULATOR_HOST overrides the default host', () {
      expect(
        resolve(
          Flavor.dev,
          useEmulator: 'TRUE',
          host: ' 192.168.1.5 ',
        ).emulatorHost,
        '192.168.1.5',
      );
      expect(
        resolve(Flavor.dev, useEmulator: 'true', host: '  ').emulatorHost,
        '10.0.2.2',
      );
    });

    test('EMULATOR_HOST alone does not turn the Emulator on', () {
      expect(
        resolve(Flavor.dev, host: 'localhost'),
        const BackendTarget.project(Flavor.dev),
      );
    });

    test('prod with the flag throws a StateError', () {
      expect(
        () => resolve(Flavor.prod, useEmulator: 'true'),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('only allowed with the dev flavor'),
          ),
        ),
      );
      expect(
        () => resolve(Flavor.prod, useEmulator: 'true', isWeb: true),
        throwsStateError,
      );
    });

    test('an unknown flag value throws a StateError', () {
      expect(
        () => resolve(Flavor.dev, useEmulator: 'yes'),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('Unknown USE_EMULATOR value "yes"'),
          ),
        ),
      );
    });
  });

  test('the Emulator project and ports match firebase.json', () {
    // Unit tests run without EMULATOR_PORT_OFFSET.
    expect(emulatorPortOffset, 0);
    expect(emulatorProjectId, 'demo-ourmoney');
    expect(EmulatorPorts.auth, 9099);
    expect(EmulatorPorts.firestore, 8080);
    expect(EmulatorPorts.functions, 5001);
    expect(EmulatorPorts.storage, 9199);

    final emulators =
        (jsonDecode(File('firebase.json').readAsStringSync())
                as Map<String, Object?>)['emulators']!
            as Map<String, Object?>;
    int portOf(String name) =>
        (emulators[name]! as Map<String, Object?>)['port']! as int;
    expect(portOf('auth'), EmulatorPorts.auth);
    expect(portOf('firestore'), EmulatorPorts.firestore);
    expect(portOf('functions'), EmulatorPorts.functions);
    expect(portOf('storage'), EmulatorPorts.storage);
  });

  test('currentBackendTarget without dart-defines uses the real project', () {
    // Unit tests run without USE_EMULATOR.
    expect(
      currentBackendTarget(Flavor.dev),
      const BackendTarget.project(Flavor.dev),
    );
  });

  test('toString names the target', () {
    expect(
      const BackendTarget.project(Flavor.prod).toString(),
      'BackendTarget.project(prod)',
    );
    expect(
      const BackendTarget.emulator(emulatorHost: 'localhost').toString(),
      'BackendTarget.emulator(localhost)',
    );
  });
}
