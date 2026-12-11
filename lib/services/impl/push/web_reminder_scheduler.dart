/// `createWebReminderScheduler(vapidKey: …)` makes the `ReminderScheduler` of
/// the web (Story 12.3); outside the web it is `NoReminderScheduler`.
library;

export 'web_reminder_scheduler_stub.dart'
    if (dart.library.js_interop) 'web_reminder_scheduler_web.dart';
