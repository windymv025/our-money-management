import 'package:flutter/foundation.dart' show immutable, kIsWeb;
import 'package:our_money/app/flavor.dart';

/// Firebase project ID used with the Emulator Suite.
///
/// The `demo-` prefix tells the Firebase SDKs and the Emulator that no real
/// project exists, so nothing can reach `dev` or `prod` and CI needs no
/// credentials.
const String emulatorProjectId = 'demo-ourmoney';

/// Shift added to every Emulator port, from
/// `--dart-define=EMULATOR_PORT_OFFSET=<n>` (default 0).
///
/// A second automation lane on the same machine runs its own Emulator Suite
/// with every port one higher (`tool/automation/run_epic.sh`, `LANE=1`), and
/// its app builds pass `EMULATOR_PORT_OFFSET=1`. Normal builds never set it.
const int emulatorPortOffset = int.fromEnvironment('EMULATOR_PORT_OFFSET');

/// Ports of the Emulator Suite, the same as in `firebase.json`, plus
/// [emulatorPortOffset].
abstract final class EmulatorPorts {
  /// Auth emulator.
  static const int auth = 9099 + emulatorPortOffset;

  /// Firestore emulator.
  static const int firestore = 8080 + emulatorPortOffset;

  /// Functions emulator.
  static const int functions = 5001 + emulatorPortOffset;

  /// Storage emulator.
  static const int storage = 9199 + emulatorPortOffset;
}

/// Emulator host the Android emulator uses to reach the development machine.
const String androidEmulatorHost = '10.0.2.2';

/// Emulator host on web, where the browser runs on the development machine.
const String webEmulatorHost = 'localhost';

/// Which backend the app talks to: the Firebase project of [flavor], or the
/// Emulator Suite at [emulatorHost].
@immutable
final class BackendTarget {
  /// Targets the real Firebase project of [flavor].
  const new project(this.flavor) : emulatorHost = null;

  /// Targets the Emulator Suite at [emulatorHost]. Only the `dev` flavor may
  /// use the Emulator.
  const new emulator({required this.emulatorHost}) : flavor = Flavor.dev;

  /// The flavor of the build.
  final Flavor flavor;

  /// Host of the Emulator Suite, or `null` when the real project is used.
  final String? emulatorHost;

  /// Whether the Emulator Suite is used instead of a real project.
  bool get usesEmulator => emulatorHost != null;

  @override
  bool operator ==(Object other) =>
      other is BackendTarget &&
      other.flavor == flavor &&
      other.emulatorHost == emulatorHost;

  @override
  int get hashCode => Object.hash(flavor, emulatorHost);

  @override
  String toString() => usesEmulator
      ? 'BackendTarget.emulator($emulatorHost)'
      : 'BackendTarget.project(${flavor.name})';
}

const String _useEmulatorDefine = String.fromEnvironment('USE_EMULATOR');
const String _emulatorHostDefine = String.fromEnvironment('EMULATOR_HOST');

/// Returns the backend target of this build for [flavor], from the
/// `--dart-define=USE_EMULATOR=true` and `EMULATOR_HOST` values.
///
/// Throws a [StateError] for `prod` with the Emulator flag, or for a flag
/// value other than `true` or `false`.
BackendTarget currentBackendTarget(Flavor flavor) => resolveBackendTarget(
  flavor: flavor,
  useEmulator: _useEmulatorDefine,
  emulatorHost: _emulatorHostDefine,
  isWeb: kIsWeb,
);

/// Resolves the backend target from [flavor], the `USE_EMULATOR` value
/// [useEmulator] and the `EMULATOR_HOST` value [emulatorHost].
///
/// Without a host, the Emulator is reached at `10.0.2.2` on Android and at
/// `localhost` on web ([isWeb]).
BackendTarget resolveBackendTarget({
  required Flavor flavor,
  required String? useEmulator,
  required String? emulatorHost,
  required bool isWeb,
}) {
  final flag = useEmulator?.trim().toLowerCase() ?? '';
  final bool emulator;
  switch (flag) {
    case '':
    case 'false':
      emulator = false;
    case 'true':
      emulator = true;
    default:
      throw StateError(
        'Unknown USE_EMULATOR value "$useEmulator". Expected true or false.',
      );
  }
  if (!emulator) return BackendTarget.project(flavor);
  if (flavor != Flavor.dev) {
    throw StateError(
      'USE_EMULATOR=true is only allowed with the dev flavor, not '
      '${flavor.name}.',
    );
  }
  final host = emulatorHost?.trim() ?? '';
  return BackendTarget.emulator(
    emulatorHost: host.isNotEmpty
        ? host
        : (isWeb ? webEmulatorHost : androidEmulatorHost),
  );
}
