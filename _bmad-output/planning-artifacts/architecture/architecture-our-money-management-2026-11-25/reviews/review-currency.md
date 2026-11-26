# Review — Độ mới và kiểm chứng thực tế (currency lens)

- **Đối tượng:** `ARCHITECTURE-SPINE.md` (bản cập nhật 2026-11-26)
- **Ngày review:** 2026-11-26
- **Lens:** mọi quyết định đã cam kết có được kiểm chứng trên web / registry / máy thật, hay chỉ khẳng định từ trí nhớ? Phiên bản hiện hành, công nghệ còn tồn tại và còn hợp, mặc định hiện tại.
- **Cách kiểm:** `flutter --version` trên máy; pub.dev API (`https://pub.dev/api/packages/<name>`); npm registry (`https://registry.npmjs.org/<name>`); mã nguồn FlutterFire và firebase-tools trên GitHub (nhánh `main`); tài liệu chính thức Firebase, Flutter, Cloudflare, WebKit.

## Tổng hợp

| Kết quả | Số mục |
| --- | --- |
| Confirmed (đúng, có thể kèm ghi chú) | 27 |
| Contradicted (sai hoặc lỗi thời) | 5 |
| Unverifiable (chưa kiểm chứng được) | 2 |

Các mục **contradicted**:

1. **C-1** TypeScript 7.0.2 không dùng được với typescript-eslint / ts-jest hiện hành → ghim TypeScript 6.0.3.
2. **C-2** Deferred "Node 24 còn beta" → sai; Node 24 GA trên Firebase từ 11/2025. Bỏ dòng Deferred; không lùi về Node 22 (xung đột `@firebase/rules-unit-testing` 6).
3. **C-3** Lý do "free quota chỉ cho `(default)`" → sai; free quota thuộc database tạo đầu tiên. Lý do thật để giữ `(default)` là Storage Rules chỉ đọc được `(default)`.
4. **C-4** AD-16 ngầm định có giai đoạn trước Blaze → sai với P1: Functions, Storage, Crashlytics web, backup, PITR đều cần Blaze.
5. **C-5** Conventions "`--obfuscate --split-debug-info`" cho mọi build phát hành → web không hỗ trợ.

---

## A. Bảng Stack — phiên bản và độ phù hợp

Tất cả số phiên bản trong bảng Stack khớp bản `latest` trên registry tại 2026-11-26. Ràng buộc SDK của mọi package Dart (`^3.12.0`, `>=3.13.0`, `flutter >=3.44.0`) thoả với Flutter 3.50.1 / Dart 3.14.0.

