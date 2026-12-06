import 'package:our_money/domain/money/money.dart';

/// The first allowed value of a statement day or a due day.
const int creditCardDayMin = 1;

/// The last allowed value of a statement day or a due day.
const int creditCardDayMax = 31;

/// Whether [day] can be a statement day or a due day (1 to 31).
bool isValidCreditCardDay(int? day) =>
    day != null && day >= creditCardDayMin && day <= creditCardDayMax;

/// The day of month that statement day or due day [day] falls on in
/// [month] (1 to 12) of [year]: [day] itself, or the last day of the month
/// when the month is shorter (day 31 in February 2027 is 28).
int statementDateIn(int year, int month, int day) {
  // Day 0 of the next month is the last day of this one.
  final last = DateTime.utc(year, month + 1, 0).day;
  return day > last ? last : day;
}

/// The debt (Dư nợ) of a credit card whose balance is [balance]: the
/// balance sign-flipped and unsigned. A card in credit (balance above 0)
/// owes nothing, so 0. Never stored.
Money creditCardDebt(Money balance) =>
    Money(balance.minor < 0 ? -balance.minor : 0, balance.currency);
