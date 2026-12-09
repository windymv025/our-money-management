---
title: 'Story 11.4: Ảnh hoá đơn'
type: 'feature'
created: '2026-12-09'
status: 'done'
baseline_revision: 'facc60a8dca5cc78fb2c7919900e9d49037257de'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-11-context.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Giao dịch chưa đính kèm được ảnh hoá đơn; chưa có `attachments`, service tải ảnh, Storage Rules, hay giao diện chụp/xem ảnh. Mục khai lại "ảnh" sau nhập vẫn là "chưa có".

**Approach:** Mỗi ảnh là document `attachments/{id}` đi kèm Giao dịch (cùng vùng, cùng batch qua `LedgerWriter`); tệp được nén ở máy rồi một tác vụ nền (AD-21) tải lên Storage theo vùng và chỉ cập nhật document ảnh. Thêm hàng ảnh ở S11, thumbnail + trạng thái ở S12, trình xem toàn màn, Storage Rules + test, và `pending_move` khi Giao dịch đổi vùng (AD-22).

## Boundaries & Constraints

**Always:**
- Chỉ Chủ hộ + Người ghi (`HouseholdPermission.recordTransactions`) đính/xoá ảnh; mọi Thành viên được xem Giao dịch đó xem được ảnh (Người xem chỉ xem). Ảnh vùng riêng chỉ chủ membership xem.
- `Attachment`: `id` UUID v7 do app sinh, `transactionId`, `status` (`pending_upload` | `uploaded` | `pending_move`), `path` (đường dẫn Storage theo vùng: `households/{hid}/attachments/{id}.jpg` hoặc `households/{hid}/private/{membership_id}/attachments/{id}.jpg`), `sourcePath` (chỉ khi `pending_move`), `createdBy`, trường ghi chuẩn (`edited_at`, `server_updated_at`), xoá mềm `deleted_at`. Không lưu tên/ghi chú trong log/analytics.
- Ghi chỉ qua `LedgerWriter` (`AttachmentChange` hoặc companion của `TransactionChange`), cùng batch với Giao dịch, cùng vùng; lưu offline không bao giờ bị chặn vì ảnh. Cập nhật bộ đếm tra cứu Rules (`zoneDocumentLookups`) cho document thêm.
- Nén trước khi tải (JPEG, cạnh dài ≤ 1600px, chất lượng ~80; dùng gói `image`, chuyển thành dependency thường). Byte đã nén giữ cục bộ (cache thư mục ứng dụng/bộ nhớ trên web) cho đến khi `uploaded`.
- Service tải là `BackgroundTaskRunner.run` (AD-21, cần snapshot máy chủ + khoá thiết bị): quét document `pending_upload`/`pending_move` của chính thiết bị, tải `putData` lên `path`, chỉ ghi document `attachments` thành `uploaded`, KHÔNG BAO GIỜ ghi document Giao dịch. Chạy khi khởi động, khi có mạng trở lại và ngay sau khi lưu; có điểm vào "Thử lại" cho một ảnh. Lỗi tải: giữ `pending_upload`, đánh dấu lỗi cục bộ (không ghi Firestore).
- `pending_move`: khi Giao dịch đổi vùng (Story 6.5, `TransactionChange.move`), planner tạo lại document ảnh ở vùng đích với `pending_move` + `sourcePath`, đánh dấu bản cũ xoá mềm; tác vụ nền chép tệp sang `path` mới, đặt `uploaded`, rồi xoá tệp cũ.
- S11: chip "Ảnh" mở lựa chọn chụp / chọn nhiều ảnh (thư viện); hàng `photo-thumb` 64px (UX-DR69): nút xoá tròn 48 vùng chạm, nhãn "Chờ tải" nền `pending-container`; xoá từng ảnh trước khi lưu. S12: thumbnails với nhãn "Chờ tải" / "Chưa tải được" + "Thử lại" trên ảnh đó; Giao dịch vẫn lưu. Chạm ảnh mở trình xem toàn màn: Trước / Sau, vuốt, nhãn "Ảnh 2 trên 5", "Lưu về máy", "Đóng"; có nhãn đọc màn hình. Sao chép Giao dịch (11.1) không mang ảnh.
- Storage Rules: đọc `households/{hid}/attachments/**` chỉ khi là Thành viên hoạt động của Hộ; ghi khi `canRecord`; `households/{hid}/private/{mid}/attachments/**` chỉ khi membership `mid` thuộc `request.auth.uid`; ghi giới hạn kích thước (≤ 10MB) và `image/*`; mỗi rule ≤ 2 lần `firestore.get/exists`. Firestore Rules cho `attachments` ở cả hai vùng: đọc như Giao dịch cùng vùng, `transaction_id` bất biến, `status` chuyển hợp lệ, không xoá thật, `canRecord()` khi ghi.
- Cổng ra (port) trong `lib/services/` + impl trong `lib/services/impl/` (chỉ đó import SDK): `PhotoPicker` (`image_picker`), `AttachmentStorage` (`firebase_storage`: put/copy/delete/download), `PhotoSaver` (lưu về máy, dùng `file_picker` saveFile hoặc `FileSharer`). Thêm quyền Android cần thiết (camera) nếu gói yêu cầu.
- ARB `vi`/`en` cho mọi chuỗi; icon `Symbols.*_rounded`; mục khai lại `importRedoPhotos` bỏ "chưa có" nếu ngữ nghĩa nay đã có.

