import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/domain/announcements/announcement.dart';
import 'package:our_money/domain/announcements/announcement_route.dart';
import 'package:our_money/domain/settings/user_settings.dart';

Map<String, String> _raw([Map<String, String> overrides = const {}]) => {
  AnnouncementKeys.id: 'news_1',
  AnnouncementKeys.titleVi: 'Tiêu đề',
  AnnouncementKeys.titleEn: 'Title',
  AnnouncementKeys.bodyVi: 'Nội dung',
  AnnouncementKeys.bodyEn: 'Body',
  AnnouncementKeys.ctaLabelVi: 'Xem',
  AnnouncementKeys.ctaLabelEn: 'Open',
  AnnouncementKeys.route: '/book',
  AnnouncementKeys.audience: 'all',
  ...overrides,
};

Announcement? _read(
  Map<String, String> raw, [
  AppLanguage language = AppLanguage.vi,
]) => switch (readAnnouncement(raw, language)) {
  ValidAnnouncement(:final announcement) => announcement,
  _ => null,
};

void main() {
  group('parseAnnouncementRoute', () {
    test('lets through the five paths, and /plan with one offering', () {
      for (final path in const [
        '/home',
        '/book',
        '/reports',
        '/accounts',
        '/plan',
      ]) {
        expect(parseAnnouncementRoute(path), path);
      }
      expect(
        parseAnnouncementRoute('/plan?offering=flash_sale-1'),
        '/plan?offering=flash_sale-1',
      );
      expect(parseAnnouncementRoute('/plan?offering=${'a' * 64}'), isNotNull);
    });

    test('refuses everything else', () {
      for (final route in <String?>[
        null,
        '',
        'book',
        '/',
        '/x',
        '/book/',
        '/book/extra',
        '/home?x=1',
        '/book?',
        '/book?offering=a',
        '/plan?',
        '/plan?offering=',
        '/plan?offering=a b',
        '/plan?offering=${'a' * 65}',
        '/plan?offering=a&offering=b',
        '/plan?offering=a&x=1',
        '/plan?x=1',
        '/home#section',
        'https://evil.test/home',
        '//evil.test/home',
        r'/\evil.test',
        '/%68ome',
        '/transaction/new/expense',
        'javascript:alert(1)',
        'mailto:a@b.c',
      ]) {
        expect(parseAnnouncementRoute(route), isNull, reason: '$route');
      }
    });
  });

  group('readAnnouncement', () {
    test('an empty or missing id is no announcement', () {
      expect(
        readAnnouncement(_raw({AnnouncementKeys.id: ''}), AppLanguage.vi),
        isA<NoAnnouncement>(),
      );
      expect(readAnnouncement(const {}, AppLanguage.vi), isA<NoAnnouncement>());
    });

    test('reads every field, in the language of the app', () {
      final vi = _read(_raw())!;
      expect(vi.id, 'news_1');
      expect(vi.title, 'Tiêu đề');
      expect(vi.body, 'Nội dung');
      expect(vi.ctaLabel, 'Xem');
      expect(vi.route, '/book');
      expect(vi.audience, AnnouncementAudience.all);
      expect(vi.start, isNull);
      expect(vi.end, isNull);
      final en = _read(_raw(), AppLanguage.en)!;
      expect(en.title, 'Title');
      expect(en.body, 'Body');
      expect(en.ctaLabel, 'Open');
    });

    test('an empty English set falls back to the Vietnamese one', () {
      final en = _read(
        _raw({
          AnnouncementKeys.titleEn: '',
          AnnouncementKeys.bodyEn: ' ',
          AnnouncementKeys.ctaLabelEn: '',
        }),
        AppLanguage.en,
      )!;
      expect(en.title, 'Tiêu đề');
      expect(en.body, 'Nội dung');
      expect(en.ctaLabel, 'Xem');
    });

    test('limits: 60, 160 and 24 characters pass, one more does not', () {
      expect(
        _read(
          _raw({
            AnnouncementKeys.titleVi: 'a' * 60,
            AnnouncementKeys.bodyVi: 'b' * 160,
            AnnouncementKeys.ctaLabelVi: 'c' * 24,
          }),
        ),
        isNotNull,
      );
      for (final overrides in [
        {AnnouncementKeys.titleVi: 'a' * 61},
        {AnnouncementKeys.titleEn: 'a' * 61},
        {AnnouncementKeys.bodyVi: 'b' * 161},
        {AnnouncementKeys.bodyEn: 'b' * 161},
        {AnnouncementKeys.ctaLabelVi: 'c' * 25},
        {AnnouncementKeys.ctaLabelEn: 'c' * 25},
      ]) {
        expect(
          readAnnouncement(_raw(overrides), AppLanguage.vi),
          isA<InvalidAnnouncement>(),
          reason: '$overrides',
        );
      }
    });

    test('counts characters, not UTF-16 units', () {
      expect(_read(_raw({AnnouncementKeys.titleVi: '😀' * 60})), isNotNull);
    });

    test('an empty title or body is invalid', () {
      for (final key in [AnnouncementKeys.titleVi, AnnouncementKeys.bodyVi]) {
        expect(
          readAnnouncement(_raw({key: ''}), AppLanguage.vi),
          isA<InvalidAnnouncement>(),
        );
      }
    });

    test('a bad id is invalid', () {
      for (final id in ['Sale', 'a b', 'a/b', 'a' * 41, 'é']) {
        expect(
          readAnnouncement(_raw({AnnouncementKeys.id: id}), AppLanguage.vi),
          isA<InvalidAnnouncement>(),
          reason: id,
        );
      }
      expect(_read(_raw({AnnouncementKeys.id: 'a' * 40})), isNotNull);
      expect(_read(_raw({AnnouncementKeys.id: 'a-1_b'})), isNotNull);
    });

    test('dates need a time zone and must run start before end', () {
      final ok = _read(
        _raw({
          AnnouncementKeys.start: '2026-12-20T00:00:00+07:00',
          AnnouncementKeys.end: '2026-12-25T12:00:00Z',
        }),
      )!;
      expect(ok.start, DateTime.utc(2026, 12, 19, 17));
      expect(ok.end, DateTime.utc(2026, 12, 25, 12));
      for (final overrides in [
        {AnnouncementKeys.start: '2026-12-20T00:00:00'},
        {AnnouncementKeys.start: '2026-12-20'},
        {AnnouncementKeys.end: 'tomorrow'},
        {AnnouncementKeys.end: '2026-12-20 10:00'},
        {
          AnnouncementKeys.start: '2026-12-20T00:00:00Z',
          AnnouncementKeys.end: '2026-12-20T00:00:00Z',
        },
        {
          AnnouncementKeys.start: '2026-12-21T00:00:00Z',
          AnnouncementKeys.end: '2026-12-20T00:00:00Z',
        },
      ]) {
        expect(
          readAnnouncement(_raw(overrides), AppLanguage.vi),
          isA<InvalidAnnouncement>(),
          reason: '$overrides',
        );
      }
    });

    test('a day that does not exist is invalid, not rolled over', () {
      for (final date in [
        '2026-02-30T00:00:00Z',
        '2026-02-29T00:00:00+07:00',
        '2026-04-31T10:00:00Z',
        '2026-13-01T00:00:00Z',
      ]) {
        for (final key in [AnnouncementKeys.start, AnnouncementKeys.end]) {
          expect(
            readAnnouncement(_raw({key: date}), AppLanguage.vi),
            isA<InvalidAnnouncement>(),
            reason: '$key $date',
          );
        }
      }
      expect(
        _read(_raw({AnnouncementKeys.start: '2028-02-29T00:00:00Z'})),
        isNotNull,
      );
    });

    test('one open end is fine', () {
      expect(
        _read(_raw({AnnouncementKeys.start: '2026-12-20T00:00:00Z'})),
        isNotNull,
      );
      expect(
        _read(_raw({AnnouncementKeys.end: '2026-12-20T00:00:00Z'})),
        isNotNull,
      );
    });

    test(
      'audience: all by default, free and paid, an unknown one is invalid',
      () {
        expect(
          _read(_raw({AnnouncementKeys.audience: ''}))!.audience,
          AnnouncementAudience.all,
        );
        expect(
          _read(_raw({AnnouncementKeys.audience: 'free'}))!.audience,
          AnnouncementAudience.free,
        );
        expect(
          _read(_raw({AnnouncementKeys.audience: 'paid'}))!.audience,
          AnnouncementAudience.paid,
        );
        expect(
          readAnnouncement(
            _raw({AnnouncementKeys.audience: 'vip'}),
            AppLanguage.vi,
          ),
          isA<InvalidAnnouncement>(),
        );
      },
    );

    test('a wrong route or no label only drops the button', () {
      for (final overrides in [
        {AnnouncementKeys.route: 'https://evil.test'},
        {AnnouncementKeys.route: ''},
        {AnnouncementKeys.ctaLabelVi: '', AnnouncementKeys.ctaLabelEn: ''},
      ]) {
        final announcement = _read(_raw(overrides))!;
        expect(announcement.ctaLabel, isNull, reason: '$overrides');
        expect(announcement.route, isNull, reason: '$overrides');
        expect(announcement.title, 'Tiêu đề');
      }
    });

    test('the text is plain: control characters are removed', () {
      final announcement = _read(
        _raw({
          AnnouncementKeys.titleVi: 'A\u0000B\u0007\nC\t',
          AnnouncementKeys.bodyVi: '<b>**x**</b> https://a.b\r\n',
        }),
      )!;
      expect(announcement.title, 'A B C');
      // No HTML, Markdown or link is interpreted: it stays as typed.
      expect(announcement.body, '<b>**x**</b> https://a.b');
    });

    test('a control character between words is a space, not nothing', () {
      final announcement = _read(
        _raw({
          AnnouncementKeys.titleVi: 'a\nb\t\tc\u200Bd\u202Ee',
          AnnouncementKeys.bodyVi: '  x \r\n y  ',
        }),
      )!;
      expect(announcement.title, 'a b c d e');
      expect(announcement.body, 'x y');
      expect(announcementPlainText('\u0000\u200F'), '');
    });

    test('an invalid reading holds nothing of the values', () {
      final reading = readAnnouncement(
        _raw({AnnouncementKeys.titleVi: 'x' * 99}),
        AppLanguage.vi,
      );
      expect(reading.toString(), isNot(contains('x' * 99)));
    });
  });

  group('announcementToShow', () {
    final start = DateTime.utc(2026, 12, 20);
    final end = DateTime.utc(2026, 12, 25);
    final windowed = readAnnouncement(
      _raw({
        AnnouncementKeys.start: '2026-12-20T00:00:00Z',
        AnnouncementKeys.end: '2026-12-25T00:00:00Z',
      }),
      AppLanguage.vi,
    );

    Announcement? show(
      AnnouncementReading reading, {
      required DateTime now,
      HouseholdPlanTier plan = HouseholdPlanTier.free,
      List<String> dismissed = const [],
    }) =>
        announcementToShow(reading, now: now, plan: plan, dismissed: dismissed);

    test('shows from start (included) until end (not included)', () {
      expect(
        show(windowed, now: start.subtract(const Duration(seconds: 1))),
        isNull,
      );
      expect(show(windowed, now: start), isNotNull);
      expect(show(windowed, now: DateTime.utc(2026, 12, 22)), isNotNull);
      expect(
        show(windowed, now: end.subtract(const Duration(seconds: 1))),
        isNotNull,
      );
      expect(show(windowed, now: end), isNull);
      expect(show(windowed, now: end.add(const Duration(days: 9))), isNull);
    });

    test('works across time zones: the device clock may be local', () {
      final local = DateTime.parse('2026-12-20T07:00:00+07:00');
      expect(show(windowed, now: local), isNotNull);
    });

    test('an open window shows any time', () {
      final open = readAnnouncement(_raw(), AppLanguage.vi);
      expect(show(open, now: DateTime.utc(2000)), isNotNull);
      expect(show(open, now: DateTime.utc(2100)), isNotNull);
    });

    test('a hidden id does not show again, a new id does', () {
      final open = readAnnouncement(_raw(), AppLanguage.vi);
      final now = DateTime.utc(2026, 12, 22);
      expect(show(open, now: now, dismissed: ['news_1']), isNull);
      expect(show(open, now: now, dismissed: ['other', 'news_0']), isNotNull);
      final next = readAnnouncement(
        _raw({AnnouncementKeys.id: 'news_2'}),
        AppLanguage.vi,
      );
      expect(show(next, now: now, dismissed: ['news_1']), isNotNull);
    });

    test('audience: all, free and paid against the plan of the household', () {
      final now = DateTime.utc(2026, 12, 22);
      for (final (audience, plan, shown) in [
        ('all', HouseholdPlanTier.free, true),
        ('all', HouseholdPlanTier.paid, true),
        ('free', HouseholdPlanTier.free, true),
        ('free', HouseholdPlanTier.paid, false),
        ('paid', HouseholdPlanTier.free, false),
        ('paid', HouseholdPlanTier.paid, true),
      ]) {
        final reading = readAnnouncement(
          _raw({AnnouncementKeys.audience: audience}),
          AppLanguage.vi,
        );
        expect(
          show(reading, now: now, plan: plan) != null,
          shown,
          reason: '$audience on $plan',
        );
      }
    });

    test('nothing for no announcement or an invalid one', () {
      final now = DateTime.utc(2026, 12, 22);
      expect(show(const NoAnnouncement(), now: now), isNull);
      expect(show(const InvalidAnnouncement(), now: now), isNull);
    });
  });

  group('withDismissedAnnouncement', () {
    test('adds the newest last and keeps each id once', () {
      expect(withDismissedAnnouncement([], 'a'), ['a']);
      expect(withDismissedAnnouncement(['a', 'b'], 'a'), ['b', 'a']);
    });

    test('keeps the last 20 ids', () {
      var ids = <String>[];
      for (var i = 0; i < 25; i++) {
        ids = withDismissedAnnouncement(ids, 'id$i');
      }
      expect(ids, hasLength(dismissedAnnouncementsMax));
      expect(ids.first, 'id5');
      expect(ids.last, 'id24');
    });
  });
}
