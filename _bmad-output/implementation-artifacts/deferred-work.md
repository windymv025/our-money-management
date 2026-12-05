# Deferred Work

- source_spec: `_bmad-output/implementation-artifacts/spec-1-1-khung-app-flutter.md`
  summary: `ConsentGatedErrorReporter` chuyển nguyên `error`, thông điệp và `reason` tới sink, chưa có bước lọc dữ liệu AD-15 (số tiền, ghi chú, tên Tài khoản tiền/Danh mục/Quỹ) trước khi gửi ra ngoài.
  evidence: Story 1.1 dùng `NoopErrorSink` nên chưa có gì rời máy; Story 1.2 nối Crashlytics/Sentry thẳng qua sink, lúc đó cần lọc hoặc hook làm sạch kèm test (review BH10, mức medium chưa xảy ra).
- source_spec: `_bmad-output/implementation-artifacts/spec-1-1-khung-app-flutter.md`
  summary: `android/app/src/main/AndroidManifest.xml` còn `allowBackup` mặc định (true) và chưa có `dataExtractionRules` loại trừ mọi dữ liệu app (AD-15).
  evidence: Khung 1.1 chưa lưu dữ liệu nào; phải xong trước khi cache Firestore offline có dữ liệu sổ (Story 1.2/3.3), nếu không dữ liệu tài chính lên sao lưu đám mây Android (review BH19).
- source_spec: `_bmad-output/implementation-artifacts/spec-1-1-khung-app-flutter.md`
  summary: Lệnh build AAB trong `AGENTS.md` dùng `--split-debug-info=build/symbols` chung cho mọi flavor, còn CI dùng `build/symbols/<flavor>`; build cả hai flavor ở máy sẽ ghi đè symbols của nhau.
  evidence: Sửa chạm file hướng dẫn agent (`AGENTS.md`) nên để Vuong quyết; đổi thành `build/symbols/<flavor>` cho khớp CI (review BH20).
- source_spec: `_bmad-output/implementation-artifacts/spec-1-2-hai-moi-truong-firebase-va-emulator.md`
  summary: Chưa có test nào chạy `bootstrap()` với reporter mặc định để chứng minh sink là Crashlytics (Android) / Sentry (web) chứ không phải `NoopErrorSink`.
  evidence: Mọi test bootstrap truyền `RecordingErrorReporter`; dựng Crashlytics cần platform channel. Story 1.6 (bật collection sau đồng ý) nên kiểm đường này end-to-end (review VG2).
- source_spec: `_bmad-output/implementation-artifacts/spec-1-2-hai-moi-truong-firebase-va-emulator.md`
  summary: `AGENTS.md` cần ghi pipeline tự động giờ cần thêm `npx`, `java`, `curl`, và bỏ chữ "which must be running" vì lệnh đi kèm là `emulators:exec` (tự bật/tắt Emulator).
  evidence: Sửa file hướng dẫn agent nên để Vuong quyết (review BH10, BH17).

## Deferred from: code review of epic 3 (2026-12-02)

- source_spec: `_bmad-output/implementation-artifacts/spec-3-13-chi-tiet-tai-khoan-tien-va-dieu-chinh-so-du.md`
  summary: ID Danh mục điều chỉnh là UUID v5 (`companionId(householdId, 'adjustment-category:<kind>')`) ngoài các trường hợp AD-7 cho phép.
  evidence: Spine AD-7 chỉ cho v5 với bản ghi định kỳ, import, ngân sách và companion `(primary_id, role)`; cần thêm ca vào spine hoặc đổi cách đặt ID — để Vuong quyết.
- source_spec: `_bmad-output/implementation-artifacts/spec-3-2-cong-ghi-duy-nhat-ledgerwriter-va-giao-thuc-ghi.md`
  summary: Rules sổ chỉ kiểm giao thức ghi: không kiểm `amount` là int, `currency`, dạng `occurred_on`, độ dài `note`/`tags`, `categories.parent_id` (hai cấp, cùng loại), và mục `history` không gắn với Giao dịch hay kiểm tham chiếu tài khoản trong `before/after` (AD-4).
  evidence: Review epic 3 (blind data, acceptance data) và security review "dưới ngưỡng"; một client tự chế có thể làm document biến khỏi `LedgerStore` của mọi thành viên hoặc làm giả Lịch sử sửa trong Hộ.