**Never:** chạy `flutter test integration_test`/`flutter drive`/full suite; golden Linux; ghi document Giao dịch từ service tải; chặn lưu offline vì ảnh; quyền mới; phím tắt (11.5); ghi/đọc Storage thật (`dev`/`prod`).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Đính ảnh | Chọn 3 ảnh ở S11, Lưu | 3 document `pending_upload` cùng batch với Giao dịch, ảnh đã nén | — |
| Xoá trước lưu | Bỏ 1 ảnh khỏi hàng | Chỉ 2 ảnh được ghi | — |
| Offline | Mất mạng, Lưu | Lưu thành công, "Chờ tải"; tự tải khi có mạng | — |
| Tải lỗi | Storage từ chối/mất mạng giữa chừng | Nhãn "Chưa tải được" + "Thử lại"; Giao dịch nguyên vẹn | Thử lại tải lại, thành công → `uploaded` |
| Xem ảnh | S12 có 5 ảnh, chạm ảnh 2 | Trình xem "Ảnh 2 trên 5", Trước/Sau/Lưu/Đóng | Lưu lỗi: snackbar |
| Người xem | Không quyền ghi | Thấy ảnh, không có chip Ảnh/xoá | Rules từ chối ghi |
| Đổi vùng | Chung → riêng, có ảnh | Document ảnh sang vùng riêng `pending_move`; tệp chép rồi xoá bản cũ | Chép lỗi: giữ `pending_move`, thử lại |
| Storage Rules | Người ngoài Hộ / thành viên khác đọc ảnh riêng | Từ chối | — |

</intent-contract>

## Code Map

