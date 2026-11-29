import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/vietnamese_only.dart';

/// Shows the `consentTitle` string of the surrounding language.
class _Title extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) =>
      Text(AppLocalizations.of(context).consentTitle);
}

void main() {
  testWidgets('under English, it shows the Vietnamese string and reads it '
      'with a Vietnamese voice', (tester) async {
    final semantics = tester.ensureSemantics();
    final vi = await AppLocalizations.delegate.load(const Locale('vi'));
    final en = await AppLocalizations.delegate.load(const Locale('en'));

    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: appLocalizationsDelegates,
        home: Scaffold(
          body: Column(
            children: [
              _Title(),
              VietnameseOnly(child: _Title()),
            ],
          ),
        ),
      ),
    );

    expect(find.text(en.consentTitle), findsOneWidget);
    expect(find.text(vi.consentTitle), findsOneWidget);
    final node = tester.getSemantics(find.byType(VietnameseOnly));
    expect(node.getSemanticsData().locale, const Locale('vi'));
    expect(
      tester.getSemantics(find.text(vi.consentTitle)).getSemanticsData().locale,
      const Locale('vi'),
    );
    semantics.dispose();
  });
}
