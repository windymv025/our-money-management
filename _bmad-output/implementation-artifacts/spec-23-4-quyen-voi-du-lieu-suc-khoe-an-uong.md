---
title: 'Story 23.4: Quyền với dữ liệu sức khoẻ Ăn uống'
type: 'feature'
created: '2026-12-15'
status: 'done'
baseline_revision: 'af4a8989b8a44f1221e6dfc9d6c52d50aa704284'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-21-context.md'
warnings: []
deferred:
  - summary: >-
      Purge job has no sweeper when afterCommit fails after removeMember/leaveHousehold; offline devices can re-sync items of a purged profile; proposals and consents keyed by profile_id are not purged.
    evidence: |-
      afterCommit runs once; Rules do not require a live profile. Needs a product decision (scheduler or rule).
    severity: medium
---

<intent-contract>

## Intent

**Problem:** Người có hồ sơ ăn uống chưa tự xoá hẳn được hồ sơ và dữ liệu sức khoẻ của mình; dữ liệu không đi theo khi rời Hộ hay xoá tài khoản; file xuất JSON thiếu dữ liệu Ăn uống; trang riêng tư chưa nói về dữ liệu sức khoẻ.

**Approach:** Command mới `purgeNutritionProfile(household_id, profile_id)` (`defineCommand`): ghi xác ghi (`deleted_at`) và job, rồi (afterCommit) xoá cứng hồ sơ, mọi `nutrition_plan_items` và `nutrition_weights` có `profile_id` đó. Lõi dùng chung `purge_profile.ts` cho `removeMember`, `leaveHousehold`, `deleteAccount` (hồ sơ gắn `membership_id` của người đó). S66 có DangerZone "Xoá hẳn hồ sơ và dữ liệu" (gõ tên). Xuất JSON nâng `schema_version` lên 4 kèm năm collection Ăn uống và `settings/nutrition`. Cập nhật `web/privacy/index.html`.

## Boundaries & Constraints

