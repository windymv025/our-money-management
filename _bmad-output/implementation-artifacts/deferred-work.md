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