- source_spec: `_bmad-output/implementation-artifacts/spec-3-2-cong-ghi-duy-nhat-ledgerwriter-va-giao-thuc-ghi.md`
  summary: DTO bỏ cả document khi gặp giá trị enum chưa biết (`type` tài khoản, `origin`/`kind` Giao dịch) và ảnh chụp `before/after` của Lịch sử sửa bỏ trường chưa biết.
  evidence: Trái AD-12/AD-20 (thay đổi schema chỉ thêm, DTO giữ trường chưa biết); quan trọng trước Epic 7 (loại tài khoản mới, origin AI).
- source_spec: `_bmad-output/implementation-artifacts/spec-3-15-goi-y-ghi-chu.md`
  summary: Gợi ý ghi chú không có xoá/tỉa, hai máy offline tạo trùng khoá (ID UUID v7), máy offline sau khi rời Hộ vẫn ghi lại, `endMembership` xoá không giới hạn trong một transaction.
  evidence: Review epic 3 (blind data, edge data); cần ID v5 theo khoá hoặc Command dọn dẹp theo trang.
- source_spec: `_bmad-output/implementation-artifacts/spec-3-6-danh-muc-hai-cap.md`
  summary: `settings/display` ghi thẳng Firestore, không qua outbox: đổi offline không được đếm và lần từ chối sau khi mở lại app không được báo.
  evidence: `lib/data/firestore/firestore_household_settings_repository.dart`; review epic 3 (blind data).
- source_spec: `_bmad-output/implementation-artifacts/spec-3-3-dong-bo-so-va-kho-so-tren-may.md`
  summary: Test Web Locks (`test/services/impl/device_lock_web_test.dart`, `@TestOn('browser')`) không chạy trong CI hay local CI.
  evidence: Cần thêm bước `flutter test --platform chrome …` vào `.github/workflows/ci.yml` và `tool/automation/local_ci.sh`; phiên tự động không được sửa `.github/`.

## Deferred from: Story 5.5 (2026-12-04)

- source_spec: `_bmad-output/implementation-artifacts/spec-5-5-trang-xoa-tai-khoan-cong-khai-va-chinh-sach-bao-mat-toi-thieu.md`
  summary: Q7 — thời hạn giữ bản ghi đồng ý, nhật ký thao tác (`audit_log`) và dấu đã xoá (`users/{uid}` chỉ còn `deleted_at`, job `delete_account`) sau khi xoá tài khoản chưa được chốt; `web/privacy/index.html` đoạn `id="consent-retention"` (dấu `RELEASE-GATE Q7`) chỉ ghi "đang được xác định".
  evidence: PRD Q7, chỉ chủ sản phẩm cùng người có chuyên môn pháp lý quyết; phải ghi con số vào trang chính sách trước lần phát hành Google Play đầu, Story 5.6 kiểm dấu `RELEASE-GATE Q7`.
- source_spec: `_bmad-output/implementation-artifacts/spec-5-5-trang-xoa-tai-khoan-cong-khai-va-chinh-sach-bao-mat-toi-thieu.md`
  summary: RELEASE-GATE contact — mục Liên hệ của `web/privacy/index.html` chưa nêu tên nhà phát triển (bên kiểm soát dữ liệu) và email liên hệ về quyền riêng tư; dấu `<!-- RELEASE-GATE contact: ... -->` đánh dấu chỗ ghi.
  evidence: Chính sách Google Play đòi trang chính sách nêu bên kiểm soát dữ liệu và cách liên hệ; chỉ Vuong quyết tên và email (không được tự đặt); Story 5.6 kiểm dấu trước lần phát hành đầu.
