import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/reminders/reminder_settings.dart';

void main() {
  test('the default time is 20:00 and the reminder is off', () {
    expect(ReminderTime.defaultTime.hour, 20);
    expect(ReminderTime.defaultTime.minute, 0);
    expect(ReminderSettings.off.enabled, isFalse);
    expect(ReminderSettings.off.time, ReminderTime.defaultTime);
  });

  test('tryCreate takes only whole numbers in range', () {
    expect(
      ReminderTime.tryCreate(7, 45),
      const ReminderTime(hour: 7, minute: 45),
    );
    expect(ReminderTime.tryCreate(0, 0), isNotNull);
    expect(ReminderTime.tryCreate(23, 59), isNotNull);
    expect(ReminderTime.tryCreate(24, 0), isNull);
    expect(ReminderTime.tryCreate(-1, 0), isNull);
    expect(ReminderTime.tryCreate(0, 60), isNull);
    expect(ReminderTime.tryCreate('7', 0), isNull);
    expect(ReminderTime.tryCreate(7.5, 0), isNull);
    expect(ReminderTime.tryCreate(null, null), isNull);
  });

  test('copyWith changes only what it is given', () {
    const settings = ReminderSettings(
      enabled: true,
      time: ReminderTime(hour: 6, minute: 30),
    );
    expect(settings.copyWith(enabled: false).time, settings.time);
    expect(settings.copyWith(time: ReminderTime.defaultTime).enabled, isTrue);
    expect(settings.copyWith(), settings);
    expect(settings.hashCode, settings.copyWith().hashCode);
  });

  test('a time prints as HH:mm', () {
    expect(const ReminderTime(hour: 7, minute: 5).toString(), '07:05');
  });
}
