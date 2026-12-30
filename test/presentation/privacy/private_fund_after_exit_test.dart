import 'package:flutter/rendering.dart' show SemanticsNode;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/household_member.dart';
import 'package:our_money/domain/money/money.dart';
import 'package:our_money/domain/money/money_format.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/accounts/private_fund_badge.dart';
import 'package:our_money/presentation/record/record_pickers.dart';
import 'package:our_money/presentation/shell/app_destination.dart';

import '../../support/book_harness.dart';
import '../../support/fake_members_repository.dart';
import '../../support/private_fund_household.dart';
import '../../support/record_harness.dart';

// Story 6.6: Lan's membership ended (she left, was removed, or deleted her
// account) or she joined again with a new membership. On Minh's device the
// transfers between "Techcombank" and her old private fund stay in the
// book with "Tài khoản riêng của <tên>" and the badge, the balance of
// "Techcombank" still holds them, nothing of the fund shows, and her old
// membership is never a transfer destination.

/// An expanded window tall enough to build every row of S26.
const Size _tallerExpandedSize = Size(1280, 1600);

/// Lan's membership after she joined again.
const String _lanNewMembershipId = 'm-lan-2';

/// The name the server gives a member who deleted their account (AD-23).
const String _formerMemberName = 'Thành viên cũ';

/// The members of the household with Lan as [lan]; the rest as in
/// [testMembers].
List<HouseholdMember> _membersWith(HouseholdMember lan) => [
  for (final member in testMembers)
    if (member.uid == 'uid-lan') lan else member,
];

/// Lan's member document in one of the states of the story.
HouseholdMember _lan({
  MemberStatus status = MemberStatus.active,
  String name = 'Lan',
  String membershipId = lanMembershipId,
  List<String> past = const [],
  bool accepts = false,
}) => HouseholdMember(
  uid: 'uid-lan',
  displayName: name,
  role: HouseholdRole.editor,
  status: status,
  membershipId: membershipId,
  acceptsPrivateTransfers: accepts,
  privateReceivingCurrency: accepts ? 'VND' : null,
  pastMembershipIds: past,
);

/// One state of Lan after her membership ended.
typedef _LanState = ({
  String label,
  HouseholdMember lan,
  String shownName,
  String? targetMembershipId,
});

final List<_LanState> _states = [
  (
    label: 'Lan left',
    lan: _lan(status: MemberStatus.left),
    shownName: 'Lan',
    targetMembershipId: null,
  ),
  (
    label: 'Lan was removed',
    lan: _lan(status: MemberStatus.removed),
    shownName: 'Lan',
    targetMembershipId: null,
  ),
  (
    label: 'Lan deleted her account',
    lan: _lan(status: MemberStatus.left, name: _formerMemberName),
    shownName: _formerMemberName,
    targetMembershipId: null,
  ),
  (
    label: 'Lan joined again',
    lan: _lan(membershipId: _lanNewMembershipId, past: [lanMembershipId]),
    shownName: 'Lan',
    targetMembershipId: null,
  ),
  (
    label: 'Lan joined again and made a new fund',
    lan: _lan(
      membershipId: _lanNewMembershipId,
      past: [lanMembershipId],
      accepts: true,
    ),
    shownName: 'Lan',
    targetMembershipId: _lanNewMembershipId,
  ),
];

/// [minor] VND as the user reads it, without sign or symbol: "4.321.000".
String _number(int minor) =>
    formatMoneyNumber(Money(minor, 'VND'), AppLanguage.vi);

/// [minor] VND as shown without a sign: "7.850.000 ₫".
String _money(int minor) => formatMoney(Money(minor, 'VND'), AppLanguage.vi);

/// Every text of the screen: each [Text], [RichText] and [EditableText]
/// (offstage ones included), each [Semantics] label, value, hint and
/// tooltip, and every node of the semantics tree when it is on.
List<String> _screenTexts(WidgetTester tester) {
  final texts = <String>[];
  void add(String? text) {
    if (text != null && text.isNotEmpty) texts.add(text);
  }

  for (final widget in tester.widgetList<Text>(
    find.byType(Text, skipOffstage: false),
  )) {
    add(widget.data);
    add(widget.textSpan?.toPlainText());
    add(widget.semanticsLabel);
  }
  for (final widget in tester.widgetList<RichText>(
    find.byType(RichText, skipOffstage: false),
  )) {
    add(widget.text.toPlainText());
  }
  for (final widget in tester.widgetList<EditableText>(
    find.byType(EditableText, skipOffstage: false),
  )) {
    add(widget.controller.text);
  }
  for (final widget in tester.widgetList<Semantics>(
    find.byType(Semantics, skipOffstage: false),
  )) {
    final properties = widget.properties;
    add(properties.label);
    add(properties.value);
    add(properties.hint);
    add(properties.tooltip);
  }
  bool visit(SemanticsNode node) {
    add(node.label);
    add(node.value);
    add(node.hint);
    add(node.tooltip);
    node.visitChildren(visit);
    return true;
  }

  for (final view in tester.binding.renderViews) {
    final root = view.owner?.semanticsOwner?.rootSemanticsNode;
    if (root != null) visit(root);
  }
  return texts;
}

/// Expects the screen to show nothing of Lan's private fund: not its name,
/// a note or a template of it, nor one of its amounts or a total holding
/// them.
void _expectSealed(WidgetTester tester, String where) {
  final forbidden = [
    ...privateTexts,
    for (final amount in [...privateAmounts, ...combinedAmounts])
      _number(amount),
  ];
  for (final text in _screenTexts(tester)) {
    for (final word in forbidden) {
      expect(text, isNot(contains(word)), reason: '$where: "$text"');
    }
  }
}

