import 'package:our_money/services/backend_target.dart';

/// Connects the app to its backend before the first screen is shown.
///
/// `app/bootstrap.dart` only knows this interface; the Firebase adapter lives
/// in `services/impl/firebase/`, so tests can pass a fake.
abstract interface class BackendInitializer {
  /// Initializes the backend for [target].
  ///
  /// May throw; bootstrap reports the error and still opens the app.
  Future<void> initialize(BackendTarget target);
}
