---
title: 'Story 17.4: Video toàn màn sau khi lưu Giao dịch mới'
type: 'feature'
created: '2026-12-16'
status: 'done'
baseline_revision: '1d9f1b0b'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-17-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-17-3-banner-mong-o-bao-cao-tai-khoan-va-danh-sach-ky.md'
warnings: []
deferred:
  - summary: >-
      Not covered by tests: the real SDK video, and the integration cases "edit" and "save from a template row while offline" (unit and widget tests cover them).
    evidence: |-
      The fake service draws no video; the epic QA step and a device run settle it.
    severity: medium
---

<intent-contract>

## Intent

**Problem:** Hộ Gói Miễn phí cần thỉnh thoảng thấy video toàn màn sau khi lưu xong một Giao dịch mới, không bao giờ lúc đang ghi; 17.1–17.3 chưa có interstitial.

**Approach:** Hàm thuần `interstitialDecision` (AD-32) quyết định theo trạng thái trên máy (`AdsState`), nguồn lưu và cấu hình; S11 gọi `InterstitialAfterSave.afterSave` sau khi ghi xong và đóng form; bộ điều khiển chờ `ads_interstitial_snackbar_ms` rồi gọi `showInterstitial()`, chỉ ghi "đã hiện" khi video thật sự hiện.

## Boundaries & Constraints

**Always:** chỉ lần lưu `is_new`, `in_app_form`, không "Lưu & tiếp", online, app ở foreground mới tính; show khi đủ `min_saves`, `min_interval_minutes`, `< max_per_day` (ngày giờ Việt Nam UTC+7), Hộ đủ `grace_days` (`households/{hid}.created_at`); video chưa tải sẵn → bỏ qua, không chờ, không ghi "đã hiện"; huỷ khi rời màn, mở S11 lại, khoá app, nền; cổng quảng cáo chặn hoặc `ads_enabled`/`ads_interstitial_enabled` tắt → trạng thái không đổi; Analytics chỉ `placement`, `reason`.

**Never:** không show khi sửa, xoá, sao chép rồi sửa, sửa hàng loạt, ghi từ lối ngoài app (`source=` trên URL S11, AD-28), nhập file, đề xuất AI, offline; không chặn hay làm chậm lần ghi (AD-20); không rewarded; không chạy `integration_test`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Lần hợp lệ 1–3 | state rỗng | `skip(tooFewSaves)`, đếm +1 | — |
| Lần hợp lệ thứ 4 | đủ mọi điều kiện | `show`; ghi "đã hiện" chỉ khi video hiện | `showInterstitial` lỗi → không ghi |
| 9 phút 59 giây / 10 phút | lần thứ 8 | skip(tooSoon) / show | đồng hồ lùi không chặn mãi |
| Lần thứ 5 trong ngày | 4 lần hôm nay (VN) | skip(dailyLimit); qua 00:00 VN thì được | — |
| Hộ mới 2 ngày 23 giờ | — | skip(grace); đủ 3 ngày thì show | `created_at` chưa có → skip |
| Nguồn/cờ "không bao giờ" | sửa, widget, import, AI, offline, nền, Lưu & tiếp | skip(notValidSave), trạng thái không đổi | — |

</intent-contract>

## Code Map

- `lib/domain/ads/interstitial_rules.dart` (mới) -- `SaveEvent`, `SaveSource`, `interstitialDecision`, `interstitialShown`, `vietnamDayOf`; dùng `AdsState` (`ads_state_store.dart`) làm `InterstitialState`, `AdsConfig`.
- `lib/presentation/ads/interstitial_providers.dart` (mới) -- `InterstitialAfterSave` (chờ snackbar, huỷ, ghi "đã hiện"), `interstitialPreloader` (tải sẵn khi bật, khi vào foreground), `currentLocationReader`.
- `lib/presentation/record/record_form_screen.dart` -- `_saved` gọi `afterSave`; `initState` gọi `cancel`; tham số `outsideEntry`. `lib/app/router.dart` -- `outsideEntry` từ query `source` (`AppRoutes.transactionSourceParameter`).
- `lib/domain/household/household.dart`, `lib/data/firestore/firestore_household_repository.dart` -- `CurrentHousehold.createdAt` từ `created_at`.
- `lib/app/app.dart` -- nghe `interstitialPreloaderProvider`.
- Tests: `test/domain/ads/interstitial_rules_test.dart`, `test/presentation/ads/interstitial_after_save_test.dart`, `test/presentation/ads/ad_interstitial_design_md_test.dart`, `test/presentation/record/record_interstitial_test.dart`, `test/domain/household/household_test.dart`; `integration_test/ads_interstitial_test.dart` (chỉ analyze).

## Tasks & Acceptance

**Execution:**
- Hàm thuần + unit test mọi nhánh -- done
- Bộ điều khiển, tải sẵn, nối S11 và router -- done
- `createdAt` của Hộ -- done
- Widget/design-md/integration test -- done

**Acceptance Criteria:**
- Given lần hợp lệ thứ 4 và video đã tải sẵn, when S11 lưu xong, then snackbar "Đã lưu" rồi sau 800 ms video, đóng xong ở lại màn đó
- Given lối ngoài app, sửa, sao chép, offline, Gói trả phí hoặc cờ tắt, when lưu, then không video, trạng thái không đổi
- Given rời màn, mở S11 lại, khoá app hoặc nền trong lúc snackbar, then video bị huỷ

## Verification

**Commands:**
- `dart format`, `dart run build_runner build`, `flutter analyze`, `dart run tool/check_imports.dart` -- clean
- `flutter test test/domain/ads test/domain/household test/presentation/ads test/presentation/record` -- pass
- `integration_test` -- deferred to epic QA

## Auto Run Result

Status: done

- Summary: pure `interstitialDecision` plus `InterstitialAfterSave`, called by S11 after a new transaction is saved; the video follows the snackbar after `ads_interstitial_snackbar_ms` and is cancelled on leaving the screen, reopening S11, lock or background. A preloader keeps one video ready.
- Files: see Code Map.
- Review: self-review only in this batch run (no subagent layers); one patch (re-check the switches right before showing).
- Follow-up review recommended: false.
- Residual risks: real SDK video on a device; Linux goldens none needed (no new golden).
