---
title: 'Story 17.3: Banner mỏng ở Báo cáo, Tài khoản và danh sách Kỳ'
type: 'feature'
created: '2026-12-16'
status: 'done'
baseline_revision: 'ec42af8511c728bb1c17fedde413674c9013f2ec'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-17-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-17-2-the-quang-cao-native-o-trang-chu-va-so.md'
warnings: []
deferred:
  - summary: >-
      Not covered by tests: screen-reader focus order (content, banner, bottom-nav), the medium window, the expanded bottom inset with a gesture bar, a real SDK banner view and its re-attach after the keyboard hides it.
    evidence: |-
      Verification-gap and intent-alignment layers; the fake view is a plain box and the test view has no system inset. The epic QA step and a device run settle it.
    severity: medium
---

<intent-contract>

## Intent

**Problem:** Hộ Gói Miễn phí cần quảng cáo ở màn xem số liệu chỉ là một dải mỏng cố định trên thanh dưới, không che biểu đồ; 17.1 và 17.2 chưa có banner.

**Approach:** Hàm thuần `bannerVisible`; widget `AdBannerSlot` (khung do app vẽ quanh `AdsService.buildView`, tải bằng `loadBanner`) đặt trong `AppShell` ngay trên `AppBottomNav` (compact/medium) hoặc cuối vùng nội dung (expanded); Scaffold tự tăng đệm dưới của nội dung bằng chiều cao banner.

## Boundaries & Constraints

**Always:** chỉ token DESIGN `ad-banner-slot` (nền `surface-container-low`, đường mảnh trên `outline-variant`, cao tối đa 64); chỉ ở màn gốc Báo cáo (`/reports`), Tài khoản (`/accounts`, `/accounts/funds`), Sổ khi chế độ Tuần hoặc Tháng (`/book`), và chỉ khi `AdBannerScreen` đó nằm trong `ads_banner_screens`, `ads_banner_enabled` bật, cổng cho phép; ẩn, không giữ chỗ, khi bàn phím mở, chọn nhiều đang bật hoặc tải lỗi/chưa tải xong; không bao giờ trên web; không vẽ đè lên view của SDK; tải lỗi chỉ thử lại khi đổi màn có banner hoặc khi mạng trở lại; Analytics chỉ `placement`, `reason`.

**Never:** không banner ở Home, Sổ › Ngày/Lịch/Tổng kết/Notes, màn con, S11, form, hub, S35, Trợ lý AI; không đổi native card (17.2); không interstitial/rewarded; không chạy `integration_test`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| `bannerVisible` | màn trong `bannerScreens`, cổng cho phép, không bàn phím/chọn nhiều | true | — |
| Bị chặn | màn null / không trong cấu hình / `bannerEnabled` tắt / cổng chặn / bàn phím / chọn nhiều | false | — |
| Tải lỗi | `loadBanner` trả `AdLoadFailed` | không dải, không đệm; log `ad_failed` + reason | thử lại khi đổi màn hoặc có mạng lại |
| Gói trả phí, web, chưa đồng ý | cổng chặn | không banner, không đệm thừa | — |

</intent-contract>

## Code Map

- `lib/domain/ads/banner_rules.dart` (mới) -- `bannerVisible`; dùng `AdBannerScreen`, `AdsConfig` (`ads_config.dart`).
- `lib/presentation/ads/ad_banner_slot.dart` (mới) -- `AdBannerSlot`, `adBannerScreenFor(path, mode)`, hằng `adBannerMaxHeight`.
- `lib/presentation/shell/app_shell.dart` -- `_compactLayout` (`bottomNavigationBar`) và `SidebarFrame` (cuối cột nội dung); `AppBottomNav` thêm `stripColor` để dải nhô của nút [+] không hở.
- `lib/presentation/book/book_providers.dart` -- `bookSelectionProvider` (`BookChoice.mode`); `lib/presentation/book/book_selection.dart` -- `rowSelectionProvider`, `canSelectRowsProvider`.
- `lib/presentation/ads/ads_providers.dart` -- `adsEligibilityProvider`, `adsConfigProvider`, `adsServiceProvider`; `lib/app/providers.dart` -- `isOnlineProvider`, `analyticsServiceProvider`.
- `test/support/fake_ads_service.dart`, `test/support/shell_harness.dart` -- khung test; mẫu `test/presentation/ads/ad_native_card_test.dart`.
- DESIGN `ad-banner-slot` đã có (Story 17.3); thêm test design-md.

## Tasks & Acceptance

**Execution:**
- `lib/domain/ads/banner_rules.dart` + `test/domain/ads/banner_rules_test.dart` -- hàm thuần và test từng điều kiện
- `lib/presentation/ads/ad_banner_slot.dart` -- widget: tải khi muốn hiện, giải phóng khi cổng chặn/đổi màn, semantics "Quảng cáo", thử lại khi có mạng; chuỗi ARB (vi, en)
- `lib/presentation/shell/app_shell.dart`, `lib/presentation/shell/app_bottom_nav.dart` -- đặt banner trên bottom-nav / cuối vùng nội dung
- Tests: `test/presentation/ads/ad_banner_slot_test.dart` (từng màn được phép, màn không được phép, bàn phím, chọn nhiều, tải lỗi, đệm dưới, Gói trả phí, semantics, 200%), `test/presentation/ads/ad_banner_design_md_test.dart`, golden Báo cáo có banner compact sáng/tối; `integration_test/ads_banner_test.dart` (chỉ analyze)

**Acceptance Criteria:**
- Given cổng cho phép và banner đã tải, when mở Báo cáo, Tài khoản hoặc Sổ › Tuần/Tháng, then dải hiện trên bottom-nav và nội dung cuộn có đệm dưới bằng chiều cao dải
- Given bàn phím mở hoặc chọn nhiều, when đó, then dải ẩn và không giữ chỗ; hết thì hiện lại
- Given Home, Sổ › Ngày, màn con, Gói trả phí hoặc web, when mở, then không dải, không đệm thừa

## Verification

**Commands:**
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')`, `dart run build_runner build`, `flutter analyze`, `dart run tool/check_imports.dart`
- `flutter test test/domain/ads test/presentation/ads test/presentation/shell` -- pass
- `integration_test` -- deferred to epic QA

## Auto Run Result

Status: done

- Summary: `AdBannerSlot` in the shell, right above `AppBottomNav` (compact, medium) or at the bottom of the content area (expanded); the Scaffold pads the body by the banner height. Pure `bannerVisible`; shows on Reports, Accounts (and funds) and Book › Week/Month only, hidden without space on keyboard, multi-select or a failed load; reload on screen or width change and retry on network return.
- Files: `lib/domain/ads/banner_rules.dart` (rules), `lib/presentation/ads/ad_banner_slot.dart` (widget, screen mapping), `lib/presentation/shell/app_shell.dart` and `app_bottom_nav.dart` (placement, `stripColor`), ARB (`adBannerSemanticsLabel`), `test/support/fake_ads_service.dart` (view and wait hooks), tests, Windows goldens, `integration_test/ads_banner_test.dart`.
- Review: 4 patches (3 medium test or layout, 1 medium width reload); deferred 1; rejected items in the Review Triage Log.
- Follow-up review recommended: false.
- Verification: format, `flutter analyze`, `dart run tool/check_imports.dart` clean; `flutter test test/domain/ads test/presentation/ads test/presentation/shell` pass; integration_test: deferred to epic QA.
- Residual risks: real SDK banner view and size unchecked on a device; Linux goldens come from the epic QA step.
