import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math';
import 'dart:typed_data';

import 'package:our_money/services/biometric_authenticator.dart';

@JS('navigator')
external _Navigator? get _navigator;

@JS('PublicKeyCredential')
external JSObject? get _publicKeyCredential;

@JS('localStorage')
external _Storage get _localStorage;

extension type _Navigator._(JSObject _) implements JSObject {
  external _Credentials? get credentials;
}

extension type _Credentials._(JSObject _) implements JSObject {
  external JSPromise<JSObject?> create(JSObject options);
  external JSPromise<JSObject?> get(JSObject options);
}

extension type _Storage._(JSObject _) implements JSObject {
  external String? getItem(String key);
  external void setItem(String key, String value);
  external void removeItem(String key);
}

/// The key of the credential the device made for the lock.
const String webAuthnCredentialKey = 'ourmoney.app_lock_credential';

/// The `BiometricAuthenticator` of the browser: WebAuthn with the
/// authenticator of the device (fingerprint, face, the device's own PIN)
/// where the browser has one. The credential never leaves the device and
/// nothing verifies it on a server: like the PIN, it only decides whether
/// the cover screen opens (AD-15).
BiometricAuthenticator createBiometricAuthenticator() =>
    WebAuthnBiometricAuthenticator();

/// [BiometricAuthenticator] over WebAuthn.
class WebAuthnBiometricAuthenticator implements BiometricAuthenticator {
  /// Creates the authenticator.
  new({Random? random}) : _random = random ?? Random.secure();

  final Random _random;

  Uint8List _bytes(int length) => Uint8List.fromList([
    for (var i = 0; i < length; i++) _random.nextInt(256),
  ]);

  JSObject _publicKeyOptions(Map<String, JSAny?> publicKey) {
    final options = JSObject();
    options['publicKey'] = _object(publicKey);
    return options;
  }

  JSObject _object(Map<String, JSAny?> fields) {
    final object = JSObject();
    for (final entry in fields.entries) {
      object[entry.key] = entry.value;
    }
    return object;
  }

  @override
  Future<bool> isAvailable() async {
    try {
      final credential = _publicKeyCredential;
      if (credential == null || _navigator?.credentials == null) return false;
      final result = await credential
          .callMethod<JSPromise<JSBoolean>>(
            'isUserVerifyingPlatformAuthenticatorAvailable'.toJS,
          )
          .toDart;
      return result.toDart;
    } on Object {
      return false;
    }
  }

  @override
  Future<bool> enroll() async {
    try {
      final credentials = _navigator?.credentials;
      if (credentials == null) return false;
      final algorithms = <JSAny?>[
        _object({'type': 'public-key'.toJS, 'alg': (-7).toJS}),
        _object({'type': 'public-key'.toJS, 'alg': (-257).toJS}),
      ].toJS;
      final created = await credentials
          .create(
            _publicKeyOptions({
              'challenge': _bytes(32).toJS,
              'rp': _object({'name': 'OurMoney'.toJS}),
              'user': _object({
                'id': _bytes(16).toJS,
                'name': 'ourmoney'.toJS,
                'displayName': 'OurMoney'.toJS,
              }),
              'pubKeyCredParams': algorithms,
              'authenticatorSelection': _object({
                'authenticatorAttachment': 'platform'.toJS,
                'userVerification': 'required'.toJS,
              }),
              'timeout': 60000.toJS,
            }),
          )
          .toDart;
      if (created == null) return false;
      final rawId = created['rawId'] as JSArrayBuffer?;
      if (rawId == null) return false;
      _localStorage.setItem(
        webAuthnCredentialKey,
        base64UrlEncode(rawId.toDart.asUint8List()),
      );
      return true;
    } on Object {
      return false;
    }
  }

  @override
  Future<bool> authenticate({required String reason}) async {
    try {
      final credentials = _navigator?.credentials;
      final stored = _localStorage.getItem(webAuthnCredentialKey);
      if (credentials == null || stored == null) return false;
      final id = base64Url.decode(stored);
      final allowed = <JSAny?>[
        _object({'type': 'public-key'.toJS, 'id': Uint8List.fromList(id).toJS}),
      ].toJS;
      final asserted = await credentials
          .get(
            _publicKeyOptions({
              'challenge': _bytes(32).toJS,
              'allowCredentials': allowed,
              'userVerification': 'required'.toJS,
              'timeout': 60000.toJS,
            }),
          )
          .toDart;
      return asserted != null;
    } on Object {
      return false;
    }
  }

  @override
  Future<void> forget() async {
    try {
      _localStorage.removeItem(webAuthnCredentialKey);
    } on Object {
      // Nothing was kept.
    }
  }
}
