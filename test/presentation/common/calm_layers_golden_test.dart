import 'dart:io';

import 'package:flex_color_scheme/flex_color_scheme.dart' show FlexScheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart'
    show appLocalizationsDelegates, fallbackLocale;
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/danger_zone.dart';
import 'package:our_money/presentation/common/grouped_list.dart';
import 'package:our_money/presentation/common/hero_card.dart';
import 'package:our_money/presentation/common/segmented_control.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

import '../../support/theme_harness.dart';
import '../theme/theme_golden_test.dart' show goldenPlatforms;

const Key _sample = Key('calm-layers-component-sample');

/// Pumps [sample] in a 360 wide page, sizes the view to it and compares it
/// with `goldens/<platform>/<name>.png`.
Future<void> _golden(
  WidgetTester tester,
  String name,
  Widget sample, {
  Brightness brightness = Brightness.light,
  double textScale = 1,
  double width = 360,
  FlexScheme? colorTheme,
}) async {
  setUpTestView(
    tester,
    size: Size(width, 3000),
    brightness: brightness,
    textScale: textScale,
  );
  final home = Scaffold(
    body: Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.margin),
        child: SizedBox(key: _sample, child: sample),
      ),
    ),
  );
  await tester.pumpWidget(
    colorTheme == null
        ? themedApp(home: home)
        : MaterialApp(
            theme: buildAppTheme(brightness, colorTheme: colorTheme),
            locale: fallbackLocale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: appLocalizationsDelegates,
            debugShowCheckedModeBanner: false,
            home: home,
          ),
  );
  await tester.pumpAndSettle();
  final height =
      tester.getSize(find.byKey(_sample)).height + 2 * AppSpacing.margin;
  tester.view.physicalSize = Size(width, height.ceilToDouble());
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);

  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('goldens/${Platform.operatingSystem}/$name.png'),
  );
}

Widget _groupedList() => GroupedList(
  sections: [
    GroupedListSection(
      title: 'Tiền tệ',
      rows: [
        for (final (title, value) in const [
          ('Tiền tệ chính', 'VND'),
          ('Tài khoản riêng của Lan', 'Điều chỉnh số dư'),
        ])
          _row(title, value),
      ],
      action: TonalButton(
        onPressed: () {},
        child: const Text('Thêm Tiền tệ phụ'),
      ),
      footer: 'Tỷ giá cập nhật hằng ngày, CHUYỂN KHOẢN NỘI BỘ.',
    ),
    GroupedListSection(
      title: 'Kỳ và tuần',
      rows: [_row('Ngày bắt đầu Kỳ', '1'), _row('Tuần bắt đầu', 'Thứ Hai')],
    ),
    DangerZone(
      actions: [
        DangerZoneAction(
          title: 'Rời Hộ',
          description: 'Bạn mất quyền xem Sổ chung.',
          buttonLabel: 'Rời',
          onPressed: () {},
        ),
      ],
    ),
  ],
);

Widget _row(String title, String value) => Builder(
  builder: (context) {
    final colors = context.appColors;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.spaceMd),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: AppTypography.labelLg.copyWith(color: colors.onSurface),
            ),
          ),
          Text(
            value,
            style: AppTypography.bodyMd.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  },
);

enum _View { day, calendar, week, month, summary, notes }

Widget _segmented() => Column(
  mainAxisSize: MainAxisSize.min,
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [
    for (final (kind, selected, values) in const [
      ('kind', _View.week, [_View.day, _View.calendar, _View.week]),
      (
        'view',
        _View.notes,
        [
          _View.day,
          _View.calendar,
          _View.week,
          _View.month,
          _View.summary,
          _View.notes,
        ],
      ),
    ]) ...[
      SegmentedControl<_View>(
        label: kind,
        keyPrefix: kind,
        values: values,
        selected: selected,
        labelOf: _viewName,
        onSelected: (_) {},
      ),
      const SizedBox(height: AppSpacing.spaceMd),
    ],
    Builder(
      builder: (context) => SegmentedControl<_View>(
        label: 'Loại',
        keyPrefix: 'kind-colour',
        values: const [_View.day, _View.calendar, _View.week],
        selected: _View.calendar,
        labelOf: (view) => const {
          _View.day: 'Chi',
          _View.calendar: 'Thu',
          _View.week: 'Chuyển khoản',
        }[view]!,
        onSelected: (_) {},
        selectedColorOf: (_) => context.appColors.incomeText,
      ),
    ),
    const SizedBox(height: AppSpacing.spaceMd),
    const SegmentedControl<_View>(
      label: 'Tắt',
      keyPrefix: 'off',
      values: [_View.day, _View.calendar],
      selected: _View.day,
      labelOf: _viewName,
      onSelected: null,
    ),
  ],
);

String _viewName(_View view) => switch (view) {
  _View.day => 'Ngày',
  _View.calendar => 'Lịch',
  _View.week => 'Tuần',
  _View.month => 'Tháng',
  _View.summary => 'Tổng kết',
  _View.notes => 'Notes',
};