| # | Mục | Spine | Thực tế (2026-11-26) | Kết quả |
| --- | --- | --- | --- | --- |
| A1 | Flutter / Dart | 3.50.1 / 3.14.0 | Stable hiện hành 3.50.1 (Dart 3.14.0, phát hành 2026-11-20); khớp `flutter --version` trên máy | Confirmed |
| A2 | flutter_riverpod / riverpod_annotation / riverpod_generator | 3.5.0 / 4.0.8 / 4.0.10 | Đúng latest (2026-11-06). `riverpod_annotation 4.0.8` phụ thuộc `riverpod 3.5.0`, `riverpod_generator 4.0.10` phụ thuộc `riverpod_annotation 4.0.8` → bộ ba nhất quán | Confirmed |
| A3 | go_router | 18.1.4 | Đúng latest (2026-11-09), cần Flutter ≥3.44 | Confirmed |
| A4 | freezed / json_serializable | 4.0.3 / 6.15.2 | Đúng latest; freezed cần Dart ≥3.13 | Confirmed |
| A5 | firebase_core … firebase_app_check (9 plugin FlutterFire) | 5.2.0, 7.2.0, 7.1.0, 7.1.0, 14.1.0, 7.1.0, 6.1.0, 13.1.0, 0.5.2 | Đúng latest, cùng đợt phát hành 2026-11-16. `firebase_crashlytics` chỉ khai báo nền tảng android/ios/macos → **không có web**, đúng như AD-17 nói | Confirmed |
| A6 | flutter_local_notifications | 23.0.4 | Đúng latest (2026-11-23). Hợp cho nhắc cục bộ theo lịch trên Android (`zonedSchedule` + package `timezone`). Ghi chú: cần core library desugaring, AGP ≥9.1.1, `compileSdk 37`; quyền `POST_NOTIFICATIONS` (Android 13+), `SCHEDULE_EXACT_ALARM`/`USE_EXACT_ALARM` hoặc chế độ inexact, `RECEIVE_BOOT_COMPLETED` để đặt lại sau khởi động. Bản 23 **đã có web** nhưng web "không hỗ trợ thông báo hẹn giờ hay lặp" → xác nhận lựa chọn Web Push qua Command cho web (AD-5) là đúng | Confirmed |
| A7 | home_widget | 0.10.0 | Đúng latest (2026-09-17). Nền tảng android + ios; hỗ trợ widget tương tác gọi Dart, gửi dữ liệu và `updateWidget` → hợp với widget thêm nhanh Android (FR-22). Widget viết bằng mã native, không bằng Flutter | Confirmed |
| A8 | local_auth | 3.0.2 | Đúng latest (2026-07-09). Nền tảng android/ios/macos/windows, **không có web** → khớp việc spine dùng WebAuthn trên web | Confirmed |
| A9 | uuid | 4.6.0 | Đúng latest. Có `v5()` và `v7()` → đủ cho AD-7 | Confirmed |
| A10 | decimal | 3.2.7 | Đúng latest (2026-11-23); `parse`/`tryParse` từ chuỗi → hợp với "tỷ giá lưu chuỗi thập phân". **Lưu ý:** `Decimal.round()` dùng `_Rounding.halfUp` (làm tròn nửa lên, xa số 0), **không có half-even**. AD-10 yêu cầu half-even → hàm quy đổi trong `domain/money` phải tự cài half-even | Confirmed (kèm sửa) |
| A11 | intl / very_good_analysis | 0.20.3 / 11.0.0 | Đúng latest; `decimal` chấp nhận `intl >=0.19 <0.21` → tương thích | Confirmed |
| A12 | Cloud Functions Node.js | 24 | Node 24 là runtime **GA** trên Cloud Functions for Firebase (xem C-2) | Confirmed |
| A13 | TypeScript | 7.0.2 | Đúng latest npm, nhưng **không hợp** với toolchain Functions (xem C-1) | **Contradicted** |
| A14 | firebase-functions / firebase-admin | 7.4.0 / 14.5.1 | Đúng latest. Peer của firebase-functions 7.4.0: `firebase-admin ^11 … ^14` → tương thích. firebase-admin 14 cần Node ≥22 | Confirmed |
| A15 | firebase-tools / @firebase/rules-unit-testing | 15.37.0 / 6.0.0 | Đúng latest. `@firebase/rules-unit-testing 6.0.0` yêu cầu **Node ≥24.12.0** và peer `firebase ^13` (latest 13.4.0) → CI phải dùng Node 24.12+ và thêm `firebase@13` vào devDependencies | Confirmed (kèm ghi chú) |
| A16 | Deferred: package `excel` không cập nhật từ 8/2024 | — | Latest 4.0.6, phát hành 2024-08-20 | Confirmed |

Nguồn: https://pub.dev/api/packages/<name> ; https://registry.npmjs.org/<name> ; https://storage.googleapis.com/flutter_infra_release/releases/releases_windows.json ; https://pub.dev/packages/flutter_local_notifications ; https://pub.dev/packages/home_widget ; https://github.com/a14n/dart-decimal/blob/master/lib/decimal.dart (dòng `Decimal round({int scale = 0}) => _roundToScale(scale, _Rounding.halfUp);`) ; https://github.com/Daegalus/dart-uuid/blob/main/lib/uuid.dart

**Đề xuất sửa spine (A10, A15):**
- AD-10: thêm "half-even tự cài trong `domain/money`; không dùng `Decimal.round()` (half-up)".
- Stack: thêm dòng `firebase` (JS, dev) `13.4.0`; ghi "CI Node ≥24.12".

---

## B. Khả năng Firebase mà các AD dựa vào

