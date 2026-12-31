import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yaml/yaml.dart';

import '../support/design_md.dart';

/// The static privacy policy page of Story 5.5, which `flutter build web`
/// copies into `build/web` and the Worker serves at `/privacy/`.
void main() {
  final html = File('web/privacy/index.html').readAsStringSync();
  final colors = readDesignFrontmatter()['colors'] as YamlMap;
  String designColor(String token) => '${colors[token]}'.trim().toUpperCase();

  test('a Vietnamese page that reads on a phone and may be indexed', () {
    expect(html, startsWith('<!DOCTYPE html>'));
    expect(html, contains('<html lang="vi">'));
    expect(html, contains('<meta charset="UTF-8">'));
    expect(
      html,
      contains(
        '<meta name="viewport" content="width=device-width, '
        'initial-scale=1">',
      ),
    );
    expect(html, contains('<meta name="robots" content="index">'));
  });

  test('no script and nothing loaded from elsewhere', () {
    expect(html.toLowerCase(), isNot(contains('<script')));
    expect(html.toLowerCase(), isNot(contains('javascript:')));
    expect(
      RegExp(r'''\ssrc\s*=\s*["']?\s*(https?:)?//''').hasMatch(html),
      isFalse,
    );
    expect(
      RegExp(r'''<link\b[^>]*\bhref\s*=\s*["']?\s*(https?:)?//''')
          .hasMatch(html),
      isFalse,
    );
    expect(RegExp(r'@import|url\(').hasMatch(html), isFalse);
  });

  test('colours are the DESIGN.md tokens', () {
    final upper = html.toUpperCase();
    for (final token in ['primary', 'on-surface', 'surface']) {
      expect(upper, contains(designColor(token)), reason: token);
    }
  });

  test('states the region, the backups, the deletion page, the '
      'retention period (Q7) and the contact', () {
    expect(html, contains('asia-southeast1'));
    expect(html, contains('us-east1'));
    expect(html, contains('14 ngày'));
    expect(html, contains('href="/delete-account"'));
    expect(html, contains('id="consent-retention"'));
    expect(html, contains('2 năm kể từ ngày bạn xoá tài khoản'));
    expect(html, contains('Phạm Minh Vương'));
    expect(html, contains('mailto:contact@wmv.io.vn'));
    expect(html, isNot(contains('RELEASE-GATE')));
    expect(html, contains('29/12/2026'));
    expect(html, contains('Phiên bản điều khoản 2'));
  });

  test('says what the ad code of the web app can read, and keeps no promise '
      'it cannot hold', () {
    expect(html, contains('id="ads"'));
    expect(html, contains('AdSense'));
    expect(html, contains('bản sao sổ cùng phiên đăng nhập'));
    expect(html, isNot(contains('không dùng dữ liệu để quảng cáo')));
    expect(html, isNot(contains('không bao giờ được gửi tới quảng cáo')));
  });

  test('covers each part of the minimum policy', () {
    for (final id in [
      'scope',
      'data',
      'purpose',
      'storage',
      'retention',
      'rights',
      'contact',
    ]) {
      expect(html, contains('id="$id"'), reason: id);
    }
    for (final phrase in [
      'dữ liệu nhạy cảm',
      'Ảnh hoá đơn',
      'Firebase Cloud Messaging',
      'Trợ lý AI',
      'Thành viên cũ',
      'Excel, CSV hoặc JSON',
      'Rút lại đồng ý',
      'không bán dữ liệu',
      'Cloudflare',
      'Sentry',
      'Crashlytics',
      'Google Analytics',
      'App Check',
      'reCAPTCHA Enterprise',
      'Play Integrity',
      'địa chỉ IP',
      'Tài khoản riêng của bạn và Giao dịch trong đó chỉ mình bạn xem được',
      'Hộ › Cài đặt › Giới thiệu &amp; pháp lý › Rút lại đồng ý',
      'Hộ › Cài đặt › Xoá tài khoản',
    ]) {
      expect(html, contains(phrase), reason: phrase);
    }
  });
}
