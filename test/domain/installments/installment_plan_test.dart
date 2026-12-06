import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/installments/installment_plan.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/period/calendar_day.dart';

InstallmentPlan plan({
  int n = 6,
  CalendarDay? start,
  int part = 2000000,
  String currency = 'VND',
}) => InstallmentPlan(
  id: 'plan',
  transactionId: 'fridge',
  cardAccountId: 'visa',
  n: n,
  startCycle: start ?? CalendarDay(2027, 3, 20),
  partAmount: Money(part, currency),
);

void main() {
  group('splitInstallments', () {
    test('an exact split gives equal parts', () {
      expect(splitInstallments(const Money(12000000, 'VND'), 6), [
        for (var i = 0; i < 6; i++) const Money(2000000, 'VND'),
      ]);
    });

    test('the remainder goes to the first part', () {
      expect(splitInstallments(const Money(10000000, 'VND'), 3), const [
        Money(3333334, 'VND'),
        Money(3333333, 'VND'),
        Money(3333333, 'VND'),
      ]);
    });

    test('the parts always add up to the total', () {
      for (final n in [2, 7, 13, 60]) {
        final parts = splitInstallments(const Money(1000001, 'VND'), n);
        expect(parts, hasLength(n));
        expect(parts.fold<int>(0, (sum, part) => sum + part.minor), 1000001);
      }
    });

    test('the part amount is the total divided by n, rounded down', () {
      expect(
        installmentPartAmount(const Money(10000000, 'VND'), 3),
        const Money(3333333, 'VND'),
      );
    });
  });

  group('installmentStartCycle', () {
    test('a purchase before the closing day is in that month cycle', () {
      expect(
        installmentStartCycle(CalendarDay(2027, 3, 15), 20),
        CalendarDay(2027, 3, 20),
      );
    });

    test('a purchase on the closing day is still in that cycle', () {
      expect(
        installmentStartCycle(CalendarDay(2027, 3, 20), 20),
        CalendarDay(2027, 3, 20),
      );
    });

    test('a purchase after the closing day goes to the next cycle', () {
      expect(
        installmentStartCycle(CalendarDay(2027, 3, 21), 20),
        CalendarDay(2027, 4, 20),
      );
    });

    test('rolls over the year and follows the end-of-month fallback', () {
      expect(
        installmentStartCycle(CalendarDay(2027, 12, 25), 20),
        CalendarDay(2028, 1, 20),
      );
      expect(
        installmentStartCycle(CalendarDay(2027, 2, 10), 31),
        CalendarDay(2027, 2, 28),
      );
      expect(
        installmentStartCycle(CalendarDay(2027, 1, 31), 31),
        CalendarDay(2027, 1, 31),
      );
    });
  });

  group('installmentPartCycle', () {
    test('part k closes k months after the start cycle', () {
      final p = plan(start: CalendarDay(2027, 11, 20));
      expect(installmentPartCycle(p, 0, 20), CalendarDay(2027, 11, 20));
      expect(installmentPartCycle(p, 2, 20), CalendarDay(2028, 1, 20));
    });

    test('a day 31 uses the last day of a shorter month', () {
      final p = plan(start: CalendarDay(2027, 1, 31));
      expect(installmentPartCycle(p, 1, 31), CalendarDay(2027, 2, 28));
      expect(installmentPartCycle(p, 2, 31), CalendarDay(2027, 3, 31));
    });
  });

  group('installmentPartDueIn', () {
    const total = Money(10000000, 'VND');
    final p = plan(n: 3, start: CalendarDay(2027, 3, 20), part: 3333333);

    test('the first cycle takes the first part with the remainder', () {
      expect(
        installmentPartDueIn(p, total, 20, CalendarDay(2027, 3, 20)),
        const Money(3333334, 'VND'),
      );
    });

    test('a later cycle takes a normal part', () {
      expect(
        installmentPartDueIn(p, total, 20, CalendarDay(2027, 5, 20)),
        const Money(3333333, 'VND'),
      );
    });

    test('a cycle before the start or after the last part takes nothing', () {
      expect(
        installmentPartDueIn(p, total, 20, CalendarDay(2027, 2, 20)),
        const Money(0, 'VND'),
      );
      expect(
        installmentPartDueIn(p, total, 20, CalendarDay(2027, 6, 20)),
        const Money(0, 'VND'),
      );
    });

    test('a date that is not a closing date takes nothing', () {
      expect(
        installmentPartDueIn(p, total, 20, CalendarDay(2027, 4, 15)),
        const Money(0, 'VND'),
      );
    });
  });

  group('installmentProgress', () {
    const total = Money(12000000, 'VND');
    final p = plan();

    InstallmentProgress on(CalendarDay today, [InstallmentPlan? of]) =>
        installmentProgress(of ?? p, total, 20, today);

    test('a part counts once its cycle closed before today', () {
      final progress = on(CalendarDay(2027, 3, 25));
      expect(progress.paid, 1);
      expect(progress.n, 6);
      expect(progress.paidAmount, const Money(2000000, 'VND'));
      expect(progress.remaining, const Money(10000000, 'VND'));
      expect(progress.total, total);
      expect(progress.isDone, isFalse);
    });

    test('nothing is paid on the closing day itself', () {
      final progress = on(CalendarDay(2027, 3, 20));
      expect(progress.paid, 0);
      expect(progress.remaining, total);
    });

    test('the next cycle makes it 2 of 6', () {
      final progress = on(CalendarDay(2027, 4, 25));
      expect(progress.paid, 2);
      expect(progress.remaining, const Money(8000000, 'VND'));
    });

    test('once every part closed: 6 of 6, nothing remains', () {
      final progress = on(CalendarDay(2028, 1, 1));
      expect(progress.paid, 6);
      expect(progress.remaining, const Money(0, 'VND'));
      expect(progress.isDone, isTrue);
      expect(on(CalendarDay(2030, 1, 1)).paid, 6);
    });

    test('the remainder is in the amount paid by the first part', () {
      final uneven = plan(n: 3, part: 3333333);
      final progress = installmentProgress(
        uneven,
        const Money(10000000, 'VND'),
        20,
        CalendarDay(2027, 3, 25),
      );
      expect(progress.paidAmount, const Money(3333334, 'VND'));
      expect(progress.remaining, const Money(6666666, 'VND'));
    });

    test('a purchase after the closing day starts in the next cycle', () {
      final start = installmentStartCycle(CalendarDay(2027, 3, 21), 20);
      final late = plan(start: start);
      expect(start, CalendarDay(2027, 4, 20));
      expect(on(CalendarDay(2027, 4, 1), late).paid, 0);
      expect(on(CalendarDay(2027, 4, 21), late).paid, 1);
    });
  });

  group('validateInstallmentPlan', () {
    test('accepts 2 to 60 parts', () {
      expect(validateInstallmentPlan(plan(n: 2)).isOk, isTrue);
      expect(validateInstallmentPlan(plan(n: 60)).isOk, isTrue);
    });

    test('refuses fewer than 2 or more than 60 parts', () {
      expect(
        validateInstallmentPlan(plan(n: 1)),
        const Err<InstallmentPlan, Failure>(InvalidDataFailure()),
      );
      expect(validateInstallmentPlan(plan(n: 61)).isErr, isTrue);
      expect(validateInstallmentPlan(plan(n: 0)).isErr, isTrue);
    });

    test('refuses a part amount of 0 or less', () {
      expect(validateInstallmentPlan(plan(part: 0)).isErr, isTrue);
      expect(validateInstallmentPlan(plan(part: -5)).isErr, isTrue);
    });

    test('isValidInstallmentCount follows the same bounds', () {
      expect(isValidInstallmentCount(2), isTrue);
      expect(isValidInstallmentCount(60), isTrue);
      expect(isValidInstallmentCount(1), isFalse);
      expect(isValidInstallmentCount(61), isFalse);
      expect(isValidInstallmentCount(null), isFalse);
    });
  });

  group('early settlement (Story 7.4)', () {
    final settled = plan().withSchedule(
      n: 6,
      partAmount: const Money(2000000, 'VND'),
      settleCycle: CalendarDay(2027, 4, 20),
    );

    test('every part after the settle cycle is due in it', () {
      const total = Money(12000000, 'VND');
      Money due(int month) => installmentPartDueIn(
        settled,
        total,
        20,
        CalendarDay(2027, month, 20),
      );
      expect(due(3), const Money(2000000, 'VND'));
      expect(due(4), const Money(10000000, 'VND'));
      expect(due(5), const Money(0, 'VND'));
      expect(due(8), const Money(0, 'VND'));
    });

    test('the parts due still add up to the total', () {
      const total = Money(10000000, 'VND');
      var sum = 0;
      for (var m = 3; m <= 9; m++) {
        sum += installmentPartDueIn(
          settled.withSchedule(
            n: 3,
            partAmount: installmentPartAmount(total, 3),
            settleCycle: CalendarDay(2027, 4, 20),
          ),
          total,
          20,
          CalendarDay(2027, m, 20),
        ).minor;
      }
      expect(sum, total.minor);
    });

    test('progress counts the settle cycle as paid once it closes', () {
      const total = Money(12000000, 'VND');
      final before = installmentProgress(
        settled,
        total,
        20,
        CalendarDay(2027, 3, 25),
      );
      expect((before.paid, before.remaining.minor), (1, 10000000));
      final during = installmentProgress(
        settled,
        total,
        20,
        CalendarDay(2027, 4, 20),
      );
      expect(during.paid, 1);
      final after = installmentProgress(
        settled,
        total,
        20,
        CalendarDay(2027, 4, 21),
      );
      expect(after.isDone, isTrue);
      expect(after.remaining.minor, 0);
    });

    test('installmentNextCycle is the first cycle not closed yet', () {
      expect(
        installmentNextCycle(20, CalendarDay(2027, 3, 25)),
        CalendarDay(2027, 4, 20),
      );
      expect(
        installmentNextCycle(20, CalendarDay(2027, 3, 20)),
        CalendarDay(2027, 3, 20),
      );
      expect(
        installmentNextCycle(31, CalendarDay(2027, 2, 10)),
        CalendarDay(2027, 2, 28),
      );
    });

    test('settling does nothing when the last part is in the next cycle', () {
      expect(
        canSettleInstallmentEarly(plan(), 20, CalendarDay(2027, 3, 25)),
        isTrue,
      );
      // n = 2 from 20/3: the last part is 20/4, the next cycle on 25/3.
      expect(
        canSettleInstallmentEarly(plan(n: 2), 20, CalendarDay(2027, 3, 25)),
        isFalse,
      );
    });

    test('withSchedule drops an earlier settlement by default', () {
      expect(
        settled
            .withSchedule(n: 8, partAmount: const Money(1500000, 'VND'))
            .settleCycle,
        isNull,
      );
    });
  });
}
