import 'dart:js_interop';

import 'package:our_money/services/impl/push/firebase_web_push_client.dart';
import 'package:our_money/services/impl/push/web_push_reminder_scheduler.dart';
import 'package:our_money/services/impl/push/web_reminder_mode.dart';
import 'package:our_money/services/reminder_scheduler.dart';

@JS('navigator')
external _Navigator get _navigator;

@JS('matchMedia')
external _MediaQueryList _matchMedia(String query);

@JS('Notification')
external _NotificationApi? get _notification;

@JS('PushManager')
external JSAny? get _pushManager;

@JS('Intl.DateTimeFormat')
external _DateTimeFormat _dateTimeFormat();

extension type _Navigator._(JSObject _) implements JSObject {
  external String get userAgent;
  external JSAny? get standalone;
  external JSAny? get serviceWorker;
}

extension type _MediaQueryList._(JSObject _) implements JSObject {
  external bool get matches;
}

extension type _NotificationApi._(JSObject _) implements JSObject {
  external String get permission;
  external JSPromise<JSString> requestPermission();
}

extension type _DateTimeFormat._(JSObject _) implements JSObject {
  external _ResolvedOptions resolvedOptions();
}

extension type _ResolvedOptions._(JSObject _) implements JSObject {
  external String? get timeZone;
}

/// The browser's `ReminderScheduler`: Web Push through `firebase_messaging`
/// when this build has the key [vapidKey] and the browser can have it, else
/// a mode that says why not.
ReminderScheduler createWebReminderScheduler({required String vapidKey}) {
  final mode = webReminderMode(
    userAgent: _userAgent(),
    standalone: _standalone(),
    pushApiPresent: _pushApiPresent(),
    vapidConfigured: vapidKey.isNotEmpty,
  );
  return WebPushReminderScheduler(
    mode: mode,
    client: FirebaseWebPushClient(
      vapidKey: vapidKey,
      permissionGranted: () async => _permission() == 'granted',
      requestPermission: _requestPermission,
      timeZone: _timeZone,
    ),
  );
}

String _userAgent() {
  try {
    return _navigator.userAgent;
  } on Object {
    return '';
  }
}

bool _standalone() {
  try {
    final standalone = _navigator.standalone;
    if (standalone != null &&
        standalone.isA<JSBoolean>() &&
        (standalone as JSBoolean).toDart) {
      return true;
    }
  } on Object {
    // Not Safari: no `navigator.standalone`.
  }
  try {
    return _matchMedia('(display-mode: standalone)').matches;
  } on Object {
    return false;
  }
}

bool _pushApiPresent() {
  try {
    return _notification != null &&
        _pushManager != null &&
        _navigator.serviceWorker != null;
  } on Object {
    return false;
  }
}

String? _permission() {
  try {
    return _notification?.permission;
  } on Object {
    return null;
  }
}

Future<bool> _requestPermission() async {
  try {
    final api = _notification;
    if (api == null) return false;
    if (api.permission == 'granted') return true;
    if (api.permission == 'denied') return false;
    return (await api.requestPermission().toDart).toDart == 'granted';
  } on Object {
    return false;
  }
}

String? _timeZone() {
  try {
    return _dateTimeFormat().resolvedOptions().timeZone;
  } on Object {
    return null;
  }
}
