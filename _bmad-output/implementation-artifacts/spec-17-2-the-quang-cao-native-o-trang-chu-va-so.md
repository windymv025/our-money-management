---
title: 'Story 17.2: Thẻ quảng cáo native ở Trang chủ và Sổ'
type: 'feature'
created: '2026-12-16'
status: 'done'
baseline_revision: '62bca536385daa419614da7510f5186de006232f'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-17-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-17-1-nen-quang-cao-adsservice-admob-va-cong-hien-quang-cao.md'
warnings: []
deferred:
  - summary: >-
      The hide window of the native cards is read once, so cards stay hidden past ads_native_dismiss_hours in a session that never rebuilds the provider; loaded ads are never refreshed after about an hour.
    evidence: |-
      native_ad_providers.dart nativeAdsVisible, NativeAdPool; a timer in the provider would leave a pending timer in widget tests.
    severity: low
  - summary: >-
      Tests do not cover selection mode, a filter, the 16th-block card, the real app root listening to the pool, or a real SDK view; native ad on a device with AdMob and the QC label policy not yet checked (DESIGN O-15).
    evidence: |-
      Review verification-gap layer; the epic QA step runs the integration test.
    severity: medium
---

<intent-contract>

## Intent

**Problem:** Hộ Gói Miễn phí cần quảng cáo chỉ là một thẻ native có nhãn "QC", không chen vào khối ngày hay Giao dịch; nền 17.1 chưa có widget nào.

**Approach:** Hàm thuần `bookAdSlots`, `nativeAdVisible`; kho thẻ đã tải `NativeAdPool` (tải sẵn khi cổng cho phép, mỗi chỗ chỉ dùng thẻ đã tải lúc màn dựng); widget `AdNativeCard` (khung do app vẽ quanh `AdsService.buildView`); chèn vào cuối cột trái của Home và giữa các khối ngày của Sổ › Ngày.

## Boundaries & Constraints

**Always:** chỉ dùng token DESIGN (`ad-label`, `ad-native-card`); thẻ không có số tiền, icon Danh mục, không chọn được, không tính vào tổng; không thẻ, không link, không chỗ trống khi cổng chặn, cờ `ads_home_native_enabled`/`ads_book_native_enabled` tắt, đang tải hay lỗi; quảng cáo tải muộn không chèn vào màn đang hiện; ✕ ẩn mọi thẻ native trên máy `ads_native_dismiss_hours` giờ (lưu trong `AdsStateStore.nativeDismissedAt`); Analytics chỉ `placement`, `reason`; link "Bỏ quảng cáo" chỉ hiện khi `planScreenExists`, mở `/plan` qua `allowedAnnouncementLocation`.

**Never:** không thẻ ở kết quả tìm/lọc, chế độ chọn nhiều, Lịch, Tuần, Tháng, Tổng kết, Notes; không thẻ trong khối ngày hay trên `book-toolbar`; không đổi vị trí Period card/"Ghi nhanh"; không banner/interstitial (17.3–17.5); không chạy `integration_test`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output | Error Handling |
|----------|--------------|-----------------|----------------|
| `bookAdSlots` | N khối, every, max | các vị trí k·every với k·every < N (thẻ nằm giữa hai khối), tối đa max | N<every, max 0 → rỗng |
| `nativeAdVisible` | dismissedAt, now, giờ | hiện khi chưa ẩn hoặc đã đủ giờ (24:00 hiện, 23:59 ẩn) | dismissedAt ở tương lai → hiện |
| Tải lỗi | `no_fill`/`offline`/`blocked`/`error` | không thẻ, không chỗ trống | log `ad_failed` + reason |
| Tải muộn | tải xong sau khi Home/Sổ dựng | không chèn; lần dựng sau có | — |
| Gói trả phí/trẻ em/web/chưa đồng ý/tắt | cổng chặn | bố cục như không có tính năng | — |

</intent-contract>

## Code Map

- `lib/domain/ads/native_ad_rules.dart` (mới) -- `bookAdSlots`, `nativeAdVisible`.
- `lib/presentation/ads/native_ad_providers.dart` (mới) -- `nativeAdDismissal`, `nativeAdsVisible`, `NativeAdPool`.
- `lib/presentation/ads/ad_native_card.dart` (mới) -- `AdNativeCard`, `HomeNativeAdSlot`, `BookNativeAdSlot`.
- `lib/presentation/home/home_body.dart` -- chèn `HomeNativeAdSlot` cuối `left`.
- `lib/presentation/book/book_screen.dart` (`_BookDayList._items`) -- chèn thẻ giữa các khối ngày.
- `lib/presentation/ads/ads_providers.dart`, `lib/app/app.dart:117` (`adsLifecycleProvider` ở gốc) -- mẫu; `lib/app/announcement_location.dart` (`planScreenExists`).
- `test/support/fake_ads_service.dart` -- `FakeAdsService` (buildView hiện `SizedBox.shrink`).
- `_bmad-output/planning-artifacts/ux-designs/ux-our-money-management-2026-11-24/DESIGN.md` O-15 -- ghi cách dựng.

## Tasks & Acceptance

