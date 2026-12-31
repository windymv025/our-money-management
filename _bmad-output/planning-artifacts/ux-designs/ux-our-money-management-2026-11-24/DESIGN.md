---
title: OurMoney — DESIGN
status: final
created: 2026-11-24
updated: 2026-12-11
sources:
  - ../../prds/prd-our-money-management-2026-11-24/prd.md
  - ../../prds/prd-our-money-management-2026-11-24/addendum.md
name: OurMoney
description: 'Sổ thu chi chung của một Hộ gia đình Việt Nam. Ghi nhẹ như nhắn tin, số tiền rõ ràng, riêng tư được tôn trọng. Hệ thiết kế Calm Layers (Vuong chốt 11/12/2026) gồm ba tầng nền màn, thẻ trắng, ô nhập lõm; bề mặt trung tính cố định, chủ đề màu chỉ đổi màu nhấn (mặc định deepBlue, flex_color_scheme), font Inter.'
colors:
  # Since 2026-12-11 (sprint-change-proposal-2026-12-11-calm-layers.md, "Calm Layers", decided by Vuong
  # 11/12/2026): three layers only - screen (surface) -> white card (surface-container-lowest) -> recessed
  # field (surface-container-low). Every SURFACE, TEXT and OUTLINE key below is a fixed neutral value used
  # by every colour theme (blendLevel 0 + explicit surface overrides in color_themes.dart). A colour theme
  # changes the ACCENT keys only (primary, on-primary, primary-container, on-primary-container,
  # primary-fixed, on-primary-fixed-variant); their hex values below are the default theme FlexScheme.deepBlue
  # as flex_color_scheme 9.0.0 builds it today (key colours on), measured 11/12/2026, and are a reference:
  # at run time they come from the selected theme. The semantic keys (income*, expense*, transfer, pending*,
  # error*, chart-*) do not change with the theme and are unchanged by Calm Layers.
  # Light mode = keys without suffix. Dark mode = the same key + '-dark' (spec: separate kebab-case tokens).
  # Components reference the base key only; in dark mode a reference to colors.X resolves to colors.X-dark.
  # Every light key has a '-dark' twin. Do not derive dark values in code.
  primary: '#223A5E'              # deepBlue seed, keepPrimary in light mode (Vuong 11/12/2026, O-13); theme accent, reference
  on-primary: '#FFFFFF'
  primary-container: '#D6E3FF'
  on-primary-container: '#254777'
  primary-fixed: '#D6E3FF'
  on-primary-fixed-variant: '#254777'   # also the base of the hero-card gradient (theme accent, light scheme)
  secondary: '#D97706'
  income: '#10B981'
  expense: '#F43F5E'
  transfer: '#131B2E'            # neutral; unchanged semantic value (close to on-surface)
  pending: '#D97706'             # same hue as secondary; Pending sync / attention ONLY
  pending-container: '#FEF3C7'
  on-pending-container: '#92400E'
  surface: '#F2F2F5'              # layer 1: screen background (cool neutral grey)
  surface-container-lowest: '#FFFFFF'   # layer 2: card, every content group
  surface-container-low: '#F2F2F5'      # layer 3: recessed field inside a card (text-field, amount-input)
  surface-container: '#EBEBF0'          # selected row, skeleton, chart track
  surface-container-high: '#E4E4EA'     # segmented-control track, badge, tag, role chip
  surface-container-highest: '#DCDCE3'  # offline band, batch bar, mono category circle
  on-surface: '#141A24'           # primary text 17.46:1 on card, 15.62:1 on screen
  on-surface-variant: '#3C3C44'   # secondary text 10.93:1 on card, 9.78:1 on screen
  on-surface-muted: '#5C5C66'     # meta, captions, field labels and placeholders: 6.61:1 card, 5.91:1 screen and field
  group-title: '#3A3A42'          # title of a grouped-list, on the screen background: 10.08:1
  outline: '#75757F'              # non-text details only (toggle off track border and thumb, sheet handle): 4.56:1 on card
  outline-variant: '#E9E9EE'      # divider and card border; decorative hairline only, never a state or boundary cue
  outline-field: '#8A8A94'        # checkbox and radio border: 3.42:1 on card, 3.06:1 on screen (WCAG 1.4.11); also the border of every field at rest
  error: '#BA1A1A'
  on-error: '#FFFFFF'
  error-container: '#FFDAD6'
  on-error-container: '#93000A'
  danger-tonal: '#FCE8EC'         # button-danger-tonal fill (Rời Hộ, Xoá Hộ, Xoá giao dịch)
  on-danger-tonal: '#AD2045'      # 5.83:1 on danger-tonal [ASSUMPTION: Vuong's #B4234A gives 5.46:1, below the 5.5 floor]
  hero-accent: '#C8A96A'          # champagne: 1px hero-card hairline (45% opacity) and hero progress bar; decorative only
  income-text: '#047857'          # amount TEXT for Income; {colors.income} stays for icons/fills
  expense-text: '#BE123C'         # amount TEXT for Expense; {colors.expense} stays for icons/fills
  inverse-surface: '#2C2D33'      # snackbar
  inverse-on-surface: '#F2F2F5'   # 12.28:1 on inverse-surface
  scrim: '#000000'                # dialogs and sheets, used at 32% opacity
  # Chart palette V1 'Rực rỡ, không cam' (accepted 2026-11-25, mockups/chart-palettes.html option V1).
  # chart-1..8 follow the fixed Category order; never amber. Ratios vs card (surface-container-lowest).
  chart-1: '#6D28D9'              # Ăn uống           7.10:1
  chart-2: '#38BDF8'              # Nhà cửa           2.14:1 (below 3:1, accepted limit)
  chart-3: '#2563EB'              # Giáo dục          5.17:1
  chart-4: '#84CC16'              # Đi lại            1.98:1 (below 3:1, accepted limit)
  chart-5: '#0891B2'              # Chăm sóc cá nhân  3.68:1
  chart-6: '#312E81'              # Sức khoẻ          11.42:1
  chart-7: '#C026D3'              # Giải trí          4.71:1
  chart-8: '#DB2777'              # Khác (always)     4.60:1
  chart-line: '#1E1B4B'           # line / trend / reference lines  15.99:1
  # Dark mode (Calm Layers "charcoal", 11/12/2026): layers are separated by tone, no shadows. Surface, text
  # and outline keys are fixed neutral values for every theme; accent keys are deepBlue (reference).
  primary-dark: '#A8C8FF'                     # deepBlue dark (theme accent; reference)
  on-primary-dark: '#07305F'
  primary-container-dark: '#254777'
  on-primary-container-dark: '#D6E3FF'
  primary-fixed-dark: '#D6E3FF'               # M3 'fixed' roles are the same in both modes
  on-primary-fixed-variant-dark: '#254777'
  secondary-dark: '#F59E0B'                   # = pending-dark
  income-dark: '#34D399'
  expense-dark: '#FB7185'
  transfer-dark: '#E2F2EF'                    # neutral; unchanged semantic value
  pending-dark: '#F59E0B'
  pending-container-dark: '#3B2A07'
  on-pending-container-dark: '#FCD34D'
  surface-dark: '#111214'                     # layer 1: screen
  surface-container-lowest-dark: '#1C1D21'    # layer 2: card (lighter than the screen: 1.11:1; replaces the Story 4.20 workaround)
  surface-container-low-dark: '#26282D'       # layer 3: field inside a card
  surface-container-dark: '#2A2C31'           # selected row, skeleton, chart track
  surface-container-high-dark: '#303238'      # badge, tag, role chip
  surface-container-highest-dark: '#3A3C43'   # offline band, batch bar, segmented-control thumb in dark mode
  on-surface-dark: '#EEF1F5'                  # 14.86:1 on card, 16.54:1 on screen
  on-surface-variant-dark: '#C4CCD7'          # 10.40:1 on card
  on-surface-muted-dark: '#A7B0BE'            # 7.70:1 on card, 6.74:1 on field
  group-title-dark: '#C9D1DC'                 # 12.17:1 on screen
  outline-dark: '#8E9099'                     # 5.29:1 on card
  outline-variant-dark: '#2B2D33'             # divider and card border; decorative
  outline-field-dark: '#73767F'               # checkbox and radio border: 3.71:1 on card, 4.13:1 on screen
  error-dark: '#FFB4AB'                       # [ASSUMPTION] M3 baseline dark
  on-error-dark: '#690005'                    # [ASSUMPTION] M3 baseline dark
  error-container-dark: '#93000A'             # [ASSUMPTION] M3 baseline dark
  on-error-container-dark: '#FFDAD6'          # [ASSUMPTION] M3 baseline dark
  danger-tonal-dark: '#3A1C25'                # [ASSUMPTION] from the mockup's dark phone
  on-danger-tonal-dark: '#FDA4AF'             # 8.09:1 on danger-tonal-dark
  hero-accent-dark: '#C8A96A'                 # same champagne in both modes
  income-text-dark: '#6EE7B7'
  expense-text-dark: '#FDA4AF'
  inverse-surface-dark: '#E4E5EA'
  inverse-on-surface-dark: '#1C1D21'          # 13.39:1 on inverse-surface-dark
  scrim-dark: '#000000'
  chart-1-dark: '#8B5CF6'         # 3.98:1 on surface-container-lowest-dark #1C1D21 (Calm Layers card)
  chart-2-dark: '#BAE6FD'         # 12.69:1
  chart-3-dark: '#3B82F6'         # 4.58:1
  chart-4-dark: '#BEF264'         # 12.89:1
  chart-5-dark: '#22D3EE'         # 9.32:1
  chart-6-dark: '#6366F1'         # 3.77:1
  chart-7-dark: '#F0ABFC'         # 9.57:1
  chart-8-dark: '#EC4899'         # 4.77:1
  chart-line-dark: '#F5F3FF'      # 15.35:1
category-colors:
  # Category icon palette (sprint-change-proposal-2026-12-10.md, decided by Vuong 10/12/2026; Story 4.21).
  # A group of its own, outside `colors` (47 + 47 colour tokens since Calm Layers).
  # Nine families with about the same lightness (OKLCH L 0.49-0.54 light, 0.76-0.81 dark) and soft
  # chroma, so no family shouts. Same twin rule as `colors`: the key without suffix is the glyph on a
  # light card, '-dark' the glyph on a dark card. The circle fill is the same colour at 12% (light) or
  # 16% (dark) over the card; the duotone lighter layer is the same colour at opacity 0.20. Never a solid
  # saturated circle. Green is for income categories only; there is no red family (red is for Expense).
  # Ratio = glyph / circle fill over the card of the deepBlue theme (light surface-container-lowest
  # #FCFCFD, dark surface-container #1F2327, Story 4.20), measured 10/12/2026; every free theme in
  # DESIGN > Colors > Màu icon Danh mục. Threshold 3:1 (non-text). Calm Layers (11/12/2026) moves the card
  # to #FFFFFF light and #1C1D21 dark; Story 19.1 measures these ratios again on the new cards (no hex change
  # expected: both new cards give the glyphs more contrast, not less).
  amber: '#99600F'                # Ăn uống, cà phê, đi chợ                   4.32:1
  sand: '#8A5434'                 # Mua sắm, gia đình, quà tặng               5.09:1
  teal: '#11786C'                 # Nhà cửa, điện nước, hoá đơn               4.43:1
  sky: '#1D6E9E'                  # Đi lại, xăng xe, gửi xe                   4.60:1
  indigo: '#3D56C4'               # Giáo dục, công việc, con cái              5.17:1
  violet: '#6646C2'               # Giải trí, văn hoá, du lịch                5.33:1
  pink: '#A33D7A'                 # Sức khoẻ, làm đẹp, thể thao               4.90:1
  green: '#167A45'                # income only: Lương, thưởng, lãi, thu khác 4.44:1
  slate: '#55606F'                # Chuyển khoản, Khác, Phí, no icon          5.26:1
  amber-dark: '#E9B46F'           # 6.02:1
  sand-dark: '#D9AC8E'            # 5.57:1
  teal-dark: '#6FCABE'            # 5.82:1
  sky-dark: '#7FBFE4'             # 5.67:1
  indigo-dark: '#9CADF2'          # 5.32:1
  violet-dark: '#BBA6EC'          # 5.36:1
  pink-dark: '#E6A3C9'            # 5.70:1
  green-dark: '#7FD6A2'           # 6.30:1
  slate-dark: '#B0B8C6'           # 5.67:1
typography:
  # Calm Layers (11/12/2026): one family, Inter, bundled as an asset (offline-first), weights 400/500/600/700/800.
  # Inter replaces Plus Jakarta Sans; Be Vietnam Pro was rejected (its Google Fonts build has no tabular figures).
  # Line heights keep room for stacked Vietnamese diacritics; Story 19.1 checks them again with Inter.
  display-lg:
    fontFamily: Inter
    fontSize: 34px
    fontWeight: '800'
    lineHeight: 44px
    letterSpacing: -0.02em
  display-lg-mobile:
    fontFamily: Inter
    fontSize: 28px
    fontWeight: '800'
    lineHeight: 36px
    letterSpacing: -0.015em
  headline-lg:
    fontFamily: Inter
    fontSize: 24px
    fontWeight: '700'
    lineHeight: 32px
    letterSpacing: -0.01em
  headline-md:
    fontFamily: Inter
    fontSize: 20px
    fontWeight: '700'
    lineHeight: 28px
    letterSpacing: -0.01em
  headline-sm:
    fontFamily: Inter
    fontSize: 18px
    fontWeight: '600'
    lineHeight: 24px
  body-lg:
    fontFamily: Inter
    fontSize: 15px              # body text and field values (was 16)
    fontWeight: '400'
    lineHeight: 22px
  body-md:
    fontFamily: Inter
    fontSize: 14px
    fontWeight: '400'
    lineHeight: 20px
  body-sm:
    fontFamily: Inter
    fontSize: 12.5px            # meta line, captions (was 12 / 400)
    fontWeight: '500'
    lineHeight: 18px
  label-lg:
    fontFamily: Inter
    fontSize: 15px              # row titles, buttons (was 14)
    fontWeight: '600'
    lineHeight: 20px
  label-md:
    fontFamily: Inter
    fontSize: 12px
    fontWeight: '600'
    lineHeight: 18px            # raised from 16px for stacked Vietnamese diacritics
    letterSpacing: 0.01em
  label-sm:
    fontFamily: Inter
    fontSize: 11px
    fontWeight: '600'
    lineHeight: 16px            # raised from 14px for stacked Vietnamese diacritics; pills only
    letterSpacing: 0.02em
  group-title:
    fontFamily: Inter
    fontSize: 13px              # title of a grouped-list, outside the card (new, Calm Layers)
    fontWeight: '700'
    lineHeight: 18px
    letterSpacing: 0.01em
  currency-display:
    fontFamily: Inter
    fontSize: 34px              # the one big number of a screen (hero-card, transaction detail)
    fontWeight: '800'
    lineHeight: 44px            # room for stacked Vietnamese diacritics
    letterSpacing: -0.02em
  currency-body:
    fontFamily: Inter
    fontSize: 15px              # every other amount
    fontWeight: '700'
    lineHeight: 22px
rounded:
  # Calm Layers: field and button 14, card 18, hero / dialog / sheet 22, segmented thumb 10.
  sm: 4px
  DEFAULT: 10px
  md: 14px
  lg: 18px
  xl: 22px
  full: 9999px
spacing:
  space-2xs: 2px
  space-xs: 4px
  space-sm: 8px
  space-sm-md: 12px
  space-md: 16px
  space-lg: 24px
  space-xl: 32px
  margin: 16px
  margin-tablet: 24px
  margin-desktop: 32px
  gutter: 16px
  gutter-sm: 12px
  min-touch-target: 48px        # Android / Material; desktop pointer minimum 24px (WCAG 2.5.8)
elevation:
  # Extension group (not in the base spec). Same twin rule as colors: '-dark' is the dark-mode value.
  # Calm Layers (11/12/2026): neutral shadows only (no theme tint). Dark mode separates layers by surface
  # tone, so resting levels and the hero have no shadow there.
  level-0: none
  level-1: '0 1px 2px rgba(17,24,39,0.05), 0 6px 18px rgba(17,24,39,0.05)'   # every card (with a 1px outline-variant border)
  level-1-row: '0 1px 3px rgba(17,24,39,0.12)'    # raised element inside a card or on a track: segmented thumb, keypad key
  bar-top: '0 1px 0 rgba(17,24,39,0.06)'          # hairline under the top bar once content scrolls under it
  bar-bottom: '0 -1px 0 rgba(17,24,39,0.06)'      # hairline above the bottom bar
  level-2: '0 6px 16px rgba(17,24,39,0.18), 0 2px 4px rgba(17,24,39,0.08)'   # primary button, [+], sheet, snackbar
  level-3: '0 12px 32px rgba(17,24,39,0.18)'
  level-hero: '0 14px 30px rgba(17,24,39,0.22)'   # hero-card
  level-0-dark: none
  level-1-dark: none
  level-1-row-dark: none
  bar-top-dark: none
  bar-bottom-dark: none
  level-2-dark: '0 8px 24px rgba(0,0,0,0.48)'
  level-3-dark: '0 12px 32px rgba(0,0,0,0.56)'
  level-hero-dark: none
