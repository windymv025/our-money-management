import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/data/firestore/nutrition/nutrition_fields.dart';
import 'package:our_money/data/memory/memory_nutrition.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/household/household_member.dart';
import 'package:our_money/domain/ledger/ledger_backend.dart';
import 'package:our_money/domain/nutrition/energy_plan.dart';
import 'package:our_money/domain/nutrition/nutrition_profile.dart';
import 'package:our_money/domain/nutrition/nutrition_repository.dart';
import 'package:our_money/domain/nutrition/nutrition_settings.dart';
import 'package:our_money/domain/nutrition/nutrition_writer.dart';
import 'package:our_money/domain/nutrition/weight_entry.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/nutrition/meals_screen.dart';
import 'package:our_money/presentation/nutrition/nutrition_deficit_card.dart';
import 'package:our_money/presentation/nutrition/nutrition_format.dart';
import 'package:our_money/presentation/nutrition/nutrition_personal_tab.dart';
import 'package:our_money/presentation/nutrition/nutrition_profile_form_screen.dart';
import 'package:our_money/presentation/nutrition/nutrition_profile_purge_dialog.dart';
import 'package:our_money/presentation/nutrition/nutrition_settings_screen.dart';
import 'package:our_money/presentation/nutrition/nutrition_targets_card.dart';
import 'package:our_money/presentation/nutrition/nutrition_week_table_card.dart';
import 'package:our_money/presentation/nutrition/nutrition_weight_card.dart';

import '../../domain/nutrition/nutrition_fixtures.dart' as fixtures;
import '../../support/fake_connectivity_service.dart';
import '../../support/fake_consent_repository.dart';
import '../../support/fake_household_repository.dart';
import '../../support/fake_members_repository.dart';
import '../../support/shell_harness.dart';

/// A tall window, so the whole form is on screen and nothing needs a scroll.
const Size _tall = Size(420, 3000);

NutritionSettings _on() => NutritionSettings(
  editedAt: DateTime.utc(2026, 12, 14),
  enabled: true,
  consentId: 'c1',
);

NutritionProfile _person(
  String id,
  String name, {
  String? membershipId,
  double goal = 60,
}) => fixtures
    .profile(id: id, goalWeightKg: goal)
    .copyWith(displayName: name, membershipId: membershipId);