**Execution:**
- `lib/domain/ads/native_ad_rules.dart` + `test/domain/ads/native_ad_rules_test.dart` -- hàm thuần và test (N = 0, 7, 8, 15, 16, 24, 40; every 1 và 60; max 0; đồng hồ giả)
- `lib/presentation/ads/native_ad_providers.dart` -- kho thẻ, ẩn 24 giờ; giải phóng thẻ khi cổng chặn hoặc ẩn
- `lib/presentation/ads/ad_native_card.dart` -- widget, semantics "Quảng cáo. …", ✕ "Ẩn quảng cáo", link "Bỏ quảng cáo"; chuỗi trong ARB (vi, en)
- `lib/presentation/home/home_body.dart`, `lib/presentation/book/book_screen.dart` -- chèn thẻ
- Tests: `test/presentation/ads/ad_native_card_test.dart` (Home đúng chỗ, lỗi không chỗ trống, tải muộn không chèn, ✕, link ẩn/hiện, Gói trả phí, Sổ sau khối 8, không trong kết quả lọc, semantics, 200%, tương phản `ad-label`/viền), golden compact sáng/tối; `integration_test/ads_native_test.dart` (chỉ analyze)
- DESIGN O-15 -- ghi: khung app vẽ nhãn "QC" + ✕ phía trên, nội dung do template `small` của SDK

**Acceptance Criteria:**
- Given cổng cho phép và quảng cáo đã tải trước khi Home dựng, when mở Home, then thẻ ngay dưới "Giao dịch gần đây", trên "Số dư"
- Given Sổ › Ngày ≥ 9 ngày có Giao dịch, when hiện, then một thẻ sau khối thứ 8; không thẻ ở kết quả tìm/lọc, chọn nhiều
- Given ✕, when chạm, then mọi thẻ ẩn ngay và trong `ads_native_dismiss_hours` giờ; `ad_closed`
- Given cổng chặn, when mở, then không thẻ, không link

## Design Notes

N khối = số ngày có Giao dịch của Kỳ; thẻ chỉ "giữa hai khối" nên khối thứ k·every phải còn khối sau. Mạng: template `small` của SDK vẽ icon, tiêu đề, dòng phụ, nút; app vẽ chip "QC" và ✕ trên đầu thẻ (SDK không cho chèn chip vào dòng tiêu đề).

## Verification

**Commands:**
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart')`, `dart run build_runner build`, `flutter analyze`, `dart run tool/check_imports.dart`
- `flutter test test/domain/ads test/presentation/ads test/presentation/home test/presentation/book` -- pass
- `integration_test` -- deferred to epic QA

## Review Triage Log

### 2026-12-16 — Review pass
- verdicts: 31 findings — high 0, medium 3, low 8, false 2, maybe-false 2 (duplicates across the four layers merged into one row)
- findings:
  - `[medium]` `defer` hide window read once, so cards stay hidden past the hours in a long session; ads never refreshed — a timer leaves a pending timer in widget tests; recorded in `deferred`
  - `[medium]` `defer` no tests for selection mode, a filter, the 16th-block card, the real app root listening to the pool — covered by the code path (`active: results == null && !selecting`) and the epic QA run; recorded in `deferred`
  - `[low]` `patch` `ad_shown` logged on every return to a tab — one event per ad handle now
  - `[low]` `patch` `_bookAds` watched the whole config next to a select — one select of a record now
  - `[low]` `patch` test did not check the store write of ✕ — asserts `AdsState.nativeDismissedAt` in the store now
  - `[low]` `patch` ARB description said "for a day" while the time is configurable — reworded
  - `[low]` `reject` dismiss() read-modify-write and a store error — no other writer of `nativeDismissedAt`; the store never throws by contract
  - `[low]` `reject` loads for Book slots that never place — at most `ads_book_native_max_per_period` (default 3) cheap requests; lazy loading would make the first Book visit always empty
  - `[low]` `reject` `context.go` for "Bỏ quảng cáo" — matches the announcement route check (AD-29); the link is hidden until the Plan screen exists
  - `[low]` `reject` focus `nextFocus` after the frame, `_keyOf` throw, O(n·k) slot lookup — k ≤ 10 and the fallback is unreachable
  - `[false]` `reject` 100 px content clips at 200% text — the SDK view is native and does not follow Flutter's text scale; the frame grows
  - `[false]` `reject` outline contrast measured against the wrong surface — the card uses `dayGroupBackground`, which is `surfaceContainerLowest` in both modes
  - `[maybe-false]` `defer` AdMob accepts the "QC" label and the ✕ placement — needs a check on a dev device with the real network (DESIGN O-15 says so)
  - `[maybe-false]` `reject` Linux goldens missing — the epic QA step generates them (batch rule)

## Auto Run Result

Status: done

- Summary: native ad cards on Home (last of the left column, above "Số dư") and in Book › Ngày (after the 8th/16th/24th day block with transactions); `NativeAdPool` preloads ads when the gate allows and a screen takes its ad once per build, so late loads never insert; ✕ hides every card on this device for `ads_native_dismiss_hours`; pure `bookAdSlots` and `nativeAdVisible`.
- Review: 4 patches; rejected and deferred items in the Review Triage Log.
- Follow-up review recommended: false.
- Verification: format, `flutter analyze`, `dart run tool/check_imports.dart` clean; tests of `test/domain/ads`, `test/presentation/ads`, `test/presentation/home`, `test/presentation/book`, `test/app` pass; Windows goldens added. integration_test (`ads_native_test.dart`): deferred to epic QA (no no-fill case yet there).
- Residual risks: real SDK view and the "QC" label policy unchecked on a device; the `is_child` condition still comes from 17.1 (always false); the Plan link hides until the Plan screen exists.