components:
  focus-ring:
    innerColor: '{colors.surface}'
    innerWidth: 2px
    outerColor: '{colors.on-surface}'
    outerWidth: 2px
    radius: component radius + 4px
  button-primary:
    # Calm Layers: filled theme primary + shadow; a button never looks like a field.
    background: '{colors.primary}'
    foreground: '{colors.on-primary}'
    typography: '{typography.label-lg}'
    radius: '{rounded.md}'
    minHeight: 48px
    padding: '0 {spacing.space-md}'
    shadow: '{elevation.level-2}'
    disabledBackground: '{colors.primary}'      # still a filled button, never a grey box that reads as an empty field
    disabledOpacity: 0.40                       # [ASSUMPTION] the whole button (fill and label) at 40%
    disabledForeground: '{colors.on-primary}'
    disabledShadow: '{elevation.level-0}'
  button-text:
    foreground: '{colors.primary}'
    destructiveForeground: '{colors.error}'
    typography: '{typography.label-lg}'
    radius: '{rounded.md}'
    minHeight: 48px
    padding: '0 {spacing.space-sm-md}'
  button-tonal:
    # Replaces the outlined button-secondary (Calm Layers, 11/12/2026). Secondary actions: "+ Thêm Tiền tệ phụ",
    # "Tạo Mẫu", "Gắn Trả góp", "Lưu & ghi tiếp", "Chuyển khoản" on the Book header, widget secondary buttons.
    # Fill = primary at 10% over the card (light); the dark fill is the theme's primary-container. No border.
    background: '{colors.primary}'
    backgroundOpacity: 0.10                     # over surface-container-lowest; deepBlue gives #E9EBEF-like tint
    backgroundDark: '{colors.primary-container}'
    foreground: '{colors.primary}'              # 5.54-5.62:1 on the tint in the 11 themes (measured 11/12/2026)
    foregroundDark: '{colors.on-primary-container}'   # 7.20-7.31:1 in the 11 themes
    border: none
    typography: '{typography.label-lg}'
    radius: '{rounded.md}'
    minHeight: 48px
    padding: '0 {spacing.space-md}'
    shadow: '{elevation.level-0}'
    disabledOpacity: 0.40
    focus: '{components.focus-ring}'
    stateLayer: foreground colour                # Material 3 hover / pressed layer
  button-danger-tonal:
    # Destructive actions shown as a button: Rời Hộ, Xoá Hộ, Xoá (S12), Xoá Tài khoản tiền… Never next to the
    # primary action of a group: in a danger-zone group, or at the start of the S12 bottom-action-bar.
    background: '{colors.danger-tonal}'
    foreground: '{colors.on-danger-tonal}'
    border: none
    typography: '{typography.label-lg}'
    radius: '{rounded.md}'
    minHeight: 48px
    padding: '0 {spacing.space-md}'
    shadow: '{elevation.level-0}'
    focus: '{components.focus-ring}'
    stateLayer: foreground colour
  fab-record:
    background: '{colors.primary}'
    foreground: '{colors.on-primary}'
    size: 56px
    iconSize: 28px
    radius: '{rounded.full}'
    offsetY: -20px
    shadow: '{elevation.level-2}'
  transaction-row:
    # Leaner rows since the UX review of 08/12/2026 (Story 4.13, UX-DR430): a row sits inside a
    # day-group block, two tiers (category · note / meta), no own background, radius or shadow;
    # rows are separated by the block's divider.
    background: transparent                    # the day-group block gives the surface
    radius: '0'                                # the block is rounded, not the row
    padding: '{spacing.space-sm-md} {spacing.space-md}'
    gap: '{spacing.space-sm-md}'
    shadow: '{elevation.level-0}'
    minHeight: 56px
    tiers: 2                                   # 1: category + ' · ' + note (one line at 100%); 2: meta
    leadingIconSize: 36px
    leadingIcon: '{components.category-icon}'  # colour by the user's category_icon_style (Story 4.21)
    titleTypography: '{typography.label-lg}'
    titleColor: '{colors.on-surface}'
    noteTypography: '{typography.body-md}'
    noteColor: '{colors.on-surface-variant}'
    noteMaxLines: 1                            # 100%; from 130% the note moves to its own line, up to 2 lines (all lines at 200%)
    metaTypography: '{typography.body-sm}'
    metaColor: '{colors.on-surface-muted}'
    amountTypography: '{typography.currency-body}'
    amountWeight: '600'
    amountIncome: '{colors.income-text}'
    amountExpense: '{colors.expense-text}'
    amountTransfer: '{colors.transfer}'
    amountRefund: '{colors.income-text}'
    feeTypography: '{typography.body-sm}'
    feeColor: '{colors.expense-text}'
    photoIndicatorIcon: photo
    photoIndicatorColor: '{colors.on-surface-variant}'
    errorAccent: '{colors.error}'
    errorAccentWidth: 4px
    selectedBackground: '{colors.surface-container}'
    selectedBackgroundDark: '{colors.surface-container}'   # Calm Layers: same as light again (the dark block is surface-container-lowest)
    numerals: tabular-nums
  day-group:
    # One block per day (Money Manager daily view; Story 4.13, UX-DR430): day-group-header on top,
    # then the day's notes (Story 11.3) and transaction-rows separated by hairlines. Home › Giao dịch
    # gần đây is one block without a header. No new token.
    background: '{colors.surface-container-lowest}'
    backgroundDark: '{colors.surface-container-lowest}'   # Calm Layers: the card is lighter than the screen in dark mode too,
                                               # so the Story 4.20 workaround (surface-container) is gone. History: Story 4.20
                                               # surface-container-lowest is darker than the page (surface) in every
                                               # flex theme, so the block melted into the page; deepBlue 1.15:1 block/page
    pageSeparationMinDark: 1.10                # luminance ratio card / screen in dark mode, fixed neutral surfaces: #1C1D21 / #111214 = 1.11 (not a WCAG pair)
    border: '{colors.outline-variant}'
    radius: '{rounded.lg}'
    shadow: '{elevation.level-1}'              # the grouped-list card shadow; none in dark (level-1-dark)
    padding: '0'
    gap: '{spacing.space-sm}'                  # between two blocks
    divider: '{colors.outline-variant}'        # 1px hairline between rows, decorative
    dividerInsetStart: 64px                    # space-md + leading icon 36 + space-sm-md: the line starts under the text, not under the icon
    headerDivider: none                        # the header sits on the block without a line under it
  day-group-header:
    # Money Manager daily-view heading (Sprint Change Proposal 08/12/2026, day heading; Story 4.12).
    # No new colour or typography tokens: every value below is an existing token. The primary dot
    # (markerColor) and the one-line "Thứ Bảy, 28/11/2026" label are gone.
    # Start: day number, weekday chip, month.year (+ "Hôm nay"); end: income then expense of the day.
    minHeight: 48px
    padding: '{spacing.space-sm} {spacing.space-md}'   # end inset = transaction-row padding: totals line up with the row amounts
    gap: '{spacing.space-sm}'
    dayNumberTypography: '{typography.headline-lg}'
    dayNumberColor: '{colors.on-surface}'
    todayDayNumberColor: '{colors.primary}'
    weekdayChipTypography: '{typography.label-sm}'
    weekdayChipRadius: '{rounded.sm}'
    weekdayChipPadding: '{spacing.space-2xs} {spacing.space-xs}'
    weekdayChipBackground: '{colors.surface-container-highest}'   # Monday to Friday: neutral
    weekdayChipForeground: '{colors.on-surface-variant}'
    sundayChipBackground: '{colors.error-container}'              # Sunday: red-ish in every theme (as in Money Manager); decorative, the weekday is also text
    sundayChipForeground: '{colors.on-error-container}'
    saturdayChipBackground: '{colors.primary-fixed}'              # Saturday: follows the selected colour theme
    saturdayChipForeground: '{colors.on-primary-fixed-variant}'
    monthYearTypography: '{typography.body-sm}'                   # "11.2026"
    monthYearColor: '{colors.on-surface-variant}'
    todayLabelTypography: '{typography.label-md}'                 # "Hôm nay" after month.year
    todayLabelColor: '{colors.primary}'
    subtotalTypography: '{typography.label-md}'
    subtotalIncome: '{colors.income-text}'                        # the user's chosen pair (Story 13.1)
    subtotalExpense: '{colors.expense-text}'
    subtotalAlign: end
    closingBalanceTypography: '{typography.body-sm}'              # S26/S27 only: "Số dư cuối ngày: X" under the heading
    closingBalanceColor: '{colors.on-surface-variant}'            # negative: expense-text
    addIcon: add_circle                                           # only for members who may record
    addIconSize: 20px
    addIconColor: '{colors.primary}'
    hoverBackground: '{colors.surface-container-low}'
    pressedBackground: '{colors.surface-container-low}'
    hoverBackgroundDark: '{colors.surface-container-low}'         # Calm Layers: same as light (the dark block is surface-container-lowest again)
    pressedBackgroundDark: '{colors.surface-container-low}'
    radius: '{rounded.md}'                                        # shape of the hover, pressed and focus area
    focus: '{components.focus-ring}'
    numerals: tabular-nums
  pending-pill:
    background: '{colors.pending-container}'
    foreground: '{colors.on-pending-container}'
    iconColor: '{colors.pending}'
    iconSize: 12px
    typography: '{typography.label-sm}'
    radius: '{rounded.full}'
    padding: '{spacing.space-2xs} {spacing.space-sm}'
  private-fund-badge:
    background: '{colors.surface-container-high}'
    foreground: '{colors.on-surface-variant}'
    icon: lock
    iconSize: 12px
    typography: '{typography.label-sm}'
    radius: '{rounded.full}'
    padding: '{spacing.space-2xs} {spacing.space-sm}'
    othersLabel: 'Tài khoản riêng của <tên Thành viên>'   # never the Fund name
    ownerLabel: 'Tài khoản riêng'                         # owner variant: Fund name stays on the name line
  row-tag:
    background: '{colors.surface-container-high}'
    foreground: '{colors.on-surface-variant}'
    typography: '{typography.label-sm}'
    radius: '{rounded.full}'
    padding: '{spacing.space-2xs} {spacing.space-sm}'
  transfer-tag:
    background: '{colors.surface-container-high}'
    foreground: '{colors.on-surface-variant}'
    typography: '{typography.label-sm}'
    radius: '{rounded.full}'
    padding: '{spacing.space-2xs} {spacing.space-sm}'
  amount-input:
    background: '{colors.surface-container-lowest}'
    border: '{colors.outline-field}'     # 3.42:1 on card, 3.06:1 on screen: a field is seen as a field (Vuong 30/12/2026)
    borderWidth: 1px
    focusedBackground: '{colors.surface-container-lowest}'
    focusedBorder: '{colors.primary}'
    focusedBorderWidth: 1.5px
    focusHalo: '{colors.primary}'
    focusHaloOpacity: 0.10
    focusHaloWidth: 4px
    errorBorder: '{colors.error}'
    radius: '{rounded.md}'
    padding: '{spacing.space-sm-md} {spacing.space-md}'
    labelTypography: '{typography.body-sm}'
    labelColor: '{colors.on-surface-muted}'
    currencySymbolTypography: '{typography.headline-lg}'
    currencySymbolColor: '{colors.on-surface-variant}'
    expressionTypography: '{typography.display-lg-mobile}'
    expressionColor: '{colors.on-surface}'
    caretColor: '{colors.primary}'
    resultTypography: '{typography.headline-md}'
    resultIncome: '{colors.income-text}'
    resultExpense: '{colors.expense-text}'
    resultTransfer: '{colors.transfer}'
    resultNeutral: '{colors.on-surface}'        # amounts that are not Income/Expense (Budget limit, actual balance)
    numerals: tabular-nums
  keypad-key:
    # Calm Layers: white keys on the screen, raised by a soft shadow.
    background: '{colors.surface-container-lowest}'
    backgroundPressed: '{colors.surface-container}'
    border: '{colors.outline-variant}'
    borderWidth: 1px
    shadow: '{elevation.level-1-row}'
    foreground: '{colors.on-surface}'
    typography: '{typography.headline-sm}'
    radius: '{rounded.md}'
    minHeight: 48px
    glyphMaxScale: 1.5
    columns: 4
    gap: '{spacing.space-sm}'
  keypad-key-operator:
    style: '{components.button-tonal}'          # tonal fill, primary glyph, no border, no shadow
    typography: '{typography.headline-md}'
    radius: '{rounded.md}'
    minHeight: 48px
  type-selector:
    # S11 Chi / Thu / Chuyển khoản: the one segmented-control style. The selected label takes the colour of
    # the kind: Chi expense-text, Thu income-text, Chuyển khoản on-surface.
    style: '{components.segmented-control}'
    selectedExpenseForeground: '{colors.expense-text}'
    selectedIncomeForeground: '{colors.income-text}'
    selectedTransferForeground: '{colors.on-surface}'
  text-field:
    # Vuong 30/12/2026: a visible border at rest, on every surface. Replaces the borderless recessed
    # field of 11/12/2026, which could not be told from plain text.
    background: '{colors.surface-container-lowest}'
    disabledBackground: '{colors.surface-container}'   # a value that cannot be edited: grey fill, faint border
    disabledBorder: '{colors.outline-variant}'
    border: '{colors.outline-field}'     # 3.42:1 on card, 3.06:1 on screen: a field is seen as a field (Vuong 30/12/2026)
    borderWidth: 1px
    focusedBackground: '{colors.surface-container-lowest}'
    focusedBorder: '{colors.primary}'
    focusedBorderWidth: 1.5px
    focusHalo: '{colors.primary}'               # soft halo outside the focused border
    focusHaloOpacity: 0.10
    focusHaloWidth: 4px
    errorBorder: '{colors.error}'
    errorBorderWidth: 1.5px
    radius: '{rounded.md}'
    minHeight: 56px
    padding: '{spacing.space-sm} {spacing.space-sm-md}'
    labelBehavior: auto            # empty and unfocused: label sits inside as the resting text; focused or filled: small label on top inside the field
    restingLabelTypography: '{typography.body-lg}'
    labelTypography: '{typography.body-sm}'
    labelColor: '{colors.on-surface-muted}'     # 5.91:1 on the field
    focusedLabelColor: '{colors.primary}'
    hintTypography: '{typography.body-lg}'
    hintColor: '{colors.on-surface-muted}'
    pickerTrailingIcon: chevron_right  # field that opens a sheet or picker; a text field has no trailing arrow
    inputTypography: '{typography.body-lg}'
    inputWeight: '500'
    inputColor: '{colors.on-surface}'
    helperTypography: '{typography.body-sm}'
    helperColor: '{colors.on-surface-muted}'
  field-error:
    icon: error
    iconSize: 16px
    iconColor: '{colors.error}'
    textColor: '{colors.error}'
    typography: '{typography.body-sm}'
  date-time-field:
    background: '{colors.surface-container-lowest}'
    border: '{colors.outline-field}'     # 3.42:1 on card, 3.06:1 on screen: a field is seen as a field (Vuong 30/12/2026)
    borderWidth: 1px
    focusedBackground: '{colors.surface-container-lowest}'
    focusedBorder: '{colors.primary}'
    focusedBorderWidth: 1.5px
    radius: '{rounded.md}'
    minHeight: 56px
    leadingIcon: calendar_today
    iconColor: '{colors.primary}'
    valueTypography: '{typography.body-lg}'
    stepButtonSize: 40px
    stepButtonColor: '{colors.on-surface-variant}'
    minTouchTarget: '{spacing.min-touch-target}'
  note-suggestion:
    background: '{colors.surface-container-lowest}'
    shadow: '{elevation.level-2}'
    radius: '{rounded.DEFAULT}'
    rowMinHeight: 48px
    rowTypography: '{typography.body-md}'
    rowColor: '{colors.on-surface}'
    matchWeight: '700'
    maxRows: 5
  picker-sheet:
    background: '{colors.surface-container-lowest}'
    radius: '{rounded.xl}'
    handleColor: '{colors.outline}'
    titleTypography: '{typography.headline-sm}'
    groupHeaderTypography: '{typography.group-title}'
    groupHeaderColor: '{colors.group-title}'
    rowMinHeight: 56px
    rowTypography: '{typography.body-lg}'
    rowSecondaryTypography: '{typography.body-sm}'
    rowSecondaryColor: '{colors.on-surface-variant}'
    selectedIcon: check
    selectedColor: '{colors.primary}'
    categoryTileColumns: 4
    categoryTileMinHeight: 72px
    categoryIconSize: 40px
    categoryIconBackground: '{colors.surface-container-high}'
    categoryIconGlyphSize: 22px
    categoryIconSet: phosphor-duotone
    categoryInitialHeight: 60%                 # compact/medium: the category sheet opens at ≥ 60% of the window height, drag to full (Story 4.17)
    searchThreshold: 12                        # a search text-field on top when the list of that kind has more than 12 categories
    privateDestinationIcon: lock
  collapsible-field:
    headerMinHeight: 48px
    labelTypography: '{typography.label-lg}'
    labelColor: '{colors.on-surface}'
    summaryTypography: '{typography.body-sm}'
    summaryColor: '{colors.on-surface-variant}'
    chevronIcon: expand_more
    contentPadding: '{spacing.space-sm} 0 {spacing.space-md}'
  input-chip:
    background: '{colors.surface-container-low}'
    border: '{colors.outline}'
    borderWidth: 1px
    foreground: '{colors.on-surface}'
    iconSize: 18px
    iconColor: '{colors.primary}'
    typography: '{typography.label-md}'
    radius: '{rounded.full}'
    minHeight: 32px
    minTouchTarget: '{spacing.min-touch-target}'
    padding: '{spacing.space-xs} {spacing.space-sm-md}'
  photo-thumb:
    size: 64px
    radius: '{rounded.DEFAULT}'
    removeIcon: close
    removeBackground: '{colors.inverse-surface}'
    removeForeground: '{colors.inverse-on-surface}'
    removeVisualSize: 24px
    minTouchTarget: '{spacing.min-touch-target}'
    pendingBackground: '{colors.pending-container}'
    pendingForeground: '{colors.on-pending-container}'
  swap-button:
    background: '{colors.surface-container-high}'
    foreground: '{colors.primary}'
    disabledForeground: '{colors.outline}'
    icon: swap_vert
    visualSize: 40px
    minTouchTarget: '{spacing.min-touch-target}'
    radius: '{rounded.full}'
  period-selector:
    background: '{colors.surface-container-low}'
    radius: '{rounded.md}'
    padding: '{spacing.space-xs}'
    labelTypography: '{typography.label-lg}'
    labelColor: '{colors.on-surface}'
    iconColor: '{colors.primary}'
    stepButtonSize: 40px
    stepButtonRadius: '{rounded.DEFAULT}'
    stepButtonColor: '{colors.on-surface-variant}'
    captionTypography: '{typography.label-md}'   # since Story 4.13: "Kỳ bắt đầu ngày N" only inside the "Khoảng báo cáo" sheet, never under the range
    captionColor: '{colors.on-surface-variant}'
    minTouchTarget: '{spacing.min-touch-target}'
  book-toolbar:
    # Pinned Book header (Story 4.14, UX-DR432, UX-DR433). Compact/medium: row 1 view-switcher, row 2
    # period-selector + search icon + filter icon (count badge), row 3 summary-strip; active filter
    # chips only when a filter is on. Expanded (S14): one row ‹ range › · search field · "Bộ lọc (n)"
    # · book-header-actions.
    background: '{colors.surface}'
    pinned: true                               # stays on top while the list scrolls; scrolls away when taller than 40% of the window [ASSUMPTION]
    rowGap: '{spacing.space-sm}'
    padding: '{spacing.space-sm} {spacing.margin}'
    iconButtonSize: 48px
    searchIcon: search
    filterIcon: filter_list
    filterBadgeBackground: '{colors.primary}'
    filterBadgeForeground: '{colors.on-primary}'
    filterBadgeTypography: '{typography.label-sm}'
    filterBadgeRadius: '{rounded.full}'
    searchFieldWidthExpanded: 320px
    filterButtonExpanded: '{components.button-tonal}'
    divider: '{colors.outline-variant}'        # hairline under the pinned header once the list scrolls under it
  view-switcher:
    # Book Ngày · Lịch · Tuần · Tháng · Tổng kết · Notes: the one segmented-control style; scrolls sideways on compact.
    style: '{components.segmented-control}'
    scrollable: true
  filter-chip:
    background: '{colors.surface-container-low}'
    foreground: '{colors.on-surface-variant}'
    typography: '{typography.label-md}'
    radius: '{rounded.full}'
    padding: '{spacing.space-xs} {spacing.space-sm-md}'
    minHeight: 32px
    minTouchTarget: '{spacing.min-touch-target}'
  filter-chip-active:
    background: '{colors.primary-container}'
    foreground: '{colors.on-primary-container}'
    leadingIcon: check
    clearIcon: close
    typography: '{typography.label-md}'
    radius: '{rounded.full}'
    padding: '{spacing.space-xs} {spacing.space-sm-md}'
    minHeight: 32px
    minTouchTarget: '{spacing.min-touch-target}'
  summary-card:
    # Cards with a figure that are not the screen's one big number (S14 per-account cards, S27). The Home
    # Period card is a hero-card since Calm Layers.
    background: '{colors.surface-container-lowest}'
    border: '{colors.outline-variant}'
    radius: '{rounded.lg}'
    padding: '{spacing.space-md}'
    shadow: '{elevation.level-1}'
    eyebrowTypography: '{typography.body-sm}'
    eyebrowColor: '{colors.on-surface-muted}'
    figureTypography: '{typography.currency-display}'
    figureColor: '{colors.on-surface}'
    figureNegativeColor: '{colors.expense-text}'
    figureNeutralColor: '{colors.on-surface}'   # amounts owed on S27 (Dư nợ, Số phải trả): unsigned, not a balance
    captionTypography: '{typography.body-sm}'
    captionColor: '{colors.on-surface-muted}'
    tileBackground: '{colors.surface-container-low}'
    tileRadius: '{rounded.DEFAULT}'
    tileFigureTypography: '{typography.currency-body}'
    tileCaptionTypography: '{typography.body-sm}'
    tileCaptionColor: '{colors.on-surface-muted}'
    closingDivider: '{colors.outline-variant}'  # hairline before the large Số dư cuối on S14 (decorative)
    homeVariant: '{components.hero-card}'       # Home Period card since Calm Layers
    scope: '{components.scope-note}'
  hero-card:
    # The signature of Calm Layers: one per screen, for the screen's one big number. Used on the Home Period
    # card, the net-worth row on top of S24 (Tài khoản tiền) and the header of S12 (Chi tiết Giao dịch). Any
    # other screen: [ASSUMPTION] none. The gradient comes from the theme's LIGHT scheme in both modes, so the
    # hero is a dark surface everywhere and all its text is white.
    gradient: radial, centre at top end (100% 0%), 120% x 140%
    gradientStart: '{colors.on-primary-fixed-variant} mixed with 12% white'   # 0%: top end corner; deepBlue #3F5D87
    gradientMid: '{colors.on-primary-fixed-variant}'                           # 45%; deepBlue #254777
    gradientEnd: '{colors.on-primary-fixed-variant} mixed with 35% black'     # 100%; deepBlue #182E4D
    hairline: '{colors.hero-accent}'            # 1px inside border
    hairlineOpacity: 0.45
    radius: '{rounded.xl}'
    padding: '{spacing.space-md} {spacing.space-md} {spacing.space-md}'
    shadow: '{elevation.level-hero}'            # none in dark mode
    foreground: white                           # fixed: the hero is a dark surface in both modes; white text: 9.35:1 on the mid stop, 6.72:1 on the start stop (deepBlue)
    eyebrowTypography: '{typography.body-sm}'
    eyebrowOpacity: 0.80                        # 6.64:1 on the mid stop
    figureTypography: '{typography.currency-display}'
    figureSign: always                          # '+' / '−' carry the meaning; amounts on the hero are white, not income/expense colours
    progressTrack: white 14%
    progressFill: '{colors.hero-accent}'        # Period day progress (Home); decorative, the text "Ngày N/M" says the same
    progressHeight: 6px
    chipBackground: white 10%                   # Thu / Chi chips: label and amount in full white, 7.16:1
    chipRadius: '{rounded.md}'
    chipFigureTypography: '{typography.currency-body}'
    chipLabelTypography: '{typography.body-sm}'
    iconTile: white 12%                         # S12: category glyph in white on a white 12% rounded tile, 56px
    scope: '{components.scope-note}'            # Home: scope-note in white 80% under the chips
    minTextContrast: 5.5                        # every hero text on the mid stop, every free and paid theme
    reducedTransparency: solid gradientMid      # OS reduce transparency / high contrast: flat fill, no gradient
  summary-strip:
    # Lean totals band (Story 4.13, UX-DR428): one row of three cells Thu · Chi · Còn lại. Replaces the
    # period card in the Book (every view but Notes), the report summary (Story 4.16), "Tổng của kết
    # quả" and the S26 totals (Tiền vào · Tiền ra · Số dư cuối, Story 4.18). It never repeats the date
    # range: the period-selector above already shows it. Calm Layers: a white card on the screen.
    background: '{colors.surface-container-lowest}'
    border: '{colors.outline-variant}'
    radius: '{rounded.lg}'
    padding: '{spacing.space-sm-md} {spacing.space-md}'
    minHeight: 56px
    shadow: '{elevation.level-1}'
    columns: 3
    labelTypography: '{typography.body-sm}'
    labelColor: '{colors.on-surface-muted}'
    figureTypography: '{typography.currency-body}'
    figureIncome: '{colors.income-text}'        # '+', the user's chosen pair (Story 13.1)
    figureExpense: '{colors.expense-text}'      # '−'
    figureRemaining: '{colors.on-surface}'
    figureNegative: '{colors.expense-text}'     # every negative total carries '−'
    selectableIndicator: '{colors.primary}'     # Reports › Danh mục: the selected Thu/Chi cell, 3px bar under it + bold label (shape, not colour alone)
    selectableIndicatorHeight: 3px
    selectedLabelWeight: '700'
    stackAt: 130%                               # text scale from which the cells stack (one label: value line each)
    scope: '{components.scope-note}'
    numerals: tabular-nums
  scope-note:
    # One-line scope caption + ⓘ on every total that FR-13 / FR-24 name (Story 4.13, UX-DR429).
    # The full sentence is the semantics label and the content of the ⓘ sheet.
    typography: '{typography.body-sm}'
    color: '{colors.on-surface-muted}'          # white 80% on a hero-card
    maxLines: 1                                 # at 100%; wraps at larger text, never cut
    infoIcon: info
    infoIconSize: 20px
    infoIconColor: '{colors.on-surface-variant}'
    minTouchTarget: '{spacing.min-touch-target}'
    sheet: '{components.bottom-sheet}'          # expanded: a confirm-dialog-like dialog with one "Đóng"
  quick-record-button:
    # From Story 4.20 (sprint-change-proposal-2026-12-10.md) Home > Ghi nhanh uses quick-entry-tile instead;
    # this block stays only as the button style of the Android widget S38 (widget.buttonStyle).
    # Home 'Ghi nhanh' since 2026-12-08 (sprint-change-proposal-2026-12-08-record-buttons.md): one primary
    # button '+ Ghi khoản chi' and two secondary buttons '+ Thu', '⇄ Chuyển khoản', each sized to its label.
    # No shared panel, no gradient, no ↑/↓ arrows, no income/expense colours. Colours follow the selected
    # colour theme in light and dark.
    order: expense, income, transfer
    layout: one row when the three fit; otherwise the primary on line 1 and the two secondary on line 2
    alignment: start
    width: label width (never stretched to fill the row)
    gap: '{spacing.space-sm}'
    typography: '{typography.label-lg}'
    radius: '{rounded.lg}'
    minHeight: 48px
    padding: '0 {spacing.space-md}'
    iconSize: 20px
    iconColor: button foreground
    expenseIcon: add
    incomeIcon: add
    transferIcon: swap_horiz
    primaryBackground: '{colors.primary}'
    primaryForeground: '{colors.on-primary}'
    primaryShadow: '{elevation.level-0}'
    secondaryStyle: '{components.button-tonal}'
    focus: '{components.focus-ring}'
    focusBackground: none   # focus shows only the focus-ring; no fill change
  quick-entry-tile:
    # Home 'Ghi nhanh' from Story 4.20 (sprint-change-proposal-2026-12-10.md, option A, decided by Vuong
    # 10/12/2026; mockups/quick-entry-options.html option A). Three equal tiles in one row Chi | Thu | Chuyển.
    # Each tile is a button that opens S11 on its tab; never a selector (no selected state).
    # Unlike quick-record-button, the tiles carry the Income / Expense colours (Vuong's decision): Chi stands
    # out most. Expense / income follow the user's chosen pair (Story 13.1); transfer follows the theme.
    order: expense, income, transfer
    layout: one row of three equal tiles at every window size and text size
    gap: '{spacing.space-sm}'
    radius: '{rounded.lg}'
    background: '{colors.surface-container-lowest}'   # Calm Layers: each tile is a white card on the screen
    border: '{colors.outline-variant}'
    borderWidth: 1px
    shadow: '{elevation.level-1}'
    labelTypography: '{typography.label-lg}'
    labelColor: '{colors.on-surface}'
    compactDirection: column                   # compact / medium: round icon above the label, centred
    compactLabels: Chi, Thu, Chuyển
    minHeight: 88px                            # grows with the text; the three tiles keep one height
    padding: '{spacing.space-sm-md} {spacing.space-xs}'
    expandedDirection: row                     # expanded (>= 840): icon left of the label
    expandedLabels: Ghi khoản chi, Thu, Chuyển khoản
    expandedMinHeight: 64px
    expandedPadding: '{spacing.space-sm-md} {spacing.space-md}'
    expandedMaxWidth: 640px                    # the three tiles together, start-aligned in the left column
    iconDiameter: 44px
    iconGlyphSize: 24px
    iconGlyphWeight: 400                       # Symbols Rounded on a coloured circle: weight 400, fill 0
    tintOpacity: 0.12                          # icon circles of Thu and Chuyển, light
    tintOpacityDark: 0.16
    expenseIcon: remove
    expenseIconBackground: '{colors.expense}'  # solid fill (the only solid circle)
    expenseIconForeground: '{colors.surface-container-lowest}'   # deepBlue 3.58:1 light, 7.02:1 dark
    expenseTileBackground: '{colors.expense}'  # light tint of the whole tile, over the white card
    expenseTileBackgroundOpacity: 0.08
    expenseTileBackgroundOpacityDark: 0.12
    expenseTileBorder: '{colors.expense}'
    expenseTileBorderOpacity: 0.40
    expenseLabelColor: '{colors.expense-text}' # deepBlue about 5.5:1 light, 7.0:1 dark on the tinted tile
    incomeIcon: add
    incomeIconBackground: '{colors.income}'    # at tintOpacity
    incomeIconForeground: '{colors.income-text}'   # deepBlue 4.79:1 light, 7.50:1 dark on its circle
    transferIcon: sync_alt
    transferIconBackground: '{colors.primary}' # at tintOpacity
    transferIconForeground: '{colors.primary}' # deepBlue 5.30:1 light, 6.45:1 dark on its circle
    focus: '{components.focus-ring}'
    focusBackground: none                      # focus shows only the focus-ring; no fill change
    stateLayer: label colour                   # Material 3 hover / pressed layer
  category-icon:
    # Round icon of a category (Story 4.9; colours from Story 4.21, sprint-change-proposal-2026-12-10.md,
    # mockups/category-icon-palette.html). The diameter comes from the place (transaction-row 36, pickers
    # and lists 40). The glyph is Phosphor duotone (no weight axis); the colour follows the user's setting
    # users/{uid}.category_icon_style: by_category (default) | by_kind | mono.
    glyphSize: 22px
    duotoneLayerOpacity: 0.20                  # lighter layer, same colour as the glyph in every style
    fillOpacity: 0.12                          # tinted circle over the card, light
    fillOpacityDark: 0.16
    byCategoryGlyph: '{category-colors.<family>}'   # the family of the icon in the catalog
    byCategoryFill: '{category-colors.<family>}'    # at fillOpacity
    noIconFamily: slate                        # initial letter: no icon, or a key this app does not know
    transferFamily: slate
    expenseOnGreen: slate                      # an expense category whose icon is in the green family: green is for income only
    byKindExpenseGlyph: '{colors.expense-text}'
    byKindExpenseFill: '{colors.expense}'      # at fillOpacity
    byKindIncomeGlyph: '{colors.income-text}'
    byKindIncomeFill: '{colors.income}'
    byKindTransferGlyph: '{colors.primary}'
    byKindTransferFill: '{colors.primary}'
    monoGlyph: '{colors.on-surface}'
    monoFill: '{colors.surface-container-highest}'   # solid, neutral; deepBlue 13.00:1 light, 9.23:1 dark
    letterTypography: '{typography.label-lg}'
    letterColor: glyph colour of the style
    transferGlyph: swap_horiz                  # Symbols Rounded, weight 400
    transferGlyphWeight: 400
    minGlyphContrast: 3.0                      # glyph / fill over the card, every style, free theme and mode
  template-chip:
    background: '{colors.surface-container-lowest}'
    border: '{colors.outline-variant}'
    radius: '{rounded.lg}'
    padding: '{spacing.space-sm} {spacing.space-md}'
    minHeight: 56px
    iconSize: 40px
    iconBackground: '{colors.primary-fixed}'
    iconColor: '{colors.on-primary-fixed-variant}'
    titleTypography: '{typography.label-lg}'
    subtitleTypography: '{typography.label-md}'
    subtitleColor: '{colors.on-surface-variant}'
    subtitleContent: amount (if the Template has one) · Money account
    shadow: '{elevation.level-1}'
  account-card:
    # Calm Layers: one row of a grouped-list (one white card per account group), no card of its own.
    background: transparent                     # the grouped-list card gives the surface
    radius: '0'
    padding: '{spacing.space-sm-md} {spacing.space-md}'
    minHeight: 64px
    iconSize: 40px
    iconBackground: '{colors.primary}'          # at 10% (button-tonal tint); glyph primary
    iconForeground: '{colors.primary}'
    nameTypography: '{typography.label-lg}'
    typeTypography: '{typography.body-sm}'      # subtitle line: account type (Bank account, E-wallet, Credit card, Shared fund…)
    typeColor: '{colors.on-surface-muted}'
    balanceTypography: '{typography.currency-body}'
    balanceColor: '{colors.on-surface}'
    balanceNegativeColor: '{colors.expense-text}'
    tags: '{components.row-tag}'                # 'Không tính vào tổng', 'Tính như Chi'
    container: '{components.grouped-list}'
    shadow: '{elevation.level-0}'
  account-group-header:
    # The group title of the grouped-list, outside the card: name at the start, group total at the end.
    typography: '{typography.group-title}'
    color: '{colors.group-title}'
    totalTypography: '{typography.group-title}'
    totalColor: '{colors.on-surface}'
    totalNegativeColor: '{colors.expense-text}' # every negative total carries '−' (user decision 2026-11-25)
    chevronIcon: expand_more
    minHeight: 48px
    homeDefault: collapsed                      # Home › Số dư since Story 4.15: one row per group "Ngân hàng · 1.500.000 ₫", tap to open in place [ASSUMPTION]
    numerals: tabular-nums
  settings-row:
    # Settings as a list (Story 4.18, UX-DR441; Money Manager style): one row "name / current value",
    # tap opens a choice sheet (compact, medium) or dialog (expanded). Also the rows of the
    # "Hộ và Cài đặt" hub (Story 4.19). Switches stay inline at the end of their row.
    # Calm Layers: rows live inside a grouped-list card; the group title sits outside the card.
    minHeight: 56px
    padding: '{spacing.space-sm-md} {spacing.space-md}'
    leadingIconSize: 24px
    leadingIconColor: '{colors.on-surface-variant}'
    titleTypography: '{typography.label-lg}'
    titleColor: '{colors.on-surface}'
    descriptionTypography: '{typography.body-sm}'   # optional second line under the title
    descriptionColor: '{colors.on-surface-muted}'
    valueTypography: '{typography.body-md}'
    valueWeight: '500'
    valueColor: '{colors.on-surface-variant}'
    trailingIcon: chevron_right                 # rows that open a sheet or a screen; none on switch rows
    trailingIconColor: '{colors.on-surface-muted}'
    groupHeaderTypography: '{typography.group-title}'
    groupHeaderColor: '{colors.group-title}'    # was primary: a group title must not look like a link
    groupGap: '{spacing.space-lg}'
    container: '{components.grouped-list}'
    divider: '{colors.outline-variant}'         # inset hairline between rows, from the grouped-list
    hoverBackground: '{colors.surface-container-low}'
    focus: '{components.focus-ring}'
  grouped-list:
    # Inset grouped list (Calm Layers, 11/12/2026; iOS / Samsung settings style). Every content group of a
    # screen is one white card: Settings and every sub-screen, Hộ và Cài đặt, Cài đặt Hộ, Thành viên &
    # Lời mời, S12 "Thông tin" and "Lịch sử sửa", Categories, Budget, Reports lists, Accounts groups.
    titlePosition: outside                      # small bold title on the screen background, above its card
    titleTypography: '{typography.group-title}'
    titleColor: '{colors.group-title}'
    titlePadding: '0 {spacing.space-xs} {spacing.space-sm}'   # start inset 4 + card inset: the title lines up with the row text
    titleTrailing: optional                     # a group total or a link ("Xem Sổ ›" in primary)
    background: '{colors.surface-container-lowest}'
    border: '{colors.outline-variant}'
    borderWidth: 1px
    radius: '{rounded.lg}'
    shadow: '{elevation.level-1}'               # none in dark mode: the card is lighter than the screen
    padding: '0'
    divider: '{colors.outline-variant}'
    dividerInsetStart: start of the row text    # 16 without a leading icon; 16 + icon + 12 with one
    groupGap: '{spacing.space-lg}'              # between a card and the next group title
    footerTypography: '{typography.body-sm}'    # optional note under a card
    footerColor: '{colors.on-surface-muted}'
    inlineButton: '{components.button-tonal}'   # an action that belongs to the group sits inside its card, full width at the end
  danger-zone:
    # The last group of a screen that has destructive actions (Calm Layers). Title "Vùng nguy hiểm"
    # (en "Danger zone"). Each row: title + one-line consequence, and a button-danger-tonal at the end.
    container: '{components.grouped-list}'
    position: last group of the screen, after a gap of '{spacing.space-xl}'
    titleColor: '{colors.group-title}'          # the title stays neutral; the buttons carry the colour
    rowTitleTypography: '{typography.label-lg}'
    rowDescriptionTypography: '{typography.body-sm}'
    rowDescriptionColor: '{colors.on-surface-muted}'
    action: '{components.button-danger-tonal}'
    actionStackAt: 130%                         # text scale from which the button moves under the text, start-aligned
  page-layout:
    # Shared content widths (Story 4.15, UX-DR435). Layout constants, not spacing tokens.
    expandedMaxWidth: 1200px                    # every expanded screen; the Book table (S14) uses the full width
    readingMaxWidth: 680px                      # single-column screens (Settings, the hub, forms, Reports) keep this column, start-aligned
    readingTwoColumnsFrom: 1080px               # Calm Layers [ASSUMPTION]: on wide windows short groups of Settings screens may sit two per row inside the 680 column's 1200 frame
    homeColumns: '7fr 5fr'                      # expanded Home from 960px of content: left the period, record, templates, recent; right the balances
    homeTwoColumnsFrom: 960px                   # content width [ASSUMPTION]
    columnGap: '{spacing.space-lg}'
    sectionGap: '{spacing.space-lg}'            # between groups (Calm Layers; was space-md)
    sectionHeadingTypography: '{typography.group-title}'   # Home section headings are grouped-list titles
    sectionHeadingColor: '{colors.group-title}'
  bottom-action-bar:
    # S12 Chi tiết Giao dịch (Calm Layers): actions at the bottom, thumb reach. Start: "Xoá" as
    # button-danger-tonal (label width); end: "Sửa Giao dịch" as button-primary filling the rest.
    # "Sao chép" stays an icon on the top-app-bar. Only the actions the role allows; none: no bar.
    background: '{colors.surface}'
    backgroundOpacity: 0.92
    backdropBlur: 24px
    shadow: '{elevation.bar-bottom}'
    padding: '{spacing.space-sm-md} {spacing.margin}'
    gap: '{spacing.space-sm-md}'
    deleteAction: '{components.button-danger-tonal}'
    editAction: '{components.button-primary}'
    stackAt: 200%                               # both buttons full width, Sửa on top, Xoá below
    expandedPlacement: end of the content column, Xoá at the start, Sửa at the end
  segmented-tabs:
    # Tài khoản tiền · Quỹ (S24), S16 Danh mục · Tài khoản tiền · Quỹ · Người tạo, Ngày / Tháng / Năm, Chi / Thu on
    # Categories (S30): the one segmented-control style. Never a coloured chip.
    style: '{components.segmented-control}'
  segmented-control:
    # The one mode switcher of Calm Layers (11/12/2026): grey track, raised white thumb. Underline tabs
    # (primary-tabs) stay only for the page tabs Báo cáo · Xu hướng · Ngân sách.
    track: '{colors.surface-container-high}'
    trackDark: '{colors.surface-container-low}'
    trackRadius: '{rounded.md}'
    trackPadding: '{spacing.space-xs}'
    gap: '{spacing.space-2xs}'
    thumb: '{colors.surface-container-lowest}'
    thumbDark: '{colors.surface-container-highest}'
    thumbRadius: '{rounded.DEFAULT}'
    thumbShadow: '{elevation.level-1-row}'      # light only
    foreground: '{colors.on-surface-variant}'   # unselected label, weight 600
    selectedForeground: '{colors.on-surface}'   # selected label, weight 700
    selectedWeight: '700'
    typography: '{typography.label-md}'
    itemMinHeight: 36px                         # visual; the touch target stays 48
    minTouchTarget: '{spacing.min-touch-target}'
    stretch: true                               # items share the width; scroll sideways when they do not fit
    selectedIndicator: thumb + weight 700 + Semantics selected   # thumb/track is 1.27:1 light, 1.34:1 dark: accepted limit, see Colors
    focus: '{components.focus-ring}'
    motion: thumb slides 200ms, none under reduced motion
  primary-tabs:
    # Reports top tabs Báo cáo · Xu hướng · Ngân sách (UX-Q4); since Calm Layers the only underline tabs of the app
    # (every other switcher is a segmented-control). Visual values follow mockups/calm-layers.html F.
    background: '{colors.surface}'
    foreground: '{colors.on-surface-muted}'
    activeForeground: '{colors.on-surface}'
    activeWeight: '700'
    indicator: '{colors.primary}'
    indicatorHeight: 3px
    indicatorRadius: '{rounded.full}'
    divider: '{colors.outline-variant}'
    typography: '{typography.label-lg}'
    minHeight: 48px
    minTouchTarget: '{spacing.min-touch-target}'
  toggle-switch:
    trackOn: '{colors.primary}'
    thumbOn: '{colors.on-primary}'
    thumbOnIcon: check
    thumbOnIconColor: '{colors.primary}'
    trackOff: '{colors.surface-container-highest}'
    trackOffBorder: '{colors.outline}'
    trackOffBorderWidth: 2px
    thumbOff: '{colors.outline}'
    disabledOpacity: 0.38
    width: 52px
    height: 32px
    radius: '{rounded.full}'
    minTouchTarget: '{spacing.min-touch-target}'
  checkbox:
    size: 18px
    border: '{colors.outline-field}'
    borderWidth: 2px
    checkedBackground: '{colors.primary}'
    checkedForeground: '{colors.on-primary}'
    radius: '{rounded.sm}'
    minTouchTarget: '{spacing.min-touch-target}'
    minTouchTargetDesktop: 24px
  household-switcher:
    background: '{colors.surface-container-low}'
    foreground: '{colors.on-surface}'
    iconColor: '{colors.primary}'
    typography: '{typography.label-lg}'
    radius: '{rounded.full}'
    minHeight: 48px
  role-chip:
    background: '{colors.surface-container-high}'
    foreground: '{colors.on-surface-variant}'
    typography: '{typography.label-md}'
    radius: '{rounded.full}'
    padding: '{spacing.space-2xs} {spacing.space-sm}'
  top-app-bar:
    background: '{colors.surface}'
    backgroundOpacity: 0.85
    backdropBlur: 24px
    minHeight: 64px
    shadow: '{elevation.bar-top}'
    actionIconSize: 24px                        # screen actions at the end (Story 4.16–4.19): icon buttons, 48 touch target
    actionColor: '{colors.on-surface-variant}'
    actionTouchTarget: '{spacing.min-touch-target}'
    hubButtonIcon: settings                     # ⚙ "Hộ và Cài đặt", last action of every tab root (Story 4.19, UX-DR443)
    hubButtonColor: '{colors.on-surface-variant}'
  bottom-nav:
    # Items since Story 4.19 (UX-DR442): Trang chủ · Sổ · [+] · Báo cáo · Tài khoản (icon account_balance_wallet).
    background: '{colors.surface}'
    backgroundOpacity: 0.9
    backdropBlur: 24px
    minHeight: 64px
    itemMinWidth: 64px
    iconSize: 24px
    labelTypography: '{typography.label-md}'
    labelMaxScale: 1.3
    activeIndicator: '{colors.primary}'
    activeIndicatorSize: 64px x 32px
    activeIndicatorRadius: '{rounded.full}'
    activeIconColor: '{colors.on-primary}'
    activeIconStyle: filled
    activeLabelColor: '{colors.on-surface}'
    activeLabelWeight: '700'
    inactiveColor: '{colors.on-surface-variant}'
    shadow: '{elevation.bar-bottom}'
  sidebar-nav:
    # Items since Story 4.19: Trang chủ · Sổ · Báo cáo · Tài khoản · Hộ và Cài đặt (icon settings).
    width: 288px
    background: '{colors.surface-container-lowest}'
    shadow: '{elevation.bar-top}'
    itemTypography: '{typography.label-lg}'
    itemColor: '{colors.on-surface-variant}'
    itemMinHeight: 48px
    itemPadding: '{spacing.space-sm} {spacing.space-md}'
    itemRadius: '{rounded.md}'
    itemHoverBackground: '{colors.surface-container-low}'
    activeBackground: '{colors.primary-container}'
    activeForeground: '{colors.on-primary-container}'
    activeIconStyle: filled
  sidebar-record-button:
    # Expanded only (Sprint Change Proposal 08/12/2026): '+ Ghi giao dịch', fixed at the top of sidebar-nav,
    # below the household-switcher and above the destinations; shown on every screen to members who may record.
    background: '{colors.primary}'
    foreground: '{colors.on-primary}'
    typography: '{typography.label-lg}'
    radius: '{rounded.lg}'
    minHeight: 56px
    padding: '0 {spacing.space-lg}'
    margin: '{spacing.space-sm} {spacing.space-md}'
    width: label width (never the full sidebar width)
    icon: add
    iconSize: 24px
    shadow: '{elevation.level-0}'
    focus: '{components.focus-ring}'
  book-header-actions:
    # Expanded Book (S14) header, right-aligned, reading order: Xuất (⋮ menu) · Chuyển khoản · Giao dịch mới.
    transferStyle: '{components.button-tonal}'
    transferIcon: swap_horiz
    newTransactionBackground: '{colors.primary}'
    newTransactionForeground: '{colors.on-primary}'
    newTransactionIcon: add
    newTransactionShadow: '{elevation.level-0}'
    typography: '{typography.label-lg}'
    radius: '{rounded.lg}'
    minHeight: 48px
    gap: '{spacing.space-sm}'
  book-table:
    background: '{colors.surface-container-lowest}'
    border: '{colors.outline-variant}'
    radius: '{rounded.lg}'
    shadow: '{elevation.level-1}'
    headerBackground: '{colors.surface-container-low}'
    headerTypography: '{typography.label-md}'
    headerColor: '{colors.on-surface-variant}'
    cellTypography: '{typography.body-md}'
    cellPadding: '{spacing.space-sm-md}'
    rowMinHeight: 48px
    rowDivider: '{colors.outline-variant}'      # 1px decorative hairline between rows
    rowSelectedBackground: '{colors.surface-container}'
    rowFocus: '{components.focus-ring}'
    selectionColumnWidth: 48px
    amountAlign: right
    amountSticky: right
    feeTypography: '{typography.body-sm}'
    feeColor: '{colors.expense-text}'
    justAddedTypography: '{typography.label-md}'
    justAddedColor: '{colors.primary}'          # 'Vừa thêm' under the date; no row tint
    headerSticky: true                          # Story 4.14: the column header row stays visible while rows scroll
    resultsStripPosition: top                   # Story 4.14: the totals / "Tổng của kết quả" strip sits above the header row, no footer strip
    resultsStripBackground: '{colors.surface-container-low}'
    resultsStripTypography: '{typography.label-lg}'
    resultsStripDivider: '{colors.outline-variant}'
    numerals: tabular-nums
  record-form-panel:
    background: '{colors.surface-container-lowest}'
    width: 440px
    dialogMaxWidth: 560px
    radius: '{rounded.xl}'
    padding: '{spacing.space-lg}'
    shadow: '{elevation.level-3}'
    titleTypography: '{typography.headline-sm}'
  confirm-dialog:
    background: '{colors.surface-container-lowest}'
    radius: '{rounded.xl}'
    padding: '{spacing.space-lg}'
    maxWidth: 560px
    shadow: '{elevation.level-3}'
    scrim: '{colors.scrim}'
    scrimOpacity: 0.32
    titleTypography: '{typography.headline-sm}'
    titleColor: '{colors.on-surface}'
    bodyTypography: '{typography.body-md}'
    bodyColor: '{colors.on-surface-variant}'
  bottom-sheet:
    background: '{colors.surface-container-lowest}'
    radius: '{rounded.xl}'
    handleColor: '{colors.outline}'
    handleSize: 32px x 4px
    shadow: '{elevation.level-2}'
    scrim: '{colors.scrim}'
    scrimOpacity: 0.32
  snackbar:
    background: '{colors.inverse-surface}'
    foreground: '{colors.inverse-on-surface}'
    typography: '{typography.body-md}'
    radius: '{rounded.DEFAULT}'
    minHeight: 48px
    padding: '{spacing.space-sm-md} {spacing.space-md}'
    shadow: '{elevation.level-2}'
  offline-banner:
    background: '{colors.surface-container-highest}'
    foreground: '{colors.on-surface}'
    icon: cloud_off
    typography: '{typography.label-lg}'
    minHeight: 40px
    padding: '{spacing.space-sm} {spacing.space-md}'
    warningBackground: '{colors.error-container}'
    warningForeground: '{colors.on-error-container}'
    warningIcon: warning
  announcement-banner:
    # Announcement from OurMoney on Home (Story 12.9, FR-61, AD-29, UX-DR445). Text comes from Remote
    # Config as plain text. Existing tokens only: no new colour or typography token. Calm Layers: a white card.
    background: '{colors.surface-container-lowest}'
    border: '{colors.outline-variant}'
    borderWidth: 1px
    radius: '{rounded.lg}'
    padding: '{spacing.space-sm-md} {spacing.space-md}'
    gap: '{spacing.space-sm}'
    minHeight: 72px
    shadow: '{elevation.level-0}'
    icon: campaign
    iconSize: 24px
    iconColor: '{colors.primary}'
    titleTypography: '{typography.label-lg}'
    titleColor: '{colors.on-surface}'
    bodyTypography: '{typography.body-md}'
    bodyColor: '{colors.on-surface-variant}'
    action: '{components.button-text}'          # optional CTA, start-aligned under the body
    closeIcon: close
    closeIconSize: 24px
    closeIconColor: '{colors.on-surface-variant}'
    minTouchTarget: '{spacing.min-touch-target}'
    focus: '{components.focus-ring}'
  ad-label:
    # "QC" label of every ad slot we draw (FR-35, P3; sprint-change-proposal-2026-12-11-ads.md, Epic 17,
    # UX-DR466). Existing tokens only, no new colour: the amber chip of the mockup is not used, because
    # amber is only for Pending sync (Do's and Don'ts). [ASSUMPTION]
    text: QC
    textEn: Ad
    background: '{colors.surface-container-highest}'
    foreground: '{colors.on-surface}'
    border: '{colors.outline}'
    borderWidth: 1px
    typography: '{typography.label-sm}'
    radius: '{rounded.sm}'
    padding: '0 {spacing.space-xs}'
  ad-native-card:
    # Native ad on Home (below "Giao dịch gần đây") and in Book > Ngày (between day groups), Story 17.2,
    # UX-DR467, UX-DR468. The size of one transaction row so it never pushes content down; the dashed
    # border and the QC label keep it from being read as a transaction. Existing tokens only.
    background: '{colors.surface-container-lowest}'
    backgroundDark: '{colors.surface-container}'      # same surface as the dark day-group block (Story 4.20)
    border: '{colors.outline}'
    borderStyle: dashed
    borderWidth: 1px
    radius: '{rounded.md}'
    padding: '{spacing.space-sm-md} {spacing.space-md}'
    gap: '{spacing.space-sm-md}'
    minHeight: 64px                            # one transaction row; grows with text scale, never a fixed height
    shadow: '{elevation.level-0}'
    marginTop: '{spacing.space-sm}'
    mediaSize: 40px                            # advertiser icon
    mediaRadius: '{rounded.DEFAULT}'
    label: '{components.ad-label}'             # before the headline, on the first line
    headlineTypography: '{typography.label-lg}'
    headlineColor: '{colors.on-surface}'
    bodyTypography: '{typography.body-sm}'
    bodyColor: '{colors.on-surface-variant}'
    bodyMaxLines: 1
    callToAction: '{components.button-secondary}'
    closeIcon: close                           # hides native ads on this device for ads_native_dismiss_hours
    closeIconSize: 20px
    closeIconColor: '{colors.on-surface-variant}'
    removeAdsTypography: '{typography.body-sm}'   # "Bỏ quảng cáo" text link under the card, opens the plan screen
    removeAdsColor: '{colors.primary}'
    minTouchTarget: '{spacing.min-touch-target}'
    focus: '{components.focus-ring}'
  ad-banner-slot:
    # Frame of the anchored adaptive banner just above bottom-nav, only on Báo cáo, Tài khoản and
    # Sổ > Tuần, Tháng (Story 17.3, UX-DR469). The SDK draws the ad and its own attribution; we never
    # draw over it. Height follows the adaptive banner for the width (about 50 dp on phones).
    background: '{colors.surface-container-low}'
    borderTop: '{colors.outline-variant}'
    borderTopWidth: 1px
    maxHeight: 64px
    contentInset: banner                       # the screen's scroll view gets bottom padding = banner height
    hiddenWhen: [keyboard-open, app-lock, load-failed]
  ad-interstitial:
    # Full-screen video after saving a new transaction (Story 17.4, UX-DR470). The SDK draws the ad; the
    # app only sets the order: the existing snackbar "Đã lưu" first, back on the previous screen, then
    # sometimes the ad. No colour or typography of our own.
    before: '{components.snackbar}'
    beforeDurationMs: 800                      # remote: ads_interstitial_snackbar_ms
    skipAfterSeconds: 5                        # AdMob ad unit setting; the close button is always there
  ad-rewarded-offer:
    # Optional "watch a video for +5 Lượt AI" offer in the AI assistant (Story 17.5, UX-DR471). Existing tokens.
    button: '{components.button-secondary}'
    icon: smart_display
    captionTypography: '{typography.body-sm}'
    captionColor: '{colors.on-surface-variant}'
  admin-stat-tile:
    # One aggregate number on the admin dashboard S56 (FR-71, Epic 18, UX-DR477). Existing tokens only.
    background: '{colors.surface-container-low}'
    radius: '{rounded.md}'
    padding: '{spacing.space-md}'
    minHeight: 88px
    labelTypography: '{typography.label-md}'
    labelColor: '{colors.on-surface-variant}'
    valueTypography: '{typography.headline-sm}'
    valueColor: '{colors.on-surface}'
    captionTypography: '{typography.body-sm}'
    captionColor: '{colors.on-surface-variant}'
    numerals: tabular-nums
  batch-action-bar:
    background: '{colors.surface-container-highest}'
    foreground: '{colors.on-surface}'
    countTypography: '{typography.label-lg}'
    actionIconSize: 24px
    actionLabelTypography: '{typography.label-md}'
    minTouchTarget: '{spacing.min-touch-target}'
    minHeight: 64px
    compactRows: 2                              # compact: row 1 ✕ + 'Đã chọn N', row 2 the six actions; expanded: one row
    shadow: '{elevation.level-2}'
  carry-over-row:
    background: '{colors.surface-container-low}'
    radius: '{rounded.md}'
    padding: '{spacing.space-sm-md} {spacing.space-md}'
    icon: east
    labelTypography: '{typography.label-lg}'
    labelColor: '{colors.on-surface-variant}'
    amountTypography: '{typography.headline-sm}'
    amountPositive: '{colors.income-text}'
    amountNegative: '{colors.expense-text}'
    numerals: tabular-nums
  calendar-cell:
    minHeight: 56px
    dayTypography: '{typography.label-md}'
    dayColor: '{colors.on-surface}'
    figureTypography: '{typography.label-md}'
    figureIncome: '{colors.income-text}'
    figureExpense: '{colors.expense-text}'
    todayRing: '{colors.primary}'
    todayRingWidth: 2px
    outsidePeriodColor: '{colors.on-surface-variant}'
    noteMarker: sticky_note_2
    noteMarkerSize: 12px
    noteMarkerColor: '{colors.on-surface-variant}'
    numerals: tabular-nums
  period-row:
    background: '{colors.surface-container-lowest}'
    radius: '{rounded.md}'
    minHeight: 56px
    labelTypography: '{typography.label-lg}'
    columnLabelTypography: '{typography.label-md}'
    columnLabelColor: '{colors.on-surface-variant}'
    figureTypography: '{typography.label-lg}'
    numerals: tabular-nums
  day-note-card:
    background: '{colors.surface-container-low}'
    radius: '{rounded.md}'
    minHeight: 48px
    padding: '{spacing.space-sm-md} {spacing.space-md}'
    icon: sticky_note_2
    iconColor: '{colors.on-surface-variant}'
    accentWidth: 4px
    accentDefault: '{colors.outline}'           # no colour chosen
    accentPalette: ['{colors.chart-1}', '{colors.chart-3}', '{colors.chart-5}', '{colors.chart-6}', '{colors.chart-7}', '{colors.chart-8}']   # [ASSUMPTION] interim; never amber
    typography: '{typography.body-md}'
    color: '{colors.on-surface}'
  chart-frame:
    background: '{colors.surface-container-lowest}'
    border: '{colors.outline-variant}'
    radius: '{rounded.lg}'
    padding: '{spacing.space-md}'
    shadow: '{elevation.level-1}'
    titleTypography: '{typography.label-lg}'
    summaryTypography: '{typography.body-md}'
    summaryColor: '{colors.on-surface}'
    track: '{colors.surface-container}'
    segmentGap: 2px
    segmentGapColor: '{colors.surface-container-lowest}'
    gridColor: '{colors.outline-variant}'
    axisLabelTypography: '{typography.label-md}'
    axisLabelColor: '{colors.on-surface-variant}'
    legendTypography: '{typography.body-sm}'
    legendMarkerSize: 12px
    categoryPalette: ['{colors.chart-1}', '{colors.chart-2}', '{colors.chart-3}', '{colors.chart-4}', '{colors.chart-5}', '{colors.chart-6}', '{colors.chart-7}', '{colors.chart-8}']
    otherCategoryColor: '{colors.chart-8}'      # "Khác" always
    repeatPattern: '45deg hatch, 2px stripes of {colors.surface-container-lowest} every 6px'   # [ASSUMPTION] slices from the 9th Category on (incl. 'Phí', FR-50 lines)
    lineColor: '{colors.chart-line}'
    incomeSeries: '{colors.income}'             # Thu/Chi bars keep the semantic tokens
    expenseSeries: '{colors.expense}'
    categoryShape: donut (ring 32px, 220px wide, 280px with large text) + legend list
    axisLabels: full amounts, never abbreviated
    legend: marker + Category name + amount (+ %); never colour alone
  net-worth-chart:
    frame: '{components.chart-frame}'
    height: 160px
    netWorthLine: '{colors.primary}'
    netWorthLineWidth: 2px
    totalAssetsLine: '{colors.chart-line}'      # solid
    totalDebtLine: '{colors.chart-line}'        # dashed; stroke style, not colour, tells them apart
    pointSize: 6px
    pointsPer: Period
    yAxisLabels: none                           # values live in the legend and 'Xem dạng bảng'
    collapsedByDefault: true                    # S24 since Story 4.18 (UX-DR440): a one-line summary row, tap to open the chart [ASSUMPTION]
    summaryRowTypography: '{typography.label-lg}'
    summaryRowFigureTypography: '{typography.currency-body}'
    summaryRowMinHeight: 56px
    minPeriodsForChart: 3                       # fewer Periods: the summary row only, no chevron, no chart
  budget-bar:
    track: '{colors.surface-container}'
    fill: '{colors.primary}'
    overFill: '{colors.expense}'                # over budget = expense colour + 'Vượt <số tiền>' text
    overGap: 2px                                # between the in-budget and the over part
    overGapColor: '{colors.surface-container-lowest}'
    scale: max(spent, budget) = full width
    height: 12px
    radius: '{rounded.full}'
    labelTypography: '{typography.label-md}'
    overLabelColor: '{colors.expense-text}'
  empty-state:
    iconSize: 48px
    iconColor: '{colors.on-surface-variant}'
    titleTypography: '{typography.headline-sm}'
    titleColor: '{colors.on-surface}'
    bodyTypography: '{typography.body-md}'
    bodyColor: '{colors.on-surface-variant}'
    padding: '{spacing.space-xl} {spacing.space-md}'
  skeleton:
    color: '{colors.surface-container}'
    radius: '{rounded.DEFAULT}'
    animation: pulse, stops after 5s; static under reduced motion
  pin-pad:
    keySize: 64px
    keyBackground: '{colors.surface-container}'
    keyForeground: '{colors.on-surface}'
    keyTypography: '{typography.headline-md}'
    keyRadius: '{rounded.full}'
    dotSize: 12px
    dotFilled: '{colors.on-surface}'
    dotEmptyBorder: '{colors.outline}'
    titleTypography: '{typography.headline-sm}'
  widget:
    background: '{colors.surface-container-lowest}'
    backgroundOpacity: user setting 0–100%
    radius: system widget radius
    titleTypography: '{typography.label-md}'
    figureTypography: '{typography.label-lg}'
    buttonStyle: '{components.quick-record-button}'
  # Đám tiệc (Epic 15, S48–S51) and Vàng và giá thị trường (Epic 16, S52–S54): added 08/12/2026, drawn with
  # Calm Layers (11/12/2026). Existing tokens only: no new colour or typography token, no gold or amber colour.
  event-card:
    # One row of S48 inside a grouped-list ("Sắp tới", "Đã qua – Đã xong"); no card of its own.
    background: transparent                     # the grouped-list card gives the surface
    radius: '0'
    padding: '{spacing.space-sm-md} {spacing.space-md}'
    minHeight: 64px
    iconSize: 40px
    iconBackground: '{colors.surface-container-high}'
    iconForeground: '{colors.on-surface-variant}'
    nameTypography: '{typography.label-lg}'
    nameColor: '{colors.on-surface}'
    metaTypography: '{typography.body-sm}'      # "Cưới · 20/03/2027 · Nhà hàng Hoa Sen"
    metaColor: '{colors.on-surface-muted}'
    totalTypography: '{typography.currency-body}'
    totalPositiveColor: '{colors.income-text}'
    totalNegativeColor: '{colors.expense-text}'
    totalZeroColor: '{colors.on-surface}'
    statusTag: '{components.row-tag}'           # Sắp tới / Đã qua / Đã xong
    container: '{components.grouped-list}'
  event-chip:
    # row-tag with an icon on a transaction row, S12 and book-table; opens S49.
    base: '{components.row-tag}'
    icon: celebration
    iconSize: 14px
    maxLabelChars: 24
    minTouchTarget: '{spacing.min-touch-target}'
  event-summary:
    # White card at the top of S49 › Tổng quan (not a hero-card: hero is only on Home, S24 and S12).
    background: '{colors.surface-container-lowest}'
    border: '{colors.outline-variant}'
    borderWidth: 1px
    radius: '{rounded.lg}'
    padding: '{spacing.space-md}'
    shadow: '{elevation.level-1}'               # none in dark mode
    incomeColor: '{colors.income-text}'
    expenseColor: '{colors.expense-text}'
    figureTypography: '{typography.currency-display}'
    figurePositiveColor: '{colors.income-text}'
    figureNegativeColor: '{colors.expense-text}'
    figureZeroColor: '{colors.on-surface}'
    labelTypography: '{typography.body-sm}'
    labelColor: '{colors.on-surface-muted}'
    valueTypography: '{typography.currency-body}'
    budget: '{components.budget-bar}'
    reconcileBackground: '{colors.surface-container-low}'   # recessed band inside the card
    reconcileRadius: '{rounded.md}'
    reconcileAction: '{components.button-tonal}'           # "Ghi phần chênh vào sổ"
    scopeTypography: '{typography.body-sm}'
    scopeColor: '{colors.on-surface-muted}'
  guest-row:
    # One row of the Khách mời list inside a grouped-list card.
    background: transparent
    radius: '0'
    padding: '{spacing.space-sm-md} {spacing.space-md}'
    minHeight: 56px
    nameTypography: '{typography.body-lg}'
    nameColor: '{colors.on-surface}'
    metaTypography: '{typography.body-sm}'      # "Bạn chú rể · +2 người · Tiền mặt"
    metaColor: '{colors.on-surface-muted}'
    giftTypography: '{typography.currency-body}'
    giftColor: '{colors.on-surface}'            # unsigned, never an income/expense colour
    tag: '{components.row-tag}'                 # "Không đến"
    noteIconSize: 16px
    container: '{components.grouped-list}'
  gold-account-row:
    # account-card variant for a gold account or a private gold fund.
    base: '{components.account-card}'
    icon: toll
    quantityTypography: '{typography.currency-body}'
    quantityColor: '{colors.on-surface}'
    valueTypography: '{typography.body-sm}'     # "≈ 106.500.000 ₫"
    valueColor: '{colors.on-surface-muted}'
    privateBadge: '{components.private-fund-badge}'
    container: '{components.grouped-list}'
  quantity-input:
    # amount-input variant for a gold quantity: same recessed field, unit suffix, decimal keypad, no 000 key.
    base: '{components.amount-input}'
    suffixTypography: '{typography.body-lg}'
    suffixColor: '{colors.on-surface-variant}'
    valueHintTypography: '{typography.body-sm}' # "≈ 17.040.000 ₫" under the field
    valueHintColor: '{colors.on-surface-muted}'
  price-freshness:
    typography: '{typography.body-sm}'
    color: '{colors.on-surface-muted}'
    staleTag: '{components.row-tag}'            # "Có thể đã cũ" after 24 h, no warning colour
  price-update-banner:
    # White card like announcement-banner (Calm Layers).
    background: '{colors.surface-container-lowest}'
    border: '{colors.outline-variant}'
    borderWidth: 1px
    radius: '{rounded.lg}'
    padding: '{spacing.space-sm-md} {spacing.space-md}'
    shadow: '{elevation.level-0}'
    icon: update
    iconColor: '{colors.primary}'
    textTypography: '{typography.body-md}'
    textColor: '{colors.on-surface}'
    action: '{components.button-tonal}'         # "Áp dụng" / "Xem"
    dismiss: '{components.button-text}'         # "Để sau"
  price-update-sheet:
    base: '{components.bottom-sheet}'
    rowCheckbox: '{components.checkbox}'
    changeTypography: '{typography.body-sm}'    # "+0,9%", never green or red
    changeColor: '{colors.on-surface-muted}'
    action: '{components.button-primary}'       # "Áp dụng N giá"
    autoApply: '{components.toggle-switch}'
  # Ăn uống (Epics 21–23, S61–S70): added 13/12/2026, Calm Layers. Existing tokens only: no new colour or
  # typography token. Status is always icon + text (row-tag), never colour alone. No hero-card in the module.
  meals-today-card:
    # Home card "Hôm nay ăn gì" (UX-DR530); white card like announcement-banner.
    background: '{colors.surface-container-lowest}'
    border: '{colors.outline-variant}'
    borderWidth: 1px
    radius: '{rounded.lg}'
    padding: '{spacing.space-md}'
    shadow: '{elevation.level-1}'
    icon: restaurant
    iconColor: '{colors.primary}'
    titleTypography: '{typography.label-lg}'
    mealTypography: '{typography.body-md}'      # next meal and its dishes, two lines max
    mealColor: '{colors.on-surface-variant}'
    personTypography: '{typography.body-sm}'    # "Minh 1.250 / 1.600 kcal" + intake-status-tag
    statusTag: '{components.intake-status-tag}'
    maxPeople: 4                                # more: "+N người"
  intake-card:
    # Per-person kcal and protein against the day target (S61, S66 preview, S68 days).
    background: '{colors.surface-container-lowest}'
    border: '{colors.outline-variant}'
    borderWidth: 1px
    radius: '{rounded.lg}'
    padding: '{spacing.space-md}'
    shadow: '{elevation.level-1}'
    nameTypography: '{typography.label-lg}'
    figureTypography: '{typography.headline-sm}'   # "1.250 / 1.600 kcal"
    figureColor: '{colors.on-surface}'
    secondaryTypography: '{typography.body-sm}'    # protein, week line
    secondaryColor: '{colors.on-surface-muted}'
    bar: '{components.budget-bar}'              # over the target uses budget-bar overFill + text
    statusTag: '{components.intake-status-tag}'
    compactWidth: 240px                         # horizontal scroll on compact
  intake-status-tag:
    base: '{components.row-tag}'
    iconSize: 14px
    onTargetIcon: check_circle                  # Đạt mục tiêu
    overTargetIcon: arrow_upward                # Vượt mục tiêu
    overTdeeIcon: block                         # Vượt TDEE
    tooLowIcon: arrow_downward                  # Quá ít
    noDataIcon: remove                          # Chưa có dữ liệu
    overForeground: '{colors.expense-text}'     # Vượt mục tiêu, Vượt TDEE: text colour only, label always shown
    otherForeground: '{colors.on-surface-variant}'
  meal-item-row:
    # One dish in a meal group of S61 (inside grouped-list, hairline between rows).
    background: transparent
    padding: '{spacing.space-sm-md} {spacing.space-md}'
    minHeight: 56px
    statusIconSize: 24px
    statusTouchTarget: '{spacing.min-touch-target}'
    openIcon: radio_button_unchecked
    eatenIcon: check_circle
    eatenIconColor: '{colors.primary}'
    skippedIcon: cancel
    skippedIconColor: '{colors.on-surface-muted}'
    nameTypography: '{typography.body-lg}'
    nameColor: '{colors.on-surface}'
    cookingColor: '{colors.on-surface-variant}' # "(áp chảo)" after the short name
    amountTypography: '{typography.body-sm}'
    amountColor: '{colors.on-surface-muted}'
    kcalTypography: '{typography.label-lg}'
    kcalColor: '{colors.on-surface}'
    skippedTextDecoration: line-through
    unplannedTag: '{components.row-tag}'        # "Phát sinh"
    pending: '{components.pending-pill}'
    container: '{components.grouped-list}'
  food-row:
    background: transparent
    padding: '{spacing.space-sm-md} {spacing.space-md}'
    minHeight: 56px
    nameTypography: '{typography.body-lg}'
    metaTypography: '{typography.body-sm}'      # "1 bát = 150 g · 174 kcal/100 g · P 3 g"
    metaColor: '{colors.on-surface-muted}'
    favoriteIcon: star
    favoriteIconColor: '{colors.primary}'
    container: '{components.grouped-list}'
  shopping-row:
    background: transparent
    padding: '{spacing.space-sm} {spacing.space-md}'
    minHeight: 56px
    check: '{components.checkbox}'
    nameTypography: '{typography.body-lg}'
    quantityTypography: '{typography.label-lg}' # "3 phần · 450 g"
    perPersonTypography: '{typography.body-sm}' # "Minh 2 · Lan 1"
    perPersonColor: '{colors.on-surface-muted}'
    boughtColor: '{colors.on-surface-muted}'
    boughtTextDecoration: line-through
    pending: '{components.pending-pill}'
    container: '{components.grouped-list}'
  nutrition-week-table:
    # S65 7-week table: cards on compact, a table with a pinned first column on medium and expanded.
    frame: '{components.chart-frame}'
    headerTypography: '{typography.label-md}'
    headerColor: '{colors.on-surface-variant}'
    cellTypography: '{typography.body-sm}'
    cellColor: '{colors.on-surface}'
    rowDivider: '{colors.outline-variant}'
    totalRowTypography: '{typography.label-lg}' # "Cả kế hoạch"
    overColor: '{colors.expense-text}'          # "Vượt X kcal – cần bù" (text, not fill)
    compactLayout: collapsible week cards
    minColumnWidth: 88px
  weight-chart:
    frame: '{components.chart-frame}'
    height: 200px
    actualPoint: '{colors.primary}'
    actualPointSize: 6px
    planLine: '{colors.chart-line}'             # solid
    planLineWidth: 2px
    goalLine: '{colors.chart-line}'             # dashed; stroke style, not colour, tells them apart
    gridColor: '{colors.outline-variant}'
    axisLabelTypography: '{typography.label-md}'
    axisLabelColor: '{colors.on-surface-variant}'
    tableToggle: Xem dạng bảng
  meal-plan-preview:
    # S68 day card of an AI meal plan.
    background: '{colors.surface-container-lowest}'
    border: '{colors.outline-variant}'
    borderWidth: 1px
    radius: '{rounded.lg}'
    padding: '{spacing.space-md}'
    shadow: '{elevation.level-1}'
    dayTypography: '{typography.label-lg}'
    totalsTypography: '{typography.body-md}'
    statusTag: '{components.intake-status-tag}'
    row: '{components.meal-item-row}'
    replacedTag: '{components.row-tag}'         # "Sẽ thay", row text line-through
    noteBackground: '{colors.surface-container-low}'
    noteTypography: '{typography.body-sm}'
    action: '{components.button-primary}'       # "Áp dụng"
    dismiss: '{components.button-text}'         # "Bỏ"
