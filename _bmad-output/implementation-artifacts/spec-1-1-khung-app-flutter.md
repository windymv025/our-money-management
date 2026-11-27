---
title: 'Story 1.1 — Khung app Flutter chạy được trên Android và web'
type: 'feature'
created: '2026-11-27'
status: 'done'
route: 'dispatch'
baseline_commit: '279a86b86c4df6a02ba007b16b2f2924c0bc6df1'
review_loop_iteration: 0
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-1-context.md'
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-our-money-management-2026-11-25/ARCHITECTURE-SPINE.md'
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** Repo chưa có mã Flutter; mọi story sau cần một khung đúng cây mã, Stack, quy ước lỗi/ID và CI của spine để viết mã vào đúng chỗ và bị chặn lỗi ngay từ PR đầu.

**Approach:** Dựng app Flutter (`android`, `web`) theo Structural Seed với flavor `dev`/`prod`, màn chờ lấy chữ từ ARB, lõi `Result<T, Failure>` + helper UUID, `ErrorReporter` gắn ở gốc `app/` (tắt gửi mặc định), kiểm import SDK và workflow GitHub Actions (format, analyze, test + golden, osv-scanner, build AAB/web làm artifact; job Play có sẵn nhưng tắt).

## Boundaries & Constraints

**Always:**
- Ports & Adapters (AD-1): `domain/` là Dart thuần, không import Flutter; chỉ `data/` và `services/impl/` được import SDK Firebase/AdMob/RevenueCat. Riverpod `@riverpod` codegen; không ChangeNotifier MVVM, không thư mục `ui/`.
- Ghim đúng phiên bản bảng Stack (Flutter 3.50.1 / Dart 3.14.0, flutter_riverpod 3.5.0, riverpod_annotation 4.0.8, riverpod_generator 4.0.10, go_router 18.1.4, freezed 4.0.3, json_serializable 6.15.2, uuid 4.6.0, decimal 3.2.7, intl 0.20.3, very_good_analysis 11.0.0); commit `pubspec.lock`.
- Mọi chuỗi hiển thị qua ARB (`app_vi.arb` là template, `app_en.arb` đủ khoá). Không commit file sinh (`*.g.dart`, `*.freezed.dart`, đầu ra gen-l10n).
- `applicationId`: `com.ourmoney.app` (prod), `com.ourmoney.app.dev` (dev). Tên hiển thị lấy từ resource Android / ARB / `web/manifest.json`, không viết cứng trong Dart.
- Báo lỗi ra ngoài **tắt** mặc định; chỉ bật qua `setCollectionEnabled(true)` (Story 1.6 gọi).
- CI chỉ chạy khi có thay đổi mã (bỏ qua `docs/**`, `_bmad-output/**`, `**/*.md`).

**Quyết định (Vuong, 27/11/2026):**
- ~~Job video automation test làm ngay trong 1.1: CI chạy `integration_test` trên Android emulator, quay màn hình, tải video làm artifact của lần chạy PR.~~ Thay bằng (Vuong, 27/11/2026, sau lần chạy CI đầu: emulator chậm ~13 phút, video phải tải và giải nén mới xem được): automation test Android chạy trên emulator ở máy trước khi mở PR; CI chạy cùng bộ test trên web (Chrome headless), ghép ảnh chụp thành GIF và hiện ngay trong một comment của PR. Bản web preview theo PR (Cloudflare) đến cùng Story 1.2.
- Tên hiển thị: prod "OurMoney", dev "OurMoney Dev".
- Giữ spec đầy đủ dù vượt 1.600 token.

**Never:**
- Không thêm package Firebase, `firebase_options`, `google-services.json`, Crashlytics hay Sentry (Story 1.2). Không tạo `functions/`, `firestore.rules` (1.2/1.2b). Không service worker tự viết (1.9), không theme/token (1.3), không chọn ngôn ngữ (1.7).
- Không bật job đẩy Play; không deploy gì; không secret trong repo.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Flavor Android | `flutter run --flavor dev` | `Flavor.dev`, id `com.ourmoney.app.dev` | N/A |
| Flavor web | `--dart-define=FLAVOR=prod` (web không có `--flavor`) | `Flavor.prod` | Thiếu/sai flavor → `StateError` lúc khởi động |
| UUID v7 | gọi `newId()` hai lần | chuỗi UUID v7 khác nhau, tăng dần theo thời gian | N/A |
| UUID v5 | cùng `(ruleId, ngày)` hai lần / khác loại ID cùng tham số | cùng ID / khác ID | N/A |
| Lỗi khi chưa đồng ý | lỗi Flutter, `PlatformDispatcher`, zone | đi vào `ErrorReporter`; không tới sink ngoài | Không làm app crash thêm |
| Thông điệp lỗi | mỗi loại `Failure`, locale vi/en | chuỗi ARB tương ứng | N/A |
| Import cấm | file trong `lib/presentation` import `package:cloud_firestore/…` | script kiểm import thoát mã ≠ 0, in file vi phạm | N/A |

