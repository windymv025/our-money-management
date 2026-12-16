import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/app.dart' show fallbackLocale;
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart';
import 'package:our_money/data/memory/memory_plan_entitlements_repository.dart';
import 'package:our_money/domain/announcements/announcement.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart';
import 'package:our_money/domain/plan/effective_plan.dart';
import 'package:our_money/domain/plan/plan_entitlement.dart';
import 'package:our_money/domain/plan/plan_ports.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/household/household_settings_screen.dart';
import 'package:our_money/presentation/plan/household_plan_row.dart';
import 'package:our_money/presentation/plan/plan_screen.dart';

import '../../support/fake_connectivity_service.dart';
import '../../support/fake_household_repository.dart';
import '../../support/shell_harness.dart';

const String _otherId = '019a0000-0000-7000-8000-000000000000';
const String _viewerId = '018a0000-0000-7000-8000-000000000000';

class _FakePlanReader implements PlanReader {
  new(this.plan);

  final EffectivePlan plan;

  @override
  Stream<EffectivePlan> watchPlan(String householdId) => Stream.value(plan);

  @override
  Stream<HouseholdPlanTier> watch(String householdId) =>
      Stream.value(householdPlanTierOf(plan));
}

PlanEntitlement _entitlement(
  String id, {
  PlanSourceKind kind = PlanSourceKind.grant,
  PlanTier tier = PlanTier.premium,
  String? appliedTo,
  DateTime? expiresAt,
  DateTime? revokedAt,
}) => PlanEntitlement(
  id: id,
  kind: kind,
  tier: tier,
  appliedHouseholdId: appliedTo,
  startsAt: null,
  expiresAt: expiresAt,
  revokedAt: revokedAt,
);

