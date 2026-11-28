import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:our_money/app/flavor.dart';
import 'package:our_money/domain/auth/auth_user.dart';
import 'package:our_money/services/auth_service.dart';
import 'package:our_money/services/backend_target.dart';
import 'package:our_money/services/error_reporter.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'providers.g.dart';

/// The flavor resolved at startup. Overridden in `bootstrap`.
@Riverpod(keepAlive: true)
Flavor flavor(Ref ref) =>
    throw UnimplementedError('flavorProvider must be overridden.');

/// The backend the app was started against: a Firebase project or the
/// Emulator. Overridden in `bootstrap`.
@Riverpod(keepAlive: true)
BackendTarget backendTarget(Ref ref) =>
    throw UnimplementedError('backendTargetProvider must be overridden.');

/// The app's single [ErrorReporter]. Overridden in `bootstrap`.
@Riverpod(keepAlive: true)
ErrorReporter errorReporter(Ref ref) =>
    throw UnimplementedError('errorReporterProvider must be overridden.');

/// The app's single [AuthService]. Overridden in `bootstrap` with the
/// Firebase adapter.
@Riverpod(keepAlive: true)
AuthService authService(Ref ref) =>
    throw UnimplementedError('authServiceProvider must be overridden.');

/// Who is signed in: loading until the [AuthService] answers, then the
/// [AuthUser] or `null` after every change.
@Riverpod(keepAlive: true)
Stream<AuthUser?> authState(Ref ref) =>
    ref.watch(authServiceProvider).authStateChanges();

/// Whether the app runs on web. Tests override it to show the web-only
/// parts, such as the shared-computer choice on the sign-in screen.
@Riverpod(keepAlive: true)
bool isWeb(Ref ref) => kIsWeb;
