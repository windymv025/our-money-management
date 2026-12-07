---
title: 'Story 8.4: Chuyển số dư sang Kỳ sau (Carry-over)'
type: 'feature'
created: '2026-12-07'
status: 'done'
baseline_revision: '6292b3967457c0950c8f335e163e98272e3a492a'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-8-context.md'
warnings: []
deferred: []
---

<intent-contract>

## Intent

**Problem:** Sổ của nhà chưa chuyển được số Còn lại cuối Kỳ sang đầu Kỳ kế tiếp như Money Manager.

**Approach:** Công tắc Chủ hộ ở S23 (`settings/display.carry_over_enabled`, mặc định tắt, hộp thoại xác nhận, không ghi Giao dịch). Hàm thuần `carryOverInto` cộng phần còn lại của mọi Giao dịch hiện được trước đầu Kỳ (theo `incomeExpenseShare`, nên đúng FR-25/FR-50 và quyền xem); không lưu. `carry-over-row` "Chuyển từ Kỳ trước" hiện ngay dưới Period card ở Sổ › Ngày, Lịch, Tổng kết khi khoảng đang xem là một Kỳ; Còn lại của card gồm phần này, Thu/Chi thì không.

## Boundaries & Constraints

**Always:**
- Chuỗi bắt đầu từ Kỳ đầu tiên có Giao dịch hiện được trong Hộ (kể cả bật sau); Kỳ đó không có dòng (hàm trả `null`).
- Không gồm phần chuyển sang: Báo cáo, Ngân sách, Sổ › Tuần/Tháng, "Tổng của kết quả" (tìm/lọc), thẻ Tài khoản tiền S14, bảng S14 trên cửa sổ rộng, màn Tài khoản tiền, Home và widget (Home không truyền `carryOver`).
- Rules `settings/display`: chủ hộ tạo/sửa `carry_over_enabled` hoặc `subcategories_enabled` (bool) cùng `server_updated_at`, không khoá khác; không ai xoá.
- Người xem và Người ghi thấy công tắc ở dạng chỉ đọc "Bật/Tắt"; dòng carry-over hiện cho mọi vai trò (là cài đặt của Hộ).

**Never:** lưu số dư chuyển; ghi vào Giao dịch; chạy test tự động `integration_test`, full suite, golden Linux, `firebase deploy`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output |
|----------|--------------|-----------------|
| Tắt (mặc định) | Có Giao dịch Kỳ trước | Không có dòng, Còn lại như cũ |
| Bật, Kỳ sau Kỳ đầu | 10/2026: +1.000.000 −400.000; Kỳ 11 | Dòng 600.000 ₫, Còn lại Kỳ 11 = Thu − Chi + 600.000 |
| Bật, Kỳ đầu tiên | Không Giao dịch trước | Không dòng |
| Bật, Tuần/Tháng, tìm/lọc, bảng rộng | — | Không dòng, không cộng |
| Chuyển khoản tính như Chi, phí, đã xoá | — | Theo `incomeExpenseShare` |
| Người không phải Chủ hộ | S23 | Chỉ đọc, không hộp thoại |

</intent-contract>

## Code Map

- `lib/domain/reports/carry_over.dart` -- `carryOverInto` (hàm thuần).
- `lib/domain/household/household.dart` -- `CurrentHousehold.carryOverEnabled`; `household_settings_repository.dart`, `lib/data/firestore/firestore_household_settings_repository.dart` -- `setCarryOverEnabled`.
- `lib/presentation/book/book_providers.dart` -- `BookView.carryOver` (chỉ khi bật, khoảng là Kỳ, chế độ không phải Tuần/Tháng); `book_screen.dart` -- chèn `CarryOverRow` (`carry_over_row.dart`) vào header; `lib/presentation/home/period_card.dart` -- tham số `carryOver`.
- `lib/presentation/household/household_settings_screen.dart` -- công tắc S23 và hộp thoại.
- `firestore.rules` (`settings/display`), `test/rules/firestore.test.ts`, `docs/firebase-environments.md`, ARB `vi`/`en`.
- Test: `test/domain/reports/carry_over_test.dart`, `test/presentation/book/book_carry_over_test.dart`, `household_settings_screen_test.dart`, `household_test.dart`, `firestore_household_settings_repository_test.dart`; `integration_test/app_test.dart` `_carryOver` (chỉ analyze).

## Tasks & Acceptance

**Execution:** [x] hàm thuần + test; [x] cài đặt, repository, Rules + test; [x] S23; [x] Sổ (Ngày, Lịch, Tổng kết) và Period card; [x] ARB; [x] integration_test (analyze).

**Acceptance Criteria:**
- Given S23, when Chủ hộ bật/tắt, then hộp thoại nói các cách xem sẽ tính lại, chỉ `settings/display` đổi.
- Given bật, when xem Ngày, Lịch, Tổng kết của một Kỳ, then có dòng "Chuyển từ Kỳ trước" không chạm được, đã gồm các Kỳ trước nữa, Còn lại gồm nó.
- Given bật, when xem Báo cáo, Ngân sách, Tuần/Tháng, kết quả tìm, Home, then không có phần chuyển sang.
- Given tính phần chuyển, then bằng hàm thuần theo FR-25 và quyền xem, không lưu.

## Spec Change Log

## Review Triage Log

### 2026-12-07 — Review pass
- verdicts: 0 findings — skipped: `--batch` runs one epic-level review (`/bmad-code-review` of the epic diff) instead of a per-story pass.

## Verification

**Commands:**
- `flutter analyze`, `dart run tool/check_imports.dart`, `dart format --output=none --set-exit-if-changed lib test integration_test tool` -- sạch
- `flutter test` trên các file test đã thêm/sửa (domain, household, book, settings repository) -- pass
- `node --test --test-concurrency=1 firestore.test.ts` trong `test/rules/` -- 222/222 trên Emulator
- Test tự động `integration_test` -- deferred to epic QA

## Auto Run Result

Status: done

Tóm tắt: công tắc Carry-over ở S23 (`settings/display.carry_over_enabled`), hàm thuần `carryOverInto`, `carry-over-row` ở Sổ › Ngày/Lịch/Tổng kết, Còn lại của Period card gồm phần chuyển; các nơi khác không đổi.

Rủi ro: Rules mới phải deploy lên dev cùng bản app; dòng đặt dưới Period card (đầu danh sách), không ở cuối Kỳ; cửa sổ rộng (bảng S14) chưa hiện dòng; Linux goldens để epic QA; điểm #10 trên Money Manager cần chủ sản phẩm kiểm tra.
