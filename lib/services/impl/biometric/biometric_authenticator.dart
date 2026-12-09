/// `createBiometricAuthenticator()` makes the `BiometricAuthenticator` of this
/// platform: WebAuthn in the browser, the fingerprint or face of the device
/// (`local_auth`) elsewhere.
library;

export 'biometric_authenticator_local_auth.dart'
    if (dart.library.js_interop) 'biometric_authenticator_web.dart';