void main() {
  late AppLocalizations vi;
  late MemoryNutritionBackend backend;
  late GoRouter router;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
  });

  Future<void> pump(
    WidgetTester tester, {
    String location = '/household',
    HouseholdRole role = HouseholdRole.owner,
    bool writeLocked = false,
    FakeConnectivityService? connectivity,
    Size size = _tall,
    double textScale = 1,
    List<(NutritionProfile, String)> seed = const [],
  }) async {
    backend = MemoryNutritionBackend(MemoryNutritionServer());
    // Profiles are in the server before the screen opens, written by `uid`.
    for (final (profile, uid) in seed) {
      await backend
          .writer(NutritionScope(householdId: testHouseholdId, uid: uid))
          .write([ProfileChange.create(profile)]);
    }
    router = await pumpShell(
      tester,
      location: location,
      size: size,
      textScale: textScale,
      settle: false,
      connectivity: connectivity,
      members: FakeMembersRepository(
        members: const [
          HouseholdMember(
            uid: 'u1',
            displayName: 'Minh',
            role: HouseholdRole.owner,
            status: MemberStatus.active,
            membershipId: 'm1',
          ),
          HouseholdMember(
            uid: 'u2',
            displayName: 'Lan',
            role: HouseholdRole.editor,
            status: MemberStatus.active,
            membershipId: 'm-lan',
          ),
        ],
      ),
      households: FakeHouseholdRepository.owner(
        testHousehold(role: role, writeLocked: writeLocked),
      ),
      overrides: [
        nutritionBackendProvider.overrideWithValue(backend),
        ledgerScopeProvider.overrideWithValue(
          const LedgerScope(
            householdId: testHouseholdId,
            uid: 'u1',
            membershipId: 'm1',
          ),
        ),
        consentStateProvider.overrideWith(
          (ref) => Stream.value(acceptedConsent()),
        ),
      ],
    );
    backend.setSettings(_on());
    await tester.pumpAndSettle();
  }

  Map<String, Map<String, Object?>> stored() =>
      backend.server.documents(nutritionProfilesCollection);

  Future<void> fill(WidgetTester tester, String name, String text) async {
    await tester.enterText(find.byKey(mealsProfileFieldKey(name)), text);
    await tester.pump();
  }

  Future<void> fillValid(WidgetTester tester, {String age = '30'}) async {
    await fill(tester, 'name', 'Người A');
    await tester.tap(find.byKey(mealsProfileSexKey('female')));
    await fill(tester, 'age', age);
    await fill(tester, 'height', '160');
    await fill(tester, 'start-weight', '65');
    await fill(tester, 'goal-weight', '60');
    await tester.pump();
  }

  Future<void> tick(WidgetTester tester) async {
    await tester.tap(find.byKey(mealsProfileConsentKey));
    await tester.pump();
  }

  Future<void> pickMember(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.byKey(mealsProfileLinkKey));
    await tester.tap(find.byKey(mealsProfileLinkKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  FilledButton save(WidgetTester tester) =>
      tester.widget<FilledButton>(find.byKey(mealsProfileSaveKey));

  group('creating a profile', () {
    testWidgets('records the consent, saves, and Cá nhân shows the target', (
      tester,
    ) async {
      await pump(tester, location: AppRoutes.mealsNewPerson);
      await fillValid(tester);
      await tick(tester);
      expect(save(tester).onPressed, isNotNull);

      await tester.tap(find.byKey(mealsProfileSaveKey));
      await tester.pumpAndSettle();

      expect(backend.profileConsents, hasLength(1));
      expect(backend.profileConsents.single.subjectIsSelf, isFalse);
      expect(stored(), hasLength(1));
      final doc = stored().values.single;
      expect(doc['consent_id'], 'profile-consent-1');
      expect(doc['display_name'], 'Người A');
      expect(currentPath(router), AppRoutes.mealsMe);
      expect(find.byKey(mealsTargetsCardKey), findsOneWidget);
      final plan = energyPlan(fixtures.profile(planWeeks: 12));
      expect(
        find.text(vi.mealsTargetsKcal(formatWhole(plan.dailyTarget, 'vi'))),
        findsWidgets,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('"my profile" links it to the member and says so', (
      tester,
    ) async {
      await pump(tester, location: AppRoutes.mealsNewPerson);
      await fillValid(tester);
      await pickMember(tester, vi.mealsProfileLinkYou);
      expect(find.text(vi.mealsProfileConsentSelf), findsOneWidget);
      await tick(tester);
      await tester.tap(find.byKey(mealsProfileSaveKey));
      await tester.pumpAndSettle();
      expect(stored().values.single['membership_id'], 'm1');
      expect(backend.profileConsents.single.subjectIsSelf, isTrue);
    });

    testWidgets('another member can be picked; no link says guardian', (
      tester,
    ) async {
      await pump(tester, location: AppRoutes.mealsNewPerson);
      await fillValid(tester);
      expect(find.text(vi.mealsProfileConsentGuardian), findsOneWidget);
      await pickMember(tester, 'Lan');
      expect(find.text(vi.mealsProfileConsent), findsOneWidget);
      await tick(tester);
      await tester.tap(find.byKey(mealsProfileSaveKey));
      await tester.pumpAndSettle();
      expect(stored().values.single['membership_id'], 'm-lan');
      expect(backend.profileConsents.single.subjectIsSelf, isFalse);
    });

    testWidgets('without the consent box ticked "Lưu" is off', (tester) async {
      await pump(tester, location: AppRoutes.mealsNewPerson);
      await fillValid(tester);
      expect(save(tester).onPressed, isNull);
      expect(find.text(vi.mealsProfileConsentRequired), findsOneWidget);
      await tick(tester);
      expect(save(tester).onPressed, isNotNull);
      await tick(tester);
      expect(save(tester).onPressed, isNull);
      expect(stored(), isEmpty);
    });

    testWidgets('a number out of range shows an error and writes nothing', (
      tester,
    ) async {
      await pump(tester, location: AppRoutes.mealsNewPerson);
      await fillValid(tester, age: '5');
      expect(find.byKey(mealsProfileErrorKey('age')), findsOneWidget);
      await tick(tester);
      await tester.tap(find.byKey(mealsProfileSaveKey));
      await tester.pumpAndSettle();
      expect(find.byKey(mealsProfileErrorKey('age')), findsOneWidget);
      expect(backend.profileConsents, isEmpty);
      expect(stored(), isEmpty);
      expect(currentPath(router), AppRoutes.mealsNewPerson);
    });

    testWidgets('empty fields are reported once a save is tried', (
      tester,
    ) async {
      await pump(tester, location: AppRoutes.mealsNewPerson);
      expect(find.byKey(mealsProfileErrorKey('age')), findsNothing);
      await tick(tester);
      await tester.tap(find.byKey(mealsProfileSaveKey));
      await tester.pumpAndSettle();
      expect(find.byKey(mealsProfileErrorKey('name')), findsOneWidget);
      expect(find.byKey(mealsProfileErrorKey('sex')), findsOneWidget);
      expect(find.byKey(mealsProfileErrorKey('age')), findsOneWidget);
      expect(stored(), isEmpty);
    });

    testWidgets('offline it says a connection is needed and "Lưu" is off', (
      tester,
    ) async {
      await pump(
        tester,
        location: AppRoutes.mealsNewPerson,
        connectivity: FakeConnectivityService.offline(),
      );
      await fillValid(tester);
      await tick(tester);
      expect(find.byKey(mealsProfileOfflineKey), findsOneWidget);
      expect(find.text(vi.mealsProfileNeedsNetwork), findsOneWidget);
      expect(save(tester).onPressed, isNull);
    });

    testWidgets('a refused consent says so in a snackbar and writes nothing', (
      tester,
    ) async {
      await pump(tester, location: AppRoutes.mealsNewPerson);
      await fillValid(tester);
      await tick(tester);
      backend.setOnline(online: false);
      await tester.tap(find.byKey(mealsProfileSaveKey));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsOneWidget);
      expect(stored(), isEmpty);
      expect(currentPath(router), AppRoutes.mealsNewPerson);
    });

    testWidgets('changing the link clears the consent box', (tester) async {
      await pump(tester, location: AppRoutes.mealsNewPerson);
      await fillValid(tester);
      await tick(tester);
      expect(save(tester).onPressed, isNotNull);
      await pickMember(tester, 'Lan');
      expect(save(tester).onPressed, isNull);
    });

    testWidgets('back with a change asks, "Keep editing" stays', (
      tester,
    ) async {
      await pump(tester, location: AppRoutes.mealsNewPerson);
      await fill(tester, 'name', 'Người A');
      final navigator = tester.state<NavigatorState>(
        find.byType(Navigator).last,
      );
      await navigator.maybePop();
      await tester.pumpAndSettle();
      expect(find.text(vi.discardChangesTitle), findsOneWidget);
      await tester.tap(find.text(vi.discardChangesKeepEditing));
      await tester.pumpAndSettle();
      expect(currentPath(router), AppRoutes.mealsNewPerson);
      expect(stored(), isEmpty);
    });

    testWidgets('a member who has a profile is not in the link list', (
      tester,
    ) async {
      await pump(
        tester,
        location: AppRoutes.mealsNewPerson,
        seed: [(_person('p1', 'Người A', membershipId: 'm1'), 'u1')],
      );
      await tester.ensureVisible(find.byKey(mealsProfileLinkKey));
      await tester.tap(find.byKey(mealsProfileLinkKey));
      await tester.pumpAndSettle();
      expect(find.text(vi.mealsProfileLinkYou), findsNothing);
      expect(find.text('Lan'), findsWidgets);
    });

    testWidgets('the household with 10 profiles cannot add an 11th', (
      tester,
    ) async {
      await pump(
        tester,
        location: AppRoutes.mealsNewPerson,
        seed: [for (var i = 0; i < 10; i++) (_person('p$i', 'Người $i'), 'u1')],
      );
      await fillValid(tester);
      await tick(tester);
      expect(find.byKey(mealsProfileLimitKey), findsOneWidget);
      expect(save(tester).onPressed, isNull);
    });

    testWidgets('the preview follows the numbers', (tester) async {
      await pump(tester, location: AppRoutes.mealsNewPerson);
      expect(find.text(vi.mealsProfilePreviewEmpty), findsOneWidget);
      await fillValid(tester);
      expect(find.byKey(mealsPreviewDailyKey), findsOneWidget);
      expect(find.text(vi.mealsProfilePreviewEmpty), findsNothing);
      await fill(tester, 'age', '5');
      expect(find.text(vi.mealsProfilePreviewEmpty), findsOneWidget);
    });
  });

  group('editing a profile', () {
    testWidgets('offline the change is shown at once and syncs later', (
      tester,
    ) async {
      await pump(
        tester,
        location: mealsPersonRoute('p1'),
        seed: [(_person('p1', 'Người A'), 'u1')],
      );
      expect(find.byKey(mealsProfileConsentKey), findsNothing);
      backend.setOnline(online: false);
      await fill(tester, 'goal-weight', '55');
      await tester.tap(find.byKey(mealsProfileSaveKey));
      await tester.pumpAndSettle();

      expect(find.byType(NutritionProfileFormScreen), findsNothing);
      router.go(AppRoutes.mealsMe);
      await tester.pumpAndSettle();
      final plan = energyPlan(fixtures.profile(goalWeightKg: 55));
      expect(
        find.text(vi.mealsTargetsKcal(formatWhole(plan.dailyTarget, 'vi'))),
        findsWidgets,
      );
      expect(stored()['p1']!['goal_weight_kg'], 60);
      backend.setOnline(online: true);
      await tester.pumpAndSettle();
      expect(stored()['p1']!['goal_weight_kg'], 55);
      expect(backend.profileConsents, isEmpty);
    });

    testWidgets('delete asks first, then can be undone from the snackbar', (
      tester,
    ) async {
      await pump(
        tester,
        location: mealsPersonRoute('p1'),
        seed: [(_person('p1', 'Người A'), 'u1')],
      );
      await tester.ensureVisible(find.byKey(mealsProfileDeleteKey));
      await tester.tap(find.byKey(mealsProfileDeleteKey));
      await tester.pumpAndSettle();
      expect(stored()['p1']!['deleted_at'], isNull);

      await tester.tap(find.byKey(mealsProfileDeleteConfirmKey));
      await tester.pumpAndSettle();
      expect(stored()['p1']!['deleted_at'], isNotNull);
      expect(find.text(vi.mealsProfileDeleted), findsOneWidget);

      await tester.tap(find.text(vi.mealsProfileUndo));
      await tester.pumpAndSettle();
      expect(stored()['p1']!['deleted_at'], isNull);
    });

    group('delete for good (Story 23.4)', () {
      Future<void> openDialog(WidgetTester tester) async {
        await tester.ensureVisible(find.byKey(mealsProfilePurgeKey));
        await tester.tap(find.byKey(mealsProfilePurgeKey));
        await tester.pumpAndSettle();
      }

      bool confirmOn(WidgetTester tester) =>
          tester
              .widget<TextButton>(find.byKey(mealsProfilePurgeConfirmKey))
              .onPressed !=
          null;

      testWidgets('the confirm button needs the exact name, then deletes', (
        tester,
      ) async {
        await pump(
          tester,
          location: mealsPersonRoute('p1'),
          seed: [(_person('p1', 'Người A'), 'u1')],
        );
        await backend
            .writer(
              const NutritionScope(householdId: testHouseholdId, uid: 'u1'),
            )
            .write([
              WeightChange.create(
                WeightEntry(
                  id: 'w1',
                  profileId: 'p1',
                  occurredOn: CalendarDay(2026, 12, 10),
                  weightKg: 62.5,
                  editedAt: DateTime.utc(2026, 12, 10),
                ),
              ),
            ]);
        await tester.pumpAndSettle();
        await openDialog(tester);
        expect(confirmOn(tester), isFalse);

        await tester.enterText(find.byKey(mealsProfilePurgeNameKey), 'Người B');
        await tester.pump();
        expect(confirmOn(tester), isFalse);

        await tester.enterText(find.byKey(mealsProfilePurgeNameKey), 'Người A');
        await tester.pump();
        expect(confirmOn(tester), isTrue);
        expect(stored(), contains('p1'));

        await tester.tap(find.byKey(mealsProfilePurgeConfirmKey));
        await tester.pumpAndSettle();
        expect(stored(), isEmpty);
        expect(backend.server.documents(nutritionWeightsCollection), isEmpty);
        expect(find.text(vi.mealsProfilePurged), findsOneWidget);
        expect(find.byKey(mealsProfilePurgeKey), findsNothing);
      });

      testWidgets('cancel deletes nothing', (tester) async {
        await pump(
          tester,
          location: mealsPersonRoute('p1'),
          seed: [(_person('p1', 'Người A'), 'u1')],
        );
        await openDialog(tester);
        await tester.tap(find.text(vi.commonCancel));
        await tester.pumpAndSettle();
        expect(stored(), contains('p1'));
      });

      testWidgets('offline: an error snackbar and the profile stays', (
        tester,
      ) async {
        await pump(
          tester,
          location: mealsPersonRoute('p1'),
          seed: [(_person('p1', 'Người A'), 'u1')],
        );
        await openDialog(tester);
        await tester.enterText(find.byKey(mealsProfilePurgeNameKey), 'Người A');
        await tester.pump();
        backend.setOnline(online: false);
        await tester.tap(find.byKey(mealsProfilePurgeConfirmKey));
        await tester.pumpAndSettle();
        expect(
          find.text(failureMessage(vi, const NetworkRequiredFailure())),
          findsOneWidget,
        );
        expect(stored(), contains('p1'));
        expect(find.byKey(mealsProfilePurgeKey), findsOneWidget);
      });

      testWidgets('a viewer sees it only on the profile linked to them', (
        tester,
      ) async {
        await pump(
          tester,
          location: mealsPersonRoute('p1'),
          role: HouseholdRole.viewer,
          seed: [(_person('p1', 'Người A', membershipId: 'm1'), 'u1')],
        );
        expect(find.byKey(mealsProfilePurgeKey), findsOneWidget);
        expect(find.byKey(mealsProfileDeleteKey), findsNothing);
      });

      testWidgets('a viewer does not see it on another profile', (
        tester,
      ) async {
        await pump(
          tester,
          location: mealsPersonRoute('p1'),
          role: HouseholdRole.viewer,
          seed: [(_person('p1', 'Người A', membershipId: 'm-lan'), 'u2')],
        );
        expect(find.byKey(mealsProfilePurgeKey), findsNothing);
      });
    });

    testWidgets('a profile that is gone says so', (tester) async {
      await pump(tester, location: mealsPersonRoute('nope'));
      expect(find.byKey(mealsProfileGoneKey), findsOneWidget);
    });

    testWidgets('a new stretch needs a weigh-in and takes its day and weight', (
      tester,
    ) async {
      await pump(
        tester,
        location: mealsPersonRoute('p1'),
        seed: [(_person('p1', 'Người A'), 'u1')],
      );
      expect(find.byKey(mealsProfileNewStretchKey), findsNothing);

      await backend
          .writer(const NutritionScope(householdId: testHouseholdId, uid: 'u1'))
          .write([
            WeightChange.create(
              WeightEntry(
                id: 'w1',
                profileId: 'p1',
                occurredOn: CalendarDay(2026, 12, 10),
                weightKg: 62.5,
                editedAt: DateTime.utc(2026, 12, 10),
              ),
            ),
          ]);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(mealsProfileNewStretchKey));
      await tester.tap(find.byKey(mealsProfileNewStretchKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(mealsProfileNewStretchConfirmKey));
      await tester.pumpAndSettle();
      expect(stored()['p1']!['start_weight_kg'], 62.5);
      expect(stored()['p1']!['plan_start_on'], '2026-12-10');
    });

    testWidgets('a viewer cannot save', (tester) async {
      await pump(
        tester,
        location: mealsPersonRoute('p1'),
        role: HouseholdRole.viewer,
        seed: [(_person('p1', 'Người A'), 'u1')],
      );
      expect(save(tester).onPressed, isNull);
      expect(find.byKey(mealsProfileDeleteKey), findsNothing);
    });
  });

  group('the Cá nhân tab', () {
    testWidgets('shows the Mục tiêu, weight, deficit and weekly cards', (
      tester,
    ) async {
      await pump(
        tester,
        location: AppRoutes.mealsMe,
        seed: [(_person('p1', 'Người A'), 'u1')],
      );
      expect(find.byKey(mealsTargetsCardKey), findsOneWidget);
      expect(find.byKey(mealsTargetsDailyKey), findsOneWidget);
      expect(find.byKey(mealsWeightCardKey), findsOneWidget);
      expect(find.byKey(mealsDeficitCardKey), findsOneWidget);
      expect(find.byKey(mealsWeekTableKey), findsOneWidget);
      expect(find.byKey(mealsEmptyKey), findsNothing);
      expect(find.byKey(mealsTargetsEditKey), findsOneWidget);
      expect(find.byKey(mealsPeopleAddKey), findsOneWidget);
    });

    testWidgets('the edit button opens the form of that profile', (
      tester,
    ) async {
      await pump(
        tester,
        location: AppRoutes.mealsMe,
        seed: [(_person('p1', 'Người A'), 'u1')],
      );
      await tester.tap(find.byKey(mealsTargetsEditKey));
      await tester.pumpAndSettle();
      expect(currentPath(router), mealsPersonRoute('p1'));
      expect(find.byType(NutritionProfileFormScreen), findsOneWidget);
    });

    testWidgets('a viewer reads the card with no edit buttons', (tester) async {
      await pump(
        tester,
        location: AppRoutes.mealsMe,
        role: HouseholdRole.viewer,
        seed: [(_person('p1', 'Người A'), 'u1')],
      );
      expect(find.byKey(mealsTargetsCardKey), findsOneWidget);
      expect(find.byKey(mealsTargetsEditKey), findsNothing);
      expect(find.byKey(mealsPeopleAddKey), findsNothing);
    });

    testWidgets('a locked recorder has no edit buttons either', (tester) async {
      await pump(
        tester,
        location: AppRoutes.mealsMe,
        role: HouseholdRole.editor,
        writeLocked: true,
        seed: [(_person('p1', 'Người A'), 'u1')],
      );
      expect(find.byKey(mealsTargetsCardKey), findsOneWidget);
      expect(find.byKey(mealsTargetsEditKey), findsNothing);
      expect(find.byKey(mealsPeopleAddKey), findsNothing);
    });

    testWidgets('with no profile the empty state stays', (tester) async {
      await pump(tester, location: AppRoutes.mealsMe);
      expect(find.byKey(mealsEmptyKey), findsOneWidget);
      expect(find.byKey(mealsTargetsCardKey), findsNothing);
    });

    testWidgets('with several people a chooser switches the card', (
      tester,
    ) async {
      await pump(
        tester,
        location: AppRoutes.mealsMe,
        seed: [
          (_person('p1', 'An'), 'u1'),
          (_person('p2', 'Bình', goal: 50), 'u1'),
        ],
      );
      final first = tester
          .widget<TargetRow>(find.byKey(mealsTargetsDailyKey))
          .value;
      await tester.tap(find.byKey(const ValueKey('meals-person-p2')));
      await tester.pumpAndSettle();
      final second = tester
          .widget<TargetRow>(find.byKey(mealsTargetsDailyKey))
          .value;
      expect(second, isNot(first));
    });

    testWidgets('the expanded window shows it without overflow', (
      tester,
    ) async {
      await pump(
        tester,
        location: AppRoutes.mealsMe,
        size: expandedSize,
        seed: [(_person('p1', 'An'), 'u1')],
      );
      expect(tester.takeException(), isNull);
      expect(find.byKey(mealsTargetsCardKey), findsOneWidget);
    });
  });

  group('the sheet for a linked member', () {
    testWidgets('shows once when someone else made the profile', (
      tester,
    ) async {
      await pump(
        tester,
        location: AppRoutes.meals,
        seed: [(_person('p1', 'Người A', membershipId: 'm1'), 'other')],
      );
      expect(find.text(vi.mealsSeenTitle), findsOneWidget);
      await tester.tap(find.byKey(mealsSeenGotItKey));
      await tester.pumpAndSettle();
      expect(find.text(vi.mealsSeenTitle), findsNothing);

      // Back on the module, it is not shown again on this device.
      router.go('/household');
      await tester.pumpAndSettle();
      router.go(AppRoutes.meals);
      await tester.pumpAndSettle();
      expect(find.text(vi.mealsSeenTitle), findsNothing);
    });

    testWidgets('"Xem hồ sơ" opens the Cá nhân tab on that profile', (
      tester,
    ) async {
      await pump(
        tester,
        location: AppRoutes.meals,
        seed: [
          (_person('p0', 'An'), 'u1'),
          (_person('p1', 'Bình', membershipId: 'm1'), 'other'),
        ],
      );
      await tester.tap(find.byKey(mealsSeenViewKey));
      await tester.pumpAndSettle();
      expect(currentPath(router), AppRoutes.mealsMe);
      expect(find.byKey(mealsTargetsCardKey), findsOneWidget);
    });

    testWidgets('does not show for a profile the member made', (tester) async {
      await pump(
        tester,
        location: AppRoutes.meals,
        seed: [(_person('p1', 'Người A', membershipId: 'm1'), 'u1')],
      );
      expect(find.text(vi.mealsSeenTitle), findsNothing);
    });

    testWidgets('does not show for a profile of nobody linked to the member', (
      tester,
    ) async {
      await pump(
        tester,
        location: AppRoutes.meals,
        seed: [(_person('p1', 'Người A'), 'other')],
      );
      expect(find.text(vi.mealsSeenTitle), findsNothing);
    });
  });

  group('S70 restore list', () {
    testWidgets('lists a deleted profile and restores it', (tester) async {
      await pump(
        tester,
        location: AppRoutes.mealsSettings,
        seed: [(_person('p1', 'Người A'), 'u1')],
      );
      expect(find.byKey(mealsDeletedProfilesKey), findsNothing);
      await backend
          .writer(const NutritionScope(householdId: testHouseholdId, uid: 'u1'))
          .write([
            ProfileChange.delete(
              _person('p1', 'Người A').copyWith(editedAt: DateTime.now()),
            ),
          ]);
      await tester.pumpAndSettle();
      expect(find.byKey(mealsDeletedProfilesKey), findsOneWidget);

      await tester.tap(find.byKey(mealsRestoreKey('p1')));
      await tester.pumpAndSettle();
      expect(find.byKey(mealsDeletedProfilesKey), findsNothing);
      expect(stored()['p1']!['deleted_at'], isNull);
      expect(find.byType(NutritionSettingsBody), findsOneWidget);
    });
  });

  group('text size', () {
    testWidgets('the form and the card do not overflow at 200%', (
      tester,
    ) async {
      await pump(
        tester,
        location: AppRoutes.mealsNewPerson,
        size: const Size(320, 4000),
        textScale: 2,
      );
      await fillValid(tester);
      expect(tester.takeException(), isNull);
      router.go(AppRoutes.mealsMe);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('the card does not overflow at 200%', (tester) async {
      await pump(
        tester,
        location: AppRoutes.mealsMe,
        size: const Size(320, 800),
        textScale: 2,
        seed: [(_person('p1', 'Người A'), 'u1')],
      );
      expect(find.byKey(mealsTargetsCardKey), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