void main() {
  late AppLocalizations vi;

  setUpAll(() async {
    vi = await AppLocalizations.delegate.load(fallbackLocale);
  });

  Future<MemoryPlanEntitlementsRepository> pump(
    WidgetTester tester, {
    String? location,
    List<PlanEntitlement> entitlements = const [],
    EffectivePlan plan = EffectivePlan.free,
    bool enabled = true,
    bool offline = false,
    double textScale = 1,
    Brightness brightness = Brightness.light,
    MemoryPlanEntitlementsRepository? repository,
  }) async {
    final fake = repository ?? MemoryPlanEntitlementsRepository(entitlements);
    final main = testHousehold();
    final households = FakeHouseholdRepository.owner(main)
      ..emit([
        main,
        testHousehold(
          id: _otherId,
          name: 'Nhà Ngoại',
          role: HouseholdRole.editor,
        ),
        testHousehold(
          id: _viewerId,
          name: 'Nhà Bạn',
          role: HouseholdRole.viewer,
        ),
      ]);
    await pumpShell(
      tester,
      location: location ?? AppRoutes.plan,
      textScale: textScale,
      brightness: brightness,
      households: households,
      connectivity: offline ? FakeConnectivityService.offline() : null,
      overrides: [
        planSourceEnabledProvider.overrideWithValue(enabled),
        planReaderProvider.overrideWithValue(_FakePlanReader(plan)),
        planEntitlementsRepositoryProvider.overrideWithValue(fake),
      ],
    );
    return fake;
  }

  Finder byKey(Key key) => find.byKey(key);

  testWidgets('a household without a source is Free with an empty list', (
    tester,
  ) async {
    await pump(tester);

    expect(find.text(vi.planScreenTitle), findsWidgets);
    expect(find.text(vi.planTierFree), findsOneWidget);
    expect(find.text(vi.planFreeHelper), findsOneWidget);
    expect(find.text(vi.planOwnedHeading), findsOneWidget);
    expect(byKey(planEmptyKey), findsOneWidget);
  });

  testWidgets('shows the tier, source and lifetime of the household plan', (
    tester,
  ) async {
    await pump(
      tester,
      plan: const EffectivePlan(
        tier: PlanTier.aiUltraPlus,
        source: PlanSourceKind.grant,
      ),
    );

    expect(find.text(vi.planTierAiUltraPlus), findsOneWidget);
    expect(
      find.text('${vi.planSourceGrant} · ${vi.planLifetime}'),
      findsOneWidget,
    );
  });

  testWidgets('lists each source with its state', (tester) async {
    await pump(
      tester,
      entitlements: [
        _entitlement('unapplied', expiresAt: DateTime.utc(2027, 3)),
        _entitlement(
          'here',
          kind: PlanSourceKind.promo,
          appliedTo: testHouseholdId,
        ),
        _entitlement('elsewhere', appliedTo: _otherId),
        _entitlement('expired', expiresAt: DateTime.utc(2026, 11)),
        _entitlement('revoked', revokedAt: DateTime.utc(2026, 11)),
      ],
    );

    String statusOf(String id) => find
        .descendant(
          of: byKey(planEntitlementKey(id)),
          matching: find.textContaining(RegExp('Chưa|Đang|Đã')),
        )
        .evaluate()
        .map((e) => (e.widget as Text).data!)
        .first;
    expect(statusOf('unapplied'), vi.planStatusUnapplied);
    expect(statusOf('here'), vi.planStatusAppliedHere);
    expect(statusOf('elsewhere'), vi.planStatusAppliedTo('Nhà Ngoại'));
    expect(statusOf('expired'), vi.planStatusExpired);
    expect(statusOf('revoked'), vi.planStatusRevoked);

    // A revoked source says so, with the support hint, and cannot be applied.
    expect(
      find.descendant(
        of: byKey(planEntitlementKey('revoked')),
        matching: find.textContaining(vi.planRevokedHint),
      ),
      findsOneWidget,
    );
    for (final id in ['revoked', 'expired']) {
      expect(byKey(planApplyKey(id)), findsNothing);
    }
    for (final id in ['unapplied', 'here', 'elsewhere']) {
      expect(byKey(planApplyKey(id)), findsOneWidget);
    }
  });

  testWidgets('applies a source to the household chosen in the sheet', (
    tester,
  ) async {
    final repository = await pump(
      tester,
      entitlements: [_entitlement('gift', appliedTo: testHouseholdId)],
    );

    await tester.tap(byKey(planApplyKey('gift')));
    await tester.pumpAndSettle();

    // Only the households where the user is the owner or a recorder.
    expect(byKey(planApplyChoiceKey(testHouseholdId)), findsOneWidget);
    expect(byKey(planApplyChoiceKey(_otherId)), findsOneWidget);
    expect(byKey(planApplyChoiceKey(_viewerId)), findsNothing);

    await tester.tap(byKey(planApplyChoiceKey(_otherId)));
    await tester.pumpAndSettle();

    expect(repository.applied, [('gift', _otherId)]);
    expect(find.text(vi.planAppliedMessage), findsOneWidget);
  });

  testWidgets('choosing the household it already applies to does nothing', (
    tester,
  ) async {
    final repository = await pump(
      tester,
      entitlements: [_entitlement('gift', appliedTo: testHouseholdId)],
    );

    await tester.tap(byKey(planApplyKey('gift')));
    await tester.pumpAndSettle();
    await tester.tap(byKey(planApplyChoiceKey(testHouseholdId)));
    await tester.pumpAndSettle();

    expect(repository.applied, isEmpty);
  });

  testWidgets('a refused apply shows the failure', (tester) async {
    final repository = MemoryPlanEntitlementsRepository([_entitlement('gift')])
      ..applyResult = const Err(ConflictFailure());
    await pump(tester, repository: repository);

    await tester.tap(byKey(planApplyKey('gift')));
    await tester.pumpAndSettle();
    await tester.tap(byKey(planApplyChoiceKey(_otherId)));
    await tester.pumpAndSettle();

    expect(find.text(vi.failureConflict), findsOneWidget);
  });

  testWidgets('offline the apply button is disabled and says "Cần mạng"', (
    tester,
  ) async {
    final repository = await pump(
      tester,
      entitlements: [_entitlement('gift')],
      offline: true,
    );

    final button = find.descendant(
      of: byKey(planApplyKey('gift')),
      matching: find.text(vi.planApplyOffline),
    );
    expect(button, findsOneWidget);
    await tester.tap(byKey(planApplyKey('gift')), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(byKey(planApplyChoiceKey(_otherId)), findsNothing);
    expect(repository.applied, isEmpty);
  });

  testWidgets('the apply button is a button for a screen reader', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, entitlements: [_entitlement('gift')]);

    final node = tester.getSemantics(byKey(planApplyKey('gift')));
    expect(node.label, contains(vi.planApplyButton));
    expect(node.flagsCollection.isButton, isTrue);
    expect(node.flagsCollection.isEnabled, Tristate.isTrue);
    semantics.dispose();
  });

  testWidgets('holds at 200% text', (tester) async {
    await pump(
      tester,
      textScale: 2,
      plan: const EffectivePlan(
        tier: PlanTier.premium,
        source: PlanSourceKind.promo,
      ),
      entitlements: [
        _entitlement('gift', expiresAt: DateTime.utc(2027, 3)),
        _entitlement('revoked', revokedAt: DateTime.utc(2026, 11)),
      ],
    );

    expect(tester.takeException(), isNull);
    expect(byKey(planApplyKey('gift')), findsOneWidget);
  });

  testWidgets('S23 shows the plan row only when plans are on', (tester) async {
    await pump(
      tester,
      location: '/household/household-settings',
      plan: const EffectivePlan(
        tier: PlanTier.premium,
        source: PlanSourceKind.store,
      ),
    );

    expect(byKey(householdPlanRowKey), findsOneWidget);
    expect(
      tester
          .widget<Text>(byKey(const ValueKey('household-settings-plan-value')))
          .data,
      vi.planTierPremium,
    );
    expect(byKey(planCurrentKey), findsNothing);
  });

  testWidgets('S23 has no plan row while plan_source_enabled is off', (
    tester,
  ) async {
    await pump(
      tester,
      location: '/household/household-settings',
      enabled: false,
    );

    expect(byKey(householdPlanRowKey), findsNothing);
    expect(find.byType(HouseholdSettingsBody), findsOneWidget);
  });

  testWidgets('S34 opens the plan screen from its "Gói" row', (tester) async {
    await pump(tester, location: AppRoutes.settings);

    await tester.ensureVisible(byKey(const ValueKey('settings-plan')));
    await tester.tap(byKey(const ValueKey('settings-plan')));
    await tester.pumpAndSettle();

    expect(byKey(planCurrentKey), findsOneWidget);
  });

  for (final (name, brightness) in [
    ('', Brightness.light),
    ('_dark', Brightness.dark),
  ]) {
    testWidgets('S55 compact golden$name', (tester) async {
      await pump(
        tester,
        brightness: brightness,
        plan: const EffectivePlan(
          tier: PlanTier.premium,
          source: PlanSourceKind.grant,
        ),
        entitlements: [
          _entitlement('gift', appliedTo: testHouseholdId),
          _entitlement(
            'code',
            kind: PlanSourceKind.promo,
            expiresAt: DateTime.utc(2027, 3),
          ),
          _entitlement('revoked', revokedAt: DateTime.utc(2026, 11)),
        ],
      );

      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile(
          'goldens/${Platform.operatingSystem}/plan_compact$name.png',
        ),
      );
    });
  }
}
