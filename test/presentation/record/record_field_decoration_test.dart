import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/record/record_fields.dart';

import '../../support/theme_harness.dart';

void main() {
  testWidgets('a picker field ends with a chevron, a typing field does not', (
    tester,
  ) async {
    setUpTestView(tester);
    await tester.pumpWidget(
      themedApp(
        home: Scaffold(
          body: Column(
            children: [
              RecordPickerField(
                label: 'Danh mục',
                value: null,
                placeholder: 'Chọn',
                onTap: () {},
              ),
              TextField(decoration: recordFieldDecoration('Ghi chú')),
            ],
          ),
        ),
      ),
    );

    expect(find.byIcon(Symbols.chevron_right_rounded), findsOneWidget);
    expect(find.byIcon(Symbols.expand_more_rounded), findsNothing);
  });

  testWidgets('an empty typing field rests its label inside the box', (
    tester,
  ) async {
    setUpTestView(tester);
    await tester.pumpWidget(
      themedApp(
        home: Scaffold(
          body: TextField(decoration: recordFieldDecoration('Ghi chú')),
        ),
      ),
    );

    final decorator = tester.widget<InputDecorator>(
      find.byType(InputDecorator),
    );
    expect(
      decorator.decoration.floatingLabelBehavior,
      FloatingLabelBehavior.auto,
    );
    expect(decorator.isFocused, isFalse);
    expect(decorator.isEmpty, isTrue);
  });

  test('alwaysFloating keeps the label above the value', () {
    expect(
      recordFieldDecoration('x', alwaysFloating: true).floatingLabelBehavior,
      FloatingLabelBehavior.always,
    );
  });
}