Widget _heroPeriod() => HeroCard.period(
  eyebrow: 'Tháng 12 · Tài khoản riêng của Lan',
  figure: const HeroFigure('+4.260.000 ₫'),
  chips: const [
    HeroChip(label: 'Thu', figure: '+12.500.000 ₫'),
    HeroChip(label: 'Chi', figure: '−8.240.000 ₫'),
  ],
  progress: 12 / 31,
  progressLabel: 'Ngày 12/31',
);

Widget _buttons() => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [
    FilledButton(onPressed: () {}, child: const Text('Lưu Giao dịch')),
    const SizedBox(height: AppSpacing.spaceSm),
    const FilledButton(onPressed: null, child: Text('Lưu Giao dịch (tắt)')),
    const SizedBox(height: AppSpacing.spaceSm),
    TonalButton(onPressed: () {}, child: const Text('Thêm Tiền tệ phụ')),
    const SizedBox(height: AppSpacing.spaceSm),
    const TonalButton(onPressed: null, child: Text('Tạo Mẫu (tắt)')),
    const SizedBox(height: AppSpacing.spaceSm),
    DangerTonalButton(onPressed: () {}, child: const Text('Xoá Hộ')),
    const SizedBox(height: AppSpacing.spaceSm),
    const Align(
      alignment: AlignmentDirectional.centerStart,
      child: Text('Ở Ễ Ậ Ỗ Ữ Ỷ · CHUYỂN KHOẢN NỘI BỘ'),
    ),
  ],
);

/// Goldens of the shared Calm Layers components (Story 19.2): Windows here,
/// Linux in the epic QA step.
void main() {
  for (final (suffix, brightness, scale) in [
    ('light', Brightness.light, 1.0),
    ('dark', Brightness.dark, 1.0),
    ('200', Brightness.light, 2.0),
  ]) {
    testWidgets('grouped_list_$suffix golden', (tester) async {
      await _golden(
        tester,
        'grouped_list_$suffix',
        _groupedList(),
        brightness: brightness,
        textScale: scale,
      );
    }, skip: !goldenPlatforms.contains(Platform.operatingSystem));

    testWidgets('segmented_control_$suffix golden', (tester) async {
      await _golden(
        tester,
        'segmented_control_$suffix',
        _segmented(),
        brightness: brightness,
        textScale: scale,
      );
    }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
  }

  testWidgets('segmented_control_scroll_320 golden', (tester) async {
    await _golden(
      tester,
      'segmented_control_scroll_320',
      _segmented(),
      width: 320,
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));

  for (final (suffix, brightness) in [
    ('light', Brightness.light),
    ('dark', Brightness.dark),
  ]) {
    testWidgets('hero_card_period_$suffix golden', (tester) async {
      await _golden(
        tester,
        'hero_card_period_$suffix',
        _heroPeriod(),
        brightness: brightness,
      );
    }, skip: !goldenPlatforms.contains(Platform.operatingSystem));

    testWidgets('buttons_calm_layers_$suffix golden', (tester) async {
      await _golden(
        tester,
        'buttons_calm_layers_$suffix',
        _buttons(),
        brightness: brightness,
      );
    }, skip: !goldenPlatforms.contains(Platform.operatingSystem));

    testWidgets('text_field_filled_states_$suffix golden', (tester) async {
      await _golden(
        tester,
        'text_field_filled_states_$suffix',
        const _FieldStates(),
        brightness: brightness,
      );
    }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
  }

  testWidgets('hero_card_sakura_light golden', (tester) async {
    await _golden(
      tester,
      'hero_card_sakura_light',
      _heroPeriod(),
      colorTheme: FlexScheme.sakura,
    );
  }, skip: !goldenPlatforms.contains(Platform.operatingSystem));
}

/// The four states of a filled text field inside a white card: empty, with
/// a value, focused and in error.
class _FieldStates extends StatefulWidget {
  const new();

  @override
  State<_FieldStates> createState() => _FieldStatesState();
}

class _FieldStatesState extends State<_FieldStates> {
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.spaceMd),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const TextField(decoration: InputDecoration(labelText: 'Ghi chú')),
          const SizedBox(height: AppSpacing.spaceSmMd),
          TextField(
            controller: TextEditingController(text: 'Chợ sáng'),
            decoration: const InputDecoration(labelText: 'Ghi chú'),
          ),
          const SizedBox(height: AppSpacing.spaceSmMd),
          TextField(
            focusNode: _focus,
            controller: TextEditingController(text: 'Tài khoản riêng của Lan'),
            decoration: const InputDecoration(labelText: 'Tên Quỹ'),
          ),
          const SizedBox(height: AppSpacing.spaceSmMd),
          TextField(
            controller: TextEditingController(text: '0'),
            decoration: const InputDecoration(
              labelText: 'Số tiền',
              errorText: 'Nhập số tiền lớn hơn 0',
            ),
          ),
        ],
      ),
    ),
  );
}
