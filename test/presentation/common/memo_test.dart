import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/presentation/common/memo.dart';

void main() {
  testWidgets('builds again only when the inputs change', (tester) async {
    var builds = 0;
    Widget app(Object inputs) => Directionality(
      textDirection: TextDirection.ltr,
      child: Memo(
        inputs: inputs,
        builder: (_) {
          builds++;
          return Text('$inputs');
        },
      ),
    );

    await tester.pumpWidget(app((1, 'a')));
    expect(builds, 1);
    await tester.pumpWidget(app((1, 'a')));
    expect(builds, 1);
    await tester.pumpWidget(app((2, 'a')));
    expect(builds, 2);
    expect(find.text('(2, a)'), findsOneWidget);
  });
}
