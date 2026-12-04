---
title: 'Story 5.6: Sẵn sàng phát hành lên kênh thử nghiệm Google Play'
type: 'chore'
created: '2026-12-04'
status: 'blocked'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/docs/firebase-environments.md'
  - '{project-root}/_bmad-output/implementation-artifacts/deferred-work.md'
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** Epic 5 đã xong phần đồng ý, chính sách, xuất, xoá (5.1–5.5) nhưng chưa có danh sách kiểm tra phát hành, chưa có quy trình khôi phục sao lưu được tập dượt, và job `play-upload` trong `.github/workflows/ci.yml` vẫn `if: false`. Gia đình chưa cài được app qua Google Play.

**Approach:** Trong repo: một file danh sách kiểm tra phát hành có ô đánh dấu đọc được bằng máy, một script kiểm cổng (mọi ô đã đánh dấu, không còn dấu `RELEASE-GATE` trong `web/privacy/index.html`), sổ tay khôi phục sao lưu, và ký bản `prod` từ biến môi trường để CI ký được. Ngoài repo (Vuong làm tay): mọi bước trên `prod`, Play Console, Cloudflare `prod`, khoá ký, secret, tập dượt khôi phục trên `dev`, và sửa job `play-upload` trong `.github/`.

## Boundaries & Constraints

**Always:** Cổng chỉ qua khi mọi mục đã được Vuong đánh dấu; script đọc file, không gọi mạng. Bản `prod` gửi lên Play ký bằng khoá phát hành, build `--release --obfuscate --split-debug-info=build/symbols/prod`, và có `WEB_ORIGIN` của tên miền `prod` (hoặc `config/app.privacy_policy_url` đã đặt trên `prod`). Sao lưu `prod` giữ đúng 14 ngày, PITR 7 ngày. Chuỗi trong tài liệu theo AGENTS.md (code, comment tiếng Anh).

**Never:** Phiên tự động không sửa `.github/`, không deploy hay ghi gì lên `prod`, không tạo tài nguyên đám mây (database khôi phục, Worker `prod`, service account), không tải lên Play, không tự đặt con số Q7 hay tên/email liên hệ, không commit khoá ký hay `key.properties`. Không bao giờ để bản ký bằng khoá debug đi lên Play.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Cổng qua | mọi `- [x]` trong file kiểm tra, không còn `RELEASE-GATE` trong trang chính sách | script thoát 0, in "release checklist complete" | — |
| Còn ô chưa đánh dấu | một dòng `- [ ]` | thoát 1, in từng mục còn mở | — |
| Còn dấu RELEASE-GATE | `<!-- RELEASE-GATE Q7 ... -->` còn trong `web/privacy/index.html` | thoát 1, nêu dấu còn lại | — |
| Thiếu file | file kiểm tra không có | thoát 1, nêu đường dẫn thiếu | — |
| Có khoá phát hành qua env | `ANDROID_KEYSTORE_PATH` + mật khẩu + alias đặt | bản release ký bằng khoá đó | thiếu một biến thì Gradle dừng, không lặng lẽ ký debug |

</intent-contract>

## Code Map

- `.github/workflows/ci.yml:317` -- job `play-upload` `if: false`, placeholder; Vuong sửa tay (phiên tự động không được sửa `.github/`).
- `.github/workflows/ci.yml` job `build-android` -- đã build AAB `--obfuscate --split-debug-info`; chưa ký khoá thật (comment "signed with the debug key").
- `android/app/build.gradle.kts:13-20,58-81` -- đọc `android/key.properties`; không có thì ký khoá debug. Thêm nguồn env cho CI.
- `web/privacy/index.html:118,130` -- dấu `RELEASE-GATE Q7` và `RELEASE-GATE contact` mà cổng phải kiểm.
- `test/web/privacy_page_test.dart` -- test trang chính sách; không đổi (dấu do Vuong gỡ khi điền nội dung).
- `lib/app/flavor.dart:71-79` -- `WEB_ORIGIN`; `prod` Android chưa có tên miền thì link chính sách không mở.
- `docs/firebase-environments.md:1309-1400` -- Console checklist và "What each project holds": App Check `prod`, sao lưu 14 ngày, cảnh báo chưa làm.
- `_bmad-output/implementation-artifacts/deferred-work.md:43-50` -- ba mục RELEASE-GATE (Q7, contact, `WEB_ORIGIN`).
- `wrangler.jsonc` -- chỉ có Worker `ourmoney-dev`; chưa có Worker/tên miền `prod`.
- `tool/check_imports.dart` -- mẫu script Dart chạy bằng `dart run tool/...`.

## Tasks & Acceptance