### B1. Firestore web: persistent cache nhiều tab, không giới hạn kích thước (AD-18) — Confirmed

- FlutterFire `Settings` có đủ: `persistenceEnabled`, `cacheSizeBytes` + hằng `Settings.CACHE_SIZE_UNLIMITED` (-1), `webPersistentTabManager` với `WebPersistentMultipleTabManager()` / `WebPersistentSingleTabManager(forceOwnership:)`. Mặc định `null` = một tab.
- `cloud_firestore_web` chuyển các setting này thành `persistentLocalCache({cacheSizeBytes, tabManager: persistentMultipleTabManager()})` của JS SDK.
- Mã đúng: `FirebaseFirestore.instance.settings = const Settings(persistenceEnabled: true, cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED, webPersistentTabManager: WebPersistentMultipleTabManager());`
- Lưu ý: trang tài liệu Firebase vẫn hiển thị `enablePersistence(PersistenceSettings(synchronizeTabs: true))` cho Flutter web — đây là API cũ; dùng `Settings` như trên. `copyWith` của `Settings` có assert khoảng 1 MB–100 MB; đặt cache qua constructor, không qua `copyWith`.
- Persistence web chỉ hỗ trợ Chrome, Safari, Firefox; dữ liệu cache không tự xoá giữa các phiên (liên quan Deferred "làm sạch cache").
- Nguồn: https://github.com/firebase/flutterfire/blob/main/packages/cloud_firestore/cloud_firestore_platform_interface/lib/src/settings.dart ; https://github.com/firebase/flutterfire/blob/main/packages/cloud_firestore/cloud_firestore_web/lib/cloud_firestore_web.dart ; https://firebase.google.com/docs/firestore/manage-data/enable-offline
- **Đề xuất:** AD-18 ghi rõ tên setting như trên để dev không dùng `enablePersistence`.

### B2. Sao lưu Firestore hằng ngày giữ 14 ngày (AD-16) — Confirmed

- Mỗi database có tối đa một lịch daily và một lịch weekly; retention tối đa 14 tuần (`14w`). 14 ngày nằm trong giới hạn. Áp dụng cho Standard và Enterprise.
- Cần gói **Blaze**; tính phí lưu trữ bản sao lưu và phí khôi phục theo dung lượng.
- Nguồn: https://firebase.google.com/docs/firestore/backups

### B3. PITR 7 ngày (AD-16) — Confirmed, **có tính phí**

- "PITR data is retained for 7 days"; mặc định tắt; **không có free tier**, cần bật billing; tính theo GiB-tháng trên kích thước DB trung bình. Có mặt ở Standard edition (bảng so sánh editions liệt kê PITR cho cả hai).
- Nguồn: https://firebase.google.com/docs/firestore/pitr ; https://firebase.google.com/docs/firestore/pricing ; https://firebase.google.com/docs/firestore/editions
- **Đề xuất:** AD-16 ghi "PITR có phí lưu trữ riêng, không free tier".

### B4. Free quota chỉ cho `(default)` — **Contradicted (C-3)**

- Trang pricing: "exactly one free database per project" và "The first database you create (regardless of its ID) qualifies for the free quota."
- Quyết định dùng `(default)` vẫn đúng, nhưng vì lý do khác: **Storage Security Rules chỉ đọc được database `(default)`** (B9).
- Firestore mặc định là Standard edition khi không chọn edition.
- Nguồn: https://firebase.google.com/docs/firestore/pricing ; https://firebase.google.com/docs/firestore/quotas ; https://firebase.google.com/docs/firestore/editions
- **Đề xuất:** AD-16 ghi "database `(default)`, Standard edition, tạo đầu tiên (để nhận free quota); bắt buộc là `(default)` vì Storage Rules chỉ `firestore.get()` được `(default)`".

### B5. Vùng `asia-southeast1` (AD-16) — Confirmed, kèm hệ quả chi phí

