import 'package:our_money/app/flavor.dart';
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