---

> Tài liệu này ghi quyết định thị giác; hành vi nằm ở EXPERIENCE.md, nội dung sản phẩm ở PRD trong `sources`. Tham chiếu thị giác đã duyệt nằm ở `mockups/` (9 màn chính, bảng chủ đề màu, bảng màu biểu đồ) và được link tại đúng mục bên dưới. **Từ 11/12/2026, [mockups/calm-layers.html](mockups/calm-layers.html) là tham chiếu thị giác chính** (rà soát, 6 nguyên tắc, trước/sau 8 màn, tối, web; [sprint-change-proposal-2026-12-11-calm-layers.md](../../sprint-change-proposal-2026-12-11-calm-layers.md)); các mock `key-*` cũ vẫn đúng về bố cục và nội dung nhưng không còn đúng về bề mặt, nút, ô nhập và font. Mục 2 và 3 của calm-layers.html còn ghi bảng màu nháp (`#EDF0F5`, `#3F4856`, `#566070`, `#384150`, `#0D1117`, `#171C24`); frontmatter thắng. **Spine thắng mockup khi có mâu thuẫn.** Mockup dùng dữ liệu mẫu tiếng Anh cho dễ đọc; dữ liệu người dùng không bao giờ được dịch (FR-44). Điều giữ và điều từ chối nằm ở EXPERIENCE.md › Inspiration & Anti-patterns.
>
> Lịch sử: bản nháp Stitch, mock cũ 01–05 và file nhập đã xóa khỏi repo ngày 27/11/2026 (còn trong lịch sử git); không dùng làm tham chiếu.