**Execution (trong repo):**
- `docs/release-checklist.md` -- tạo danh sách kiểm tra phát hành: mỗi mục một dòng `- [ ]` có mã (CR-1, CR-2, CR-3, CR-10 trên `prod`; link S8 và chính sách ở Data safety; tên miền trùng developer website; Q7 và contact đã điền; App Check `prod` enforce; sao lưu 14 ngày + PITR 7 ngày; tập dượt khôi phục `dev` ngày …; khoá ký và SHA-256 trong Firebase `prod`; Rules/indexes/Functions đã deploy `prod`) -- nguồn duy nhất mà cổng đọc.
- `tool/release/check_release_gate.dart` -- đọc `docs/release-checklist.md` và `web/privacy/index.html`, thoát 1 và liệt kê mục mở / dấu `RELEASE-GATE` còn lại, thoát 0 khi xong -- job `play-upload` gọi script này trước khi tải lên.
- `test/tool/check_release_gate_test.dart` -- test đủ các dòng của I/O Matrix bằng file tạm.
- `docs/backup-restore.md` -- sổ tay: bật sao lưu hằng ngày giữ 14 ngày + PITR 7 ngày, restore sang database mới (`gcloud firestore databases restore`), đối soát (đếm document theo collection, so số dư bằng file xuất JSON của Story 5.2), xoá database tạm; mục "Lần tập dượt" để Vuong ghi ngày và kết quả trên `dev`.
- `android/app/build.gradle.kts` -- ngoài `key.properties`, nhận khoá từ env (`ANDROID_KEYSTORE_PATH`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`); thiếu một phần thì dừng build.
- `docs/play-release.md` -- nội dung job `play-upload` đã soạn sẵn để Vuong dán vào `ci.yml`: `needs: [build-android, e2e-web]`, chỉ trên `push` vào `main`, chạy `dart run tool/release/check_release_gate.dart`, giải mã keystore từ secret, build `prod` với `WEB_ORIGIN`, tải lên track `internal` bằng action Play đã ghim SHA, giữ symbols làm artifact; danh sách secret cần tạo.

**Execution (Vuong làm tay, ngoài repo — điều kiện mở khoá):**
1. Chọn tên miền `prod`, tạo Worker `ourmoney-prod` trên Cloudflare, thêm domain vào Authorized domains của `prod`.
2. Chốt Q7 với người có chuyên môn pháp lý; điền tên nhà phát triển + email liên hệ; gỡ hai dấu `RELEASE-GATE` trong `web/privacy/index.html`.
3. Tạo khoá phát hành, thêm SHA-1/SHA-256 vào app Android `prod` (Google sign-in, Play Integrity), enforce App Check `prod`.
4. Deploy Rules, indexes, Functions lên `prod`; bật sao lưu 14 ngày + PITR 7 ngày; kiểm CR-1, CR-2, CR-3, CR-10 trên `prod`.
5. Tạo app trên Play Console, khai Data safety (link S8 + link chính sách), developer website cùng tên miền, service account Play + secret GitHub.
6. Tập dượt khôi phục trên `dev` theo `docs/backup-restore.md` (tạo database tạm), ghi kết quả.
7. Sửa job `play-upload` trong `.github/workflows/ci.yml` theo `docs/play-release.md`.

**Acceptance Criteria:**
- Given `docs/release-checklist.md` còn mục mở hoặc trang chính sách còn `RELEASE-GATE`, when job `play-upload` chạy, then job dừng trước khi build/tải lên và nêu mục còn mở.
- Given mọi mục đã đánh dấu, when merge vào `main`, then AAB `prod` ký khoá phát hành, `--obfuscate --split-debug-info`, lên track thử nghiệm Google Play.
- Given sổ tay khôi phục, when tập dượt trên `dev`, then khôi phục thành công và mục "Lần tập dượt" ghi ngày, các bước, kết quả đối soát.

## Spec Change Log

## Review Triage Log

## Design Notes

Story này chủ yếu là việc vận hành. Phiên tự động chỉ làm được phần trong repo; mọi AC đều phụ thuộc bước tay ở trên, và một AC (bật job CI) chỉ hoàn tất khi sửa `.github/`. Vì vậy spec dừng `blocked` ngay sau khi lập kế hoạch. Mở khoá: Vuong làm xong bước 1–3 (đủ để biết `WEB_ORIGIN` và có nội dung chính sách), đặt `status: ready-for-dev`, commit, chạy lại; phiên tự động làm phần trong repo, các bước 4–7 vẫn là của Vuong và được đánh dấu trong `docs/release-checklist.md`.

## Verification

**Commands:**
- `dart format --output=none --set-exit-if-changed tool/release test/tool` -- expected: không đổi.
- `flutter analyze` -- expected: không lỗi.
- `flutter test test/tool/check_release_gate_test.dart` -- expected: pass.
- `dart run tool/release/check_release_gate.dart` -- expected: thoát 1, liệt kê mục mở (chưa phát hành).
- `flutter build appbundle --flavor prod --release --obfuscate --split-debug-info=build/symbols/prod` -- expected: build được khi không có khoá (ký debug, như CI hiện nay).
- Automation tests -- deferred to epic QA (story không đổi màn hình).

## Auto Run Result

Status: blocked
Blocking condition: Story 5.6 cần các bước tay ngoài repo và việc trong danh sách "Ask Vuong": chọn tên miền và tạo Worker Cloudflare `prod`; chốt Q7 với người có chuyên môn pháp lý và điền tên/email liên hệ vào trang chính sách; tạo khoá ký phát hành và đăng ký SHA trên Firebase `prod`; deploy Rules/Functions lên `prod` và kiểm CR-1, CR-2, CR-3, CR-10 trên `prod`; bật sao lưu 14 ngày + PITR 7 ngày trên `prod`; tạo app trên Play Console, khai Data safety và developer website, tạo service account Play và secret GitHub; tập dượt khôi phục trên `dev` (tạo database tạm = thay đổi tài nguyên đám mây); sửa job `play-upload` trong `.github/workflows/ci.yml` (phiên tự động không được sửa `.github/`; tải lên Play là việc "Ask Vuong").