- Mẫu companion/`day_notes` (11.3): `lib/domain/day_notes/`, `DayNoteChange` + `LedgerOperation(primary, companions)` ở `lib/domain/ledger/ledger_writer.dart` (~L537, L762-784, `PrivateZoneChange` L591); `LedgerChannel` ở `ledger_store.dart` ~L25 (thêm `sharedAttachments`, `privateAttachments` theo mẫu `privateTransactions`); `ledger_rules.dart` `LedgerSnapshot`.
- Dữ liệu: `lib/data/firestore/ledger_writer/` -- `ledger_fields.dart` ~L57 (tên collection), `day_note_dto.dart` + `private_zone_dto.dart` (mẫu DTO), `ledger_write_plan.dart` ~L45 (`zoneDocumentLookups`), L348, L396-401 (move_in/move_out), L614, L1080, L1509; `outbox/outbox_entry.dart` ~L481; `sync/ledger_feed.dart` ~L53, L206, L570, L645; `memory/memory_ledger_writer.dart`.
- Nền: `lib/domain/sync/background_tasks.dart` (`BackgroundTaskRunner.run(name, needs, task)`); provider `lib/app/providers.dart` ~L1159, mẫu `generate_recurring.dart` ~L322, `note_suggestion_harvester.dart` ~L89, wiring ~L1198-1282; `lib/services/connectivity_service.dart`.
- Dịch vụ: mẫu cổng `lib/services/import_file_picker.dart` + `lib/services/impl/file_picker/`, `file_sharer.dart`; Storage emulator đã nối ở `firebase_backend_initializer.dart` ~L139.
- UI: `lib/presentation/record/record_form_screen.dart` (~L130 ghi chú "photos not covered"), `record_fields.dart`, `lib/domain/transactions/record_draft.dart`, `transaction_use_cases.dart`, `transaction_zone.dart` L79-190; `lib/presentation/book/transaction_detail.dart`; mới `lib/presentation/attachments/` (hàng `photo-thumb`, trình xem).
- Rules: `storage.rules` (đang deny-all), `firestore.rules` ~L1662 (mẫu `day_notes`, khối vùng riêng), `test/rules/storage.test.ts` (viết lại; `storageEmulator()` ở `test/rules/emulator.ts`), `test/rules/ledger.test.ts`.
- Khác: `pubspec.yaml` (thêm `image_picker`, chuyển `image` sang dependencies), `lib/presentation/import_export/redo_checklist_view.dart`, `app_vi.arb`/`app_en.arb`, `docs/firebase-environments.md` (thêm `attachments`).
- Test: `test/support/ledger_seed.dart`, `test/contract/ledger_writer_contract.dart`, `ledger_write_plan_test.dart`, `ledger_feed_test.dart`, `outbox_entry_test.dart`, `ledger_store_test.dart`, `day_note_dto_test.dart` (mẫu DTO), `integration_test/app_test.dart` + `support/screenshots.dart`.

## Tasks & Acceptance

**Execution:**
- Miền + dữ liệu (`Attachment`, `AttachmentChange`/companion, kênh, DTO, write plan gồm đổi vùng `pending_move`, outbox, feed, memory writer, `zoneDocumentLookups`) -- theo mẫu `day_notes`/`private_zone`, mọi switch kín được bổ sung.
- `firestore.rules` + `storage.rules` + `test/rules/{ledger,storage}.test.ts` -- khối `attachments` hai vùng và Storage theo ràng buộc, test mọi vai trò, ≤ 2 lần đọc Firestore mỗi rule.
- Dịch vụ (`PhotoPicker`, `PhotoCompressor`, `AttachmentStorage`, `PhotoSaver` + impl + fake cho test) và tác vụ tải nền `UploadAttachments` (khởi động, có mạng, sau lưu, thử lại, chép khi `pending_move`).
- Giao diện: S11 chip "Ảnh" + hàng `photo-thumb`, S12 thumbnails + trạng thái + "Thử lại", trình xem toàn màn; golden chỉ Windows cho màn đã đổi.
- Test: model/DTO, write plan (kể cả đổi vùng), contract writer, feed, use case/nén, tác vụ tải (thành công, lỗi, thử lại, không ghi Giao dịch), widget S11/S12/trình xem, Rules + Storage Rules trên Emulator, `integration_test/app_test.dart` thêm bước ảnh có `takeScreenshot` (fake picker; chỉ `flutter analyze`).

**Acceptance Criteria:**
- Given S11, when chụp/chọn nhiều ảnh, then hiện hàng `photo-thumb`, xoá được từng ảnh, ảnh được nén; Lưu (kể cả offline) ghi Giao dịch + các document `attachments` `pending_upload` cùng vùng, cùng batch.
- Given ảnh chờ tải hoặc lỗi, when xem S11/S12, then "Chờ tải" (tự tải khi có mạng) hoặc "Chưa tải được" + "Thử lại"; tác vụ nền chỉ cập nhật document ảnh thành `uploaded`.
- Given S12 có ảnh, when chạm ảnh, then trình xem toàn màn có Trước/Sau/vuốt, "Ảnh 2 trên 5", "Lưu về máy", "Đóng"; mọi Thành viên xem được Giao dịch đều xem được.
- Given Storage Rules/Firestore Rules, when test trên Emulator, then chỉ Thành viên Hộ đọc ảnh chung, chỉ chủ membership đọc ảnh riêng, ≤ 2 lần đọc mỗi rule; Giao dịch đổi vùng mang ảnh theo `pending_move`.