</frozen-after-approval>

## Code Map

Repo chưa có mã; chỉ có `.gitignore` (đã bỏ qua `*.g.dart`, `*.freezed.dart`, `build/`, `**/android/gradlew`, `*.jks`, `key.properties`), `.gitattributes`, `AGENTS.md`, `README.md`, `docs/`. Đã thử trong scratchpad: các phiên bản Stack giải được cùng nhau trên Flutter 3.50.1; template `flutter create` của 3.50 dùng `package:material_ui/material_ui.dart`; `flutter build web` không có `--flavor`.

- `AGENTS.md` -- dòng TODO "Running and verifying" (Story 1.1) và TODO job video ở mục Policy.
- `.gitignore` -- thêm thư mục đầu ra gen-l10n.

## Tasks & Acceptance

**Execution:**
- [x] `pubspec.yaml`, `analysis_options.yaml`, `l10n.yaml`, `android/`, `web/` -- `flutter create --org com.ourmoney --project-name our_money --platforms android,web .`, xoá mã demo; ghim Stack; `very_good_analysis` loại trừ file sinh; gen-l10n (`generate: true`, template `app_vi.arb`, đầu ra trong `lib/l10n/` bị gitignore).
- [x] `android/app/build.gradle.kts`, `android/app/src/main/AndroidManifest.xml`, `MainActivity.kt` -- namespace `com.ourmoney.app`; `productFlavors` dev (`applicationIdSuffix ".dev"`) / prod; `resValue` `app_name`; `android:label="@string/app_name"`; ký release bằng `key.properties` nếu có, không thì ký debug (chỉ để CI build).
- [x] `web/index.html`, `web/manifest.json` -- title/name "OurMoney".
- [x] `lib/l10n/app_vi.arb`, `lib/l10n/app_en.arb` -- `appTitle`, chữ màn chờ, 7 thông điệp `Failure`.
- [x] `lib/domain/core/result.dart`, `failure.dart`, `ids.dart` -- `Result<T, E>` sealed (`Ok`/`Err`, `fold`, `map`); `Failure` sealed 7 loại; `newId()` v7 và v5 cho đúng 4 trường hợp AD-7 (lần lặp, dòng nhập, Ngân sách, bản ghi đi kèm) với namespace cố định.
- [x] `lib/domain/{money,period,reports,ledger}/`, `lib/data/{firestore,memory}/` -- giữ thư mục bằng `.gitkeep`.
- [x] `lib/services/error_reporter.dart`, `lib/services/impl/consent_gated_error_reporter.dart` -- interface + bản mặc định tắt gửi, chuyển tiếp tới `ErrorSink` (1.1 dùng sink rỗng) chỉ khi bật.
- [x] `lib/app/flavor.dart`, `bootstrap.dart`, `app.dart`, `router.dart`, `lib/main.dart` -- giải flavor; `runZonedGuarded` + `FlutterError.onError` + `PlatformDispatcher.onError` → `ErrorReporter`; `ProviderScope`; `MaterialApp.router` locale `vi` (1.7 thêm chọn ngôn ngữ); router `@riverpod`.
- [x] `lib/presentation/splash/splash_screen.dart`, `lib/presentation/common/failure_message.dart` -- màn chờ chỉ dùng chuỗi ARB; ánh xạ `Failure` → ARB bằng `switch` đầy đủ.
- [x] `tool/check_imports.dart` -- quét `lib/`, báo lỗi import `firebase_*`, `cloud_firestore`, `cloud_functions`, `google_mobile_ads`, `purchases_flutter` ngoài `lib/data/` và `lib/services/impl/`.
- [x] `test/` -- unit test Result, Failure message (vi, en), ids, flavor, error reporter + bootstrap handlers, check_imports; widget test + golden màn chờ (`flutter_test_config.dart` so golden có ngưỡng nhỏ để chạy được cả Windows và Linux CI).
- [x] `integration_test/app_test.dart` -- mở app, thấy chữ màn chờ.
- [x] `.github/workflows/ci.yml` -- PR + push `main`, `paths-ignore` tài liệu; job check (pub get, build_runner, `dart format --set-exit-if-changed` trên file được track, analyze, check_imports, test); osv-scanner; build AAB dev/prod `--obfuscate --split-debug-info` + symbols; build web dev/prod `--source-maps`, tách `*.map` sang artifact riêng; job `e2e-web` chạy `integration_test` bằng `flutter drive` trên Chrome headless, ghép ảnh chụp thành GIF (`tool/make_e2e_gif.dart`), đẩy lên nhánh `ci-media` và cập nhật một comment cố định trên PR (thay job emulator ban đầu); job `play-upload` `if: false` kèm ghi chú bật sau Epic 5.
- [x] `AGENTS.md` -- thay dòng TODO "Running and verifying" bằng lệnh đã kiểm; xoá "(TODO: add this job with the CI story)" vì job video đã có.

