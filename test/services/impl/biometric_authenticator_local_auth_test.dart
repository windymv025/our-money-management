import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_platform_interface/local_auth_platform_interface.dart';
import 'package:our_money/services/impl/biometric/biometric_authenticator_local_auth.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

/// A `local_auth` platform whose answers the test sets.
class _FakePlatform extends LocalAuthPlatform with MockPlatformInterfaceMixin {
  bool supported = true;
  List<BiometricType> enrolled = [BiometricType.fingerprint];
  bool confirms = true;
  bool throws = false;
  final List<AuthenticationOptions> options = [];
  final List<String> reasons = [];

  @override
  Future<bool> isDeviceSupported() async {
    if (throws) throw StateError('no platform');
    return supported;
  }

  @override
  Future<List<BiometricType>> getEnrolledBiometrics() async => enrolled;

  @override
  Future<bool> authenticate({
    required String localizedReason,
    required Iterable<AuthMessages> authMessages,
    AuthenticationOptions options = const AuthenticationOptions(),
  }) async {
    if (throws) throw StateError('no platform');
    this.options.add(options);
    reasons.add(localizedReason);
    return confirms;
  }
}

void main() {
  late _FakePlatform platform;
  late LocalAuthBiometricAuthenticator authenticator;

  setUp(() {
    platform = _FakePlatform();
    LocalAuthPlatform.instance = platform;
    authenticator = LocalAuthBiometricAuthenticator(LocalAuthentication());
  });

  test(
    'is available only with a supported device and enrolled biometrics',
    () async {
      expect(await authenticator.isAvailable(), isTrue);
      platform.enrolled = [];
      expect(await authenticator.isAvailable(), isFalse);
      platform
        ..enrolled = [BiometricType.fingerprint]
        ..supported = false;
      expect(await authenticator.isAvailable(), isFalse);
    },
  );

  test('asks for biometrics only, never the device PIN', () async {
    expect(await authenticator.authenticate(reason: 'Mở khoá'), isTrue);
    expect(platform.reasons, ['Mở khoá']);
    expect(platform.options.single.biometricOnly, isTrue);
  });

  test('a refusal is false', () async {
    platform.confirms = false;
    expect(await authenticator.authenticate(reason: 'x'), isFalse);
  });

  test('a platform error never throws', () async {
    platform.throws = true;
    expect(await authenticator.isAvailable(), isFalse);
    expect(await authenticator.authenticate(reason: 'x'), isFalse);
  });

  test('enroll needs nothing on the device; forget does nothing', () async {
    expect(await authenticator.enroll(), isTrue);
    await authenticator.forget();
  });
}