## Brand & Style

OurMoney là một cuốn sổ chung của cả nhà, không phải một ứng dụng ngân hàng. Ghi một khoản chợ hay ly cà phê sáng phải nhẹ như gửi một tin nhắn; xem lại cuối Kỳ phải yên tâm như nhìn vào một tờ sao kê gọn gàng. Phong cách từ 11/12/2026: **Calm Layers** — tối giản, sạch, "soft layered" như bộ Cài đặt của iOS / Samsung, Revolut, Monzo, Apple Wallet. **Ba tầng, không có tầng thứ tư:** nền màn xám trung tính `{colors.surface}`, **thẻ trắng** `{colors.surface-container-lowest}` chứa **mọi** nhóm nội dung, và **ô nhập lõm** `{colors.surface-container-low}` nằm trong thẻ. Nút là khối đặc hoặc khối tông màu, không bao giờ chỉ có viền, nên nhìn ra ngay đâu là nút, đâu là ô nhập, đâu là nền. Mỗi màn **một con số chính**; dấu ấn riêng là `{components.hero-card}` xanh navy (theo chủ đề) với viền mảnh champagne `{colors.hero-accent}`. Một màu nhấn duy nhất (`{colors.primary}` của chủ đề đang chọn), và số tiền luôn là thứ rõ nhất trên màn hình.

Ba tư thế thị giác:

- **Rõ, nhẹ, liếc là thấy.** Một cột, ít trang trí; nhóm nào cũng là một thẻ, tiêu đề nhóm nhỏ đậm nằm ngoài thẻ; chữ tương phản cao (mọi cặp chữ trung tính ≥ 5.5:1). Người dùng đang đứng ở chợ hay ngồi sau xe máy vẫn đọc được số dư và khoản vừa ghi; dùng theo thói quen vì nút luôn ở cùng chỗ (hành động chính ở cuối thẻ hoặc đáy màn, hành động phá huỷ ở nhóm riêng).
- **Tin cậy mà không lạnh.** Góc bo mềm (thẻ 18, nút và ô nhập 14, hero 22), bóng trung tính rất nhẹ ở chế độ sáng, tách tầng bằng tông ở chế độ tối; con số và căn lề chính xác tuyệt đối (chữ số bằng chiều rộng, font Inter).
- **Trung thực về trạng thái.** Màn hình không bao giờ tuyên bố điều nó không biết: không "đã đồng bộ hết", không "đã xác minh", không "đã mã hoá". Chỉ có dấu Pending sync trên từng Giao dịch chưa lên máy chủ.

OurMoney không có khái niệm chia tiền hay công nợ giữa Thành viên; không có avatar Thành viên chồng nhau, thanh tỉ lệ chia hay "ai nợ ai".

## Colors

Bảng màu tonal kiểu Material 3 cộng các màu ngữ nghĩa cho tiền. **Từ 11/12/2026 (Calm Layers):** mọi vai trò **bề mặt, chữ và đường viền** là giá trị trung tính cố định trong frontmatter, giống nhau ở mọi chủ đề màu; chủ đề màu chỉ đổi **màu nhấn** (xem §Chủ đề màu). Mọi màu là **mặc định của thiết kế**. PRD cho mỗi Người dùng đổi màu hiển thị Thu và Chi (FR-25, §4.7), nên `{colors.income}` / `{colors.income-text}` và `{colors.expense}` / `{colors.expense-text}` là giá trị mặc định, không phải hằng số; màu Người dùng chọn phải qua cùng kiểm tra tương phản (quy tắc ở Quy tắc màu bên dưới, hành vi bộ chọn ở EXPERIENCE.md › Accessibility Floor).

**Sáng và tối.** Mỗi màu có hai token: tên gốc cho chế độ sáng và tên gốc + `-dark` cho chế độ tối. Thành phần và EXPERIENCE.md chỉ tham chiếu tên gốc; khi Người dùng chọn chế độ tối (FR-25), mọi tham chiếu `colors.X` lấy giá trị `colors.X-dark`. Cùng quy tắc cho nhóm `elevation`. Vài thành phần có thuộc tính `...Dark` riêng (ví dụ `segmented-control.thumbDark`) khi tầng tối cần một bậc khác tầng sáng.

- **Primary (`{colors.primary}`, màu nhấn của chủ đề; mặc định deepBlue navy `#223A5E` · tối `#A8C8FF`)** — màu nhấn duy nhất. Nút chính, nút tonal (nền phủ 10%), nút ghi [+], chỉ báo mục đang chọn, công tắc bật, viền ô đang nhập, con trỏ ô số tiền, link, biểu tượng nhấn mạnh. Không dùng để tô số tiền Thu. Gốc của nền `hero-card` là `{colors.on-primary-fixed-variant}` (tông 30 của chủ đề, deepBlue `#254777`), luôn lấy từ bảng màu sáng của chủ đề.
- **Amber (`{colors.secondary}` = `{colors.pending}` `#D97706` · tối `#F59E0B`)** — **chỉ** cho Pending sync và chỗ cần chú ý. Không dùng cho Chi, không dùng trong biểu đồ (bảng màu biểu đồ V1 không có cam), không dùng trang trí, không dùng cho thông báo.
- **Income — hai token.** `{colors.income}` (`#10B981` · tối `#34D399`) cho biểu tượng, chấm, nền tint. `{colors.income-text}` (`#047857` · tối `#6EE7B7`) cho mọi số tiền Thu dạng chữ, có dấu `+`; cũng là màu của khoản hoàn tiền (Chi âm) — luôn kèm tag "Hoàn".
- **Expense — hai token.** `{colors.expense}` (`#F43F5E` · tối `#FB7185`) cho biểu tượng, chấm, nền tint. `{colors.expense-text}` (`#BE123C` · tối `#FDA4AF`) cho mọi số tiền Chi dạng chữ, có dấu `−` (U+2212), và cho **mọi số âm**: Còn lại âm, Số dư âm, tổng nhóm âm, tổng âm (quyết định 25/11/2026). Không dùng `{colors.error}` cho Chi.
- **Transfer (`{colors.transfer}`, trung tính = `{colors.on-surface}`)** — Chuyển khoản nội bộ: không màu Thu/Chi, không dấu, ghi "Techcombank → MoMo". Không vào tổng Thu/Chi, **trừ Chuyển khoản tính như Chi** (FR-50): dòng vẫn trung tính, thêm `{components.row-tag}` "Tính như Chi", số tiền được tính vào tổng Chi. Phí chuyển khoản là Chi (FR-14), hiện bằng `{colors.expense-text}` trên dòng phụ.
- **Pending container (`{colors.pending-container}` / `{colors.on-pending-container}`)** — nền và chữ của pill Pending sync; chấm/biểu tượng trong pill dùng `{colors.pending}`.
- **Bề mặt (Calm Layers, cố định cho mọi chủ đề).** Tầng 1 nền màn `{colors.surface}` (sáng `#F2F2F5` · tối `#111214`); tầng 2 **thẻ** `{colors.surface-container-lowest}` (`#FFFFFF` · `#1C1D21`) cho mọi nhóm nội dung, viền 1px `{colors.outline-variant}` + bóng `{elevation.level-1}` ở chế độ sáng; tầng 3 **ô nhập lõm** `{colors.surface-container-low}` (`#F2F2F5` · `#26282D`) chỉ nằm trong thẻ. `{colors.surface-container}` cho hàng đang chọn, skeleton, rãnh biểu đồ; `{colors.surface-container-high}` cho rãnh `segmented-control`, badge, tag, chip Vai trò; `{colors.surface-container-highest}` cho dải offline, thanh chọn nhiều, vòng icon Danh mục kiểu Đơn sắc, núm `segmented-control` ở chế độ tối. Chế độ tối tách tầng bằng tông (thẻ sáng hơn nền màn 1.11:1), không bóng. *Thay cách làm của Story 4.20 (khối `day-group` tối dùng `surface-container` vì thẻ flex tối hơn nền): từ Calm Layers mọi thẻ dùng `{colors.surface-container-lowest}` ở cả hai chế độ.*
- **Chữ (ba bậc + tiêu đề nhóm).** `{colors.on-surface}` (`#141A24` · `#EEF1F5`) cho tiêu đề, giá trị và số tiền trung tính; `{colors.on-surface-variant}` (`#3C3C44` · `#C4CCD7`) cho chữ phụ, giá trị của hàng Cài đặt, ghi chú; `{colors.on-surface-muted}` (`#5C5C66` · `#A7B0BE`) cho dòng meta (Tài khoản tiền • Người tạo • giờ), mô tả dưới hàng, nhãn và placeholder trong ô nhập; `{colors.group-title}` (`#3A3A42` · `#C9D1DC`, đậm 700) cho tiêu đề nhóm nằm trên nền màn. Vuong không nhận tiêu đề nhóm ~4.2:1: **mọi cặp chữ trung tính ≥ 5.5:1 trên đúng bề mặt của nó** (bảng bên dưới). `{colors.outline}` chỉ cho chi tiết phi chữ: rãnh và núm toggle tắt, tay kéo sheet, nút ⇄ bị tắt, chấm PIN trống, gờ mặc định của Ghi chú theo ngày — không dùng cho chữ. `{colors.outline-field}` là viền của checkbox và radio (≥ 3:1, WCAG 1.4.11); **ô nhập không có viền** từ Calm Layers. `{colors.outline-variant}` là đường kẻ giữa hàng và viền thẻ, chỉ để trang trí.
- **Error (`{colors.error}`)** — lỗi nhập, lỗi thao tác, dòng bị máy chủ từ chối. Luôn kèm biểu tượng `error` và chữ.
- **Inverse (`{colors.inverse-surface}` / `{colors.inverse-on-surface}`)** — snackbar và nút xoá trên ảnh thu nhỏ.
- **Danger tonal (`{colors.danger-tonal}` / `{colors.on-danger-tonal}`)** — nền hồng nhạt, chữ đỏ của `button-danger-tonal` (Rời Hộ, Xoá Hộ, Xoá Giao dịch…). Không dùng cho số tiền Chi (vẫn `{colors.expense-text}`), không dùng cho lỗi (vẫn `{colors.error}`).
- **Hero accent (`{colors.hero-accent}` champagne `#C8A96A`)** — chỉ trên `hero-card`: viền mảnh 1px độ mờ 45% và thanh tiến độ Kỳ. Trang trí, không mang nghĩa; không dùng ở chỗ khác.
- **Scrim (`{colors.scrim}` 32%)** — sau hộp thoại và bottom sheet.

**Quy tắc màu** (số liệu ở bảng tương phản bên dưới):
- Số tiền dạng chữ **luôn** dùng `{colors.income-text}` / `{colors.expense-text}`; `{colors.income}` / `{colors.expense}` chỉ cho biểu tượng, chấm, nền tint.
- **Giới hạn đã chấp nhận:** ở chế độ sáng, biểu tượng Thu dưới 3:1 (2.54 / 2.07) và biểu tượng Chi trên vòng tròn trung tính 2.99. Vì thế **màu không bao giờ là tín hiệu duy nhất**: mọi số tiền và mọi tổng có dấu `+` / `−` hoặc nhãn, biểu tượng có hình riêng, Chuyển khoản có "→" và tag, hoàn tiền có tag "Hoàn", Pending sync có chữ, trạng thái chọn có chỉ báo hình dạng.
- `{colors.income-text}` và `{colors.expense-text}` có độ chói gần bằng nhau (1.15:1); với người mù màu đỏ–lục, dấu và nhãn là tín hiệu chính.
- **Màu Thu/Chi do Người dùng chọn (FR-25):** chỉ chọn từ bộ cặp màu định sẵn; mỗi cặp có tông chữ đạt 4.5:1 và tông biểu tượng đạt 3:1 trên `{colors.surface-container-lowest}` và `{colors.surface}` ở **cả hai chế độ** (như cặp `income-text` / `income`). Không cho chọn cùng một màu cho Thu và Chi. Bộ cặp màu cụ thể: `[ASSUMPTION]` dựng khi làm màn S34. Hành vi ở EXPERIENCE.md.
- **Trạng thái chọn.** `bottom-nav`, `sidebar-nav`, `filter-chip-active`, `toggle-switch`: nền `{colors.primary}` (hoặc `primary-container`) ≥ 3:1 so với nền **và** chữ đậm hoặc biểu tượng tô đặc. `segmented-control` (mọi bộ chọn chế độ từ Calm Layers): núm trắng nổi trên rãnh xám **+** nhãn đậm 700 `{colors.on-surface}` (đoạn chưa chọn 600 `{colors.on-surface-variant}`) **+** bóng núm **+** semantics "đã chọn". Núm / rãnh chỉ 1.27:1 (sáng) / 1.34:1 (tối): **giới hạn đã chấp nhận** `[ASSUMPTION — Vuong chọn kiểu iOS ngày 11/12; cần xác nhận]`; không bao giờ chỉ đổi màu chữ.
- **Hero.** Chữ trên `hero-card` luôn trắng (nền hero tối ở cả hai chế độ); số tiền trên hero mang dấu `+` / `−` và nhãn (Thu, Chi, Còn lại) thay cho màu Thu/Chi — ngoại lệ có chủ đích của quy tắc "số tiền dạng chữ luôn `*-text`" `[ASSUMPTION]`.

### Chủ đề màu (từ 2026-12-05; chỉ đổi màu nhấn từ 2026-12-11)

Quyết định của chủ sản phẩm ([sprint-change-proposal-2026-12-05.md](../../sprint-change-proposal-2026-12-05.md); Calm Layers: [sprint-change-proposal-2026-12-11-calm-layers.md](../../sprint-change-proposal-2026-12-11-calm-layers.md)): màu nhấn lấy từ một chủ đề của `flex_color_scheme` 9.0.0.

- **Mặc định:** `FlexScheme.deepBlue` (navy; primary sáng = màu seed `#223A5E` nhờ `keepPrimary` ở chế độ sáng, quyết định của Vuong 11/12/2026; tối giữ `#A8C8FF` từ key colours). Chủ đề nào có màu seed dưới 6.42:1 trên thẻ trắng (đủ để chữ nút tonal đạt 5.5:1) thì giữ primary tông 40 của key colours (test tương phản quyết định).
- **Người dùng chọn chủ đề** ở Cài đặt › Hiển thị (S34), theo từng Người dùng (FR-25). **Từ 31/12/2026 có 29 chủ đề, trước mắt tất cả miễn phí** (Vuong). 5 chủ đề luôn miễn phí: deepBlue, bigStone, money, indigoM3, sakura. 24 chủ đề đánh dấu trả phí để dùng khi bán lại (`allColorThemesFreeProvider` = false thì khoá với nhãn "Premium · sắp có"): mandyRed, jungle, gold, deepPurple, outerSpace, barossa và 18 chủ đề thêm 31/12/2026: red, deepOrangeM3, orangeM3, mango, limeM3, green, tealM3, cyanM3, blueWhale, blue, shadViolet, purpleM3, shadRose, redWine, espresso, greyLaw, greys, sanJuanBlue.
- **Chủ đề chỉ đổi vai trò NHẤN** (Calm Layers): `primary`, `on-primary`, `primary-container`, `on-primary-container`, `primary-fixed`, `on-primary-fixed-variant` — tức nút chính, màu phủ của nút tonal, mục nav đang chọn, công tắc, viền và quầng ô đang nhập, nền gradient của `hero-card`. **Mọi vai trò bề mặt, chữ, đường viền** (`surface*`, `on-surface*`, `group-title`, `outline*`, `inverse-*`) là giá trị trung tính cố định trong frontmatter, giống nhau ở mọi chủ đề: `color_themes.dart` dựng scheme với `blendLevel: 0` và ghi đè rõ các vai trò bề mặt bằng token (thay `levelSurfacesLowScaffold` blend 4). Vì vậy cách vá tối của Story 4.20 (khối ngày `surface-container`) không còn cần.
- **Màu mang nghĩa không đổi theo chủ đề:** `income*`, `expense*`, `transfer`, `pending*`, `error*`, `danger-tonal*`, `hero-accent`, `chart-*`, `category-colors` vẫn lấy từ frontmatter.
- **Độ tương phản theo chủ đề:** mọi chủ đề cho chọn phải đạt các cặp ở bảng bên dưới (sáng lẫn tối) **và** `primary` ≥ 4.5:1 trên thẻ trắng, `primary-dark` ≥ 4.5:1 trên thẻ tối `#1C1D21`, chữ nút tonal ≥ 5.5:1 trên nền nút, chữ trắng ≥ 5.5:1 trên nền gốc của `hero-card`. Đo 11/12/2026 cho cả 11 chủ đề: `primary` / `#FFFFFF` 6.43–6.50, `primary-dark` / `#1C1D21` 9.86–9.93, `primary` / nền tonal 5.54–5.62, `on-primary-container-dark` / `primary-container-dark` 7.20–7.31 — **không chủ đề nào phải nâng tông hay bỏ**. Chủ đề không đạt (sau này) thì nâng một tông hoặc không có trong danh sách `[ASSUMPTION]`.
- **Ô xem trước chủ đề** (S34 › Chủ đề màu): chấm thứ ba (trước là màu bề mặt, nay mọi chủ đề giống nhau) đổi thành **một hero tí hon**: ô bo `{rounded.DEFAULT}` tô gradient `hero-card` của chủ đề đó, viền champagne 1px.
- **Màu tối:** quy tắc "không suy ra màu tối bằng code" không áp cho màu nhấn của chủ đề (thư viện sinh cả hai chế độ), vẫn áp cho token mang nghĩa và mọi token bề mặt.

### Độ tương phản (WCAG 2.x)

*Từ 2026-12-11 (Calm Layers): bề mặt và chữ là giá trị cố định nên tỷ lệ của chúng là kết quả thật ở mọi chủ đề. Các hàng có `primary*` ghi giá trị deepBlue (frontmatter); `contrast_test` đo lại các hàng "pass" cho cả 11 chủ đề.*

Ngưỡng WCAG: chữ thường 4.5:1; chữ lớn (≥ 24px, hoặc ≥ 18.66px đậm) và thành phần không phải chữ 3:1. **Sàn riêng của OurMoney (Vuong, 11/12/2026): mọi cặp chữ trung tính và chữ của nút ≥ 5.5:1** trên đúng bề mặt của nó (cột Ngưỡng ghi 5.5). Màu số tiền Thu/Chi là màu ngữ nghĩa không đổi, giữ ngưỡng 4.5 (một số cặp dưới 5.5 — xem ghi chú dưới bảng). Tỷ lệ tính theo công thức độ chói tương đối WCAG 2.x, làm tròn 2 chữ số, đo 11/12/2026.

**Chế độ sáng**

| Trước / nền | Dùng cho | Tỷ lệ | Ngưỡng | Kết quả |
|---|---|---|---|---|
| income-text `#047857` / trắng | số tiền Thu, hoàn tiền trên thẻ, hàng | 5.48 | 4.5 | pass |
| income-text / surface `#F2F2F5` | số tiền Thu trên nền màn (tổng của tiêu đề nhóm) | 4.91 | 4.5 | pass |
| income-text / surface-container-low `#F2F2F5` | số Thu trong ô số tiền (ô lõm) | 4.91 | 4.5 | pass |
| income-text / surface-container `#EBEBF0` | hàng đang chọn (chọn nhiều) | 4.62 | 4.5 | pass |
| expense-text `#BE123C` / trắng | số tiền Chi, phí, số âm | 6.29 | 4.5 | pass |
| expense-text / surface | số tiền Chi trên nền màn | 5.63 | 4.5 | pass |
| expense-text / surface-container-low | số Chi trong ô số tiền | 5.63 | 4.5 | pass |
| expense-text / surface-container | hàng đang chọn | 5.29 | 4.5 | pass |
| income `#10B981` / trắng | biểu tượng Thu | 2.54 | 3.0 | **FAIL — giới hạn đã chấp nhận** |
| income / surface-container-high `#E4E4EA` | biểu tượng Thu trong vòng tròn trung tính | 2.00 | 3.0 | **FAIL — giới hạn đã chấp nhận** |
| expense `#F43F5E` / trắng | biểu tượng Chi | 3.67 | 3.0 | pass |
| expense / surface-container-high | biểu tượng Chi trong vòng tròn trung tính | 2.90 | 3.0 | **FAIL — giới hạn đã chấp nhận** |
| pending `#D97706` / trắng | biểu tượng đồng bộ | 3.19 | 3.0 | pass |
| pending / pending-container `#FEF3C7` | biểu tượng trong pill | 2.86 | 3.0 | **FAIL** — luôn kèm chữ "Pending sync" |
| on-pending-container `#92400E` / pending-container | chữ pill Pending sync | 6.37 | 4.5 | pass |
| on-surface `#141A24` / trắng | tiêu đề hàng, giá trị, số tiền trung tính trên thẻ; nhãn đoạn đang chọn trên núm trắng | 17.46 | 5.5 | pass |
| on-surface / surface | tiêu đề màn; vòng ngoài của focus-ring | 15.62 | 3.0 / 5.5 | pass |
| on-surface / surface-container-low | giá trị trong ô nhập | 15.62 | 5.5 | pass |
| on-surface-variant `#3C3C44` / trắng | chữ phụ, giá trị hàng Cài đặt, ghi chú | 10.93 | 5.5 | pass |
| on-surface-variant / surface | chữ phụ trên nền màn | 9.78 | 5.5 | pass |
| on-surface-variant / surface-container-high `#E4E4EA` | nhãn đoạn chưa chọn của segmented-control; badge, tag, chip Vai trò | 8.63 | 5.5 | pass |
| on-surface-muted `#5C5C66` / trắng | dòng meta, mô tả dưới hàng, nhãn của hàng "Thông tin" | 6.61 | 5.5 | pass |
| on-surface-muted / surface | meta, chú thích trên nền màn | 5.91 | 5.5 | pass |
| on-surface-muted / surface-container-low | nhãn và placeholder trong ô nhập | 5.91 | 5.5 | pass |
| group-title `#3A3A42` / surface | tiêu đề nhóm ngoài thẻ | 10.08 | 5.5 | pass |
| on-surface / surface-container-highest `#DCDCE3` | dải offline, thanh chọn nhiều | 12.79 | 5.5 | pass |
| outline `#75757F` / trắng | viền rãnh và núm toggle tắt | 4.56 | 3.0 | pass |
| outline-field `#8A8A94` / trắng | viền checkbox, radio trên thẻ | 3.42 | 3.0 | pass |
| outline-field / surface | viền checkbox trên nền màn | 3.06 | 3.0 | pass |
| primary `#223A5E` / trắng | nút chữ, link, viền ô đang nhập, chữ nút tonal tham chiếu; chữ trắng trên nút chính | 11.44 | 4.5 | pass |
| primary / surface | chỉ báo đang chọn của bottom-nav, rãnh toggle bật | 5.78 | 3.0 | pass |
| on-primary `#FFFFFF` / primary | chữ nút chính | 6.46 | 5.5 | pass |
| on-primary-container `#254777` / primary-container `#D6E3FF` | chip lọc, mục sidebar đang chọn | 7.25 | 5.5 | pass |
| surface / primary | vòng trong của focus-ring trên phần tử nền primary | 5.78 | 3.0 | pass |
| on-danger-tonal `#AD2045` / danger-tonal `#FCE8EC` | chữ nút nguy hiểm (Rời Hộ, Xoá Hộ, Xoá) | 5.83 | 5.5 | pass |
| error `#BA1A1A` / trắng | chữ lỗi, viền ô lỗi | 6.46 | 4.5 | pass |
| on-error-container `#93000A` / error-container `#FFDAD6` | dải cảnh báo chưa đồng bộ lâu | 7.24 | 4.5 | pass |
| inverse-on-surface `#F2F2F5` / inverse-surface `#2C2D33` | snackbar | 12.28 | 5.5 | pass |

**Chế độ tối**

| Trước / nền | Dùng cho | Tỷ lệ | Ngưỡng | Kết quả |
|---|---|---|---|---|
| income-text-dark `#6EE7B7` / surface-dark `#111214` | số tiền Thu trên nền màn | 12.30 | 4.5 | pass |
| income-text-dark / surface-container-lowest-dark `#1C1D21` | số tiền Thu, hoàn tiền trên thẻ, hàng | 11.05 | 4.5 | pass |
| income-text-dark / surface-container-low-dark `#26282D` | số Thu trong ô số tiền | 9.68 | 4.5 | pass |
| income-text-dark / surface-container-dark `#2A2C31` | hàng đang chọn | 9.17 | 4.5 | pass |
| expense-text-dark `#FDA4AF` / surface-dark | số tiền Chi trên nền màn | 9.91 | 4.5 | pass |
| expense-text-dark / surface-container-lowest-dark | số tiền Chi, phí, số âm | 8.91 | 4.5 | pass |
| expense-text-dark / surface-container-low-dark | số Chi trong ô số tiền | 7.80 | 4.5 | pass |
| expense-text-dark / surface-container-dark | hàng đang chọn | 7.39 | 4.5 | pass |
| income-dark `#34D399` / surface-container-lowest-dark | biểu tượng Thu | 8.76 | 3.0 | pass |
| income-dark / surface-container-high-dark `#303238` | biểu tượng Thu trong vòng tròn trung tính | 6.66 | 3.0 | pass |
| expense-dark `#FB7185` / surface-container-lowest-dark | biểu tượng Chi | 6.26 | 3.0 | pass |
| expense-dark / surface-container-high-dark | biểu tượng Chi trong vòng tròn trung tính | 4.76 | 3.0 | pass |
| pending-dark `#F59E0B` / surface-container-lowest-dark | biểu tượng đồng bộ | 7.84 | 3.0 | pass |
| pending-dark / pending-container-dark `#3B2A07` | biểu tượng trong pill | 6.43 | 3.0 | pass |
| on-pending-container-dark `#FCD34D` / pending-container-dark | chữ pill Pending sync | 9.58 | 4.5 | pass |
| on-surface-dark `#EEF1F5` / surface-container-lowest-dark | tiêu đề hàng, giá trị, số tiền trung tính trên thẻ | 14.86 | 5.5 | pass |
| on-surface-dark / surface-dark | tiêu đề màn; vòng ngoài focus-ring | 16.54 | 3.0 / 5.5 | pass |
| on-surface-dark / surface-container-low-dark | giá trị trong ô nhập | 13.02 | 5.5 | pass |
| on-surface-variant-dark `#C4CCD7` / surface-container-lowest-dark | chữ phụ, giá trị hàng Cài đặt | 10.40 | 5.5 | pass |
| on-surface-variant-dark / surface-dark | chữ phụ trên nền màn | 11.57 | 5.5 | pass |
| on-surface-variant-dark / surface-container-low-dark | nhãn đoạn chưa chọn trên rãnh tối của segmented-control | 9.11 | 5.5 | pass |
| on-surface-variant-dark / surface-container-high-dark | badge, tag, chip Vai trò | 7.91 | 5.5 | pass |
| on-surface-muted-dark `#A7B0BE` / surface-container-lowest-dark | dòng meta, mô tả dưới hàng | 7.70 | 5.5 | pass |
| on-surface-muted-dark / surface-dark | meta, chú thích trên nền màn | 8.57 | 5.5 | pass |
| on-surface-muted-dark / surface-container-low-dark | nhãn và placeholder trong ô nhập | 6.74 | 5.5 | pass |
| group-title-dark `#C9D1DC` / surface-dark | tiêu đề nhóm ngoài thẻ | 12.17 | 5.5 | pass |
| on-surface-dark / surface-container-highest-dark `#3A3C43` | dải offline, thanh chọn nhiều; nhãn đoạn đang chọn trên núm tối | 9.72 | 5.5 | pass |
| outline-dark `#8E9099` / surface-container-lowest-dark | viền rãnh và núm toggle tắt | 5.29 | 3.0 | pass |
| outline-field-dark `#73767F` / surface-container-lowest-dark | viền checkbox, radio trên thẻ | 3.71 | 3.0 | pass |
| outline-field-dark / surface-dark | viền checkbox trên nền màn | 4.13 | 3.0 | pass |
| primary-dark `#A8C8FF` / surface-container-lowest-dark | nút chữ, link, viền ô đang nhập | 9.92 | 4.5 | pass |
| primary-dark / surface-dark | chỉ báo đang chọn của bottom-nav, rãnh toggle bật | 11.04 | 3.0 | pass |
| on-primary-dark `#07305F` / primary-dark | chữ nút chính | 7.75 | 5.5 | pass |
| on-primary-container-dark `#D6E3FF` / primary-container-dark `#254777` | chip lọc, mục sidebar đang chọn, chữ nút tonal tối | 7.25 | 5.5 | pass |
| surface-dark / primary-dark | vòng trong focus-ring trên phần tử nền primary | 11.04 | 3.0 | pass |
| on-danger-tonal-dark `#FDA4AF` / danger-tonal-dark `#3A1C25` `[ASSUMPTION]` | chữ nút nguy hiểm | 8.09 | 5.5 | pass |
| error-dark `#FFB4AB` `[ASSUMPTION]` / surface-container-lowest-dark | chữ lỗi, viền ô lỗi | 9.92 | 4.5 | pass |
| on-error-container-dark `#FFDAD6` / error-container-dark `#93000A` `[ASSUMPTION]` | dải cảnh báo, khối lỗi | 7.24 | 4.5 | pass |
| inverse-on-surface-dark `#1C1D21` / inverse-surface-dark `#E4E5EA` | snackbar | 13.39 | 5.5 | pass |

