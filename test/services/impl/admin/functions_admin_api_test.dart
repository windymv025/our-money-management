import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/admin/admin_failure.dart';
import 'package:our_money/services/impl/admin/functions_admin_api.dart';

void main() {
  group('adminFailureOf', () {
    test('unauthenticated with the reason reauth asks to sign in again', () {
      expect(
        adminFailureOf(
          FirebaseFunctionsException(
            code: 'unauthenticated',
            message: 'x',
            details: const {'reason': 'reauth'},
          ),
        ),
        AdminFailure.reauth,
      );
    });

    test('unauthenticated without the reason is unknown', () {
      expect(
        adminFailureOf(
          FirebaseFunctionsException(code: 'unauthenticated', message: 'x'),
        ),
        AdminFailure.unknown,
      );
    });

    test('permission-denied, network errors and the rest', () {
      expect(
        adminFailureOf(
          FirebaseFunctionsException(code: 'permission-denied', message: 'x'),
        ),
        AdminFailure.permissionDenied,
      );
      expect(
        adminFailureOf(
          FirebaseFunctionsException(code: 'unavailable', message: 'x'),
        ),
        AdminFailure.networkRequired,
      );
      expect(
        adminFailureOf(
          FirebaseFunctionsException(code: 'internal', message: 'x'),
        ),
        AdminFailure.unknown,
      );
    });

    test('not-found, failed-precondition and invalid-argument', () {
      for (final (code, failure) in [
        ('not-found', AdminFailure.notFound),
        ('failed-precondition', AdminFailure.failedPrecondition),
        ('invalid-argument', AdminFailure.invalid),
      ]) {
        expect(
          adminFailureOf(FirebaseFunctionsException(code: code, message: 'x')),
          failure,
        );
      }
    });
  });
}