- Firestore có `asia-southeast1` (Singapore) trong danh sách vùng.
- Cloud Storage: Always Free chỉ áp cho bucket ở US-CENTRAL1, US-EAST1, US-WEST1; bucket ở vùng khác tính giá chuẩn từ byte đầu tiên. Vị trí bucket không đổi được sau khi tạo.
- Nguồn: https://firebase.google.com/docs/firestore/locations ; https://firebase.google.com/docs/storage/faqs-storage-changes-announced-sept-2024
- **Đề xuất:** AD-16 ghi "Storage `asia-southeast1` không có Always Free — chấp nhận phí nhỏ đổi lấy độ trễ/vùng dữ liệu".

### B6. Thời điểm lên Blaze (AD-16 "Bật cảnh báo ngân sách từ ngày lên gói Blaze") — **Contradicted (C-4)**

- Câu chữ ngầm định có giai đoạn chạy Spark. Thực tế các thành phần P1 đều cần Blaze: Cloud Functions (Commands `redeemInvite`, `deleteAccount`); Cloud Storage for Firebase (bucket mặc định cần Blaze; từ 2026-02-03 project Spark mất quyền đọc/ghi bucket mặc định); Crashlytics web (cần Blaze); scheduled backups và PITR.
- Nguồn: https://firebase.google.com/docs/storage/faqs-storage-changes-announced-sept-2024 ; https://firebase.google.com/docs/crashlytics/web/get-started ; https://firebase.google.com/docs/firestore/backups
- **Đề xuất:** AD-16: "Cả `dev` và `prod` ở gói Blaze ngay từ P1 (Functions, Storage, Crashlytics web; prod thêm backup + PITR). Bật cảnh báo ngân sách khi tạo project."

### B7. Crashlytics cho web (AD-17) — Confirmed nhưng ở trạng thái **Preview**

- Có Crashlytics web chính thức: `getCrashlytics(app)` tự bắt lỗi window chưa xử lý và unhandled rejection; `recordError` cho lỗi đã bắt; hỗ trợ upload source map.
- Đây là **preview**: không SLA, không chính sách deprecation, có thể đổi không tương thích ngược. Cần Blaze; dùng Cloud Logging (telemetry) và Cloud Storage (source map), đều có phí ngoài mức free. CLI ≥15.35.0 cho `firebase crashlytics:setup` (spine dùng 15.37.0 → đủ).
- Tài liệu chỉ hướng dẫn Angular, Next.js, React, React Router, TanStack Router; không có Flutter.
- Nguồn: https://firebase.google.com/docs/crashlytics/web/get-started ; https://firebase.google.com/docs/reference/js/crashlytics
- **Đề xuất:** AD-17 ghi "Crashlytics web đang preview; `ErrorReporter` cách ly nó nên đổi sang dịch vụ khác (vd. Sentry) chỉ đụng adapter".

### B8. Flutter web gọi Crashlytics web qua interop (AD-17) — **Unverifiable (U-1)**

- Khả thi về mặt cung cấp: `firebase_core_web` dùng Firebase JS SDK `13.4.0` (`supportedFirebaseJsSdkVersion`) và tải từ gstatic; `https://www.gstatic.com/firebasejs/13.4.0/firebase-crashlytics.js` tồn tại (HTTP 200); npm `firebase@13.4.0` có export `./crashlytics`.
- Chưa kiểm chứng được: không có tài liệu hay ví dụ chính thức cho Flutter web; chưa rõ stack trace dart2js/dart2wasm sau minify có ánh xạ được về mã Dart qua source map Crashlytics hay không (cần `flutter build web --source-maps`); `getCrashlytics` tự bắt lỗi JS, còn lỗi Dart phải chuyển thủ công qua `recordError`.
- Nguồn: https://github.com/firebase/flutterfire/blob/main/packages/firebase_core/firebase_core_web/lib/src/firebase_sdk_version.dart ; https://www.gstatic.com/firebasejs/13.4.0/firebase-crashlytics.js
- **Đề xuất:** thêm một spike ngắn ở story khởi tạo: build web release với `--source-maps`, ném lỗi Dart, xem stack trace trên console Crashlytics. Ghi kết quả vào AD-17.

### B9. Storage Rules đọc Firestore (AD-19) — Confirmed, kèm giới hạn