**Always:**
- Quyền `purgeNutritionProfile`: Chủ hộ (`manage_members`) hoặc Thành viên đang `active` có `membership_id` trùng `membership_id` của hồ sơ; người khác `permission-denied`. Hồ sơ không có: `not-found`. Cần mạng (Command).
- Thứ tự trong giao dịch: mọi đọc trước mọi ghi. Giao dịch ghi `deleted_at` lên hồ sơ (dùng `writes.update`, tự thêm `server_updated_at`) và job `jobs/purge_nutrition:{hid}:{profile_id}` (`kind`, `household_id`, `profile_id`, `uid`, `status: 'running'`, `created_at`). Sau commit (`afterCommit`) xoá cứng theo lô ≤ 500: `nutrition_plan_items` và `nutrition_weights` có `profile_id`, rồi hồ sơ, rồi job `status: 'done'`. Gọi lại tiếp tục job (hồ sơ đã có `deleted_at` hoặc đã mất mà job `running` do chính người gọi bắt đầu/ cùng hộ → chạy tiếp, không ghi thêm).
- `audit_log`, log, job: chỉ ID; không tên hồ sơ, số liệu, tên món (AD-5, AD-35, CR-12).
- `removeMember`, `leaveHousehold`: trong giao dịch đọc hồ sơ `nutrition_profiles` của hộ có `membership_id == membership_id người rời` (kể cả đã `deleted_at`), ghi xác ghi + job cho từng hồ sơ; afterCommit chạy các job `running` của hộ đó. `deleteAccount`: với mỗi hộ người dùng rời (còn người khác), đọc hồ sơ gắn `membership_id` của họ, ghi xác ghi + job, thêm danh sách `{household_id, profile_id}` vào job `delete_account` (`nutrition_profiles`), `runAccountDeletion` chạy lõi xoá cho từng mục (an toàn chạy lại). Hộ bị xoá cả hộ: `recursiveDelete` đã xoá hết, không cần thêm. Hồ sơ không gắn ai và hồ sơ của người khác giữ nguyên.
- Dart: `NutritionBackend.purgeProfile(scope, profileId)` gọi Command (mẫu `recordConsent`: `mayReachCommands`, lỗi → `Failure`: mất mạng `NetworkRequiredFailure`, `permission-denied` `PermissionDeniedFailure`, `not-found` `NotFoundFailure`, khác `SyncRejectedFailure`); bản memory xoá hồ sơ + món + cân nặng của hồ sơ khỏi kho giả và theo `failure`/`_online`. Use case `NutritionProfileUseCases.purge(stored)` (lỗi nếu người dùng không phải Chủ hộ/ghi được thì để màn quyết định hiển thị; use case chỉ gọi backend).
- S66: DangerZone thứ hai "Xoá hẳn hồ sơ và dữ liệu" (hiện khi người dùng là Chủ hộ hoặc chủ hồ sơ; Chủ hộ/ghi giữ hành động "Xoá hồ sơ" mềm cũ), mở hộp thoại gõ đúng tên hồ sơ để bật nút; nút gọi use case; thành công → đóng form + snackbar, máy khác thấy hồ sơ biến mất (store nhận xoá cứng/`deleted_at`); thất bại → snackbar lỗi theo `failureMessage`. Chuỗi qua ARB (`vi`, `en`).
- Xuất JSON: `ledgerJsonSchemaVersion` 4 (ghi ở comment: "Version 4 (Story 23.4) adds the five nutrition collections and `nutrition_settings`"); `ledgerJsonOldestReadableVersion` giữ 1 và `decodeLedgerJson` đọc được bản 4 (bỏ qua phần Ăn uống, nhập lại thuộc Story 9.5). Khoá thêm sau `history`: `nutrition_foods`, `nutrition_profiles`, `nutrition_plan_items`, `nutrition_weights`, `nutrition_shopping_ticks` (mảng, sắp theo `id`, mỗi mảng luôn có) và `nutrition_settings` (object hoặc `null`). Chỉ ghi các khoá này khi Hộ có dữ liệu Ăn uống hoặc `settings/nutrition` (truyền `NutritionExport?` ≠ null); khi không, file như bản 3 nhưng `schema_version` vẫn là 4 và các khoá Ăn uống vắng. Tên trường kỹ thuật như `*Fields` ở `lib/data/firestore/nutrition/nutrition_fields.dart` (chuỗi cố định trong `domain/`, kèm `created_by`, `edited_at`, `deleted_at`); bản đồ hoá thành hàm thuần trong `lib/domain/nutrition/nutrition_export.dart`. Ngày dạng `YYYY-MM-DD`, thời điểm UTC ISO 8601. `ExportController._runJson` đọc `nutritionStateProvider`/cài đặt (nếu module bật hoặc có dữ liệu) và truyền vào; không đổi bản xuất Excel.
- `web/privacy/index.html`: thêm đoạn "Dữ liệu sức khoẻ (module Ăn uống)" ở cả bản `vi` và `en`: loại dữ liệu (hồ sơ, cân nặng, kcal, thực đơn), mục đích, cả Hộ thấy, đồng ý khi bật và khi lập hồ sơ, không gửi tới quảng cáo hay Analytics, chỉ tới AI khi Chủ hộ bật và Thành viên tự kết nối, xoá hẳn được (cách làm); thêm ghi chú HTML comment trong mã rằng câu chữ chờ xác nhận pháp lý `[ASSUMPTION — Q-NUT-7]`.
- Dữ liệu sức khoẻ không vào Analytics/log: không log tên món, tên hồ sơ, kcal, cân nặng.