Finder _inside(Finder parent, Finder matching) =>
    find.descendant(of: parent, matching: matching);

/// Every row of the "Tài khoản riêng của Thành viên khác" group of the open
/// picker, by its key.
List<String> _memberRows(WidgetTester tester) => [
  for (final element
      in find
          .byWidgetPredicate(
            (widget) =>
                widget is PickerRow &&
                switch (widget.key) {
                  ValueKey<String>(:final value) => value.startsWith(
                    'account-picker-member-',
                  ),
                  _ => false,
                },
          )
          .evaluate())
    (element.widget.key! as ValueKey<String>).value,
];

void main() {
  late PrivateFundHousehold household;
  late AppLocalizations vi;

  setUpAll(() async {
    household = await PrivateFundHousehold.build();
    vi = await AppLocalizations.delegate.load(const Locale('vi'));
  });

  /// The shell at [location] on Minh's device, as the owner, with Lan as
  /// [lan].
  Future<void> pumpMinh(
    WidgetTester tester,
    HouseholdMember lan, {
    String location = '/book',
    Size size = tallCompactSize,
  }) => pumpBook(
    tester,
    ledger: TestLedger(household.minhSnapshot),
    location: location,
    size: size,
    members: FakeMembersRepository(members: _membersWith(lan)),
  );

  for (final state in _states) {
    group(state.label, () {
      String toLan() =>
          'Techcombank → ${vi.bookPrivateFundOf(state.shownName)}';
      String fromLan() =>
          '${vi.bookPrivateFundOf(state.shownName)} → Techcombank';

      testWidgets('the book keeps both transfers with "Tài khoản riêng của '
          '${state.shownName}" and the badge, nothing of the fund', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        await pumpMinh(tester, state.lan);

        for (final (id, title) in [
          (household.transferInId, toLan()),
          (household.transferOutId, fromLan()),
        ]) {
          await scrollBookTo(tester, bookRow(id));
          expect(_inside(bookRow(id), find.text(title)), findsOneWidget);
          expect(
            _inside(bookRow(id), find.byType(PrivateFundBadge)),
            findsOneWidget,
          );
        }
        expect(find.textContaining(vi.bookOthersPrivateFund), findsNothing);
        expect(bookRow(household.privateIncomeId), findsNothing);
        expect(bookRow(household.privateExpenseId), findsNothing);
        _expectSealed(tester, 'Sổ');
        semantics.dispose();
      });

      testWidgets('S26 of Techcombank: the balance still holds both '
          'transfers', (tester) async {
        final semantics = tester.ensureSemantics();
        await pumpMinh(
          tester,
          state.lan,
          location: AppRoutes.accountDetail(
            AppDestination.accounts,
            bookBankId,
          ),
          size: _tallerExpandedSize,
        );

        expect(
          _inside(
            find.byKey(const ValueKey('account-detail-balance')),
            find.text(_money(bankBalance)),
          ),
          findsOneWidget,
        );
        for (final id in [household.transferInId, household.transferOutId]) {
          final row = find.byKey(ValueKey('account-detail-tx-$id'));
          expect(row, findsOneWidget, reason: id);
          expect(_inside(row, find.byType(PrivateFundBadge)), findsOneWidget);
        }
        _expectSealed(tester, 'S26');
        semantics.dispose();
      });

      testWidgets('S12 of both transfers reads "Tài khoản riêng của '
          '${state.shownName}"', (tester) async {
        final semantics = tester.ensureSemantics();
        for (final id in [household.transferInId, household.transferOutId]) {
          await pumpMinh(
            tester,
            state.lan,
            location: AppRoutes.transactionDetail(AppDestination.book, id),
          );
          final detail = find.byKey(const ValueKey('transaction-detail'));
          expect(detail, findsOneWidget);
          expect(
            _inside(detail, find.text(vi.bookPrivateFundOf(state.shownName))),
            findsWidgets,
            reason: id,
          );
          expect(_inside(detail, find.byType(PrivateFundBadge)), findsWidgets);
          expect(
            _inside(detail, find.textContaining(vi.bookOthersPrivateFund)),
            findsNothing,
          );
          _expectSealed(tester, 'S12 $id');
        }
        semantics.dispose();
      });

      testWidgets('the Đích picker of S11 never offers the old membership', (
        tester,
      ) async {
        await pumpMinh(
          tester,
          state.lan,
          location: '/transaction/new/transfer',
        );
        await tapShown(tester, find.byKey(recordTo));

        final expected = [
          if (state.targetMembershipId case final id?)
            'account-picker-member-$id',
        ];
        expect(_memberRows(tester), expected);
        expect(
          find.text(vi.recordMemberFundsSection),
          expected.isEmpty ? findsNothing : findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('account-picker-member-$lanMembershipId')),
          findsNothing,
        );
        _expectSealed(tester, 'S11 Đích');
      });
    });
  }

  testWidgets('a join back without past_membership_ids (before Story 6.6) '
      'loses the name: the old transfers read "Tài khoản riêng của Thành viên '
      'khác"', (tester) async {
    await pumpMinh(tester, _lan(membershipId: _lanNewMembershipId));

    await scrollBookTo(tester, bookRow(household.transferInId));
    expect(
      _inside(
        bookRow(household.transferInId),
        find.text('Techcombank → ${vi.bookOthersPrivateFund}'),
      ),
      findsOneWidget,
    );
  });
}