- source_spec: `_bmad-output/implementation-artifacts/spec-5-5-trang-xoa-tai-khoan-cong-khai-va-chinh-sach-bao-mat-toi-thieu.md`
  summary: RELEASE-GATE — bản Android `prod` build không có `WEB_ORIGIN` thì link chính sách (S2, S34, S8) không có địa chỉ và báo "Chưa mở được chính sách bảo mật".
  evidence: `privacyPolicyUrlProvider` lấy `config/app.privacy_policy_url`, không có thì `<web origin>/privacy/`, mà `webOriginOf(Flavor.prod)` là `null` khi chưa chọn tên miền (Q1); Story 5.6: chọn tên miền `prod` và build với `WEB_ORIGIN`, hoặc đặt `config/app.privacy_policy_url` trên `prod`.

## Deferred from: Story 6.5 (2026-12-05)

- source_spec: `_bmad-output/implementation-artifacts/spec-6-5-doi-giao-dich-giua-so-chung-va-quy-rieng.md`
  summary: Sửa một Chuyển khoản ở sổ chung mà vẫn ở sổ chung nhưng thêm, bỏ hoặc đổi phía `pf:` (vd Techcombank → Vietcombank thành Techcombank → Quỹ của mình, hay Techcombank → Quỹ A thành Techcombank → Vietcombank, hay đảo ⇄ một Chuyển khoản có phía Quỹ) vẫn bị từ chối như Story 6.2: `zoneEditOf` trả `refused`, S11 không hiện lựa chọn đó.
  evidence: Phạm vi "Never" của spec 6.5; cần `transfer_side` tạo/đổi cùng batch với một `update` giữ vùng (và luật Rules cho pin khác `side` vốn chỉ-cho-tạo), chưa có thiết kế.
- source_spec: `_bmad-output/implementation-artifacts/spec-6-5-doi-giao-dich-giua-so-chung-va-quy-rieng.md`
  summary: Một Chuyển khoản đã rời sổ chung giữ nguyên `transfer_side` cũ (chỉ-cho-tạo), nên mọi lần chuyển nó về sổ chung với Quỹ của mình ở phía kia (vd A→X đã có pin `source/A`, chuyển vào vùng riêng rồi sửa thành X→A) bị `zoneEditOf` từ chối mãi mãi; S11 chỉ ẩn lựa chọn đó, không nói lý do.
  evidence: `transfer_sides` chỉ-cho-tạo, `repin` giữ `side` (AD-3); cần thiết kế đổi `side` của pin (hoặc xoá pin trong Command) trước khi mở trường hợp này.
- source_spec: `_bmad-output/implementation-artifacts/spec-6-5-doi-giao-dich-giua-so-chung-va-quy-rieng.md`
  summary: Ảnh hoá đơn không đi theo khi Giao dịch đổi vùng (document ảnh `pending_move`, chép tệp Storage của AD-22).
  evidence: Chưa có tính năng ảnh trong mã; story ảnh (FR-19) làm phần này.
- source_spec: `_bmad-output/implementation-artifacts/spec-6-5-doi-giao-dich-giua-so-chung-va-quy-rieng.md`
  summary: Phí đã bị một lần sửa trước bỏ (xoá mềm) rồi được thêm lại trong chính lần sửa đổi vùng: `UpdateTransfer` tạo phí (`create`) ở vùng mới; nếu vùng đó còn xác ghi `moved` của phí (phí từng đổi vùng trước đó) thì Rules từ chối `create` lên xác ghi và batch vào "Không đồng bộ được".
  evidence: Trường hợp hiếm (phí đổi vùng, bị bỏ, Chuyển khoản đổi vùng ngược lại cùng lúc thêm phí); cần `move` từ một phí đã xoá mềm, mà AD-22 chỉ cho `move_out` trên document còn sống.
- source_spec: `_bmad-output/implementation-artifacts/spec-6-5-doi-giao-dich-giua-so-chung-va-quy-rieng.md`
  summary: Một lần chuyển vùng bị từ chối, vì bất kỳ lý do nào (`olderEdit`, `deleted`, `oldSchema`…), không được ghi thành `rejected_version` trong Lịch sử sửa; batch ở lại danh sách "Không đồng bộ được" cho tới khi người dùng xem và bỏ nó (`historyKeepsEveryTransaction` là `false` cho mọi batch có `move_out`).
  evidence: Vùng đích không có Giao dịch nên Rules không nhận mục `rejected_version` ở đó, còn ghi vào vùng cũ thì lộ nội dung riêng ra sổ chung.