**Never:** Không đổi Rules (`firestore.rules`) và `LedgerWriter`; không `git add -f`; không chạy automation test ở batch; không chạy bộ test đầy đủ; không đụng `local/fitness/`; không ghi `updated_at`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Chủ hộ xoá hồ sơ người khác | `purgeNutritionProfile`, hồ sơ có món + cân nặng | Hồ sơ, món, cân nặng của hồ sơ mất; hồ sơ khác giữ; `audit_log` 1 dòng `succeeded`, không tên/số liệu | — |
| Chủ hồ sơ tự xoá | Thành viên `membership_id` khớp | Như trên | — |
| Người khác | Thành viên không phải chủ hồ sơ, không phải Chủ hộ | Từ chối, không ghi | `permission-denied` |
| Không có hồ sơ | `profile_id` lạ | Từ chối | `not-found` |
| Job dở | Hồ sơ đã `deleted_at`, job `running`, còn món | Gọi lại xoá tiếp, hồ sơ mất, job `done` | — |
| removeMember/leaveHousehold | Người rời có hồ sơ gắn + món + cân nặng | Cùng job xoá hồ sơ đó và dữ liệu; hồ sơ không gắn ai, hồ sơ người khác giữ nguyên | — |
| deleteAccount | Người dùng có hồ sơ trong hộ còn người khác | Hồ sơ và dữ liệu của họ mất; hồ sơ người khác giữ | — |
| Xuất JSON | Hộ có dữ liệu Ăn uống | File `schema_version` 4 có năm collection + `nutrition_settings` | — |
| Xuất JSON | Hộ không có dữ liệu Ăn uống | Không có khoá Ăn uống, vẫn đọc lại được | — |
| S66 nhập sai tên | Tên không khớp | Nút xoá tắt | — |
| S66 mất mạng | Backend trả `NetworkRequiredFailure` | Snackbar lỗi, hồ sơ còn | — |

</intent-contract>

## Code Map

- `functions/src/nutrition/purge_profile.ts` (mới) -- lõi dùng chung: `readLinkedProfileRefs(db, writes, hid, membershipId)`, `writePurgeTombstones(...)`, `runProfilePurge(db, hid, profileId)`, `runRunningPurgeJobs(db, hid)`, hằng `PURGE_NUTRITION_JOB_KIND`, `NUTRITION_PROFILES_COLLECTION` (tên collection `nutrition_profiles`, `nutrition_plan_items`, `nutrition_weights`).
- `functions/src/commands/purge_nutrition_profile.ts` (mới) -- `defineCommand`, `parse` đúng `{household_id, profile_id}`; mẫu `commands/remove_member.ts`, `commands/delete_household.ts` (job + afterCommit), `command/household_access.ts` (`requireHouseholdPermission`, vai trò Chủ hộ; thành viên: đọc `members/{uid}` để lấy `membership_id`/`status`).
- `functions/src/commands/remove_member.ts`, `leave_household.ts`, `end_membership.ts` -- gọi lõi trong `endMembership` (đọc hồ sơ trước mọi ghi) và `afterCommit: ({db, data}) => runRunningPurgeJobs(db, data.householdId)`.
- `functions/src/commands/delete_account.ts` -- đọc hồ sơ gắn `membership_id` cho mỗi hộ `leaving`, ghi tombstone + job, danh sách `nutrition_profiles` trong job; `runAccountDeletion` gọi `runProfilePurge`.
- `functions/src/index.ts` -- export `purgeNutritionProfile`.
- `functions/test/purge_nutrition_profile.test.ts` (mới); bổ sung `remove_member.test.ts`, `leave_household.test.ts`, `delete_account.test.ts` (mẫu `firebase-functions-test` + Emulator như các test cạnh).
- `lib/domain/nutrition/nutrition_repository.dart` (`NutritionBackend.purgeProfile`), `lib/data/firestore/nutrition/firestore_nutrition_backend.dart` (Command `purgeNutritionProfile`; hằng tên Command + payload `purgeNutritionProfilePayload`), `lib/data/memory/memory_nutrition.dart`, `lib/domain/nutrition/profile_use_cases.dart` (`purge`).
- `lib/presentation/nutrition/nutrition_profile_form_screen.dart` -- DangerZone + hộp thoại gõ tên (mẫu gõ tên: `presentation/events/event_overview.dart` hoặc luồng xoá Hộ), khoá `mealsProfilePurgeKey`.
- `lib/domain/nutrition/nutrition_export.dart` (mới) + `lib/domain/import_export/ledger_json.dart` (`encodeLedgerJson(..., NutritionExport? nutrition)`), `lib/presentation/import_export/export_controller.dart`.
- `web/privacy/index.html`.
- `lib/l10n/app_{vi,en}.arb` -- chuỗi mới (`mealsProfilePurge*`).
- Đọc trước khi sửa: spine AD-3 đến AD-6, AD-12, AD-20 đến AD-22, AD-35, AD-36; `lib/data/firestore/nutrition/nutrition_fields.dart` (tên trường).