**Acceptance Criteria:**
- Given khung đã dựng, when `flutter run --flavor dev|prod` trên Android hoặc chạy bản web build cho từng flavor, then app mở màn chờ chữ lấy từ `app_vi.arb`.
- Given mã hiện có, when `flutter analyze`, then 0 issue; when thêm import Firebase vào `presentation/`, then `dart run tool/check_imports.dart` thất bại.
- Given một PR sửa mã, when GitHub Actions chạy, then mọi job xanh và có artifact AAB, symbols, web, source map và GIF automation test hiện trong comment của PR; PR chỉ sửa tài liệu thì không job nào chạy.

## Implementation Notes

- Package ngoài bảng Stack ghim theo bản giải được: `material_ui` 1.11.1 (template Flutter 3.50 thay `package:flutter/material.dart`), `meta` 1.19.0, `freezed_annotation` 3.1.0, `json_annotation` 4.12.0, `build_runner` 2.17.1.
- gen-l10n ghi ra `lib/l10n/gen/` (gitignore); `flutter pub get` sinh lại. Delegate Material/Cupertino lấy từ `GlobalMaterialLocalizations.delegates` của `material_ui`.
- Thêm ngoài spec: `lib/app/providers.dart` (`flavorProvider`, `errorReporterProvider`, override trong bootstrap — Story 1.6 cần lấy reporter), `test/support/fake_error_reporter.dart`.
- `newId()` dùng bộ sinh v7 riêng (`UuidV7Generator`, bộ đếm 12 bit trong `rand_a`) vì v7 của package `uuid` không bảo đảm tăng dần trong cùng mili giây hay khi đồng hồ lùi. Namespace v5: `5d57a763-6777-4327-8f42-2494495d8545`.
- `resolveFlavor` nhận cả `--flavor` lẫn `FLAVOR`; hai giá trị lệch nhau → `StateError`. Hai tham số là `required` để `dart fix` không xoá `buildFlavor: appFlavor` (lúc phân tích `appFlavor` luôn null).
- Golden sinh trên Windows; `test/flutter_test_config.dart` cho lệch tối đa 0,5% điểm ảnh. Nếu CI Linux vẫn lệch, sinh lại golden trên CI.
- Bộ icon app (`branding/`, icon adaptive Android, icon web) có sẵn trong cây làm việc lúc cài đặt, không do spec yêu cầu; Vuong chọn giữ trong nhánh này (27/11/2026).
- Kiểm tra cục bộ: format, analyze (0 issue), check_imports, `flutter test` (51 pass); build AAB dev và web prod thành công; `integration_test --flavor dev` pass trên emulator API 36; cài dev + prod cạnh nhau thấy "OurMoney Dev" và "OurMoney". CI GitHub Actions chưa chạy lần nào.
- Bỏ ngoài phạm vi (không có trong AC 1.1): `allowBackup=false` + `dataExtractionRules` (AD-15), bật semantics web khi khởi động (AD-18).

## Spec Change Log