- `firestore.get()` / `firestore.exists()` có trong Storage Rules, đường dẫn `/databases/(default)/documents/...`.
- Giới hạn: **tối đa 2 document Firestore mỗi lần đánh giá**; **chỉ database `(default)`**; lượt đọc tính phí Firestore; lần deploy đầu sẽ hỏi cấp IAM để nối hai sản phẩm.
- Kiểm thành viên (`members/{uid}`) + chủ sở hữu (so `uid` trong đường dẫn) chỉ cần 1 lượt đọc → vừa giới hạn.
- Nguồn: https://firebase.google.com/docs/storage/security/rules-conditions
- **Đề xuất:** AD-19 ghi "≤2 lượt `firestore.get` mỗi rule; chỉ đọc `members/{uid}`".

### B10. App Check cho Flutter web và Android (AD-6) — Confirmed

- `firebase_app_check 0.5.x`: `activate({providerWeb, providerAndroid = const AndroidPlayIntegrityProvider(), …})`. Web: `ReCaptchaV3Provider` hoặc `ReCaptchaEnterpriseProvider`. Android mặc định Play Integrity.
- Trang hướng dẫn Firebase vẫn dùng tên tham số cũ `androidProvider` / `webProvider`; mã nguồn 0.5.x dùng `providerAndroid` / `providerWeb`.
- Nguồn: https://github.com/firebase/flutterfire/blob/main/packages/firebase_app_check/firebase_app_check/lib/src/firebase_app_check.dart ; https://firebase.google.com/docs/app-check/flutter/default-providers
- **Đề xuất:** AD-6 ghi provider: Android Play Integrity, web reCAPTCHA Enterprise (hoặc v3), debug provider cho dev/CI; đăng ký domain Cloudflare (cả preview theo nhánh) vào khoá reCAPTCHA.

### B11. Cloud Functions Node.js 24 (Stack + Deferred) — **Contradicted (C-2)**