## Tasks & Acceptance

**Execution:**
- Functions như Code Map. Chuỗi `server_updated_at` do `defineCommand` thêm; xoá cứng ngoài giao dịch (`afterCommit`) theo lô ≤ 500 bằng `db.batch()`. Job doc không chứa tên.
- Dart như Code Map; `dart format`, `flutter analyze`, `dart run tool/check_imports.dart`.
- `functions/test/purge_nutrition_profile.test.ts` -- quyền (Chủ hộ, chủ hồ sơ, người khác, không có hồ sơ), xác ghi + xoá cứng món + cân nặng đúng `profile_id`, job chạy tiếp, audit không có tên/số liệu.
- `functions/test/{remove_member,leave_household,delete_account}.test.ts` -- hồ sơ gắn người đó và dữ liệu mất; hồ sơ không gắn ai và hồ sơ người khác giữ nguyên.
- `test/domain/import_export/ledger_json_test.dart` -- cập nhật (`schema_version` 4, khoá gốc), thêm test năm collection + settings, hộ không có dữ liệu, bản 3 vẫn đọc được.
- `test/domain/nutrition/nutrition_export_test.dart` (mới); `test/domain/nutrition/profile_use_cases_test.dart` (purge); test backend memory.
- `test/presentation/nutrition/` -- widget S66 purge (gõ tên bật nút, gọi use case, lỗi mạng), golden Windows `nutrition_profile_purge_compact` (`flutter test --update-goldens <file>`).
- `test/privacy_analytics_test.dart` (hoặc cạnh test nutrition hiện có) -- quét sự kiện Analytics (fake `services/analytics`) và log của module: không chứa tên món, tên hồ sơ, số kcal, cân nặng từ dữ liệu test.
- `integration_test/app_test.dart` -- bước xoá hẳn một hồ sơ, `takeScreenshot('meals_purge')` (chỉ `flutter analyze`).

**Acceptance Criteria:**
- Given Chủ hộ hoặc chủ hồ sơ, when gọi `purgeNutritionProfile`, then hồ sơ + món + cân nặng của hồ sơ bị xoá cứng theo job tiếp tục được, người khác bị từ chối, `audit_log` không có tên/số liệu.
- Given `removeMember`/`leaveHousehold`/`deleteAccount` cho người có hồ sơ gắn, when chạy, then hồ sơ và dữ liệu đó mất, hồ sơ khác giữ.
- Given S66 DangerZone, when gõ đúng tên rồi xác nhận, then Command chạy và máy khác thấy hồ sơ biến mất.
- Given xuất JSON đầy đủ, when Hộ có dữ liệu Ăn uống, then file có năm collection + `nutrition_settings`, `schema_version` 4.
- Given `web/privacy/index.html`, then có đoạn dữ liệu sức khoẻ `vi` và `en` và ghi chú Q-NUT-7.

## Spec Change Log

## Review Triage Log