- 27/11/2026 — Vuong đổi quyết định về video (sau lần chạy CI đầu của PR #5: job emulator ~13 phút, phải dọn đĩa runner mới chạy, video chỉ xem được sau khi tải `.zip`). Sửa: bỏ job emulator khỏi CI; Android automation test bắt buộc pass ở máy trước khi mở PR (ghi trong `AGENTS.md`); CI chạy `integration_test` trên web, đăng GIF vào comment PR. Tránh: PR chờ lâu và bằng chứng khó xem. KEEP: `integration_test/app_test.dart` vẫn chạy được cả `flutter test integration_test --flavor dev` (Android) lẫn `flutter drive` (web).

## Review Triage Log

Vòng 1 (27/11/2026). VG = verification-gap, BH = blind-hunter, EC = edge-case-hunter.

| # | Phát hiện | Verdict | Bằng chứng | Route |
|---|---|---|---|---|
| VG1 | Không test nào gọi `bootstrap()`; bỏ `installErrorHandlers` hay override vẫn xanh | medium | Gap đã kiểm; chỉ `main.dart` gọi `bootstrap` | patch P1 |
| VG2 | Chỉ ghim giá trị `budgetId`, `companionId`; `recurringOccurrenceId`, `importRowId` đổi định dạng không bị bắt | medium | `ids_test.dart` không so giá trị cố định của hai hàm này | patch P2 |
| VG3 | Upload video `if-no-files-found: warn`, script nuốt lỗi `screenrecord` → PR xanh không video | medium | `ci.yml` bước upload, script `|| true` | patch P3 |
| VG4 | Đường `--dart-define=FLAVOR` của web không test nào chạy | medium | `flavor_test` chỉ gọi `resolveFlavor`; integration test chỉ Android | patch P4 |
| VG-o | Vòng `screenrecord` không nghỉ khi lỗi ngay | low | Lỗi tức thì → lặp liên tục trong cả lần chạy test | patch P5 |
| BH1 | `pubspec.lock`, golden, icon không có trong diff | false | Diff loại `pubspec.lock` và `*.png` khi sinh; các file có trong cây làm việc | reject |
| BH2 | CI `flutter pub get` không ép lockfile | low | Lock lệch pubspec → CI âm thầm giải lại; sửa trực tiếp | patch P6 |
| BH3 | `check_imports` không chặn Flutter/`dart:ui` trong `domain/` | medium | Boundaries: `domain/` là Dart thuần; script không kiểm | patch P7 |
| BH4 | `check_imports` khớp cả comment/chuỗi | low | Thất bại ồn (false positive), hiếm; sửa cần thêm bước bỏ comment | reject |
| BH5 | Test bỏ qua đường khởi động thật | medium | Cùng gốc VG1 | patch P1 |
| BH6 | Web build không chạy trong CI; số JS trong `ids.dart` | medium | Phần flavor cùng gốc VG4; số học `ms` < 2^53 nên phần JS là false | patch P4 |
| BH7 | Phần ID chứa `\u001f` làm trùng ID | low | Có thật nhưng các phần do app sinh (ID, ngày, nhãn, fingerprint); sửa thêm nhánh guard | reject |
| BH8 | `Failure` không mang chi tiết | low | Không có lỗi hiện tại; thêm bề mặt public, để story 3.12 quyết | reject |
| BH9 | `Result` thiếu combinator | low | Không lỗi; thêm bề mặt public | reject |
| BH10 | `ErrorReporter` không lọc dữ liệu AD-15 trước sink | medium (chưa xảy ra) | Sink 1.1 là no-op; Story 1.2 nối Crashlytics | defer |
| BH11 | `cancel-in-progress` huỷ cả lần chạy trên `main` | low | Hai merge liền nhau huỷ lần chạy đầu; sửa một biểu thức | patch P8 |
| BH12 | Action ghim theo tag, không theo SHA | low | Tag đổi được; sửa trực tiếp các ref | patch P9 |
| BH13 | `wait` recorder có thể treo 180 s | low | Race hiếm giữa hai đoạn; sửa phải đổi cơ chế dừng | reject |
| BH14 | Không kiểm `app_en.arb` đủ khoá | medium | gen-l10n chỉ cảnh báo; thiếu khoá en âm thầm rơi về vi | patch P10 |
| BH15 | `.gitignore` `**/failures/` quá rộng | low | Bỏ qua mọi thư mục `failures/`, kể cả trong `lib/` | patch P11 |
| BH16 | Golden hiện chữ dạng ô (font test) | low | Có thật; nạp font là việc của Story 1.3 (golden theme) | reject |
| BH17 | Web dev và prod giống hệt nhau | low | Có thật; tách manifest theo flavor thêm độ phức tạp, preview web ở 1.2 | reject |
| BH18 | `manifest.json` khoá `portrait-primary` trái với Android và bố cục ≥ 840dp (1.4) | medium | Xoá một dòng | patch P12 |
| BH19 | `allowBackup` mặc định true (AD-15) | medium (chưa xảy ra) | Chưa lưu dữ liệu nào; yêu cầu thuộc story khác | defer |
| BH20 | Đường symbols trong AGENTS.md trùng giữa hai flavor | low | Sửa chạm AGENTS.md | defer |
| BH21 | Ký debug âm thầm, tên artifact không ghi | low | Play từ chối bundle ký debug; quyết định đã ghi trong spec | reject |
| EC1 | Vòng `screenrecord` bận | low | Cùng gốc VG-o | patch P5 |
| EC2 | `key.properties` thiếu khoá → lỗi khó hiểu | false | Build thất bại ồn, đúng hành vi | reject |
| EC3 | Thiếu `local.properties` → FileNotFoundException | false | Mã template Flutter; `flutter` tự tạo file; thất bại ồn | reject |
| EC4 | Reporter inject trả Future lỗi → vòng lặp báo lỗi | low | Hợp đồng ghi "must never throw"; bản mặc định không ném; chỉ test inject | reject |
| EC5 | `sink.send` treo → Future dồn lại | maybe-false | Sink 1.1 no-op; cần adapter 1.2 để biết | reject (nếu đúng chỉ low) |
| EC6 | `\u001f` trong phần ID | low | Cùng BH7 | reject |
| EC7 | `Ok`/`Err` `==` bất đối xứng với kiểu tham số khác nhau | low | `Ok<num>(1)==Ok<int>(1)` true, chiều ngược false; sửa trực tiếp | patch P13 |
| EC8 | `purchases_ui_flutter` lọt kiểm import | low | Regex chỉ khớp đúng `purchases_flutter` | patch P7 |
| EC9 | Comment bị coi là import | low | Cùng BH4 | reject |
| EC10 | Gốc không có `lib/` → in OK | low | Chỉ khi truyền sai đối số tay; CI không truyền | reject |
| EC11 | `**/failures/` quá rộng | low | Cùng BH15 | patch P11 |
| EC12 | Video có thể thiếu mà CI xanh | medium | Cùng VG3 | patch P3 |

## Design Notes

UUID v5: một namespace UUID sinh một lần, ghi hằng số, không bao giờ đổi (đổi là đổi mọi ID xác định). Tên băm = `"{loại}\u001f{phần1}\u001f{phần2}…"` để hai loại khác nhau với cùng tham số không trùng ID, và ký tự phân cách không xuất hiện trong ID/ngày/nhãn Kỳ.

```dart
String recurringOccurrenceId(String ruleId, String occurredOn);
String importRowId(String hid, String source, String rowFingerprint);
String budgetId(String categoryId, String periodLabel);
String companionId(String primaryId, String role); // role: 'fee', 'history:{write_id}'…
```

## Verification

**Commands:**
- `flutter pub get && dart run build_runner build` (build_runner 2.17 bỏ cờ `--delete-conflicting-outputs`) -- expected: không lỗi
- `dart format --set-exit-if-changed $(git ls-files '*.dart')` -- expected: exit 0
- `flutter analyze` -- expected: No issues found
- `dart run tool/check_imports.dart` -- expected: exit 0
- `flutter test` -- expected: tất cả pass
- `flutter build appbundle --flavor dev --release --obfuscate --split-debug-info=build/symbols` và `flutter build web --release --dart-define=FLAVOR=prod --source-maps` -- expected: build thành công
- `flutter test integration_test --flavor dev` trên emulator/thiết bị -- expected: pass

**Manual checks:**
- Cài bản dev và prod cạnh nhau trên Android: hai app, đúng tên, màn chờ tiếng Việt.