*Ghi chú:* ba cặp chữ Thu/Chi dưới sàn 5.5 nhưng trên 4.5 (`income-text` trên nền màn / ô nhập 4.91, trên hàng đang chọn 4.62; `expense-text` trên hàng đang chọn 5.29). Màu Thu/Chi là màu ngữ nghĩa Vuong giữ nguyên (và Người dùng có thể đổi, Story 13.1), nên sàn 5.5 không áp cho chúng `[ASSUMPTION — cần Vuong xác nhận]`. Hai bảng trên được `contrast_test.dart` đọc: 38 hàng sáng, 39 hàng tối (trước Calm Layers: 30 / 29).

**Thành phần Calm Layers** (không nằm trong hai bảng trên vì nền là màu pha; Story 19.1 và 19.2 có test riêng cho mọi chủ đề):

| Cặp | Dùng cho | deepBlue | 11 chủ đề | Ngưỡng |
|---|---|---|---|---|
| `primary` / nền `button-tonal` (primary 10% trên thẻ trắng) | chữ nút tonal, sáng | 5.60 | 5.54–5.62 | 5.5 |
| `on-primary-container-dark` / `primary-container-dark` | chữ nút tonal, tối | 7.25 | 7.20–7.31 | 5.5 |
| `primary` / trắng | màu nhấn trên thẻ | 6.46 | 6.43–6.50 | 4.5 |
| `primary-dark` / `#1C1D21` | màu nhấn trên thẻ tối | 9.92 | 9.86–9.93 | 4.5 |
| trắng / gốc hero `on-primary-fixed-variant` `#254777` | số chính, nhãn trên hero | 9.35 | đo trong test | 5.5 |
| trắng 80% (`#D3DAE4`) / gốc hero | eyebrow, scope-note trên hero | 6.64 | đo trong test | 5.5 |
| trắng / chip hero (trắng 10% trên gốc, `#3B5985`) | nhãn và số Thu/Chi trên hero | 7.16 | đo trong test | 5.5 |
| trắng / điểm sáng nhất của gradient (`#3F5D87`) | số chính ở góc trên | 6.72 | đo trong test | 5.5 |
| champagne `#C8A96A` / gốc hero | viền mảnh, thanh tiến độ | 4.16 | — | trang trí |
| núm trắng / rãnh `surface-container-high` | trạng thái chọn của segmented-control (sáng) | 1.27 | cố định | **giới hạn đã chấp nhận** `[ASSUMPTION]` |
| núm `surface-container-highest-dark` / rãnh `surface-container-low-dark` | trạng thái chọn (tối) | 1.34 | cố định | **giới hạn đã chấp nhận** `[ASSUMPTION]` |
| `expense-text` / núm trắng · `expense-text-dark` / núm tối | nhãn "Chi" đang chọn ở S11 | 6.29 · 5.82 | cố định | 4.5 |
| thẻ / nền màn | tách tầng (không phải cặp WCAG) | 1.12 sáng · 1.11 tối | cố định | ≥ 1.10 |
| viền ô nhập / thẻ | viền `outline-field` 1px quanh ô | 3.42 sáng · 3.71 tối | cố định | Vuong 30/12/2026: ô nhập phải nhận ra ngay |

*Vì sao `on-danger-tonal` là `#AD2045`:* màu Vuong chọn `#B4234A` cho 5.46:1 trên `#FCE8EC`, dưới sàn 5.5; `#AD2045` cùng sắc, đậm hơn một chút, cho 5.83:1 `[ASSUMPTION]`. *Ranh giới ô nhập (WCAG 1.4.11):* từ 30/12/2026 mọi ô nhập có viền `{colors.outline-field}` 1px (≥ 3:1 trên thẻ và trên nền màn), thay cho ô lõm không viền 1.12:1 mà Vuong không nhận ra là ô nhập.


### Bảng màu biểu đồ (V1 "Rực rỡ, không cam")

Người dùng chọn ngày 25/11/2026 trong [mockups/chart-palettes.html](mockups/chart-palettes.html) (phương án V1): màu tươi, bão hoà để biểu đồ bắt mắt; **không có cam/amber** (amber chỉ cho Pending sync). Tỷ lệ tính trên nền thẻ biểu đồ `{colors.surface-container-lowest}` (sáng `#FFFFFF` · tối `#1C1D21` từ Calm Layers).

| Thứ tự | Danh mục | Token | Sáng | Tỷ lệ | Tối | Tỷ lệ |
|---|---|---|---|---|---|---|
| 1 | Ăn uống | `{colors.chart-1}` | `#6D28D9` | 7.10 | `#8B5CF6` | 3.98 |
| 2 | Nhà cửa | `{colors.chart-2}` | `#38BDF8` | **2.14** | `#BAE6FD` | 12.69 |
| 3 | Giáo dục | `{colors.chart-3}` | `#2563EB` | 5.17 | `#3B82F6` | 4.58 |
| 4 | Đi lại | `{colors.chart-4}` | `#84CC16` | **1.98** | `#BEF264` | 12.89 |
| 5 | Chăm sóc cá nhân | `{colors.chart-5}` | `#0891B2` | 3.68 | `#22D3EE` | 9.32 |
| 6 | Sức khoẻ | `{colors.chart-6}` | `#312E81` | 11.42 | `#6366F1` | 3.77 |
| 7 | Giải trí | `{colors.chart-7}` | `#C026D3` | 4.71 | `#F0ABFC` | 9.57 |
| 8 | Khác | `{colors.chart-8}` | `#DB2777` | 4.60 | `#EC4899` | 4.77 |
| — | Đường (xu hướng, tham chiếu, tổng tài sản / tổng nợ) | `{colors.chart-line}` | `#1E1B4B` | 15.99 | `#F5F3FF` | 15.35 |

- **Gán màu cho Danh mục** `[ASSUMPTION]`: tám Danh mục mặc định nhận `{colors.chart-1}` … `{colors.chart-8}` theo thứ tự trên. Danh mục thứ chín trở đi và Danh mục do Người dùng tạo lấy màu xoay vòng theo thứ tự bảng màu (`chart-1`, `chart-2`, …, bỏ qua `chart-8`) **và** phủ vân chéo `repeatPattern` của `{components.chart-frame}` (cả trên lát lẫn dấu chú giải), để màu lặp không bao giờ là khác biệt duy nhất; **"Khác" luôn là `{colors.chart-8}`**. Danh mục "Phí" (FR-14) và mỗi dòng Chuyển khoản tính như Chi (FR-50, một dòng riêng mang tên Tài khoản tiền đích, như EXPERIENCE.md HV-3) theo cùng quy tắc thứ chín trở đi. Màu theo Danh mục, không theo thứ hạng số tiền, để cùng Danh mục giữ cùng màu giữa các Kỳ.
- **Thu / Chi** trong biểu đồ cột giữ `{colors.income}` / `{colors.expense}`; **vượt Ngân sách** = `{colors.expense}` kèm chữ "Vượt <số tiền>" bằng `{colors.expense-text}` (`{components.budget-bar}`).
- **Giới hạn đã chấp nhận (sáng):** `{colors.chart-2}` sky `#38BDF8` 2.14:1 và `{colors.chart-4}` lime `#84CC16` 1.98:1 dưới 3:1 trên nền thẻ. Bù lại: phân đoạn kề nhau cách khe 2px màu nền thẻ (`segmentGapColor` của `{components.chart-frame}`), và chú giải **luôn** có dấu + tên Danh mục + số tiền (+ %), cộng dòng tóm tắt bằng chữ và "Xem dạng bảng". Chế độ tối: mọi màu ≥ 3:1 trên nền thẻ.

### Màu icon Danh mục (từ 2026-12-10)

Quyết định của chủ sản phẩm ([sprint-change-proposal-2026-12-10.md](../../sprint-change-proposal-2026-12-10.md), Vuong 10/12/2026; mockup [category-icon-palette](mockups/category-icon-palette.html), [book-contrast-options](mockups/book-contrast-options.html)). Token ở nhóm frontmatter riêng `category-colors` (không nằm trong `colors`). Cách vẽ: `{components.category-icon}`.

- **Ba kiểu, theo Người dùng** (Cài đặt › Hiển thị › "Màu icon danh mục", `users/{uid}.category_icon_style`): **Theo danh mục** (`by_category`, mặc định) · **Theo loại giao dịch** (`by_kind`) · **Đơn sắc** (`mono`).
- **Theo danh mục:** màu đến từ **họ màu của icon** trong catalog (`lib/presentation/categories/category_icons.dart`). Danh mục không lưu màu, Người dùng không chọn màu; Danh mục cũ có màu ngay khi có bản app mới. Danh mục chưa có icon (chữ cái đầu) hoặc khoá icon lạ: slate. Chuyển khoản: slate.
- **Chín họ** cùng độ sáng, độ đậm dịu: không họ nào "hét" hơn họ khác. **Xanh lá chỉ cho Danh mục Thu**: Danh mục Chi mà icon thuộc họ green thì vẽ slate. **Không có họ đỏ**: đỏ để dành cho số tiền Chi.
- **Vòng tròn** là màu họ phủ 12% (sáng) / 16% (tối) trên nền thẻ; glyph là màu họ; lớp phụ duotone cùng màu, độ mờ 0.20. Không bao giờ vòng đặc bão hoà.
- **Theo loại giao dịch:** Chi glyph `{colors.expense-text}` trên `{colors.expense}` 12/16%; Thu glyph `{colors.income-text}` trên `{colors.income}` 12/16%; Chuyển khoản glyph và vòng `{colors.primary}` (theo chủ đề). Dùng tông chữ (`*-text`) cho glyph vì tông biểu tượng sáng (`income` 2.22:1) không đạt 3:1 trên vòng nhạt. Theo cặp màu Thu/Chi Người dùng chọn (Story 13.1).
- **Đơn sắc:** vòng đặc `{colors.surface-container-highest}`, glyph và chữ cái `{colors.on-surface}` (deepBlue 13.00:1 sáng, 9.23:1 tối).
- **Biểu đồ:** giữ bảng màu biểu đồ V1 ở trên (`chart-*`), **không** đổi theo màu icon `[ASSUMPTION — O-11, Vuong chưa quyết]`.

| Họ | Dùng cho (ví dụ) | Sáng | Glyph / vòng · glyph / thẻ (sáng) | Tối | Glyph / vòng · glyph / thẻ (tối) | Thấp nhất ở 5 chủ đề miễn phí (sáng · tối) |
|---|---|---|---|---|---|---|
| amber | Ăn uống, cà phê, đi chợ | `#99600F` | 4.32 · 5.08 | `#E9B46F` | 6.02 · 8.45 | 4.32 · 6.01 |
| sand | Mua sắm, gia đình, quà tặng | `#8A5434` | 5.09 · 6.03 | `#D9AC8E` | 5.57 · 7.71 | 5.09 · 5.56 |
| teal | Nhà cửa, điện nước, hoá đơn | `#11786C` | 4.43 · 5.22 | `#6FCABE` | 5.82 · 8.18 | 4.43 · 5.81 |
| sky | Đi lại, xăng xe, gửi xe | `#1D6E9E` | 4.60 · 5.42 | `#7FBFE4` | 5.67 · 7.89 | 4.60 · 5.65 |
| indigo | Giáo dục, công việc, con cái | `#3D56C4` | 5.17 · 6.16 | `#9CADF2` | 5.32 · 7.28 | 5.17 · 5.32 |
| violet | Giải trí, văn hoá, du lịch | `#6646C2` | 5.33 · 6.36 | `#BBA6EC` | 5.36 · 7.36 | 5.33 · 5.36 |
| pink | Sức khoẻ, làm đẹp, thể thao | `#A33D7A` | 4.90 · 5.84 | `#E6A3C9` | 5.70 · 7.87 | 4.90 · 5.65 |
| green | Chỉ Thu: Lương, thưởng, lãi, thu khác | `#167A45` | 4.44 · 5.25 | `#7FD6A2` | 6.30 · 9.07 | 4.44 · 6.30 |
| slate | Chuyển khoản, Khác, Phí, chưa có icon | `#55606F` | 5.26 · 6.23 | `#B0B8C6` | 5.67 · 7.92 | 5.26 · 5.66 |

Đo ngày 10/12/2026 theo WCAG 2.x, ngưỡng 3:1 (thành phần không phải chữ). "Thẻ" là nền khối `day-group`: sáng `{colors.surface-container-lowest}` (deepBlue `#FCFCFD`), tối `{colors.surface-container}` (deepBlue `#1F2327`, Story 4.20); "vòng" là màu họ phủ 12% / 16% trên thẻ đó. Cả chín họ đạt ở cả hai chế độ và cả 5 chủ đề miễn phí, nên không chỉnh mã hex nào so với mockup. Kiểu "Theo loại giao dịch" (deepBlue): Chi 5.24 sáng · 6.57 tối, Thu 4.79 · 7.50, Chuyển khoản 5.30 · 6.45. Test của Story 4.21 đo lại cho mọi chủ đề, mọi kiểu và cả nền sheet chọn Danh mục; bảng này không nằm trong hai bảng của §Độ tương phản (test hiện có đếm 30 / 29 hàng ở đó). *Calm Layers (11/12/2026): thẻ đổi sang `#FFFFFF` (sáng) và `#1C1D21` (tối, mọi thẻ kể cả `day-group`); cả hai cho glyph tương phản cao hơn, Story 19.1 đo lại bảng này trên thẻ mới.*

**Bề mặt thẻ ở chế độ tối (Story 4.20)** — *thay bởi Calm Layers (11/12/2026):* mọi thẻ, kể cả khối `day-group`, dùng `{colors.surface-container-lowest}` `#1C1D21` trên nền màn `#111214` (1.11:1) ở mọi chủ đề, nên ngoại lệ `surface-container` của Story 4.20 và bảng đo cũ (deepBlue `#1F2327` trên `#13161C`, 1.15) bỏ đi. Các cặp chữ trên thẻ tối nằm ở bảng §Độ tương phản › Chế độ tối.

## Typography

Một họ chữ cho mọi vai trò: **Inter** (từ Calm Layers 11/12/2026, thay Plus Jakarta Sans), weight 400 / 500 / 600 / 700 / 800, **đóng gói trong app** (`assets/fonts/`, SIL OFL 1.1) để hiện đúng khi offline, không tải từ Google Fonts. Lý do: x-height cao, đọc tốt ở cỡ nhỏ, có **chữ số bằng chiều rộng** (`tnum`) và đủ dấu tiếng Việt. Be Vietnam Pro bị loại vì bản Google Fonts không có chữ số bằng chiều rộng.

| Vai trò | Token | Dùng ở |
|---|---|---|
| Display | `{typography.display-lg}` 34/800, `display-lg-mobile` 28/800 | Biểu thức trong ô số tiền (mobile); số lớn trên desktop |
| Headline | `{typography.headline-lg}` 24/700 / `headline-md` 20/700 / `headline-sm` 18/600 | Tiêu đề màn hình (20), số ngày của `day-group-header` (24) / kết quả ô số tiền, phím phép tính / nhãn nút Lưu, tiêu đề hộp thoại |
| Body | `{typography.body-lg}` 15/400 / `body-md` 14/400 / `body-sm` 12.5/500 | Giá trị ô nhập (đậm 500) và ghi chú / nội dung hộp thoại, giá trị hàng Cài đặt / meta, mô tả dưới hàng, nhãn nhỏ trong ô nhập, chú thích phạm vi |
| Label | `{typography.label-lg}` 15/600 / `label-md` 12/600 / `label-sm` 11/600 | Tiêu đề hàng, nhãn nút, mục nav desktop / nhãn bottom-nav, nhãn `segmented-control`, chip, tiêu đề cột bảng / **chỉ** pill, tag trên hàng, chip thứ của `day-group-header` và số đếm trên nút Bộ lọc |
| Group title | `{typography.group-title}` 13/700 | Tiêu đề nhóm của `grouped-list` (ngoài thẻ), tiêu đề phần ở Home, tiêu đề nhóm Tài khoản tiền, `danger-zone` |
| Currency | `{typography.currency-display}` 34/800, letter-spacing −0.02em / `currency-body` 15/700 | **Con số chính duy nhất** của màn (`hero-card`: Còn lại của Kỳ ở Home, tài sản ròng ở S24, số tiền ở S12) / mọi số tiền khác (hàng Giao dịch, `summary-strip`, hàng Tài khoản tiền, chip trên hero) |

Từ Calm Layers có thêm một token: `group-title` (14 token typography). Bản rà soát UX 08/12/2026 gọi `title-md` / `title-sm`; hệ này **không có** hai token đó: `title-md` (số của dải tổng) dùng `{typography.currency-body}`, `title-sm` (tiêu đề phần) dùng `{typography.group-title}` (trước Calm Layers: `label-lg`).

**Một con số chính mỗi màn.** Chỉ một số dùng `currency-display` 34/800 (trên `hero-card` hoặc đầu S12); mọi số khác dùng `currency-body` 15/700. Không có hai số to cạnh nhau.

**Số tiền.**
- Mọi số tiền dùng chữ số bằng chiều rộng (`FontFeature.tabularFigures()` — Inter có `tnum`): token `currency-*` và `display-*` mang sẵn; mọi kiểu chữ khác khi hiện số tiền thêm `numerals: tabular-nums` như hiện nay. Cột số trong sổ, bảng desktop và báo cáo thẳng hàng.
- Định dạng theo **Ngôn ngữ giao diện**, không theo Tiền chính (FR-45): tiếng Việt `20.000 ₫` (khoảng trắng không ngắt trước `₫`), tiếng Anh `₫20,000`. Tiền tệ có phần lẻ hiện đủ số chữ số của tiền tệ đó (`1.500,50 US$`).
- Dấu: Thu `+`, Chi `−` (U+2212, không dùng gạch nối), Chuyển khoản không dấu, hoàn tiền `+` kèm tag "Hoàn". Dấu là hình hiển thị; cách đọc cho trình đọc màn hình nằm ở EXPERIENCE.md › Accessibility Floor › Đọc số tiền.
- Không nhãn nào được viết cứng theo một ngôn ngữ trong thiết kế.

**Dấu tiếng Việt.** Số đo dọc của Inter khác Plus Jakarta Sans, nên mọi chiều cao dòng phải kiểm lại; `lineHeight` của `{typography.label-sm}` (16px), `{typography.label-md}` (18px), `{typography.group-title}` (18px) và `{typography.currency-display}` / `display-lg` (44px) để dấu chồng trên chữ hoa ("Ở", "Ễ", "Ậ") không bị cắt; Story 19.1 kiểm lại mọi token bằng golden. Quy tắc:
- Không có khung chữ nào cắt theo chiều dọc: chiều cao tự giãn theo nội dung; không `overflow: hidden` / `ClipRRect` sát chữ.
- Eyebrow và tiêu đề nhóm không viết hoa toàn bộ ở tiếng Việt (viết hoa đầu câu); tiếng Anh cũng theo kiểu câu cho thống nhất.
- Chuỗi kiểm tra bắt buộc ở 100% và 200%: "Ở Ễ Ậ Ỗ Ữ Ỷ", "CHUYỂN KHOẢN NỘI BỘ", "Điều chỉnh số dư", "Tài khoản riêng của Lan".

**Co giãn chữ.** Bố cục chịu được cỡ chữ hệ thống tới 200% ở luồng ghi Giao dịch và báo cáo (NFR-11) và chữ dài hơn bản tiếng Việt ~40%: thanh và hàng dùng `minHeight`, không `height`; cho phép xuống dòng; không cắt số tiền. Ngoại lệ có chủ đích: nhãn `{components.bottom-nav}` co tối đa 1.3× và chữ trên `{components.keypad-key}` co tối đa 1.5× — nhãn đầy đủ luôn có trong semantics. `{typography.label-sm}` 11px chỉ dùng cho pill, tag trên hàng, chip thứ và huy hiệu số trên nút Bộ lọc; nhãn bottom-nav, chip, tiêu đề cột bảng dùng `{typography.label-md}` 12px. Ở 200%, `segmented-control` cuộn ngang thay vì cắt nhãn; hàng của `danger-zone` đưa nút xuống dưới chữ từ 130%.

## Layout & Spacing

Thang 4px: `{spacing.space-2xs}` 2 · `{spacing.space-xs}` 4 · `{spacing.space-sm}` 8 · `{spacing.space-sm-md}` 12 · `{spacing.space-md}` 16 · `{spacing.space-lg}` 24 · `{spacing.space-xl}` 32. `{spacing.space-2xs}` chỉ cho đệm dọc của pill/tag. Mọi phần tử tương tác có vùng chạm tối thiểu `{spacing.min-touch-target}` (48dp) trên điện thoại; hình hiển thị có thể nhỏ hơn, vùng chạm giãn ra. Desktop với con trỏ: tối thiểu 24×24 px. **Calm Layers:** trong thẻ đệm `{spacing.space-md}` 16; giữa hai nhóm (`grouped-list`) `{spacing.space-lg}` 24 (tiêu đề nhóm cách thẻ của nó `{spacing.space-sm}` 8); `danger-zone` cách nhóm trên `{spacing.space-xl}` 32.

Mốc theo **lớp kích thước cửa sổ của Material 3** (đơn vị dp / CSS px), dùng chung cho app Android và bản web:

| Lớp | Bề rộng cửa sổ | Khung | Lề | Ghi chú |
|---|---|---|---|---|
| Compact | < 600 | `{components.top-app-bar}` + `{components.bottom-nav}`, một cột | `{spacing.margin}` 16 | Mock dựng ở 390. Hành động chính (Lưu, bàn phím số, [+]) trong ~40% dưới màn để dùng một tay. `{components.account-card}` một cột. |
| Medium | 600–839 | Khung mobile; nội dung giới hạn 680 ở giữa | `{spacing.margin-tablet}` 24 | Máy gập, máy tính bảng nhỏ, cửa sổ trình duyệt hẹp. `{components.account-card}` hai cột. |
| Expanded | ≥ 840 | `{components.sidebar-nav}` 288 cố định bên trái | `{spacing.margin-desktop}` 32 | Nội dung tối đa 1200 (`{components.page-layout}`, Story 4.15); màn một cột giữ cột đọc 680 căn đầu; Home hai cột khi nội dung ≥ 960. Book là `{components.book-table}` hết chiều rộng còn lại, cột số tiền dính phải khi cuộn ngang; thẻ tóm tắt theo Tài khoản tiền xếp hàng ngang trên bảng; `{components.account-card}` ba cột; form ghi là `{components.record-form-panel}`. |

Cả dọc và ngang đều được hỗ trợ; lớp tính theo bề rộng hiện tại.

## Elevation & Depth

**Ba tầng, không có tầng thứ tư** (Calm Layers): nền màn → thẻ → ô nhập lõm trong thẻ. Phân tầng bằng tông bề mặt trước, viền mảnh và bóng sau: ở chế độ sáng thẻ trắng tách khỏi nền `#F2F2F5` nhờ cả tông (1.12:1), viền 1px `{colors.outline-variant}` lẫn bóng trung tính rất nhẹ; bóng không pha màu chủ đề. Ở chế độ tối, tầng nghỉ **không có bóng** (thẻ sáng hơn nền 1.11:1); tầng nổi dùng bóng đen đậm hơn. Mọi bóng là token trong nhóm `elevation` có cặp `-dark`.

| Tầng | Dùng cho | Token |
|---|---|---|
| 0 — Nền | `{colors.surface}` | `{elevation.level-0}` |
| 1 — Thẻ | mọi thẻ: `grouped-list`, `day-group`, `summary-card`, `summary-strip`, `template-chip`, `quick-entry-tile`, `chart-frame`, `book-table`, `announcement-banner` (hàng bên trong không có bóng riêng) | `{elevation.level-1}` |
| 1 — Nổi trong thẻ | núm `segmented-control`, `keypad-key` | `{elevation.level-1-row}` |
| Hero | `hero-card` | `{elevation.level-hero}` (tối: không) |
| Thanh | `top-app-bar`, `sidebar-nav` / `bottom-nav`, `bottom-action-bar` | `{elevation.bar-top}` / `{elevation.bar-bottom}` (đường mảnh) |
| 2 — Nổi | `button-primary`, `fab-record`, nút Lưu, `bottom-sheet`, `snackbar`, `note-suggestion`, `batch-action-bar` | `{elevation.level-2}` |
| 3 — Hộp thoại | `confirm-dialog`, `record-form-panel` | `{elevation.level-3}` |

Ô nhập (`text-field`, `amount-input`, `date-time-field`) **không** có bóng: nền `{colors.surface-container-lowest}`, viền 1px `{colors.outline-field}`. Nút tonal và nút nguy hiểm không có bóng; chỉ nút chính có bóng. Thanh trên và thanh dưới trong mờ (85% / 90% + blur). Khi hệ điều hành bật "Giảm độ trong suốt" hoặc tương phản cao, cả hai thành nền `{colors.surface}` đặc và `hero-card` thành nền đặc `gradientMid`. Trạng thái nhấn: thu nhỏ nhẹ (0.95–0.98) và giảm bóng; tắt thu nhỏ khi bật giảm chuyển động.

## Shapes

Thang bo góc Calm Layers (11/12/2026; trước là "roundness 8"): `{rounded.sm}` 4 · `{rounded.DEFAULT}` 10 · `{rounded.md}` 14 · `{rounded.lg}` 18 · `{rounded.xl}` 22 · `{rounded.full}`. Không có góc vuông.

- `{rounded.sm}` — khung checkbox, chip thứ của `day-group-header`.
- `{rounded.DEFAULT}` — núm `segmented-control`, ô con trong thẻ, nút ‹ ›, snackbar, ảnh thu nhỏ, ô xem trước chủ đề.
- `{rounded.md}` — **ô nhập và nút**: `text-field`, `date-time-field`, `amount-input`, `button-primary`, `button-tonal`, `button-danger-tonal`, `button-text`, nút ghi (`quick-record-button` của widget, `sidebar-record-button`, `book-header-actions`), phím số, rãnh `segmented-control`, chip trên hero, mục sidebar, dòng Carry-over, thẻ Ghi chú theo ngày.
- `{rounded.lg}` — **thẻ**: `grouped-list`, `day-group`, `summary-card`, `summary-strip`, `quick-entry-tile`, `template-chip`, `chart-frame`, `book-table`, `announcement-banner`.
- `{rounded.xl}` — `hero-card`, hộp thoại, bottom sheet và picker (góc trên), ngăn form desktop.
- `{rounded.full}` — chip, pill, badge, tag, nút [+], bộ chọn Hộ, chip Vai trò, nút ⇄, chỉ báo bottom-nav, icon tròn Danh mục.

## Components

Giá trị nằm ở frontmatter; phần dưới chỉ ghi ý đồ, biến thể và điều cấm. Mỗi nhóm có link tới mockup minh hoạ bố cục (mock `key-*` vẽ theo chủ đề A cũ); bề mặt, nút, ô nhập, chữ và font theo [calm-layers](mockups/calm-layers.html) từ 11/12/2026.

**Quy tắc Calm Layers cho mọi màn** (Vuong 11/12/2026): (1) ba tầng nền → thẻ → ô nhập, không tầng thứ tư; (2) **mọi nhóm nội dung nằm trong một thẻ** (`grouped-list`), tiêu đề nhóm nhỏ đậm ở ngoài thẻ — không còn chữ nằm thẳng trên nền màn trừ tiêu đề màn, tiêu đề nhóm và chú thích dưới thẻ; (3) nút ra nút, ô ra ô: nút chính đặc có bóng, nút phụ tonal, nút nguy hiểm tonal hồng, ô nhập nền trắng có viền mảnh (30/12/2026), **không còn nút chỉ có viền**; (4) chữ tương phản cao (≥ 5.5:1); (5) một con số chính mỗi màn, `hero-card` là điểm nhấn; (6) một kiểu bộ chọn chế độ (`segmented-control`), tab gạch chân chỉ cho tab cấp trang (`primary-tabs`). Hành động phá huỷ ở nhóm `danger-zone` cuối màn hoặc vị trí riêng, không bao giờ sát nút chính. Đây là thay đổi thị giác: không đổi hành vi, dữ liệu hay nội dung.

