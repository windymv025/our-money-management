import 'package:our_money/services/reminder_scheduler.dart';

/// `createWebReminderScheduler()` outside the web: no web reminder.
ReminderScheduler createWebReminderScheduler({required String vapidKey}) =>
    const NoReminderScheduler();