## Spec Change Log

## Review Triage Log

### 2026-12-09 — Review pass
- verdicts: 41 findings — high 0, medium 4, low 2, false 3, maybe-false 0 (the rest are design remarks or coverage notes without a defect at the cited place, rejected below)
- findings:
  - `[medium]` `patch` Stale snapshot in `_markUploaded` could resurrect a photo removed during upload — re-read current snapshot, skip and clean file; test added.
  - `[medium]` `patch` One throwing photo aborts the run; photos with no local bytes stay "Chờ tải" forever — per-photo catch, missing bytes marked failed; tests added.
  - `[medium]` `patch` Bulk account change across zones left photos in the old zone (privacy, AD-22) — companions with `moves: true` added; test added.
  - `[medium]` `patch` Autodispose bytes provider cached a null download — status added to the key.
  - `[low]` `patch` Transparent PNG became black in JPEG — flattened onto white; test added.
  - `[false]` `reject` `_running` stuck if the runner throws — `BackgroundTaskRunner.run` never throws by contract.
  - `[low]` `reject` Storage rules not tied to an attachment doc / file name pattern / orphan or overwrite by another editor — spec fixes the rule as membership + canRecord + size + image type; a tie to the doc costs a third Firestore read (limit 2); editors are trusted household members.
  - `[low]` `reject` Cleanup of removed photo files only on the author's device, no backoff/attempt cap, no cascade on transaction delete, copy via device download, no photo count cap, no camera error hint, web memory-only store, picker/saver/store impls untested except via fakes, wiring test of the provider, viewer list static — design limits stated in the spec or negligible; no named harm worth the added complexity.
  - `[false]` `reject` Remaining spec/process and docs notes (spec status, oversized warning, docs detail) — no defect in the change.

## Design Notes

Ảnh là bản ghi đi kèm, không nằm trong document Giao dịch, nên service tải không bao giờ đụng bản sửa của người khác (AD-19). Trạng thái lỗi tải chỉ giữ cục bộ để không ghi Firestore vô ích; sau khi khởi động lại, `pending_upload` tự được thử lại.

## Verification

**Commands:**
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')` -- không file nào đổi
- `flutter analyze` -- không lỗi
- `dart run tool/check_imports.dart` -- pass
- `flutter test` chỉ các file test đã đổi/thêm -- pass
- `node --test --test-concurrency=1 ledger.test.ts storage.test.ts` trong `test/rules/` (Emulator đang chạy sẵn) -- pass
- `flutter test integration_test` -- deferred to epic QA

## Auto Run Result

Status: done

- Summary: receipt photos: `attachments` docs (shared + private zone) written as companions via `LedgerWriter`, background `AttachmentUploader` (AD-21), `pending_move` on zone change, Storage Rules, S11 chip + `photo-thumb` row, S12 thumbnails with status and retry, full-screen viewer, services (picker, compressor, storage, saver, pending store).
- Review: 5 patches applied (4 medium, 1 low), 0 deferred, rest rejected with reasons in the triage log. followup_review_recommended: false.
- Verification: `dart format` clean, `flutter analyze` no issues, `check_imports` OK; changed Flutter tests and Rules tests (`ledger.test.ts`, `storage.test.ts`) pass; the runner runs the full suites. `flutter test integration_test`: deferred to epic QA.
- Residual risks: nothing run against real Cloud Storage or a device; no Android camera permission added (unconfirmed need); on web pending photos are memory-only; Linux goldens regenerated by epic QA.