**Nền chung**
- **focus-ring** — mọi phần tử tương tác (hàng, hàng bảng, chip, phím số, đoạn chọn, mục nav, nút ‹ ›, ô chọn, ô nhập) hiện vòng này khi nhận tiêu điểm bàn phím: vòng trong 2px `{colors.surface}` + vòng ngoài 2px `{colors.on-surface}`, bo theo thành phần + 4px. Hai tông nên đọc được cả trên nền sáng lẫn trên phần tử nền `{colors.primary}` (`filter-chip-active`, mục sidebar đang chọn, nút chính). Không thay vòng này bằng đổi màu nền.
- **Icon** — Material Symbols **Rounded** (package `material_symbols_icons`), weight 300, grade 0, fill 0; fill 1 chỉ cho trạng thái đang chọn (mục bottom-nav, sidebar, đoạn chọn đang chọn). Cỡ theo từng thành phần (24 mặc định). Không dùng `Icons.*` của Flutter. Ngoại lệ duy nhất: icon Danh mục (xem `category-icon`). Glyph Symbols nằm trên vòng tròn có màu (`quick-entry-tile`, glyph Chuyển khoản của `category-icon`) dùng weight 400 để giữ tương phản ở cỡ nhỏ (Sprint Change Proposal 10/12/2026) `[ASSUMPTION]`.
- **category-icon** — icon Danh mục là Phosphor **duotone** (package `phosphor_flutter`, không có trục weight) trong vòng tròn (40px ở picker và danh sách, 36px trong `transaction-row`); glyph 22px. *Từ Story 4.21 (Sprint Change Proposal 10/12/2026, thay kiểu trung tính cũ `{colors.surface-container-high}` + glyph `{colors.on-surface-variant}` + lớp phụ `{colors.primary}`, O-8):* màu theo cài đặt "Màu icon danh mục" của Người dùng — **Theo danh mục** (mặc định): glyph màu họ của icon (`category-colors`), vòng cùng màu 12% (sáng) / 16% (tối) trên nền thẻ, lớp phụ cùng màu 0.20; **Theo loại giao dịch**: Chi `{colors.expense-text}` / Thu `{colors.income-text}` / Chuyển khoản `{colors.primary}` trên vòng cùng họ màu 12/16%; **Đơn sắc**: vòng đặc `{colors.surface-container-highest}`, glyph `{colors.on-surface}`. Danh mục chưa có icon (hoặc khoá icon lạ): chữ cái đầu `label-lg`, màu slate (đơn sắc: `{colors.on-surface}`). Chuyển khoản: `swap_horiz` (Symbols Rounded, weight 400) màu slate. Glyph so với vòng ≥ 3:1 ở mọi kiểu, chủ đề và chế độ (bảng ở Colors › Màu icon Danh mục). Áp ở mọi nơi có icon Danh mục: Sổ, Giao dịch gần đây, picker Danh mục, S30, chú giải và danh sách của Báo cáo, Ngân sách, kết quả tìm, Thùng rác; biểu đồ giữ `chart-*` `[ASSUMPTION — O-11]`.
- **button-primary** — tối đa một nút chính trong vùng nội dung của mỗi màn; nút "Ghi giao dịch" của `sidebar-record-button` thuộc khung điều hướng nên không tính vào giới hạn này `[Vuong xác nhận 08/12]`. Nền `{colors.primary}` đặc + bóng `{elevation.level-2}`, bo `{rounded.md}`. Biến thể nút Lưu: rộng hết, nhãn `{typography.headline-sm}` kèm số tiền đã hiểu, neo trong thanh dính đáy. Tắt: **vẫn là nút đặc** `{colors.primary}` mờ 40% (không còn nền xám trông như ô trống), không bóng; vẫn nhận tiêu điểm để đọc được lý do.
- **button-text** — hành động phụ và nút trong hộp thoại. Hành động phá huỷ (Xoá) dùng `destructiveForeground` kèm động từ rõ ("Xoá 3 Giao dịch"), không chỉ màu.
- **button-tonal** — *thay `button-secondary` có viền từ Calm Layers (11/12/2026); không còn nút chỉ có viền trong app.* Nút phụ: nền `{colors.primary}` phủ 10% trên thẻ (tối: `{colors.primary-container}`), chữ và icon `{colors.primary}` (tối: `{colors.on-primary-container}`), không viền, không bóng, bo `{rounded.md}`, cao tối thiểu 48. Dùng cho hành động phụ cạnh nút chính hoặc hành động của một nhóm: "+ Thêm Tiền tệ phụ", "Tạo Mẫu", "Gắn Trả góp", "Lưu & ghi tiếp", "Chuyển khoản" trên đầu Book, Bộ lọc trên Book desktop, phím phép tính, nút phụ của widget. Hành động của nhóm nằm **trong** thẻ của nhóm, rộng hết ở cuối thẻ (điện thoại) hoặc cuối hàng (desktop). Màu theo chủ đề đang chọn; không bao giờ tô màu Thu/Chi. Tiêu điểm chỉ là `focus-ring`; hover/nhấn dùng lớp trạng thái Material 3 của màu chữ.
- **button-danger-tonal** — hành động phá huỷ dạng nút: nền `{colors.danger-tonal}`, chữ `{colors.on-danger-tonal}`, không viền, không bóng. Nhãn là động từ rõ ("Rời Hộ", "Xoá Hộ", "Xoá"); vẫn qua `confirm-dialog` như hiện nay. Chỉ đứng trong `danger-zone` hoặc ở đầu `bottom-action-bar` của S12, không bao giờ ngay cạnh nút chính của một nhóm. Hộp thoại xác nhận giữ hai `button-text` (hành động phá huỷ dùng `destructiveForeground`).
- **text-field** — mọi ô chữ (ghi chú, tên, tìm kiếm) và ô chọn mở sheet (Nguồn, Danh mục, Tài khoản tiền…). *Từ 30/12/2026 (Vuong), thay kiểu ô lõm không viền của 11/12/2026:* nền `{colors.surface-container-lowest}`, **viền 1px `{colors.outline-field}`**, bo `{rounded.md}`, như nhau trên nền màn, trong thẻ và trong sheet. Ô chỉ đọc hoặc đang khoá: nền `{colors.surface-container}`, viền mờ `{colors.outline-variant}`, chữ và nhãn vẫn đọc rõ. Ô trống chưa có tiêu điểm: nhãn nằm trong ô, cỡ `body-lg`, màu `{colors.on-surface-muted}`; có tiêu điểm hoặc có giá trị: nhãn nhỏ `body-sm` ở dòng trên **bên trong** ô, giá trị `body-lg` đậm 500 ở dưới. Nhãn không bao giờ mất; gợi ý (hint) chỉ hiện khi ô có tiêu điểm và còn trống. **Tiêu điểm:** nền chuyển trắng `{colors.surface-container-lowest}` + viền 1.5px `{colors.primary}` + quầng mềm 4px `{colors.primary}` 10%, nhãn đổi `{colors.primary}`. Lỗi: viền 1.5px `{colors.error}` + `field-error` bên dưới. Ô chọn mở sheet có icon `chevron_right` ở cuối; ô gõ chữ không có mũi tên. `date-time-field` và `amount-input` cùng kiểu.
- **field-error** — biểu tượng `error` + chữ lỗi `{colors.error}`; không bao giờ chỉ đổi màu viền.
- **toggle-switch** — tắt: rãnh `{colors.surface-container-highest}` viền 2px `{colors.outline}`, núm `{colors.outline}`; bật: rãnh `{colors.primary}`, núm `{colors.on-primary}` có dấu `check`. Vị trí núm + dấu check là tín hiệu không phụ thuộc màu. Tắt (disabled): độ mờ 0.38 cả rãnh lẫn núm.
- **checkbox** — ô chọn ở chế độ chọn nhiều và cột chọn của bảng; đã chọn: nền `{colors.primary}` + dấu check. Viền khi chưa chọn `{colors.outline-field}` (≥ 3:1).
- **confirm-dialog** — tiêu đề nói việc, thân nói số lượng + hậu quả + khôi phục được không, hai nút `button-text` căn phải (Huỷ trước, hành động sau). Trên điện thoại rộng tối đa bề rộng màn − 2 × `{spacing.margin}`.
- **bottom-sheet** — khung chung cho picker, menu hành động, Export, bộ chọn khoảng; tay nắm 32×4, góc trên `{rounded.xl}`, tiêu đề + nút "Đóng" `button-text` trên cùng; mục đang chọn có dấu `check` (không chỉ màu). Ví dụ: bộ chọn khoảng và sheet Xuất trong [key-period-report-mobile](mockups/key-period-report-mobile.html).
- **snackbar** — một dòng trạng thái sau thao tác ("Đã lưu trên máy này · sẽ đồng bộ khi có mạng"); nằm trên bottom-nav / thanh Lưu; không chặn thao tác; không bao giờ là xác nhận duy nhất.
- **empty-state** — biểu tượng 48 + một câu tiêu đề + một câu giải thích + tối đa một hành động. Không minh hoạ trang trí.
- **skeleton** — khối `{colors.surface-container}` theo đúng bố cục thật; nhịp mờ dừng sau 5 giây; tĩnh khi giảm chuyển động.
- **grouped-list** (Calm Layers) — khung chung của mọi nhóm nội dung: tiêu đề nhóm `{typography.group-title}` `{colors.group-title}` **ngoài** thẻ, phía trên (tuỳ chọn có tổng hoặc link ở cuối, ví dụ "Xem Sổ ›" màu `{colors.primary}`); dưới là một thẻ trắng `{rounded.lg}` viền `{colors.outline-variant}` bóng `{elevation.level-1}`, các hàng bên trong cách nhau bằng đường mảnh `{colors.outline-variant}` thụt tới chỗ bắt đầu chữ. Áp cho Cài đặt và mọi màn con, hub "Hộ và Cài đặt", Cài đặt Hộ, Thành viên & Lời mời, S12 ("Thông tin", "Lịch sử sửa"), Danh mục, Ngân sách, danh sách của Báo cáo, nhóm Tài khoản tiền. Ghi chú dưới thẻ dùng `body-sm` `{colors.on-surface-muted}`. Một hành động của nhóm (ví dụ "+ Thêm Tiền tệ phụ") là `button-tonal` trong thẻ. Expanded: nhóm ngắn có thể đứng hai cột trong khung 1200 `[ASSUMPTION]`.
- **danger-zone** (Calm Layers) — nhóm cuối màn có tiêu đề "Vùng nguy hiểm" (en "Danger zone"), cách nhóm trên `{spacing.space-xl}`; mỗi hàng: tên hành động + một dòng hậu quả `{colors.on-surface-muted}` + `button-danger-tonal` ở cuối hàng (từ 130% cỡ chữ: nút xuống dưới chữ). Áp ở Thành viên & Lời mời (S21: Rời Hộ, Xoá Hộ), chi tiết Tài khoản tiền và các màn có Xoá/Ẩn vĩnh viễn. Không bao giờ đặt nút phá huỷ ngay cạnh nút chính.
- **segmented-control** (Calm Layers) — **một kiểu duy nhất** cho mọi bộ chọn chế độ: S11 Chi · Thu · Chuyển khoản (`type-selector`), Sổ Ngày · Lịch · Tuần · Tháng · Tổng kết · Notes (`view-switcher`), Tài khoản tiền · Quỹ và S16 Danh mục · Tài khoản tiền · Quỹ · Người tạo (`segmented-tabs`), Ngày / Tháng / Năm, Chi / Thu ở Danh mục (S30; chip cam cũ là lỗi lệch chủ đề). Rãnh xám `{colors.surface-container-high}` bo `{rounded.md}` đệm 4; núm trắng `{colors.surface-container-lowest}` bo `{rounded.DEFAULT}` có bóng `{elevation.level-1-row}`; đoạn đang chọn chữ 700 `{colors.on-surface}`, đoạn khác 600 `{colors.on-surface-variant}`; ở S11 nhãn đang chọn theo loại (Chi `expense-text`, Thu `income-text`). Tối: rãnh `{colors.surface-container-low}`, núm `{colors.surface-container-highest}`. Các đoạn chia đều chiều rộng; không vừa thì cuộn ngang (Sổ compact, 200%). Núm trượt 200 ms, tắt khi giảm chuyển động. Đọc "đã chọn". Tab gạch chân (`primary-tabs`) chỉ còn cho tab cấp trang Báo cáo · Xu hướng · Ngân sách.
- **hero-card** (Calm Layers) — dấu ấn của OurMoney, **một cái mỗi màn**, cho con số chính: Period card ở Home, hàng tài sản ròng đầu S24 (Tài khoản tiền), đầu S12 (Chi tiết Giao dịch); màn khác không có `[ASSUMPTION]`. Nền gradient tròn từ góc trên cuối, lấy từ `{colors.on-primary-fixed-variant}` của chủ đề (bảng màu sáng ở cả hai chế độ): sáng hơn 12% ở góc, gốc ở 45%, tối hơn 35% ở cuối; viền mảnh 1px `{colors.hero-accent}` 45%; bo `{rounded.xl}`; bóng `{elevation.level-hero}` (tối: không). Mọi chữ trắng (eyebrow trắng 80%); số `{typography.currency-display}` 34/800 luôn có dấu và nhãn. Home: eyebrow "Kỳ này · 05/12 – 04/01 · Ngày 7/31", nhãn "Còn lại", số, thanh tiến độ Kỳ champagne (trang trí, ẩn với trình đọc màn hình vì chữ "Ngày 7/31" đã nói), hai chip Thu / Chi trắng 10%, `scope-note` trắng 80%. S24: "Tài sản ròng", số, dòng tăng/giảm so với Kỳ trước; chạm mở biểu đồ như hàng tóm tắt cũ (`net-worth-chart`). S12: ô icon Danh mục glyph trắng trên ô trắng 12%, "Chi · Ăn uống", số tiền, ngày giờ. Giảm độ trong suốt / tương phản cao: nền đặc. Ô xem trước chủ đề ở S34 là một hero tí hon.
- **bottom-action-bar** (Calm Layers, S12) — thanh dính đáy, trên bottom-nav: đầu thanh "Xoá" (`button-danger-tonal`, rộng theo nhãn), phần còn lại "Sửa Giao dịch" (`button-primary`, icon `edit`). "Sao chép" vẫn là icon trên thanh trên. Chỉ hiện hành động Vai trò được làm; không có hành động nào thì không có thanh. 200% cỡ chữ: hai nút rộng hết, Sửa trên, Xoá dưới. Expanded: hai nút ở cuối cột nội dung, Xoá bên trái, Sửa bên phải.

**Khung điều hướng** — [key-home-mobile](mockups/key-home-mobile.html) (compact), [key-book-desktop](mockups/key-book-desktop.html) (expanded)
- **top-app-bar** — màn cấp 1: `{components.household-switcher}` + `{components.role-chip}`, rồi (căn cuối) các hành động của màn là nút icon 48 (`actionColor`; Báo cáo ⋮; Tài khoản + và ⋮; 🔍 và Bộ lọc của Sổ nằm trong `book-toolbar`, không ở đây), cuối cùng là nút ⚙ "Hộ và Cài đặt" (`hubButtonIcon`; Story 4.19). Màn con có hành động quản lý (S12 Sửa · Sao chép · Xoá, S24 + và ⋮, S26 Sửa và ⋮, S29 +, S21 Tạo Lời mời) đặt chúng ở cuối thanh, không thành nút lớn trong nội dung (Story 4.16–4.18). Màn con (Tài khoản tiền, chi tiết thẻ, sửa Ngân sách, S11): nút quay lại (hoặc ✕ ở S11) + tiêu đề `{typography.headline-sm}`, không có switcher. Không có chuông thông báo. Ở cỡ chữ lớn, chip Vai trò xuống dòng dưới switcher thay vì bị cắt.
- **household-switcher** — capsule một cái duy nhất mỗi màn; tên Hộ là dữ liệu người dùng.
- **role-chip** — chỉ đọc, không tương tác: "Chủ hộ" / "Người ghi" / "Người xem".
- **bottom-nav** — 5 khe **Trang chủ · Sổ · [+] · Báo cáo · Tài khoản** (*Home · Book · [+] · Reports · Accounts*; từ Story 4.19, Vuong chốt 08/12/2026 theo Money Manager; mock cũ còn khe Household); với Người xem 4 khe (không có [+]), các khe giãn đều. Mục đang chọn: chỉ báo hình viên thuốc `{colors.primary}` phía sau biểu tượng tô đặc `{colors.on-primary}` + nhãn đậm — không chỉ đổi màu.
- **fab-record** — nút [+] tròn ở **giữa** bottom-nav, nhô lên 20px. Không đặt góc phải dưới.
- **sidebar-nav** (expanded) — tên app, household-switcher + chip Vai trò ở đầu, ngay dưới là `sidebar-record-button`, rồi các mục điều hướng (từ Story 4.19: Trang chủ · Sổ · Báo cáo · Tài khoản · Hộ và Cài đặt, khớp thanh dưới và nút ⚙); mục đang chọn nền `{colors.primary-container}` + biểu tượng tô đặc; chân sidebar: "N thay đổi chờ đồng bộ" (kiểu pending-pill, ẩn khi 0) và người dùng (chữ cái đầu trong vòng tròn `{colors.surface-container-high}` + tên + Vai trò).
- **sidebar-record-button** (expanded; Sprint Change Proposal 08/12/2026) — nút "+ Ghi giao dịch" cố định trong `sidebar-nav`, dưới household-switcher và trên mục Home, hiện ở mọi màn (vai trò như [+] của bottom-nav, kiểu nút Soạn thư của Gmail). Nền `{colors.primary}`, chữ và icon `add` `{colors.on-primary}` theo chủ đề màu đang chọn, sáng lẫn tối; cao 56, bo `{rounded.lg}`, rộng theo nhãn (không kéo hết bề rộng sidebar), không bóng. Mở `record-form-panel` ở tab Chi. Ẩn với Người xem và Người ghi tạm khoá (như [+]); khi ẩn không để lại khoảng trống. Tiêu điểm chỉ là `focus-ring`. Mockup [key-book-desktop](mockups/key-book-desktop.html) đã vẽ nút này và hai nút đầu trang Book theo `book-header-actions` (cập nhật 08/12/2026).
- **offline-banner** — dải đầu nội dung, dưới top-app-bar: `cloud_off` + "Offline · sẽ đồng bộ khi có mạng", nền trung tính (không amber). Biến thể `warning` (nền `{colors.error-container}`) chỉ cho cảnh báo Giao dịch chưa đồng bộ lâu trên Safari iPhone.

**Sổ và hàng** — [key-book-mobile](mockups/key-book-mobile.html), [key-book-desktop](mockups/key-book-desktop.html)
- **transaction-row** (gọn từ Story 4.13, theo mật độ Daily của Money Manager) — nằm trong một khối `day-group`, không có nền, bo hay bóng riêng; các hàng cách nhau bằng đường mảnh của khối. Trái: icon Danh mục trong vòng tròn 36px (`category-icon`, màu theo cài đặt của Người dùng từ Story 4.21). Giữa, **hai tầng**: tầng 1 Danh mục hai cấp ("Ăn uống › Đi chợ") hoặc với Chuyển khoản "Techcombank → MoMo", rồi " · " + ghi chú `noteTypography` cắt một dòng ở 100% (từ 130% ghi chú xuống dòng riêng, tối đa 2 dòng; 200% hiện hết), kèm tag/pill (xuống tầng 2 khi không vừa); tầng 2 meta "Tài khoản tiền • Người tạo • giờ" `{colors.on-surface-variant}` (ngoài hôm nay, giờ thay bằng ngày). Phải: số tiền `{typography.currency-body}`, không bao giờ bị cắt. Cao tối thiểu 56, padding `{spacing.space-sm-md}` `{spacing.space-md}`. Biến thể:
  - *Chuyển khoản* — icon `swap_horiz` trên `{colors.surface-container-highest}`, `{components.transfer-tag}` "Chuyển khoản nội bộ", số tiền trung tính không dấu; meta bỏ Tài khoản tiền (đã có ở dòng 1): "Người tạo • giờ". Có phí thì thêm dòng phụ "Phí −3.300 ₫" `feeTypography` / `feeColor` ngay dưới số tiền; không có dòng Chi "Phí" riêng (đóng UX-Q25).
  - *Tính như Chi* — như Chuyển khoản + `{components.row-tag}` "Tính như Chi".
  - *Hoàn tiền (Chi âm)* — số tiền "+25.000 ₫" `amountRefund` + `{components.row-tag}` "Hoàn"; Danh mục vẫn là Danh mục Chi gốc.
  - *Thu âm* — số tiền "−X ₫" `{colors.expense-text}` + row-tag "Giảm thu" `[ASSUMPTION]`.
  - *Điều chỉnh* — row-tag "Điều chỉnh"; màu số tiền theo hướng chênh lệch.
  - *Sắp tới* (Giao dịch định kỳ có ngày tương lai) — row-tag "Sắp tới"; giữ màu số tiền.
  - *Có ảnh* — biểu tượng `photo` 16px cạnh meta.
  - *Tài khoản riêng* — với người khác, phía Tài khoản riêng ghi "Tài khoản riêng của Lan" (`othersLabel`, không bao giờ tên Quỹ), ví dụ "Techcombank → Tài khoản riêng của Lan".
  - *Bị máy chủ từ chối* — gờ trái 4px `{colors.error}` ở mép trái của hàng bên trong khối + `{components.field-error}` dưới meta nêu lý do.
  - *Bản sửa không được giữ* — dòng thông báo `body-sm` dưới meta, biểu tượng `history`, chữ `{colors.on-surface-variant}`.
  - *Đang chọn* — `selectedBackground` + `{components.checkbox}` đã tích ở đầu hàng. Hàng không chọn được (Chuyển khoản có Tài khoản riêng của người khác) giữ ô chọn tắt (độ mờ 0.38) + dòng lý do `body-sm` dưới meta.
- **day-group-header** (sửa theo Sprint Change Proposal 08/12/2026, tiêu đề ngày; Story 4.12; theo cách xem Ngày của Money Manager) — một hàng, cao tối thiểu 48:
  - *Bên trái* — số ngày lớn `dayNumberTypography` ("28"); chip thứ viết tắt `weekdayChip*` ("T7"; vi: CN, T2…T7; en: Sun, Mon…Sat), bo `{rounded.sm}`: Chủ nhật nền `{colors.error-container}` chữ `{colors.on-error-container}` (đỏ nhạt ở mọi chủ đề, như Money Manager), Thứ Bảy nền `{colors.primary-fixed}` chữ `{colors.on-primary-fixed-variant}` (theo chủ đề màu đang chọn), Thứ Hai–Thứ Sáu trung tính `{colors.surface-container-highest}` / `{colors.on-surface-variant}`; tháng.năm nhỏ `monthYearTypography` ("11.2026"). Hôm nay: số ngày `{colors.primary}` và chữ "Hôm nay" sau tháng.năm (có chữ, không chỉ màu). Không còn chấm `{colors.primary}` và dòng "Thứ Tư, 25/11/2026".
  - *Bên phải* — tổng ngày căn phải, thứ tự cố định Thu rồi Chi, mỗi số có dấu (`+5.000.000 ₫`, `−392.000 ₫`), **cả khi bằng 0** (`+0 ₫`) để vị trí không đổi; màu theo cặp Thu/Chi Người dùng chọn (`income-text`, `expense-text`, Story 13.1). Lề phải của tiêu đề bằng padding của `transaction-row` nên cột tổng ngày thẳng với cột số tiền của các hàng bên dưới.
  - *Chạm để ghi* — với Thành viên được ghi, cả tiêu đề là vùng chạm mở S11 tab Chi với ngày đó; icon `add_circle` 20 `{colors.primary}` đứng cuối cụm bên trái (ngay sau tháng.năm / "Hôm nay"), không đứng sau cột tổng, để cột tổng vẫn thẳng với số tiền của hàng `[Vuong xác nhận 08/12: vị trí icon]`. Hover và lúc nhấn: nền `{colors.surface-container-low}` bo `{rounded.md}`; tiêu điểm: `{components.focus-ring}` quanh cả tiêu đề. Người xem, Người ghi tạm khoá: không có icon, không có nền hover, không chạm được.
  - *Biến thể chi tiết Tài khoản tiền* (S26, S27) — cùng cụm trái và cách chạm; bên phải là Tiền vào / Tiền ra của Tài khoản tiền đó; dòng "Số dư cuối ngày: X" `closingBalanceTypography` dưới tiêu đề (âm: `{colors.expense-text}`).
  - *Hẹp, cỡ chữ lớn* — cụm tổng xuống dòng dưới cụm trái và vẫn căn phải; số ngày, chip và tháng.năm không bị cắt; chip giãn theo chữ.
  - Là tiêu đề (heading); với Thành viên được ghi cũng là nút (EXPERIENCE §Component Patterns, §Accessibility Floor).
  - Từ Story 4.13 tiêu đề này là đầu của khối `day-group` (phần "để sau" của Story 4.12 nay được làm).
- **day-group** (Story 4.13; Sprint Change Proposal 08/12/2026, bố cục gọn) — mỗi ngày một thẻ nền `{colors.surface-container-lowest}` ở cả hai chế độ (Calm Layers; ngoại lệ tối của Story 4.20 bỏ đi) bo `{rounded.lg}`, viền `{colors.outline-variant}`, bóng `{elevation.level-1}` (tối: không bóng): `day-group-header` ở đầu, rồi Ghi chú theo ngày (`day-note-card`, Story 11.3), rồi các `transaction-row` cách nhau bằng đường mảnh 1px `{colors.outline-variant}` thụt vào 64 (bắt đầu dưới chữ, không dưới icon). Khối cách nhau `{spacing.space-sm}`. Dòng Carry-over nằm ngoài, trên khối đầu. Dùng ở Sổ › Ngày (cả danh sách ngày dưới Lịch, kết quả tìm/lọc), S26, S27; Home › Giao dịch gần đây là **một** khối không tiêu đề ngày. Bảng S14 không dùng khối (ngày là một cột).
- **carry-over-row** — dòng đầu Kỳ "Chuyển từ Kỳ trước", nền `{colors.surface-container-low}` (khác thẻ trắng của Giao dịch), biểu tượng `east`, số có dấu theo chiều. Không có bóng, không chạm được.
- **day-note-card** — Ghi chú theo ngày ngay dưới tiêu đề nhóm ngày: biểu tượng ghi chú + nội dung; màu Người dùng chọn chỉ là gờ trái 4px trang trí, không mang nghĩa. `[ASSUMPTION]` tạm thời: chọn từ sáu màu `accentPalette` (đạt ≥ 3:1 trên nền thẻ `{colors.surface-container-low}`: sáng 3.34–10.36, tối 3.59–9.13; không amber); chưa chọn → `accentDefault`.
- **pending-pill** — "Pending sync" / "Chờ đồng bộ" + biểu tượng `sync` (tĩnh, không quay). Cùng kiểu cho dòng đếm "N Giao dịch chờ đồng bộ" trên Home (dòng đầu nội dung, ngay dưới `offline-banner`, không tương tác) và chân sidebar.
- **private-fund-badge** — pill trung tính có khoá, không amber, không màu thương hiệu (riêng tư không phải cảnh báo). Người khác thấy: "Tài khoản riêng của Lan" / *Lan's private fund* (`othersLabel`) — tên Thành viên chủ Quỹ, **không bao giờ** tên Quỹ hay Số dư. Biến thể chủ Quỹ: tên Quỹ ở dòng tên của thẻ/hàng + badge khoá "Tài khoản riêng" / *Private fund* (`ownerLabel`) thay dòng loại, nghĩa "chỉ bạn thấy" ([key-home-mobile](mockups/key-home-mobile.html), khối Số dư).
- **row-tag** — pill trung tính không icon cho nhãn phụ của hàng và của thẻ Tài khoản tiền: "Hoàn", "Điều chỉnh", "Tính như Chi", "Sắp tới", "Không tính vào tổng". **transfer-tag** là row-tag với chữ "Chuyển khoản nội bộ" / *Internal transfer* (đúng từ vựng; không viết tắt "Chuyển khoản" / "Transfer").
- **calendar-cell** — ô ngày của cách xem Lịch: số ngày ở trên; Thu ở dòng 1, Chi ở dòng 2 (vị trí cố định, có dấu); hôm nay có vòng 2px `{colors.primary}`; ngày có Ghi chú theo ngày có biểu tượng ghi chú 12px. Ở cỡ chữ > 130%, ô chỉ hiện Chi (có dấu) + biểu tượng ghi chú; từ 175% chuyển sang danh sách tuần (EXPERIENCE.md).
- **period-row** — một dòng của cách xem Tuần / Tháng: nhãn khoảng + ba cột Thu / Chi / Còn lại có nhãn cột; ở cỡ chữ lớn ba cột xếp dọc.
- **book-table** (expanded) — thẻ trắng `{rounded.lg}` viền `{colors.outline-variant}`:
  - *Bố cục* — chú thích bảng ("Giao dịch · Tài khoản tiền: Techcombank · 05/11 – 04/12/2026 · mới nhất trước"); hàng tiêu đề nền `headerBackground`, tiêu đề cột là tiêu đề bảng thật; cột chọn (`{components.checkbox}`) · Ngày · Loại · Danh mục · Tài khoản tiền · Ghi chú · Người tạo · Số tiền; hàng cách nhau bằng đường mảnh `rowDivider`.
  - *Chuyển khoản* — Loại "Chuyển khoản nội bộ", Danh mục "—", cột Tài khoản tiền ghi "Techcombank → MoMo"; phí là dòng phụ `feeTypography` / `feeColor` trong ô Số tiền.
  - *Trạng thái* — `{components.pending-pill}` nằm dưới chữ Loại. Hàng vừa lưu có nhãn "Vừa thêm" (`justAddedTypography` / `justAddedColor`) dưới ngày và giữ `rowFocus`, không tô nền. Tiêu điểm theo **cả hàng** (`rowFocus`), không theo ô. Hàng đang chọn: `rowSelectedBackground` + ô đã tích.
  - *Dải tổng* (từ Story 4.14 nằm **trên** hàng tiêu đề cột, `resultsStripPosition: top`; không còn dải ở chân bảng) — `summary-strip` Thu · Chi · Còn lại của khoảng đang xem; khi tìm/lọc là "Tổng của kết quả": "N Giao dịch khớp" + Thu · Chi · Còn lại + "Chọn tất cả kết quả" + `scope-note`. Lọc đúng một Tài khoản tiền: thẻ tóm tắt theo Tài khoản tiền thay chỗ dải này. Hàng tiêu đề cột dính khi cuộn (`headerSticky`).
- **book-toolbar** (Story 4.14) — đầu Sổ **ghim** khi cuộn. Compact/medium: hàng 1 `view-switcher`; hàng 2 `period-selector` (không chú thích) + nút icon `search` + nút icon `filter_list` có huy hiệu số điều kiện (`filterBadge*`, nền `{colors.primary}` chữ `{colors.on-primary}`); khi đang tìm: một hàng ô tìm (`text-field`) ngay dưới hàng 2; khi đang lọc: một hàng `filter-chip-active` (chỉ chip đang lọc, mỗi chip có ✕); hàng 3 `summary-strip` (ẩn ở Notes). Cao khoảng 170 ở 360×800, 100%; khi cao hơn 40% chiều cao cửa sổ (chữ lớn, màn ngang) thì cuộn theo nội dung thay vì ghim `[ASSUMPTION]`. Expanded (S14): một hàng ‹ khoảng › · ô tìm 320 luôn hiện · "Bộ lọc (n)" (`button-tonal` từ Calm Layers, icon `filter_list`, mở popover các trường lọc) · `book-header-actions` căn phải; chip đang lọc ở hàng dưới khi có. Đường mảnh `divider` dưới đầu ghim khi danh sách cuộn dưới nó.
  - Không có ô "khớp", nút "Mark all matched" hay nhãn "matches statement".
- **batch-action-bar** — điện thoại: thay chỗ bottom-nav (không có [+] khi đang chọn), **hai hàng** (`compactRows`): hàng 1 ✕ + "Đã chọn N", hàng 2 Đổi ngày · Ghi chú · Tài khoản tiền · Danh mục · Tag · Xoá chia đều, mỗi hành động biểu tượng + nhãn. Expanded: một hàng, dính trên đầu bảng.

