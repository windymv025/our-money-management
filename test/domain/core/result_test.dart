import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';

void main() {
  group('Result', () {
    test('Ok folds to the value branch', () {
      const Result<int, Failure> result = Ok(2);

      expect(result.isOk, isTrue);
      expect(result.isErr, isFalse);
      expect(result.fold((v) => 'ok $v', (e) => 'err $e'), 'ok 2');
    });

    test('Err folds to the error branch', () {
      const Result<int, Failure> result = Err(NotFoundFailure());

      expect(result.isErr, isTrue);
      expect(result.isOk, isFalse);
      expect(result.fold((v) => 'ok', (e) => e), const NotFoundFailure());
    });

    test('map transforms Ok and keeps Err', () {
      const Result<int, Failure> ok = Ok(2);
      const Result<int, Failure> err = Err(ConflictFailure());

      expect(ok.map((v) => v * 10), const Ok<int, Failure>(20));
      expect(
        err.map((v) => v * 10),
        const Err<int, Failure>(ConflictFailure()),
      );
    });

    test('equality is by value', () {
      expect(const Ok<int, Failure>(1), const Ok<int, Failure>(1));
      expect(const Ok<int, Failure>(1), isNot(const Ok<int, Failure>(2)));
      // Symmetric across type arguments.
      expect(const Ok<num, Failure>(1) == const Ok<int, Failure>(1), isTrue);
      expect(const Ok<int, Failure>(1) == const Ok<num, Failure>(1), isTrue);
      expect(
        const Err<int, Failure>(NotFoundFailure()) ==
            const Err<num, Failure>(NotFoundFailure()),
        isTrue,
      );
      expect(
        const Err<int, Failure>(NotFoundFailure()).hashCode,
        const Err<int, Failure>(NotFoundFailure()).hashCode,
      );
    });

    test('switch over Result is exhaustive', () {
      String describe(Result<int, Failure> r) => switch (r) {
        Ok(:final value) => 'value $value',
        Err(:final error) => 'error ${error.name}',
      };

      expect(describe(const Ok(3)), 'value 3');
      expect(describe(const Err(InvalidDataFailure())), 'error invalid_data');
    });
  });

  group('Failure', () {
    test('has seven distinct kinds', () {
      const failures = <Failure>[
        NetworkRequiredFailure(),
        PermissionDeniedFailure(),
        NotFoundFailure(),
        ConflictFailure(),
        SyncRejectedFailure(),
        InvalidDataFailure(),
        ConsentRequiredFailure(),
      ];

      expect(failures.map((f) => f.name).toSet(), hasLength(7));
      expect(failures.toSet(), hasLength(7));
    });

    test('two failures of the same kind are equal', () {
      // ignore: prefer_const_constructors, testing non-const instances.
      expect(NotFoundFailure(), NotFoundFailure());
      expect(const NotFoundFailure(), isNot(const ConflictFailure()));
    });
  });
}
