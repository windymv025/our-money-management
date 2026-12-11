import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/services/impl/push/functions_announcement_topic_command.dart';

class _FakeCallable extends Fake implements HttpsCallable {
  new(this.owner);

  final _FakeFunctions owner;

  @override
  Future<HttpsCallableResult<R>> call<R>([dynamic parameters]) async {
    owner.payloads.add(parameters);
    if (owner.failing) throw StateError('offline');
    return _FakeResult<R>();
  }
}

class _FakeResult<R> extends Fake implements HttpsCallableResult<R>;

class _FakeFunctions extends Fake implements FirebaseFunctions {
  final List<String> names = [];
  final List<Object?> payloads = [];
  bool failing = false;

  @override
  HttpsCallable httpsCallable(String name, {HttpsCallableOptions? options}) {
    names.add(name);
    return _FakeCallable(this);
  }
}

void main() {
  test('the payload is exactly device_id, enabled and language', () {
    final payload = announcementTopicPayload(
      deviceId: 'd1',
      enabled: true,
      language: AppLanguage.en,
    );
    expect(payload, {'device_id': 'd1', 'enabled': true, 'language': 'en'});
    expect(payload.keys, unorderedEquals(['device_id', 'enabled', 'language']));
    expect(
      announcementTopicPayload(
        deviceId: 'd2',
        enabled: false,
        language: AppLanguage.vi,
      )['language'],
      'vi',
    );
  });

  test('calls setAnnouncementTopic with it and says it worked', () async {
    final functions = _FakeFunctions();
    final command = FunctionsAnnouncementTopicCommand(functions: functions);

    final ok = await command.call(
      deviceId: 'd1',
      enabled: true,
      language: AppLanguage.vi,
    );

    expect(ok, isTrue);
    expect(functions.names, ['setAnnouncementTopic']);
    expect(functions.payloads.single, {
      'device_id': 'd1',
      'enabled': true,
      'language': 'vi',
    });
  });

  test('says it failed, and never throws, on an error', () async {
    final functions = _FakeFunctions()..failing = true;
    final command = FunctionsAnnouncementTopicCommand(functions: functions);
    expect(
      await command.call(
        deviceId: 'd1',
        enabled: false,
        language: AppLanguage.en,
      ),
      isFalse,
    );
  });
}