**Form ghi (S11)** — [key-quick-add-mobile](mockups/key-quick-add-mobile.html) (từ Mẫu, có trạng thái lỗi), [key-record-form-transfer-mobile](mockups/key-record-form-transfer-mobile.html) (Chuyển khoản có phí, Chi trên thẻ, picker Danh mục, picker Đích)
- Bố cục compact: thanh trên cấp 2 (✕ + tiêu đề "Giao dịch mới" hoặc "Mẫu: <tên Mẫu>"), `offline-banner` khi mất mạng (trung tính, không bao giờ là pill amber), rồi các trường **xếp dọc, mỗi trường rộng hết** (Danh mục và Tài khoản tiền không nằm cạnh nhau), thanh Lưu dính đáy ngay trên bàn phím số khi bàn phím mở.
- **type-selector** — Chi / Thu / Chuyển khoản nội bộ; từ Calm Layers là một `segmented-control` (núm trắng nổi trên rãnh xám), nhãn đang chọn theo loại: Chi `{colors.expense-text}`, Thu `{colors.income-text}`, Chuyển khoản `{colors.on-surface}`; không còn đoạn nền `{colors.primary}`.
- **amount-input** — khối có viền: ký hiệu tiền, biểu thức đang gõ (`350000+42000`) `{typography.display-lg-mobile}`, dòng kết quả "= 392.000 ₫" theo màu loại Giao dịch (Chi `resultExpense`, Thu `resultIncome`, Chuyển khoản `resultTransfer`); số không phải Thu/Chi (hạn mức Ngân sách, số dư thực tế khi Điều chỉnh) dùng `resultNeutral`. Đơn vị là đồng. Biểu thức dài xuống dòng; dòng kết quả không bao giờ bị cắt. Lỗi: viền `{colors.error}` + `field-error` thay dòng kết quả.
- **keypad-key** / **keypad-key-operator** — lưới 4 cột `7 8 9 ÷ / 4 5 6 × / 1 2 3 − / 000 0 ⌫ +`; phím cao tối thiểu 48px, giãn theo chữ; cột phép tính chữ `{colors.primary}`. Không có chip +10k/+50k.
- **picker-sheet** — bottom sheet (compact, medium) hoặc menu thả (expanded) cho Danh mục và Tài khoản tiền:
  - *Danh mục* — lưới 4 cột ô cha (icon 40 + tên); ô đang chọn có huy hiệu `check` + tên đậm; chạm cha có con → danh sách con kèm hàng "Chỉ <cha>"; khi Danh mục con tắt chỉ có cấp cha. Ở cỡ chữ lớn, lưới thành danh sách.
  - *Tài khoản tiền* — danh sách theo nhóm (`groupHeaderTypography`), mỗi hàng tên + Số dư (`rowSecondary`; Số dư âm có `−` và `{colors.expense-text}`), mục đang chọn có `check`. Quỹ nằm cùng danh sách trong nhóm của nó. Ở Đích, Tài khoản tiền đang là Nguồn vẫn hiện nhưng tắt.
  - *Đích Tài khoản riêng của người khác* (chỉ ở Đích của Chuyển khoản) — nhóm cuối "Tài khoản riêng của Thành viên khác", mỗi Thành viên một hàng: khoá + "Tài khoản riêng của Lan", dòng phụ "Ẩn tên Quỹ và Số dư". Không có Số dư.
  - Có ô tìm (`text-field`) khi danh sách dài hơn một màn `[ASSUMPTION]`; với Danh mục: khi loại đó có hơn 12 Danh mục (`searchThreshold`), tìm theo tên cả hai cấp, không phân biệt dấu (Story 4.17).
  - *Cao* (Story 4.17) — sheet Danh mục mở ở ≥ 60% chiều cao cửa sổ (`categoryInitialHeight`), kéo lên được toàn màn; không còn sheet thấp che nửa form.
- **category-icon-picker** — trong form tạo/sửa Danh mục (S30): hàng "Icon" hiện icon hiện tại; chạm mở sheet lưới 6 cột (điện thoại) / 8 cột (rộng) các icon tuyển sẵn, chia nhóm (Ăn uống, Đi lại, Nhà cửa, Mua sắm, Sức khoẻ, Giáo dục, Giải trí, Gia đình, Thu nhập, Khác); ô 48×48, ô đang chọn viền 2px `{colors.primary}` + huy hiệu `check`; có ô "Không icon" (chữ cái đầu). Có ô tìm theo tên icon (vi, en). Mỗi ô có nhãn cho trình đọc màn hình (tên icon theo ngôn ngữ app).
- **proposal-card** — thẻ `surface-container-low`, bo 12, padding 16: dòng đầu là nhãn hành động (`Thêm` / `Sửa` / `Xoá`, chip nhỏ; Xoá dùng `{colors.expense-text}`) + "từ <tên ứng dụng AI> · <giờ>"; thân như `transaction-row` (Sửa: mỗi trường đổi một dòng "trước → sau", trước gạch ngang `{colors.on-surface-variant}`); chân: `button-text` "Bỏ" và `button-primary` "Xác nhận". Trường AI tự suy ra (không có trong yêu cầu) có chấm `{colors.primary}` (như FR-37). Cảnh báo "đã đổi sau đề xuất": dải `{colors.error-container}` trên thân.
- **proposal-banner** — dải trên Home dưới Period card: icon `smart_toy`, "N đề xuất từ AI đang chờ", chevron; ẩn khi N = 0.
- **announcement-banner** (Story 12.9, FR-61) — thông báo chung từ OurMoney ở Home, dưới Period card và `proposal-banner` (nếu có), trên "Ghi nhanh". Thẻ trắng `{colors.surface-container-lowest}` viền 1px `{colors.outline-variant}`, bo `{rounded.lg}`, bóng `{elevation.level-1}` (Calm Layers): icon `campaign` `{colors.primary}` bên trái; tiêu đề `label-lg` `{colors.on-surface}`; nội dung `body-md` `{colors.on-surface-variant}`; nút CTA tuỳ chọn là `button-text` căn trái dưới nội dung; nút ✕ (`close`, vùng chạm 48) ở góc trên cuối. Chữ từ Remote Config hiện như chữ thường, xuống dòng ở cỡ chữ lớn, không cắt. Màu theo chủ đề màu đang chọn, sáng lẫn tối. Không amber, không `error-container`, không màu Thu/Chi, không ảnh hay nền tô đậm: banner là tin phụ, không phải cảnh báo. Một banner tại một thời điểm, chỉ ở Home.
- **token-reveal** — sheet: ô mã font monospace, nền `surface-container-high`, nút Sao chép; dòng cảnh báo "Mã chỉ hiện một lần" `{colors.error}`; hai khối hướng dẫn thu gọn được.
- **date-time-field** — "Hôm nay, 14:32"; nút ‹ › lùi/tiến một ngày; chạm giá trị mở bộ chọn ngày/giờ của hệ thống.
- **text-field** cho Ghi chú, nhiều dòng (tối đa 3 dòng hiện), kèm **note-suggestion**: danh sách gợi ý nổi ngay dưới ô, tối đa 5 hàng, phần khớp in đậm.
- **input-chip** — chip "Tag" và "Ảnh" thu gọn cạnh nhau dưới Ghi chú; có viền `{colors.outline}`; khi có giá trị: "Tag · 2", "Ảnh · 3".
- **photo-thumb** — hàng ảnh 64px dưới chip Ảnh; nút xoá tròn trên góc (vùng chạm 48); ảnh chờ tải lên có nhãn "Chờ tải" trên nền `pendingBackground`.
- **collapsible-field** — trường điều kiện thu gọn: Trả góp, Tỷ giá, Phí (kèm Danh mục phí), Số tiền đích. Tiêu đề hàng + dòng tóm tắt giá trị hiện tại ("Không trả góp", "Phí 3.300 ₫ · Phí") + `expand_more`. Phí mở ra: ô "Số tiền phí" là `text-field` số tiền thường (không có bàn phím số riêng hay dòng kết quả), ô "Danh mục phí" (mặc định "Phí"), dòng chú thích `body-sm` "Ghi là khoản Chi của <Nguồn>".
- **swap-button** — nút ⇄ tròn giữa Nguồn và Đích; tắt (khi Đích là Tài khoản riêng của người khác) dùng `disabledForeground` và có dòng lý do ngay dưới.
- **record-form-panel** (expanded) — form ghi mở thành ngăn phải rộng 440 trên bảng Book, hoặc hộp thoại 560 khi mở từ Home và các màn khác (kể cả từ `sidebar-record-button` khi không ở Book); bố cục trường giống điện thoại, không có lưới phím số.
- **book-header-actions** (expanded, S14; Sprint Change Proposal 08/12/2026) — đầu trang Book, căn phải, theo thứ tự đọc: Xuất (menu ⋮ hiện có) · "Chuyển khoản" (`button-tonal`, icon `swap_horiz`) · "+ Giao dịch mới" (nền `{colors.primary}`, chữ `{colors.on-primary}`, icon `add`, không bóng). "Chuyển khoản" mở `record-form-panel` tab Chuyển khoản, "Giao dịch mới" mở tab Chi. Ẩn hai nút ghi với Người xem và Người ghi tạm khoá; Xuất vẫn còn. Compact/medium không có hai nút này (đã có [+]).

**Home, tài khoản, báo cáo** — [key-home-mobile](mockups/key-home-mobile.html), [key-money-accounts-mobile](mockups/key-money-accounts-mobile.html), [key-credit-card-mobile](mockups/key-credit-card-mobile.html), [key-period-report-mobile](mockups/key-period-report-mobile.html), [key-budget-mobile](mockups/key-budget-mobile.html)
- **summary-card** — *Từ Calm Layers, Period card ở Home là một `hero-card` (cùng nội dung: eyebrow là tiêu đề phần, "Còn lại", số, hai ô Thu/Chi, `scope-note`; thêm thanh tiến độ Kỳ trang trí; số trắng có dấu thay `{colors.primary}`).* Home (gọn từ Story 4.13): eyebrow "Kỳ này · 05/11 – 04/12/2026 · Ngày 24/30" là tiêu đề của phần (không còn tiêu đề "Kỳ này" riêng phía trên); nhãn "Còn lại", con số `{typography.currency-display}` `{colors.primary}` (âm: `figureNegativeColor` + `−`); hai ô Thu/Chi **không** icon tròn (nhãn + số có dấu); một dòng phạm vi `{components.scope-note}`. Cao khoảng 170 ở 360 dp, 100%. Sổ, Báo cáo và "Tổng của kết quả" không dùng thẻ này nữa mà dùng `summary-strip`. Các biến thể còn lại:
  - *Thẻ theo Tài khoản tiền (S14)* — eyebrow "<Tài khoản tiền> · Kỳ này" + dòng công thức `captionTypography` ("Số dư cuối = Số dư đầu + Thu − Chi + Chuyển khoản vào − Chuyển khoản ra. Phí chuyển khoản tính là Chi."); **năm ô** `tileBackground` Số dư đầu · Thu · Chi · Chuyển khoản vào · Chuyển khoản ra, mỗi ô có dòng phụ `tileCaptionTypography` (ngày, hoặc số Giao dịch: "11 Giao dịch + 1 phí chuyển khoản"); bên phải, sau đường mảnh `closingDivider`, **Số dư cuối** lớn `figureTypography` (`figureColor`; âm `figureNegativeColor`). Thu/Chi có dấu và màu Thu/Chi; Chuyển khoản vào/ra trung tính không dấu.
  - *Chi tiết thẻ tín dụng (S27)* — Dư nợ và Số phải trả là số tiền nợ, không phải Số dư: không dấu, `figureNeutralColor`; mỗi số có một dòng giải thích `captionTypography` (Số phải trả: Chu kỳ sao kê đã chốt + hạn trả). Ngay dưới là `button-primary` rộng hết "Trả 2.500.000 ₫ từ Techcombank" + dòng phụ "Mở Chuyển khoản Techcombank → VIB Card. Sửa được số tiền trước khi lưu."
  - Không có thanh tỉ lệ chia, "ai nợ ai", thanh % Ngân sách trên Home, hay badge "sức khoẻ tài chính".
- **quick-entry-tile** — Home › "Ghi nhanh" **từ Story 4.20** (Sprint Change Proposal 10/12/2026, phương án A, Vuong chốt 10/12/2026; mockup [quick-entry-options](mockups/quick-entry-options.html) phương án A). Thay phương án B (một nút chính + hai nút phụ rộng theo nhãn) vì người dùng đọc nó thành bộ lọc và thấy lệch. **Ba ô bằng nhau trong một hàng** Chi | Thu | Chuyển, cách nhau `space-sm`, viền 1px `{colors.outline-variant}`, bo `{rounded.lg}`. Điện thoại: vòng tròn 44 ở trên, nhãn `label-lg` ở dưới, căn giữa, nhãn ngắn "Chi", "Thu", "Chuyển". Web rộng (expanded): vẫn ba ô bằng nhau một hàng (tổng tối đa 640, căn đầu cột trái), icon bên trái nhãn, nhãn đầy đủ "Ghi khoản chi", "Thu", "Chuyển khoản". **Chi** nổi nhất: glyph `remove` trên vòng **đặc** `{colors.expense}`, cả ô phủ `{colors.expense}` 8% (tối 12%) và viền `{colors.expense}` 40%, nhãn `{colors.expense-text}`. **Thu**: `add` `{colors.income-text}` trên vòng `{colors.income}` nhạt. **Chuyển**: `sync_alt` `{colors.primary}` trên vòng `{colors.primary}` nhạt. Màu Thu/Chi theo cặp Người dùng chọn (Story 13.1); Chuyển theo chủ đề màu. Mỗi ô là một nút mở S11 đúng tab như trước, không có trạng thái chọn; tiêu điểm chỉ là `focus-ring`. Cỡ chữ lớn: nhãn xuống dòng trong ô, ba ô cùng cao, không bao giờ đổi thành hai hàng. Chỉ hiện với Thành viên được ghi (FR-5). *Calm Layers: mỗi ô là một thẻ trắng `{colors.surface-container-lowest}` viền `{colors.outline-variant}` bóng `{elevation.level-1}` trên nền màn; ô Chi giữ lớp phủ `expense` 8% (tối 12%) và viền `expense` 40% để nổi nhất; vòng icon giữ hình tròn (mockup calm-layers vẽ ô vuông bo góc — không áp, `[ASSUMPTION]`).*
- **quick-record-button** — *Từ Story 4.20 Home dùng `quick-entry-tile`; kiểu này chỉ còn là kiểu nút của widget S38.* Home › "Ghi nhanh" (từ 08/12/2026, Sprint Change Proposal 08/12/2026): **một nút chính** "+ Ghi khoản chi" (Chi là việc làm nhiều nhất; nền `{colors.primary}`, chữ `{colors.on-primary}`) và **hai nút phụ** "+ Thu", "⇄ Chuyển khoản" kiểu `button-secondary` (từ Calm Layers: `button-tonal`). Nhãn là động từ hoặc có dấu cộng để đọc ra là "thêm", không phải bộ lọc. Mỗi nút rộng theo nhãn, căn trái, không kéo giãn theo bề rộng màn (trên desktop không thành thanh tab); một hàng nếu vừa, không vừa thì nút chính ở dòng 1, hai nút phụ ở dòng 2 `[Vuong xác nhận 08/12]`; cỡ chữ lớn thì nhãn xuống dòng trong nút, không cắt. Không có khung chung, không gradient, không mũi tên ↑/↓ (dễ đọc thành sắp xếp). Màu theo chủ đề màu đang chọn (Story 1.11), sáng lẫn tối; không dùng `{colors.income}` / `{colors.expense}` cho nền, viền, chữ hay icon: icon theo màu chữ của nút. Tiêu điểm bàn phím chỉ là `focus-ring`, không đổi nền (nền xám + viền đậm trông như "đang chọn"). Chỉ hiện với Thành viên được ghi (FR-5). Mockup [key-home-mobile](mockups/key-home-mobile.html) đã vẽ theo kiểu này (cập nhật 08/12/2026).
- **template-chip** — hàng Mẫu cuộn ngang; icon tròn `{colors.primary-fixed}`; tiêu đề = tên Mẫu; dòng phụ `subtitleTypography` = "số tiền · Tài khoản tiền" khi Mẫu có số tiền, chỉ "Tài khoản tiền" khi không ("Đi chợ / Quỹ chi tiêu nhà", "Ăn sáng & cà phê / 45.000 ₫ · Tiền mặt").
- **account-card** — dòng tên `nameTypography` + dòng loại `typeTypography` (Tài khoản ngân hàng, Ví điện tử, Thẻ tín dụng, Thẻ ghi nợ, Tiết kiệm, Bảo hiểm, Quỹ chung…); Số dư căn phải. Số dư âm (thẻ tín dụng, khoản vay) có `−` và `balanceNegativeColor`. Tag (`{components.row-tag}`) cạnh dòng loại: "Không tính vào tổng" khi tắt Tính vào tổng; "Tính như Chi" khi bật Chuyển khoản tính như Chi (FR-50). Tài khoản riêng của chính mình: tên Quỹ + badge "Tài khoản riêng" thay dòng loại (`{components.private-fund-badge}` biến thể chủ Quỹ). Thẻ ghi nợ không có Số dư riêng: dòng loại "Thẻ ghi nợ · Trừ vào <tài khoản liên kết>", không có số `[ASSUMPTION]`.
- **account-group-header** — tên nhóm + tổng nhóm + chevron (Home › Số dư từ Story 4.15: mặc định thu gọn, mỗi nhóm một hàng); tổng âm có `−` và `totalNegativeColor` (mọi tổng âm, như Số dư âm); cả hàng là nút thu gọn/mở, cao tối thiểu 48. Nhóm "Đã ẩn (N)" dùng cùng thành phần, mặc định thu gọn, nằm cuối danh sách, trên lối vào "Tài khoản tiền đã xoá".
- **primary-tabs** — ba tab trên cùng của Báo cáo: **Báo cáo · Xu hướng · Ngân sách** (UX-Q4), ngay dưới thanh trên. Tab đang chọn: vạch chỉ báo `indicator` 3px dưới nhãn + chữ đậm `activeForeground` (hình dạng + độ đậm, không chỉ màu); đường mảnh `divider` dưới cả hàng. Không có mock riêng; giá trị thị giác là `[ASSUMPTION]`.
- **segmented-tabs** — tab breakdown trong tab Báo cáo (Danh mục · Tài khoản tiền · Quỹ · Người tạo, đúng thứ tự này) và Tài khoản tiền · Quỹ ở S24; từ Calm Layers là một `segmented-control` (núm trắng, chữ đậm), không còn đoạn nền `{colors.primary}`. Tab Danh mục chọn **Chi · Thu** bằng cách chạm ô Chi hoặc Thu của `summary-strip` ngay trên (Story 4.16; mặc định Chi; ô đang chọn có vạch 3px `{colors.primary}` + nhãn đậm), không còn bộ chuyển hai đoạn riêng.
- **view-switcher** — bộ chuyển cách xem Book (Ngày · Lịch · Tuần · Tháng · Tổng kết · Notes); từ Calm Layers là một `segmented-control`, cuộn ngang trên compact.
- **period-selector** — `‹ khoảng ›` với nút 40 (vùng chạm 48), icon lịch; từ Story 4.13 **không** có dòng chú thích dưới khoảng. Chạm nhãn mở `bottom-sheet` "Khoảng báo cáo": Tuần · Tháng (Kỳ) · Năm · Tuỳ chọn; hàng đang chọn có `check` và dòng phụ khoảng hiện tại; hàng Tháng (Kỳ) có dòng phụ "Kỳ bắt đầu ngày 5". Home không có thành phần này, chỉ có nhãn Kỳ tĩnh trong Period card.
- **filter-chip** / **filter-chip-active** — chưa chọn: "Danh mục: Tất cả" + `expand_more`. Đang lọc: nền `{colors.primary-container}` + dấu `check` đầu chip + nút ✕ riêng ở cuối (vùng chạm 48 riêng, không chồng vùng chạm của chip). Hàng chip của Sổ: Tài khoản tiền · Danh mục · Người tạo · Tag · Loại · Khoảng thời gian ("Khoảng thời gian: Cả Kỳ"); cuộn ngang trên compact.
- **chart-frame** — khung chung cho mọi biểu đồ (phân bổ Danh mục, xu hướng nhiều khoảng, Ngân sách, tài sản ròng): tiêu đề, **một dòng tóm tắt bằng chữ** ("Chi lớn nhất: Ăn uống 7.600.000 ₫, 38%"), biểu đồ, chú giải (dấu hình + tên + giá trị + %), nút "Xem dạng bảng". Phân bổ Danh mục là **biểu đồ vòng (donut)** + danh sách chú giải (`categoryShape`; Vuong đổi 31/12/2026, trước đó là thanh xếp chồng ngang). Giữa vòng là tổng Chi hoặc Thu; chạm một lát thì lát nhô ra 6px và giữa vòng hiện tên, số tiền, %; chạm lại lát đó để về tổng; chạm giữa vòng (có chevron) để mở và cuộn tới hàng trong danh sách. Từ hai mục dưới 3% trở lên gộp thành một lát "Các mục nhỏ (N)" màu `outline`; danh sách vẫn đủ từng mục. Xu hướng: mỗi Kỳ một nhóm cột Thu (`incomeSeries`) / Chi (`expenseSeries`) + đường Còn lại có điểm (`lineColor`); nhãn trục ghi đủ số tiền, không viết tắt "10M". Màu Danh mục (`{colors.chart-1}` … `{colors.chart-8}`, `repeatPattern` từ Danh mục thứ 9), màu đường `{colors.chart-line}` và khe 2px giữa phân đoạn: xem Colors › Bảng màu biểu đồ. Danh sách "Chi tiết theo Danh mục" dưới biểu đồ: mỗi Danh mục cha một hàng (dấu màu + tên + "N Danh mục con" + số tiền + %), chevron mở/gập.
- **net-worth-chart** — đầu màn Tài khoản tiền (S24). Từ Story 4.18 mặc định thu thành **một hàng tóm tắt** "Tài sản ròng 25.940.000 ₫ · tăng 2.540.000 ₫ so với Kỳ trước" + `expand_more` (cao tối thiểu 56); chạm mở biểu đồ ngay tại chỗ; dữ liệu ít hơn 3 Kỳ: chỉ hàng tóm tắt, không chevron, không biểu đồ. Khi mở, trong `chart-frame`: dòng tóm tắt ("Tài sản ròng 25.940.000 ₫ ngày 25/11/2026, tăng 2.540.000 ₫ so với Kỳ 05/10 – 04/11/2026"); đường tài sản ròng `{colors.primary}` 2px, một điểm mỗi Kỳ; đường tổng tài sản / tổng nợ dùng `{colors.chart-line}`, phân biệt bằng kiểu nét (liền / gạch) chứ không bằng màu; **không có nhãn trục tung** — giá trị nằm ở chú giải (Tài sản ròng · Tổng tài sản · Tổng nợ) và "Xem dạng bảng"; chú thích phạm vi "Chỉ gồm Tài khoản tiền bật Tính vào tổng. Không gồm Tài khoản riêng của người khác."
- **budget-bar** — thanh Ngân sách so với thực chi: chiều dài đầy = `max(đã chi, hạn mức)` (`scale`); phần trong hạn mức `{colors.primary}`, phần vượt `{colors.expense}` cách phần trong hạn mức khe 2px (`overGap`) kèm chữ "Vượt 600.000 ₫" `overLabelColor` có biểu tượng; chưa vượt: chữ "Còn 200.000 ₫". Mỗi hàng: tên Danh mục + "đã chi / hạn mức". Chỉ ở Báo cáo › Ngân sách và Book › Tổng kết, không ở Home. Hàng tổng Ngân sách ở đầu danh sách; Danh mục chưa có Ngân sách xếp dưới, ghi "Chưa đặt", không có thanh.
- **summary-strip** (Story 4.13; Sprint Change Proposal 08/12/2026, bố cục gọn) — một hàng ba ô **Thu · Chi · Còn lại**: nhãn `body-sm` `{colors.on-surface-muted}`, số `{typography.currency-body}` có dấu (Thu `+` `{colors.income-text}`, Chi `−` `{colors.expense-text}`, Còn lại `{colors.on-surface}`, âm `−` `{colors.expense-text}`); thẻ trắng `{colors.surface-container-lowest}` viền `{colors.outline-variant}`, bo `{rounded.lg}`, bóng `{elevation.level-1}` (Calm Layers), cao tối thiểu 56; không lặp dải ngày (period-selector ngay trên đã có). Một dòng `scope-note` dưới. Từ 130% cỡ chữ ba ô xếp dọc, mỗi ô một dòng "nhãn: số". Biến thể: *kết quả tìm/lọc* (thêm "N Giao dịch khớp"); *S26* (Tiền vào · Tiền ra · Số dư cuối, Story 4.18); *chọn được* ở Báo cáo › Danh mục (ô Thu/Chi là nút chọn, đang chọn có vạch `selectableIndicator` + nhãn đậm; Còn lại không chọn được). Không dùng trên Home (Home giữ số Còn lại to của `hero-card`).
- **scope-note** (Story 4.13) — chú thích phạm vi một dòng `body-sm` `{colors.on-surface-variant}` + nút ⓘ (`info` 20, vùng chạm 48): "Không gồm Chuyển khoản, Tài khoản riêng người khác" (Ngân sách: "Không gồm Tài khoản riêng người khác"); ⓘ mở `bottom-sheet` (expanded: hộp thoại) "Con số này gồm gì" với câu đầy đủ. Không bao giờ bị cắt: chữ lớn thì xuống dòng. Khi loại Giao dịch điều chỉnh: thêm dòng thứ hai "Đã loại Giao dịch điều chỉnh".
- **settings-row** (Story 4.18; Calm Layers 11/12/2026) — Cài đặt và hub "Hộ và Cài đặt" là danh sách hàng trong các `grouped-list`: icon 24 (tuỳ chọn) + tên `label-lg` 15/600 `{colors.on-surface}` (+ mô tả `body-sm` `{colors.on-surface-muted}` khi cần) + giá trị hiện tại `body-md` 500 `{colors.on-surface-variant}` ở cuối hàng (xuống dòng dưới tên khi không đủ chỗ, và từ 130% cỡ chữ) + `chevron_right`; chạm mở sheet chọn (compact, medium) hoặc hộp thoại (expanded) có hàng radio + `check`, đổi ngay. Hàng công tắc giữ `toggle-switch` ở cuối hàng, không chevron. Tiêu đề nhóm `group-title` `{colors.group-title}` ngoài thẻ (không còn `{colors.primary}`, trông như link). Đường mảnh thụt giữa các hàng trong cùng thẻ.
- **page-layout** (Story 4.15) — bề rộng nội dung chung trên expanded: tối đa 1200; màn một cột (Cài đặt, hub, form, Báo cáo) giữ cột đọc 680 căn đầu; Home hai cột 7:5 khi nội dung ≥ 960 (trái: thẻ Kỳ, nút ghi, Mẫu, Giao dịch gần đây; phải: Số dư); bảng Sổ (S14) hết bề rộng. Tiêu đề phần ở Home `{typography.label-lg}` `{colors.on-surface}`, khoảng cách giữa phần `{spacing.space-md}`.
- **widget** (Android) — nền `{colors.surface-container-lowest}` với độ trong suốt Người dùng chọn; nút theo kiểu quick-record-button mới: Chi là nút chính `{colors.primary}` / `{colors.on-primary}`, Thu và Chuyển khoản là nút phụ (từ Calm Layers: `button-tonal`, nền `{colors.primary}` 10%, chữ `{colors.primary}`, không viền); màu lấy từ chủ đề màu đang chọn mà app ghi vào kho widget, không màu Thu/Chi `[Vuong xác nhận 08/12]`; ở 4×1 nhãn có thể rút gọn "Chi" / "Thu" / "Chuyển khoản" nếu không đủ chỗ `[Vuong xác nhận 08/12]`; khi khoá app bật, vùng số hiện "Mở khoá để xem".
- **Lối tắt ghi nhanh ngoài app** (Android: thông báo ghi nhanh S44, ô Cài đặt nhanh S45, lối tắt biểu tượng app S46; `shortcuts` của bản web) — hệ thống vẽ khung, app chỉ chọn icon và chữ. Icon nhỏ của thông báo và icon ô Cài đặt nhanh: glyph Material Symbols Rounded đơn sắc (trắng trên nền trong suốt, theo quy định của Android), dùng `edit_square` `[ASSUMPTION]`. Nút của thông báo: chỉ chữ ("Chi", "Thu", "Chuyển khoản"). Icon lối tắt biểu tượng app: glyph Rounded của loại (`remove` Chi, `add` Thu, `swap_horiz` Chuyển khoản) màu `{colors.on-primary-container}` trên vòng tròn `{colors.primary-container}`, cùng kiểu adaptive icon; bản web dùng PNG 96×96 cùng hình `[ASSUMPTION]`. Không màu Thu/Chi trên các bề mặt này vì hệ thống có thể đổi màu. Các bề mặt này **không** theo `quick-record-button`: hệ thống vẽ nút, app không đặt màu nền hay viền.

**Quảng cáo Gói Miễn phí (P3, Epic 17)** — [free-plan-ads](mockups/free-plan-ads.html) (chế độ tối; Vuong chốt vị trí và tần suất 11/12/2026, sprint-change-proposal-2026-12-11-ads.md). Mockup dùng tên tab và thanh dưới cũ (Tổng quan, Thêm) và chip QC màu amber; spine này thắng: Trang chủ · Sổ · [+] · Báo cáo · Tài khoản, nhãn QC trung tính. Màn nhập liệu (S11, bàn phím số, bảng chọn Danh mục, mọi form) không có quảng cáo.
- **ad-label** — nhãn "QC" (en "Ad") trên mọi khung quảng cáo app tự vẽ: chip nhỏ `label-sm` `{colors.on-surface}` trên `{colors.surface-container-highest}`, viền 1px `{colors.outline}`, bo `{rounded.sm}`. Không dùng amber (amber chỉ cho Pending sync). `[ASSUMPTION: mạng quảng cáo chấp nhận chữ "QC"; nếu không thì dùng "Quảng cáo"]` (O-15).
- **ad-native-card** — thẻ quảng cáo native cao bằng một dòng Giao dịch (tối thiểu 64, lớn lên theo cỡ chữ). Nền cùng bề mặt khối ngày (`{colors.surface-container-lowest}`; tối `{colors.surface-container}`), **viền đứt** 1px `{colors.outline}`, bo `{rounded.md}`, không bóng. Từ trái: icon nhà quảng cáo 40 bo `{rounded.DEFAULT}` · dòng đầu `ad-label` + tiêu đề `label-lg` · dòng phụ `body-sm` `{colors.on-surface-variant}` một dòng · nút hành động `button-secondary` ("Mở", "Cài đặt", chữ do quảng cáo) · nút ✕ 20 (vùng chạm 48). Dưới thẻ, căn cuối: link chữ "Bỏ quảng cáo" `body-sm` `{colors.primary}` (vùng chạm 48). Home: ngay dưới khối "Giao dịch gần đây", trên "Số dư". Sổ › Ngày: giữa hai khối ngày, cách khối trên `space-sm`, không bao giờ trong khối. Không có số tiền, không có icon Danh mục, không có tổng ngày, để không giống Giao dịch.
- **ad-banner-slot** — dải cố định ngay trên `bottom-nav`, nền `{colors.surface-container-low}`, đường mảnh trên `{colors.outline-variant}`; SDK vẽ quảng cáo và nhãn của nó, app không vẽ đè lên. Cao theo banner thích ứng (khoảng 50 dp trên điện thoại, tối đa 64). Nội dung cuộn của màn có khoảng đệm dưới bằng chiều cao banner nên biểu đồ và hàng cuối không bị che. Ẩn (không giữ chỗ) khi bàn phím mở, khi S6 phủ, khi tải lỗi. Chỉ ở Báo cáo (ba tab), Tài khoản (S24, hai đoạn) và Sổ › Tuần, Tháng.
- **ad-interstitial** — video toàn màn do SDK vẽ. Trước nó luôn là `snackbar` "Đã lưu" (0,8 giây) trên màn trước; video bỏ qua được sau 5 giây, luôn có nút đóng. Không có khung hay màu riêng của app.
- **ad-rewarded-offer** — lời mời tự chọn trong khung Trợ lý AI khi còn ít hoặc hết Lượt AI: `button-secondary` icon `smart_display` "Xem video, nhận +5 Lượt AI" + dòng phụ `body-sm` "Còn 2 lần hôm nay". Không bao giờ tự mở video.