### 2026-12-15 — Review pass
- verdicts: ~35 findings (blind, edge-case, verification-gap, intent) — high 0, medium 3, low 8, false 1, maybe-false 0 (the rest rejected)
- findings:
  - `[medium]` `[patch]` Tiếp tục job khi hồ sơ đã mất không kiểm quyền — chỉ Chủ hộ hoặc người bắt đầu job; có test.
  - `[medium]` `[patch]` Không có test cho payload/ánh xạ lỗi của backend Firestore và cho nối xuất JSON với provider — thêm hai file test.
  - `[low]` `[patch]` Hộp thoại gõ tên hiện sẵn tên trong hint; nút xoá hiện ở form tạo mới; form nháy "hồ sơ đã mất"; backend giả dùng sai tên trường cân nặng; marker `—`; comment `membership_id` trong xuất — đã sửa.
  - `[false]` `[reject]` Thiếu chỉ mục tổng hợp cho truy vấn job — ba bộ lọc bằng nhau dùng index merge, không cần composite.
  - `[low]` `[reject]` Xuất JSON khi store chưa sẵn sàng bỏ phần Ăn uống, cảnh báo ở luồng rời Hộ, timeout client, tên hồ sơ trống, job hỏng, UUID v7 cho profile_id — không xảy ra trong dùng thường hoặc ngoài phạm vi.
  - `[medium]` `[defer]` Job `running` không có bộ quét lại khi afterCommit lỗi (removeMember/leaveHousehold), thiết bị offline ghi lại món của hồ sơ đã xoá, đề xuất/consent theo `profile_id` không xoá — thiết kế AD-5 (gọi lại để tiếp tục); cần quyết định riêng.
  - `[low]` `[reject]` Test quét Analytics là quét mã nguồn, không dùng fake chạy thật — giao diện Analytics không có tham số văn bản tự do.


## Design Notes

Xác ghi (`deleted_at`) trước khi xoá cứng theo AD-5; job `jobs/purge_nutrition:{hid}:{profile_id}` cho phép gọi lại tiếp tục. `removeMember`/`leaveHousehold` dùng cùng lõi qua `afterCommit` quét các job `running` của hộ.

## Verification

- `npm --prefix functions run lint`, `npm --prefix functions run build`; `node --test` các file test Functions mới/đổi (Emulator đang chạy): `purge_nutrition_profile`, `remove_member`, `leave_household`, `delete_account` trong `functions/`.
- `flutter analyze`, `dart format`, `dart run tool/check_imports.dart`.
- `flutter test` các file test mới/đổi (đường dẫn trong Tasks), golden Windows.
- `integration_test`: deferred to epic QA.
- Không chạy bộ test đầy đủ.

## Auto Run Result

Status: done

- Tóm tắt: `purgeNutritionProfile` (Command, job, xoá cứng sau commit) cùng lõi dùng cho `removeMember`, `leaveHousehold`, `deleteAccount`; S66 có hành động "Xoá hẳn" gõ tên; xuất JSON v4 có năm collection Ăn uống và `nutrition_settings`; trang riêng tư có đoạn dữ liệu sức khoẻ vi/en.
- Files: xem Code Map; thêm `purge_profile.ts`, `purge_nutrition_profile.ts`, `nutrition_export.dart`, `nutrition_profile_purge_dialog.dart`, các test, golden Windows `nutrition_profile_purge_compact`, bước `_mealsPurge`.
- Review: 2 medium + 1 nhóm low đã patch, 1 medium defer, còn lại reject như log.
- Verification: `flutter analyze`, format, `check_imports`, `functions` lint, `flutter test` các file đổi, `node --test` bốn file Functions (103 pass). `integration_test`: deferred to epic QA.
- Follow-up review: không cần.
- Rủi ro còn lại: deploy `purgeNutritionProfile` lên `dev` trước khi app gọi; golden Linux và automation ở QA epic.
