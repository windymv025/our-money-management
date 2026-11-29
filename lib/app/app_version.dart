/// The version of this build: the `version` of `pubspec.yaml` without its
/// `+build` part.
///
/// Compared with the Remote Config `min_app_version` to decide whether S7
/// ("Cần cập nhật OurMoney") replaces the app (Story 1.10). A constant
/// compiled into the build, not `PackageInfo`: on web `PackageInfo` reads
/// `version.json` from the server, which tells the newest deployed version
/// instead of the one running. `test/app/app_version_test.dart` keeps it
/// equal to `pubspec.yaml`; change both together.
const String appVersion = '0.1.0';