**Gói, mã ưu đãi và trang quản trị (P3, Epic 18)** — chưa có mockup; chỉ dùng thành phần và token sẵn có `[ASSUMPTION]`.
- **S55 Gói của bạn, S23 hàng Gói** — `settings-row` như mọi cài đặt; sheet "Nhập mã ưu đãi" có một `text-field` chữ in hoa, font chữ số bằng chiều rộng, và `button-primary` "Đổi mã".
- **Trang quản trị** (bản web) — thanh trên "Quản trị OurMoney" với chip môi trường (`dev` trung tính `{colors.surface-container-highest}`, `prod` `{colors.error-container}` để không nhầm môi trường); bố cục `page-layout` một cột 1200; danh sách là `settings-row`; hành động thay đổi qua `confirm-dialog` có ô lý do; biểu đồ trong `chart-frame` dùng `chart-*`.
- **admin-stat-tile** — ô số liệu: nhãn `label-md` `{colors.on-surface-variant}`, số `headline-sm` `{colors.on-surface}` chữ số bằng chiều rộng, dòng phụ `body-sm`; nền `{colors.surface-container-low}`, bo `{rounded.md}`, không bóng; lưới 2 cột (compact) / 4 cột (expanded).

**Khoá app (S6)**
- **pin-pad** — tiêu đề, hàng chấm số đã nhập (chấm đặc / chấm viền, không hiện chữ số), lưới phím tròn 64, nút sinh trắc khi có, "Quên PIN?" dạng `button-text`.

**Đám tiệc (S48–S51)** — thêm 08/12/2026 (FR-62…FR-65, EXPERIENCE §Đám tiệc); theo Quy tắc Calm Layers từ 11/12/2026 (ba tầng, `grouped-list`, `button-tonal`, ô lõm, không `hero-card` vì hero chỉ ở Home, S24, S12). Chỉ dùng token, bậc bề mặt, bảng màu biểu đồ và typography đã có; không thêm token màu hay chữ mới. Chưa có mock `[ASSUMPTION]`.
- **event-card** — hàng của S48 trong `grouped-list` (tiêu đề nhóm "Sắp tới" / "Đã qua – Đã xong" ngoài thẻ, các hàng cách nhau bằng đường mảnh thụt tới chữ, như hàng `account-card` trong nhóm Tài khoản tiền): icon loại Đám tiệc (Material Symbols Rounded: Cưới `favorite`, Đám hỏi `diamond`, Sinh nhật `cake`, Đầy tháng/Thôi nôi `child_care`, Tân gia `home`, Tang lễ `local_florist`, Khác và loại tự thêm `celebration`) trong vòng tròn 40 `{colors.surface-container-high}`; dòng 1 tên `{typography.label-lg}`; dòng 2 "Cưới · 20/03/2027 · Nhà hàng Hoa Sen" `{typography.body-sm}` `{colors.on-surface-muted}`; bên phải Tổng = Thu − Chi có dấu (`+32.000.000 ₫` màu `{colors.income-text}`, `−5.000.000 ₫` màu `{colors.expense-text}`, `0 ₫` màu `{colors.on-surface}`; chưa có Giao dịch thì "—"; không nhãn "lời/lỗ"), dưới là `row-tag` trạng thái "Sắp tới" / "Đã qua" / "Đã xong". Không thanh tiến độ màu trên hàng.
- **event-chip** — `row-tag` có icon `celebration` 14px + tên Đám tiệc (cắt một dòng, tối đa 24 ký tự hiện), ở tầng 1 của `transaction-row` gọn cạnh tag khác (xuống tầng 2 khi không vừa, như mọi tag từ Story 4.13), hàng `book-table` và S12; chạm được (vùng chạm 48) mở S49; Đám tiệc đã xoá: chữ "(đã xoá)", không chạm được. Không màu thương hiệu, không amber. Đây là thứ **duy nhất** Đám tiệc thêm vào dòng Giao dịch ở Sổ, S12, S14 và Báo cáo: dòng giữ Danh mục, ghi chú, số tiền như thường, không thêm số liệu hay dòng phụ nào (Vuong xác nhận 08/12).
- **event-summary** — thẻ trắng đầu tab Tổng quan (thẻ của `grouped-list`, nội dung như `summary-card`; không phải `hero-card`): hàng ba số **Thu** (màu `{colors.income-text}`) · **Chi** (màu `{colors.expense-text}`) · **Tổng** = Thu − Chi, Tổng là con số `{typography.currency-display}` có dấu: dương `+` màu `{colors.income-text}`, âm `−` màu `{colors.expense-text}` (`figureNegativeColor` của `summary-card`), 0 màu `{colors.on-surface}` — tức cặp màu Thu/Chi người dùng chọn (Story 13.1); không bao giờ nhãn "Lời", "Lỗ" (Vuong xác nhận 08/12). Dưới là lưới hai cột nhãn/giá trị: Ngân sách · Còn lại (hoặc "Vượt" màu Chi) · Tiền mừng đã ghi sổ · Khách mời · Người dự; `budget-bar` Ngân sách so với Đã chi dưới lưới; chú thích phạm vi `{typography.body-sm}` "Không gồm Tài khoản riêng của người khác". Dòng đối chiếu Tiền mừng (khi lệch) là dải lõm `{colors.surface-container-low}` bo `{rounded.md}` trong thẻ, với `button-tonal` "Ghi phần chênh vào sổ" (hành động của nhóm). Ở cỡ chữ lớn lưới thành một cột.
- **guest-row** — hàng danh sách Khách mời trong thẻ của `grouped-list` (đường mảnh thụt giữa các hàng), cao tối thiểu 56: dòng 1 họ tên `{typography.body-lg}`; dòng 2 "Bạn chú rể · +2 người · Tiền mặt" `{typography.body-sm}` `{colors.on-surface-muted}`; bên phải Tiền mừng (không dấu, màu `{colors.on-surface}`; 0 ₫ hiện "—"); Có đến = Không: tên giữ màu, thêm `row-tag` "Không đến"; Chưa rõ: không tag. Ghi chú có thì icon `sticky_note_2` 16px cạnh dòng 2.
- **Biểu đồ Đám tiệc** — dùng `chart-frame` (thẻ trắng như khung biểu đồ của Báo cáo từ Calm Layers): Chi theo Danh mục là donut theo thứ tự màu `chart-1`… như Báo cáo; Tiền mừng theo quan hệ là thanh ngang một màu `{colors.chart-line}`, nhãn quan hệ bên trái, số tiền và số người bên phải; Ngân sách so với thực chi theo khoản dự kiến là các `budget-bar` xếp dọc. Nhãn và chú giải chỉ dùng Thu, Chi, Tổng.

**Vàng và giá thị trường (S52–S54)** — thêm 08/12/2026 (FR-66…FR-68, EXPERIENCE §Vàng và giá thị trường); theo Quy tắc Calm Layers từ 11/12/2026. Chỉ dùng token, bậc bề mặt và typography đã có; không thêm token màu hay chữ mới, không màu vàng kim hay amber. Chưa có mock `[ASSUMPTION]`.
- **gold-account-row** — biến thể của `account-card` cho Tài khoản vàng: icon `toll` (Material Symbols Rounded) `[ASSUMPTION — UX-Q32]`; dòng loại ghi tên Loại vàng ("SJC miếng"); bên phải số lượng kèm đơn vị ("12,5 chỉ") kiểu Số dư, dưới là "≈ 106.500.000 ₫" `{typography.body-sm}` `{colors.on-surface-muted}`. Nằm trong thẻ `grouped-list` của nhóm "Vàng" như mọi nhóm Tài khoản tiền. Tổng nhóm "Vàng" (`account-group-header`) là tổng giá trị quy đổi theo Tiền chính. Tài khoản riêng bằng vàng (Vuong xác nhận 08/12; chỉ chủ Quỹ thấy): cùng hàng, nằm trong nhóm của Quỹ, thêm `private-fund-badge` biến thể chủ Quỹ trên dòng loại ("SJC miếng · Tài khoản riêng"); không thêm token. Đầu màn chi tiết của nó dùng đầu S52 với `price-freshness` (chỉ đọc với Loại vàng của Hộ; Loại vàng riêng có `price-update-banner` "Áp dụng" cho chủ Quỹ). S54 biến thể "Loại vàng riêng": cùng bố cục S54, thêm dòng chú thích `{typography.body-sm}` `{colors.on-surface-muted}` có icon `lock` 16px.
- **quantity-input** — biến thể của `amount-input` cho số lượng vàng, cùng kiểu ô của `text-field` (nền trắng, viền `{colors.outline-field}`): hậu tố đơn vị ("chỉ", "lượng", "g") `{typography.body-lg}` `{colors.on-surface-variant}` bên phải số; bàn phím số có dấu thập phân theo Ngôn ngữ giao diện, không có phím `000`; số chữ số lẻ theo đơn vị (chỉ 2, lượng 3, gram 2); dòng phụ "≈ 17.040.000 ₫" `{colors.on-surface-muted}` dưới ô.
- **price-freshness** — một dòng `{typography.body-sm}` `{colors.on-surface-muted}`: "Giá quy đổi 8.520.000 ₫/chỉ · áp dụng 09:15 08/12 · Nguồn: SJC"; giá cũ hơn 24 giờ thêm `row-tag` "Có thể đã cũ" (không màu cảnh báo). Có chữ "Giá tham khảo" ở S53 và S52.
- **price-update-banner** — thẻ trắng như `announcement-banner` Calm Layers (`{colors.surface-container-lowest}`, viền 1px `{colors.outline-variant}`, `{rounded.lg}`, `{elevation.level-1}`): icon `update` `{colors.primary}`, "Giá mới 8.600.000 ₫/chỉ · cập nhật 10:15 08/12" (hoặc "Có giá mới cho 3 mục"), `button-tonal` "Áp dụng" / "Xem" và `button-text` "Để sau"; không chấm đỏ, không màu Thu/Chi.
- **price-update-sheet** — `bottom-sheet` (expanded: hộp thoại 560) của S53: mỗi hàng `checkbox` + tên + "hiện hành → mới" + mức đổi bằng chữ ("+0,9%", `{colors.on-surface-muted}`, không xanh/đỏ) + nguồn, giờ; `button-primary` "Áp dụng N giá"; cuối sheet `toggle-switch` "Tự áp dụng giá thị trường" và dòng ghi công nguồn `{typography.body-sm}`.
- **guest-row (bổ sung)** — Khách mời có quà hiện vật: icon `redeem` 16px + chữ quà ở dòng 2 (cắt một dòng); có vàng mừng (Epic 16): dòng 2 thêm "2 chỉ SJC miếng"; Tiền mừng bên phải giữ nguyên chỉ là tiền.

**Ăn uống (S61–S70)** — thêm 13/12/2026 (FR-72…FR-79, EXPERIENCE §Ăn uống); theo Quy tắc Calm Layers (ba tầng, `grouped-list`, `button-tonal`, ô lõm, không `hero-card`). Chỉ dùng token, bậc bề mặt và typography đã có; không thêm token màu hay chữ mới. Trạng thái luôn là icon + chữ, không chỉ màu. Chưa có mock `[ASSUMPTION]`.
- **meals-today-card** — thẻ trắng trên Home (như `announcement-banner`): icon `restaurant` `{colors.primary}`, "Hôm nay ăn gì · Bữa trưa", tên các món (tối đa hai dòng), rồi mỗi người một dòng "Minh 1.250 / 1.600 kcal" + `intake-status-tag`; chạm mở S61.
- **intake-card** — thẻ trắng một người: tên, "1.250 / 1.600 kcal" `{typography.headline-sm}`, `budget-bar` (vượt mục tiêu dùng `overFill` kèm chữ "Vượt 120 kcal"), "Protein 72 / 96 g", dòng tuần; `intake-status-tag` góc trên cuối. Compact rộng 240 và cuộn ngang khi Cả nhà.
- **intake-status-tag** — `row-tag` có icon 14px: Đạt mục tiêu (`check_circle`), Vượt mục tiêu (`arrow_upward`), Vượt TDEE (`block`), Quá ít (`arrow_downward`), Chưa có dữ liệu (`remove`). Hai trạng thái vượt dùng chữ `{colors.expense-text}`; nền luôn `row-tag`.
- **meal-item-row** — hàng món trong `grouped-list`: icon trạng thái chạm được (vùng chạm 48: vòng trống → `check_circle` `{colors.primary}` → `cancel` mờ), tên ngắn + cách nấu trong ngoặc, lượng `{typography.body-sm}` mờ, kcal bên phải; Không ăn: chữ gạch; Phát sinh: `row-tag`; đang chờ đồng bộ: `pending-pill`.
- **food-row** — hàng Thực phẩm: tên, dòng "1 bát = 150 g · 174 kcal/100 g · P 3 g" mờ, ⭐ `star` `{colors.primary}` khi hay ăn.
- **shopping-row** — `checkbox` + tên + tổng lượng `{typography.label-lg}` + phần từng người mờ; đã mua: chữ mờ gạch. Mục Mua sẵn / ăn ngoài: cùng hàng, không ô.
- **nutrition-week-table** — trong `chart-frame`: compact là thẻ tuần gập được; medium+ là bảng cột đầu ghim, cuộn ngang, hàng cuối "Cả kế hoạch" `{typography.label-lg}`; "Vượt … – cần bù" chữ `{colors.expense-text}`, không tô nền.
- **weight-chart** — trong `chart-frame`, cao 200: điểm cân thực tế `{colors.primary}`, đường kế hoạch liền và đường mục tiêu đứt cùng `{colors.chart-line}` (khác nhau bằng nét, không bằng màu), chú giải đủ chữ, "Xem dạng bảng"; vẽ bằng `CustomPainter` trong `RepaintBoundary`.
- **meal-plan-preview** — thẻ trắng một ngày của S68: "T2 15/12" + "1.390 / 1.400 kcal · Protein 92 / 90 g" + `intake-status-tag`; các bữa dùng `meal-item-row` không có icon trạng thái; món sẽ thay: chữ gạch + `row-tag` "Sẽ thay"; ghi chú của AI trong khung `{colors.surface-container-low}`.

## Do's and Don'ts

| Do | Don't |
|---|---|
| Một màu nhấn `{colors.primary}` (của chủ đề) cho hành động và chỉ báo đang chọn; bề mặt và chữ trung tính, giống nhau ở mọi chủ đề | Tô số tiền Thu bằng `{colors.primary}`; để chủ đề màu pha vào nền màn, thẻ hay chữ |
| Amber chỉ cho Pending sync / cần chú ý | Amber cho Chi, trong biểu đồ, cho thông báo, cho "quyết toán chia tiền" |
| Số tiền Thu `{colors.income-text}` `+`, Chi `{colors.expense-text}` `−`, Chuyển khoản trung tính không dấu; hoàn tiền `+` kèm tag "Hoàn" | Đỏ lỗi `{colors.error}` cho Chi; tô chữ số tiền bằng `{colors.income}` / `{colors.expense}`; tô màu Thu/Chi cho Chuyển khoản |
| Tổng Thu/Chi không gồm Chuyển khoản, **trừ** Chuyển khoản tính như Chi (FR-50); phí chuyển khoản là Chi | Cộng Chuyển khoản thường vào tổng; bỏ Chuyển khoản tính như Chi hay phí ra khỏi tổng Chi |
| Mọi tổng, Số dư âm, Còn lại âm có dấu hoặc nhãn | Hai số cùng cỡ chỉ khác màu (kiểu ô lịch không nhãn) |
| Trạng thái chọn = chỉ báo hình dạng + chữ đậm / biểu tượng tô đặc (bottom-nav, sidebar: nền ≥ 3:1; `segmented-control`: núm trắng nổi + chữ 700 + semantics) | Chỉ đổi màu chữ hay nền nhạt để báo mục đang chọn; chip màu (cam) làm bộ chọn chế độ |
| `{components.focus-ring}` hai tông trên mọi phần tử tương tác; ô nhập có thêm viền `{colors.primary}` 1.5px + quầng khi đang nhập | Bỏ vòng tiêu điểm, hay vòng một màu trùng nền `{colors.primary}` |
| Chữ số bằng chiều rộng; định dạng theo Ngôn ngữ giao diện (FR-45) | Chữ số tỉ lệ; viết cứng `20.000 ₫` hay `₫20,000` vào thiết kế |
| Pill "Pending sync" trên từng Giao dịch chưa đồng bộ | Tuyên bố toàn cục "đã đồng bộ hết", "đã xác minh", "đã mã hoá" |
| Badge "Tài khoản riêng của <Thành viên>" trung tính có khoá | Hiện tên Quỹ / Số dư Tài khoản riêng của người khác; dùng màu cảnh báo cho riêng tư |
| Ô số tiền theo đồng, có phím `000` | Hiểu số theo nghìn; chip +10k / +50k |
| Một household-switcher trên top-app-bar; nút [+] giữa bottom-nav | Chuông thông báo trên header; switcher lặp; FAB góc phải |
| Thông báo chung từ OurMoney là một `announcement-banner` phẳng, đóng được, dưới Period card, bằng token sẵn có | Banner quảng cáo tô đậm, ảnh, amber hay màu Thu/Chi; banner chặn thao tác, che nút ghi, hiện ở form ghi; hộp thư hay chuông thông báo trong app |
| Nút ghi là nút thật; ở Home (từ Story 4.20) ba ô `quick-entry-tile` bằng nhau, mỗi ô có vòng icon riêng, Chi nổi nhất bằng nền và viền màu Chi; desktop có "+ Ghi giao dịch" trên sidebar | Nút ghi trông như bộ lọc hay segmented control (ô trong một khung chung có vạch ngăn, đoạn "đang chọn", mũi tên ↑/↓, nền xám khi có tiêu điểm); nút chính + nút phụ lệch kích thước ở Home; tô `sidebar-record-button`, `book-header-actions` hay nút widget bằng màu Thu/Chi; desktop không có lối ghi ở mọi màn |
| Icon Danh mục theo cài đặt "Màu icon danh mục": họ màu dịu của `category-colors` trên vòng nhạt 12/16%, xanh lá chỉ cho Thu; ở chế độ tối khối ngày sáng hơn nền màn | Vòng đặc bão hoà; họ màu đỏ; lưu màu trên Danh mục hay bắt Người dùng chọn màu; đổi màu biểu đồ theo màu icon khi Vuong chưa quyết (O-11); khối tối hơn hoặc gần bằng nền màn ở chế độ tối |
| Tiêu đề ngày kiểu Money Manager: số ngày lớn, chip thứ (Chủ nhật `error-container`, Thứ Bảy `primary-fixed`, ngày thường trung tính), tháng.năm nhỏ, tổng ngày thẳng cột số tiền; chạm để ghi ngày đó | Mã hex hay token màu mới cho chip thứ; chỉ dùng màu để báo Chủ nhật/Thứ Bảy/Hôm nay (chip có chữ, "Hôm nay" có chữ); tô chip bằng `income`/`expense` (đổi theo màu Thu/Chi Người dùng chọn) |
| Danh sách Giao dịch gom khối theo ngày, hàng hai tầng cách nhau bằng đường mảnh; tổng là `summary-strip` một hàng; chú thích phạm vi một dòng + ⓘ (câu đầy đủ trong nhãn đọc) | Mỗi Giao dịch một thẻ có bóng; thẻ Kỳ to lặp dải ngày của bộ chọn ngay trên; hai–ba dòng chú thích xám trên mỗi thẻ |
| Nút quản lý (tạo, sửa, sắp xếp, xoá) là icon trên thanh trên hoặc trong ⋮; đầu màn dành cho số liệu | Nút quản lý to chiếm đầu màn ("Tạo Tài khoản tiền", "Sửa Ngân sách") hay công tắc ít dùng đứng trên biểu đồ |
| Token sẵn có cho mọi thành phần gọn (`currency-body`, `label-lg`, `surface-container-low`, `outline-variant`) | Thêm token `title-md` / `title-sm` hay màu mới cho bố cục gọn |
| Thẻ `{rounded.lg}` 18, nút và ô nhập `{rounded.md}` 14, hero / hộp thoại `{rounded.xl}` 22, chip/pill `{rounded.full}` | Góc vuông; bo tuỳ tiện ngoài thang `rounded` |
| `minHeight` và chữ xuống dòng ở cỡ chữ 200%, vùng chạm 48dp | `height` cố định cắt số tiền, nhãn hay dấu tiếng Việt; vùng chạm dưới 48dp trên điện thoại (dưới 24px trên desktop) |
| Bóng là token `elevation` có cặp `-dark` | Giá trị `rgba` / hex viết thẳng trong thành phần; bóng sáng giữ nguyên ở chế độ tối |
| **Ba tầng:** nền màn → thẻ trắng chứa **mọi** nhóm nội dung → ô nhập lõm trong thẻ (Calm Layers) | Chữ và hàng nằm thẳng trên nền màn; chỗ có thẻ, chỗ không; thẻ lồng thẻ (tầng thứ tư) |
| Tiêu đề nhóm nhỏ, đậm 700, `{colors.group-title}`, **ngoài** thẻ | Tiêu đề nhóm màu `{colors.primary}` (trông như link) hay chữ xám nhạt ~4:1 |
| Nút chính đặc có bóng; nút phụ `button-tonal`; nút phá huỷ `button-danger-tonal` trong `danger-zone` | Nút chỉ có viền (trông như ô nhập); nút Xoá/Rời ngay cạnh nút chính; nút tắt màu xám như ô trống |
| Ô nhập nền trắng, viền 1px `{colors.outline-field}`, nhãn luôn hiện; đang nhập: viền primary 1.5px + quầng; ô chỉ đọc: nền xám `{colors.surface-container}` | Ô nhập không viền, nhìn như chữ thường; ô chỉ đọc nhìn như ô nhập được |
| Một con số chính mỗi màn (`currency-display` 34/800); `hero-card` chỉ cho con số đó | Hai số to cạnh nhau; dùng hero cho thẻ phụ; màu champagne ngoài hero |
| Một kiểu bộ chọn chế độ (`segmented-control`); tab gạch chân chỉ ở tab cấp trang Báo cáo | Năm kiểu bộ chọn khác nhau (viên thuốc đặc, viền ô, chip màu, ô vuông) |
| Font Inter đóng gói trong app, chữ số bằng chiều rộng cho mọi số tiền | Tải font từ mạng; font không có `tnum` |
| Quảng cáo (P3, Gói Miễn phí, app mobile) chỉ ở bốn chỗ đã chốt: thẻ native viền đứt có nhãn QC ở Trang chủ và giữa các khối ngày của Sổ, banner mỏng trên thanh dưới ở màn xem, video sau khi lưu theo tần suất; token sẵn có | Quảng cáo ở màn nhập liệu (S11, bàn phím số, bảng chọn Danh mục, form); thẻ quảng cáo trong một khối ngày, có số tiền hay icon Danh mục; nhãn QC màu amber hay màu Thu/Chi; vẽ đè lên quảng cáo của SDK; để khoảng trống khi quảng cáo không tải được; banner che biểu đồ hay hàng cuối |

## Open items

Mọi mục còn mở có owner và điều kiện xem lại ở bảng giả định cuối EXPERIENCE.md.

**Còn mở**

- **O-4 `primary-container` trùng `primary`** — chip lọc đang chọn và mục sidebar đang chọn trông như nút chính. Giữ, hay dùng `{colors.primary-fixed}` / `{colors.on-primary-fixed-variant}` (7.25:1)? Focus ring hai tông đã xử lý vấn đề tiêu điểm; còn lại là thẩm mỹ. *Calm Layers: với deepBlue `primary-container` là `#D6E3FF` (khác `primary` `#3F5F90`), nên chip lọc và mục sidebar đang chọn đã khác nút chính; xem lại khi đóng Epic 19.*
- **O-13 Màu primary của deepBlue — ĐÃ QUYẾT (Vuong 11/12/2026):** nút chính navy đậm `#223A5E` như mockup: bật `keepPrimary` cho chế độ sáng (trắng trên `#223A5E` 11.44:1); chế độ tối giữ `#A8C8FF`. Chủ đề có màu seed dưới 4.5:1 trên thẻ trắng giữ primary tông 40.
- **O-14 Giới hạn đã chấp nhận của Calm Layers** — núm `segmented-control` / rãnh 1.27:1 (tối 1.34:1) dưới 3:1 của WCAG 1.4.11; bù bằng chữ đậm 700 + bóng núm + semantics. (Ô nhập không còn trong giới hạn này từ 30/12/2026: có viền `outline-field`.) `[ASSUMPTION]` — Vuong xác nhận khi duyệt Story 19.2.
- **O-11 Biểu đồ có theo màu icon Danh mục không** — từ Story 4.21 icon Danh mục có họ màu (`category-colors`), còn thanh xếp chồng và chấm chú giải của Báo cáo vẫn theo `chart-1` … `chart-8`, nên cùng một Danh mục có thể có màu icon khác màu biểu đồ. Tạm giữ biểu đồ như cũ `[ASSUMPTION]`; Vuong chưa quyết (đặt 10/12/2026). Xem lại trên bản dev sau Story 4.21.
- ~~**O-12 Các thẻ khác ở chế độ tối**~~ — đóng 11/12/2026 (Vuong, Calm Layers): mọi thẻ dùng `{colors.surface-container-lowest}` `#1C1D21` trên nền `#111214` ở mọi chủ đề; ngoại lệ `day-group` của Story 4.20 bỏ đi.
- **O-15 Nhãn và khung quảng cáo** (đặt 11/12/2026, Epic 17) — nhãn "QC" trung tính (`ad-label`, token sẵn có) thay chip amber của mockup `[ASSUMPTION]`; cần kiểm chính sách AdMob có nhận chữ "QC" không (nếu không: "Quảng cáo"), và xem trên bản dev ở 5 chủ đề miễn phí, sáng và tối. Thẻ native dùng template nhỏ của SDK hay layout native riêng quyết ở Story 17.2. **Đã quyết ở Story 17.2 (16/12/2026):** template `small` của SDK (icon, tiêu đề, dòng phụ, nút hành động do SDK vẽ trong một vùng cao 100); app vẽ khung đứt, chip `ad-label` và ✕ ở hàng trên cùng của thẻ, vì SDK không cho chèn chip vào dòng tiêu đề; link "Bỏ quảng cáo" chỉ hiện khi có màn Gói. Chưa xem trên thiết bị với mạng thật.
- **O-10 Màu gờ Ghi chú theo ngày** — `[ASSUMPTION]` tạm: sáu màu `accentPalette` của `{components.day-note-card}`. Xem lại khi làm S15.

**Đã đóng**

- ~~**O-8 Nền icon Danh mục**~~ — đóng 10/12/2026 (Vuong, Sprint Change Proposal 10/12/2026): bỏ kiểu trung tính `{colors.surface-container-high}` + glyph `{colors.on-surface-variant}` (xám trên xám, nhoè ở chế độ tối); thay bằng `category-icon` ba kiểu (mặc định Theo danh mục, chín họ `category-colors`), Story 4.21.
- ~~**O-1 Dark mode**~~ — đóng 25/11/2026 (chủ đề A). Các vai trò `[ASSUMPTION]` trong frontmatter xác nhận khi render màn tối đầu tiên.
- ~~**O-2 Tương phản còn lại**~~ — đóng 25/11/2026: meta dùng `{colors.on-surface-variant}` (8.86 / 9.34:1); rãnh toggle tắt có viền 2px `{colors.outline}` (4.50:1 sáng / 4.96:1 tối) + núm `{colors.outline}`; bật có dấu check. Giới hạn đã chấp nhận của biểu tượng Thu/Chi sáng giữ nguyên.
- ~~**O-3 Bảng màu biểu đồ**~~ — đóng 25/11/2026: V1 "Rực rỡ, không cam" (`{colors.chart-1}` … `{colors.chart-8}`, `{colors.chart-line}`, mỗi màu có cặp `-dark`), xem Colors › Bảng màu biểu đồ. Không có amber; giới hạn sáng của sky / lime bù bằng khe 2px + chú giải có tên và số tiền. Quy tắc gán màu cho Danh mục thứ 9+ / do Người dùng tạo là `[ASSUMPTION]`. Đóng cùng UX-Q26.
- ~~**O-5 Breakpoint**~~ — đóng: lớp kích thước cửa sổ Material 3 (Layout & Spacing), cùng số với EXPERIENCE.md.
- ~~**O-6 Chữ 11px**~~ — đóng: 11px chỉ cho pill và tag; nhãn bottom-nav, chip, tiêu đề cột 12px.
- ~~**O-7 Kiểu hiển thị chưa có**~~ — đóng phần lớn: Điều chỉnh, hoàn tiền, Tính như Chi, phí, ảnh, Sắp tới, lỗi máy chủ (transaction-row); Ghi chú theo ngày (day-note-card); bottom sheet; widget; chú thích Tài khoản riêng (summary-card); tổng âm (account-group-header, quyết định 25/11/2026). Còn `[ASSUMPTION]`: hiển thị Thu âm, thẻ ghi nợ trong danh sách, màu Danh mục thứ 9+ (vân chéo).
- ~~**O-9 Mock lỗi thời**~~ — đóng 25/11/2026: 9 màn chính vẽ lại theo mô hình Quỹ mới, chủ đề A và bảng màu V1, được duyệt và chuyển sang `mockups/`; link tại từng nhóm thành phần. Đóng cùng UX-Q2.
