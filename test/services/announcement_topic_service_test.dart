import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/services/announcement_messaging.dart';
import 'package:our_money/services/announcement_topic_service.dart';

import '../support/fake_announcement_messaging.dart';

void main() {
  late FakeAnnouncementMessaging messaging;
  late FakeAnnouncementTopicCommand command;
  late AnnouncementTopicService service;

  setUp(() {
    messaging = FakeAnnouncementMessaging();
    command = FakeAnnouncementTopicCommand();
    service = AnnouncementTopicService(messaging: messaging, command: command);
  });

  test('the topics are named announcements_vi and announcements_en', () {
    expect(announcementTopicOf(AppLanguage.vi), 'announcements_vi');
    expect(announcementTopicOf(AppLanguage.en), 'announcements_en');
    expect(announcementTopics, ['announcements_vi', 'announcements_en']);
  });

  group('on the device', () {
    test('turned on: one topic, the one of the language', () async {
      final ok = await service.applyOnDevice(
        wanted: true,
        language: AppLanguage.vi,
      );
      expect(ok, isTrue);
      expect(messaging.topics, {'announcements_vi'});
    });

    test(
      'a change of language leaves the old topic and joins the new',
      () async {
        await service.applyOnDevice(wanted: true, language: AppLanguage.vi);
        messaging.calls.clear();

        await service.applyOnDevice(wanted: true, language: AppLanguage.en);

        expect(messaging.calls, [
          'unsubscribe:announcements_vi',
          'subscribe:announcements_en',
        ]);
        expect(messaging.topics, {'announcements_en'});
      },
    );

    test('turned off, or signed out: no topic at all', () async {
      await service.applyOnDevice(wanted: true, language: AppLanguage.vi);
      await service.applyOnDevice(wanted: false, language: AppLanguage.vi);
      expect(messaging.topics, isEmpty);
      // On again: back in the topic.
      await service.applyOnDevice(wanted: true, language: AppLanguage.vi);
      expect(messaging.topics, {'announcements_vi'});
    });

    test('says nothing new when nothing changed', () async {
      await service.applyOnDevice(wanted: true, language: AppLanguage.vi);
      messaging.calls.clear();
      await service.applyOnDevice(wanted: true, language: AppLanguage.vi);
      expect(messaging.calls, isEmpty);
    });

    test('a failure (offline) is tried again by the next call', () async {
      messaging.failing = true;
      final failed = await service.applyOnDevice(
        wanted: true,
        language: AppLanguage.vi,
      );
      expect(failed, isFalse);
      expect(messaging.topics, isEmpty);

      messaging.failing = false;
      final ok = await service.applyOnDevice(
        wanted: true,
        language: AppLanguage.vi,
      );
      expect(ok, isTrue);
      expect(messaging.topics, {'announcements_vi'});
    });

    test('does nothing where the device has no topics (web)', () async {
      final web = AnnouncementTopicService(
        messaging: FakeAnnouncementMessaging(supported: false),
        command: command,
      );
      expect(
        await web.applyOnDevice(wanted: true, language: AppLanguage.vi),
        isFalse,
      );
    });
  });

  group('on the web', () {
    test(
      'asks the Command with the device, the switch and the language',
      () async {
        final ok = await service.applyOnWeb(
          deviceId: 'd1',
          wanted: true,
          language: AppLanguage.en,
          tokenKey: 1,
        );
        expect(ok, isTrue);
        expect(command.calls, [
          (deviceId: 'd1', enabled: true, language: AppLanguage.en),
        ]);
      },
    );

    test('asks again for a change of switch, language or token only', () async {
      Future<void> apply({
        bool wanted = true,
        AppLanguage language = AppLanguage.vi,
        int token = 1,
      }) async {
        await service.applyOnWeb(
          deviceId: 'd1',
          wanted: wanted,
          language: language,
          tokenKey: token,
        );
      }

      await apply();
      await apply();
      expect(command.calls, hasLength(1));
      await apply(wanted: false);
      await apply(language: AppLanguage.en);
      await apply(token: 2);
      expect(command.calls, hasLength(4));
    });

    test('a failure is asked again', () async {
      command.works = false;
      expect(
        await service.applyOnWeb(
          deviceId: 'd1',
          wanted: true,
          language: AppLanguage.vi,
          tokenKey: 1,
        ),
        isFalse,
      );
      command.works = true;
      await service.applyOnWeb(
        deviceId: 'd1',
        wanted: true,
        language: AppLanguage.vi,
        tokenKey: 1,
      );
      expect(command.calls, hasLength(2));
    });
  });
}