- firebase-tools `src/deploy/functions/runtimes/supported/types.ts`: `nodejs24` `status: "GA"` (commit "Update Node.js 24 runtime status to GA", #9523, 2025-11-25), deprecation 2028-04-30, decommission 2028-10-31. Bản tag `v15.37.0` cũng ghi GA. `nodejs26` mới là beta. `nodejs20` đã decommission 2026-10-30.
- Trang "manage functions" của Firebase vẫn chỉ liệt kê Node 18/20/22 — tài liệu cũ, không phản ánh CLI.
- Lùi về Node 22 sẽ xung đột với `@firebase/rules-unit-testing 6.0.0` (Node ≥24.12) nếu test Rules nằm cùng package/CI.
- Nguồn: https://github.com/firebase/firebase-tools/blob/main/src/deploy/functions/runtimes/supported/types.ts ; https://github.com/firebase/firebase-tools/pull/9475 ; https://docs.cloud.google.com/functions/docs/runtime-support
- **Đề xuất:** xoá dòng Deferred "Trạng thái Node 24 trên Functions"; Stack ghi "Node.js 24 (GA), `engines.node: "24"`".

### B12. Security Rules: create-only và "xoá thắng sửa trừ khôi phục" (AD-12, AD-13) — Confirmed, kèm chỉnh câu chữ

- Có đủ công cụ: `allow create` tách khỏi `allow update`; `resource` (trạng thái hiện tại) và `request.resource` (trạng thái sau ghi); `request.resource.data.diff(resource.data).affectedKeys().hasOnly([...])` để giới hạn trường thay đổi; `keys().hasOnly()` khi create.
- Giới hạn `get()`/`exists()`: 10 mỗi request đơn, 20 cho batch/transaction; vượt → permission denied. Batch AD-8 (bản ghi chính + đi kèm) mỗi thao tác đều kiểm `members/{uid}` — lượt get cùng document được cache, không tính trùng.
- Chỉnh câu chữ AD-12: thao tác khôi phục không thể "chỉ xoá `deleted_at`" vì cùng lần ghi phải đặt `server_updated_at`, `updated_at`, `updated_by`, `schema_version`, `write_op`. Rule đúng: `resource.data.deleted_at == null || (request.resource.data.write_op == 'restore' && request.resource.data.deleted_at == null && diff.affectedKeys().hasOnly(['deleted_at','write_op','server_updated_at','updated_at','updated_by','schema_version']))`.
- AD-13: một `set()` vào document đã có được Rules đánh giá là `update` (hành vi đã biết; trang tài liệu trên không nói rõ). Vì batch là tất cả-hoặc-không, lần sinh lặp bị từ chối sẽ kéo theo cả batch bị từ chối và cache cục bộ bị hoàn tác → nên ghi mỗi lần lặp trong batch riêng (lặp + bản ghi đi kèm của chính nó), không gộp nhiều lần lặp.
- Nguồn: https://firebase.google.com/docs/firestore/security/rules-conditions ; https://firebase.google.com/docs/firestore/security/rules-fields
- **Đề xuất:** sửa câu AD-12 như trên; AD-13 thêm "mỗi lần lặp một batch".

---

## C. Flutter web

### C1. Bật semantics khi khởi động (AD-18) — Confirmed, vẫn cần ở Flutter 3.50

- Tài liệu hiện hành: "For performance reasons, Flutter's web accessibility is not on by default." Cách bật: `SemanticsBinding.instance.ensureSemantics()` (import `package:flutter/semantics.dart`), gọi khi `kIsWeb`. Nếu không, người dùng phải bấm nút ẩn `aria-label="Enable accessibility"`.
- `ensureSemantics()` trả về `SemanticsHandle`; giữ handle suốt đời app (không `dispose`).
- Nguồn: https://docs.flutter.dev/ui/accessibility/web-accessibility ; https://api.flutter.dev/flutter/semantics/SemanticsBinding/ensureSemantics.html
- **Đề xuất:** AD-18 ghi tên API `SemanticsBinding.instance.ensureSemantics()` và lưu ý chi phí hiệu năng (đo trên máy Android tầm thấp chạy web).

### C2. `--obfuscate --split-debug-info` cho build phát hành (Conventions) — **Contradicted (C-5)**

- "Web apps don't support obfuscation." Hỗ trợ: `aar`, `apk`, `appbundle`, `ios`, `ipa`, `linux`, `macos`, `windows`. Web release đã minify sẵn.
- Nguồn: https://docs.flutter.dev/deployment/obfuscate
- **Đề xuất:** Conventions "Bảo mật build": "AAB dùng `--obfuscate --split-debug-info` và upload symbol lên Crashlytics; web release minify mặc định, build với `--source-maps` và upload source map lên Crashlytics web (không phục vụ `.map` công khai trên Cloudflare)".

---

## D. Công nghệ đã nêu tên: còn tồn tại, còn hợp, có mặc định tốt hơn không

### D1. TypeScript 7.0.2 cho Functions — **Contradicted (C-1)**

- TypeScript 7.0 (bản Go native) phát hành 2026-07-08; 7.0 chưa có API lập trình ổn định cho công cụ khác.
- `typescript-eslint` 8.74.0 (latest) peer `typescript >=4.8.4 <6.1.0`; `ts-jest` 29.4.15 peer `typescript >=4.3 <7`. Template `firebase init functions` (TypeScript) dùng ESLint + typescript-eslint → `npm install` lỗi ERESOLVE với TS 7.
- Microsoft cung cấp `@typescript/typescript6` (6.0.2) để công cụ cũ dùng API 6.0 song song.
- Nguồn: https://devblogs.microsoft.com/typescript/announcing-typescript-7-0/ ; https://registry.npmjs.org/typescript-eslint/latest ; https://registry.npmjs.org/ts-jest/latest ; https://github.com/typescript-eslint/typescript-eslint/issues/12518
- **Đề xuất:** Stack ghi "TypeScript 6.0.3" (latest 6.x). Xem lại khi typescript-eslint hỗ trợ TS 7 (dự kiến sau TS 7.1).

### D2. Cloudflare Pages (Structural Seed) — Confirmed còn hoạt động; có mặc định mới

- Pages không bị deprecate, nhưng Cloudflare khuyến nghị dự án mới dùng **Workers + Static Assets**; tính năng mới chỉ ra trên Workers.
- Nguồn: https://developers.cloudflare.com/workers/static-assets/migrate-from-pages/ ; https://developers.cloudflare.com/workers/static-assets/compatibility-matrix ; https://blog.cloudflare.com/pages-and-workers-are-converging-into-one-experience/
- **Đề xuất:** cân nhắc đổi "Pages" thành "Workers Static Assets" cho web app + site công khai (preview theo nhánh có ở cả hai). Không bắt buộc; nếu giữ Pages, ghi lý do.

### D3. Web Push nhắc ghi sổ cho người dùng iPhone (AD-5, FR-56) — Confirmed có điều kiện

- Web Push trên iOS/iPadOS chỉ chạy cho web app **đã thêm vào Màn hình chính** (iOS ≥16.4), manifest `display: standalone|fullscreen`, xin quyền từ thao tác của người dùng. Trong tab Safari thường không có Web Push. FCM hỗ trợ Safari iOS với các bước bổ sung.
- Nguồn: https://webkit.org/blog/13878/web-push-for-web-apps-on-ios-and-ipados/ ; https://firebase.blog/posts/2023/08/fcm-for-safari
- **Đề xuất:** AD-5 hoặc Capability map ghi "Web Push trên iPhone yêu cầu PWA đã cài vào Màn hình chính".

### D4. WebAuthn cho khoá app trên web (Capability map, FR-2) — **Unverifiable (U-2)**

- `local_auth` không có web (A8). Spine nêu "WebAuthn trên web" nhưng không nêu package hay cách gọi (interop `navigator.credentials` qua `package:web`, hay package pub.dev nào), nên không kiểm chứng được độ phù hợp hay độ mới.
- **Đề xuất:** ghi rõ cách làm (vd. interop `package:web` tới `navigator.credentials.create/get` với `userVerification: "required"`) hoặc đưa vào Deferred với story FR-2.

### D5. Các tên khác — Confirmed

- Firebase Auth, Remote Config, FCM, Analytics, Emulator Suite, GitHub Actions, Google Play track thử nghiệm: còn tồn tại và hợp.
- Không có thành phần đã ngừng (Dynamic Links, Workers Sites…) trong spine.
- Firestore editions: tạo DB không chọn edition → Standard. Standard có real-time + offline + backup + PITR. Nguồn: https://firebase.google.com/docs/firestore/editions

---

## Danh sách sửa spine đề xuất (gọn)

| Chỗ | Sửa |
| --- | --- |
| Stack | TypeScript `7.0.2` → `6.0.3` (C-1); Node.js `24` ghi GA; thêm `firebase` (JS, dev) `13.4.0`; ghi CI Node ≥24.12 |
| Deferred | Xoá dòng "Trạng thái Node 24 trên Functions" (C-2) |
| AD-16 | Lý do `(default)` = Storage Rules + DB đầu tiên nhận free quota (C-3); "Blaze cho cả dev và prod từ P1, cảnh báo ngân sách khi tạo project" (C-4); PITR có phí; Storage asia-southeast1 không có Always Free |
| Conventions — Bảo mật build | Obfuscate chỉ cho Android; web dùng minify + source map riêng tư (C-5) |
| AD-10 | Half-even tự cài, không dùng `Decimal.round()` |
| AD-12 | Khôi phục cho phép đổi `deleted_at` + các trường metadata, dùng `diff().affectedKeys().hasOnly(...)` |
| AD-13 | Mỗi lần lặp một batch riêng |
| AD-17 | Crashlytics web là preview; spike interop + source map (U-1) |
| AD-18 | Tên setting `Settings(persistenceEnabled, cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED, webPersistentTabManager: WebPersistentMultipleTabManager())`; `SemanticsBinding.instance.ensureSemantics()` |
| AD-19 | ≤2 lượt `firestore.get` mỗi rule, chỉ `(default)` |
| AD-6 | Provider App Check: Play Integrity / reCAPTCHA Enterprise / debug |
| Capability map | Cách làm WebAuthn (U-2); Web Push iPhone cần PWA đã cài |
| Structural Seed | Cân nhắc Cloudflare Workers Static Assets thay Pages |
