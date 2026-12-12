// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'announcement_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The push side of the announcements on this device (Android): no topics by
/// default (web, tests); `bootstrap` overrides it on Android. Tests override
/// it.

@ProviderFor(announcementMessaging)
final announcementMessagingProvider = AnnouncementMessagingProvider._();

/// The push side of the announcements on this device (Android): no topics by
/// default (web, tests); `bootstrap` overrides it on Android. Tests override
/// it.

final class AnnouncementMessagingProvider
    extends
        $FunctionalProvider<
          AnnouncementMessaging,
          AnnouncementMessaging,
          AnnouncementMessaging
        >
    with $Provider<AnnouncementMessaging> {
  /// The push side of the announcements on this device (Android): no topics by
  /// default (web, tests); `bootstrap` overrides it on Android. Tests override
  /// it.
  AnnouncementMessagingProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'announcementMessagingProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$announcementMessagingHash();

  @$internal
  @override
  $ProviderElement<AnnouncementMessaging> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AnnouncementMessaging create(Ref ref) {
    return announcementMessaging(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AnnouncementMessaging value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AnnouncementMessaging>(value),
    );
  }
}

String _$announcementMessagingHash() =>
    r'2eced4bddbd24837b826ad29bf4633122b9ca2df';

/// The `setAnnouncementTopic` Command of the web: none by default;
/// `bootstrap` overrides it on web. Tests override it.

@ProviderFor(announcementTopicCommand)
final announcementTopicCommandProvider = AnnouncementTopicCommandProvider._();

/// The `setAnnouncementTopic` Command of the web: none by default;
/// `bootstrap` overrides it on web. Tests override it.

final class AnnouncementTopicCommandProvider
    extends
        $FunctionalProvider<
          AnnouncementTopicCommand,
          AnnouncementTopicCommand,
          AnnouncementTopicCommand
        >
    with $Provider<AnnouncementTopicCommand> {
  /// The `setAnnouncementTopic` Command of the web: none by default;
  /// `bootstrap` overrides it on web. Tests override it.
  AnnouncementTopicCommandProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'announcementTopicCommandProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$announcementTopicCommandHash();

  @$internal
  @override
  $ProviderElement<AnnouncementTopicCommand> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AnnouncementTopicCommand create(Ref ref) {
    return announcementTopicCommand(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AnnouncementTopicCommand value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AnnouncementTopicCommand>(value),
    );
  }
}

String _$announcementTopicCommandHash() =>
    r'88972d874024a5814e8553db623f715c5006cd89';

/// The service that keeps this device in its announcement topic.

@ProviderFor(announcementTopicService)
final announcementTopicServiceProvider = AnnouncementTopicServiceProvider._();

/// The service that keeps this device in its announcement topic.

final class AnnouncementTopicServiceProvider
    extends
        $FunctionalProvider<
          AnnouncementTopicService,
          AnnouncementTopicService,
          AnnouncementTopicService
        >
    with $Provider<AnnouncementTopicService> {
  /// The service that keeps this device in its announcement topic.
  AnnouncementTopicServiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'announcementTopicServiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$announcementTopicServiceHash();

  @$internal
  @override
  $ProviderElement<AnnouncementTopicService> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AnnouncementTopicService create(Ref ref) {
    return announcementTopicService(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AnnouncementTopicService value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AnnouncementTopicService>(value),
    );
  }
}

String _$announcementTopicServiceHash() =>
    r'e38ba32013beef85cbb44171ae7b419ca44a4dd8';

/// Where this device keeps the IDs of the hidden announcements: in memory by
/// default; `bootstrap` overrides it with `shared_preferences`. Tests
/// override it.

@ProviderFor(dismissedAnnouncementStore)
final dismissedAnnouncementStoreProvider =
    DismissedAnnouncementStoreProvider._();

/// Where this device keeps the IDs of the hidden announcements: in memory by
/// default; `bootstrap` overrides it with `shared_preferences`. Tests
/// override it.

final class DismissedAnnouncementStoreProvider
    extends
        $FunctionalProvider<
          DismissedAnnouncementStore,
          DismissedAnnouncementStore,
          DismissedAnnouncementStore
        >
    with $Provider<DismissedAnnouncementStore> {
  /// Where this device keeps the IDs of the hidden announcements: in memory by
  /// default; `bootstrap` overrides it with `shared_preferences`. Tests
  /// override it.
  DismissedAnnouncementStoreProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'dismissedAnnouncementStoreProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$dismissedAnnouncementStoreHash();

  @$internal
  @override
  $ProviderElement<DismissedAnnouncementStore> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  DismissedAnnouncementStore create(Ref ref) {
    return dismissedAnnouncementStore(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DismissedAnnouncementStore value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DismissedAnnouncementStore>(value),
    );
  }
}

String _$dismissedAnnouncementStoreHash() =>
    r'6e36fa5ec5742835d11f681935645d5663cf539c';

/// Where this Android device keeps "Thông báo từ OurMoney": in memory by
/// default; `bootstrap` overrides it with `shared_preferences`. Tests
/// override it.

@ProviderFor(announcementPreferenceStore)
final announcementPreferenceStoreProvider =
    AnnouncementPreferenceStoreProvider._();

/// Where this Android device keeps "Thông báo từ OurMoney": in memory by
/// default; `bootstrap` overrides it with `shared_preferences`. Tests
/// override it.

final class AnnouncementPreferenceStoreProvider
    extends
        $FunctionalProvider<
          AnnouncementPreferenceStore,
          AnnouncementPreferenceStore,
          AnnouncementPreferenceStore
        >
    with $Provider<AnnouncementPreferenceStore> {
  /// Where this Android device keeps "Thông báo từ OurMoney": in memory by
  /// default; `bootstrap` overrides it with `shared_preferences`. Tests
  /// override it.
  AnnouncementPreferenceStoreProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'announcementPreferenceStoreProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$announcementPreferenceStoreHash();

  @$internal
  @override
  $ProviderElement<AnnouncementPreferenceStore> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AnnouncementPreferenceStore create(Ref ref) {
    return announcementPreferenceStore(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AnnouncementPreferenceStore value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AnnouncementPreferenceStore>(value),
    );
  }
}

String _$announcementPreferenceStoreHash() =>
    r'6b9550e34c20c8bfae3d5b039fe66cd7ca4a4621';

/// The plan of a household: always Free before P3. Tests override it.

@ProviderFor(householdPlanReader)
final householdPlanReaderProvider = HouseholdPlanReaderProvider._();

/// The plan of a household: always Free before P3. Tests override it.

final class HouseholdPlanReaderProvider
    extends
        $FunctionalProvider<
          HouseholdPlanReader,
          HouseholdPlanReader,
          HouseholdPlanReader
        >
    with $Provider<HouseholdPlanReader> {
  /// The plan of a household: always Free before P3. Tests override it.
  HouseholdPlanReaderProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'householdPlanReaderProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$householdPlanReaderHash();

  @$internal
  @override
  $ProviderElement<HouseholdPlanReader> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  HouseholdPlanReader create(Ref ref) {
    return householdPlanReader(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HouseholdPlanReader value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HouseholdPlanReader>(value),
    );
  }
}

String _$householdPlanReaderHash() =>
    r'872f7a7e2c41bd06fcbf36e15b4be6ce6ffdc647';

/// The plan of the open household; Free while there is none or it loads.

@ProviderFor(householdPlan)
final householdPlanProvider = HouseholdPlanProvider._();

/// The plan of the open household; Free while there is none or it loads.

final class HouseholdPlanProvider
    extends
        $FunctionalProvider<
          AsyncValue<HouseholdPlanTier>,
          HouseholdPlanTier,
          Stream<HouseholdPlanTier>
        >
    with
        $FutureModifier<HouseholdPlanTier>,
        $StreamProvider<HouseholdPlanTier> {
  /// The plan of the open household; Free while there is none or it loads.
  HouseholdPlanProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'householdPlanProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$householdPlanHash();

  @$internal
  @override
  $StreamProviderElement<HouseholdPlanTier> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<HouseholdPlanTier> create(Ref ref) {
    return householdPlan(ref);
  }
}

String _$householdPlanHash() => r'48b03418de217b80db911bb67d5f4ded10f47664';

/// Whether the notifications from OurMoney are pushed to this device: the
/// setting of the device document on the web, the one kept on the device on
/// Android. On by default; loading until it is read.

@ProviderFor(announcementsEnabled)
final announcementsEnabledProvider = AnnouncementsEnabledProvider._();

/// Whether the notifications from OurMoney are pushed to this device: the
/// setting of the device document on the web, the one kept on the device on
/// Android. On by default; loading until it is read.

final class AnnouncementsEnabledProvider
    extends $FunctionalProvider<AsyncValue<bool>, bool, Stream<bool>>
    with $FutureModifier<bool>, $StreamProvider<bool> {
  /// Whether the notifications from OurMoney are pushed to this device: the
  /// setting of the device document on the web, the one kept on the device on
  /// Android. On by default; loading until it is read.
  AnnouncementsEnabledProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'announcementsEnabledProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$announcementsEnabledHash();

  @$internal
  @override
  $StreamProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<bool> create(Ref ref) {
    return announcementsEnabled(ref);
  }
}

String _$announcementsEnabledHash() =>
    r'cd20ef87a32e1b29db9c49390b7d32e1fd5e3463';

/// The hidden announcement IDs of this device, oldest first; hides one more
/// on [dismiss].

@ProviderFor(DismissedAnnouncements)
final dismissedAnnouncementsProvider = DismissedAnnouncementsProvider._();

/// The hidden announcement IDs of this device, oldest first; hides one more
/// on [dismiss].
final class DismissedAnnouncementsProvider
    extends $AsyncNotifierProvider<DismissedAnnouncements, List<String>> {
  /// The hidden announcement IDs of this device, oldest first; hides one more
  /// on [dismiss].
  DismissedAnnouncementsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'dismissedAnnouncementsProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$dismissedAnnouncementsHash();

  @$internal
  @override
  DismissedAnnouncements create() => DismissedAnnouncements();
}

String _$dismissedAnnouncementsHash() =>
    r'0439a8c29647b824b40876628112f4ec0f217ef2';

/// The hidden announcement IDs of this device, oldest first; hides one more
/// on [dismiss].

abstract class _$DismissedAnnouncements extends $AsyncNotifier<List<String>> {
  FutureOr<List<String>> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AsyncValue<List<String>>, List<String>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<List<String>>, List<String>>,
              AsyncValue<List<String>>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The last report, so the same wrong values are reported once.

@ProviderFor(reportedAnnouncement)
final reportedAnnouncementProvider = ReportedAnnouncementProvider._();

/// The last report, so the same wrong values are reported once.

final class ReportedAnnouncementProvider
    extends
        $FunctionalProvider<
          ReportedAnnouncement,
          ReportedAnnouncement,
          ReportedAnnouncement
        >
    with $Provider<ReportedAnnouncement> {
  /// The last report, so the same wrong values are reported once.
  ReportedAnnouncementProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'reportedAnnouncementProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$reportedAnnouncementHash();

  @$internal
  @override
  $ProviderElement<ReportedAnnouncement> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  ReportedAnnouncement create(Ref ref) {
    return reportedAnnouncement(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ReportedAnnouncement value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ReportedAnnouncement>(value),
    );
  }
}

String _$reportedAnnouncementHash() =>
    r'44a3e9125f9450a4b354c7fdab410253c75f433b';

/// What Remote Config says about the banner, in the language of the app. A
/// value that cannot make a banner is reported once per change, with no
/// content, and gives no banner.

@ProviderFor(announcementReading)
final announcementReadingProvider = AnnouncementReadingProvider._();

/// What Remote Config says about the banner, in the language of the app. A
/// value that cannot make a banner is reported once per change, with no
/// content, and gives no banner.

final class AnnouncementReadingProvider
    extends
        $FunctionalProvider<
          AnnouncementReading,
          AnnouncementReading,
          AnnouncementReading
        >
    with $Provider<AnnouncementReading> {
  /// What Remote Config says about the banner, in the language of the app. A
  /// value that cannot make a banner is reported once per change, with no
  /// content, and gives no banner.
  AnnouncementReadingProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'announcementReadingProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$announcementReadingHash();

  @$internal
  @override
  $ProviderElement<AnnouncementReading> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AnnouncementReading create(Ref ref) {
    return announcementReading(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AnnouncementReading value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AnnouncementReading>(value),
    );
  }
}

String _$announcementReadingHash() =>
    r'8a301b2e1b9c522b336b2e162157c3198b44a1f4';

/// The announcement the banner on Home shows now, or `null`: the reading is
/// valid, the time of the device is in its window, the plan of the household
/// is in its audience and it was not hidden on this device. Worked out again
/// each time Home is built and when the app comes back to the foreground.

@ProviderFor(announcementToShowNow)
final announcementToShowNowProvider = AnnouncementToShowNowProvider._();

/// The announcement the banner on Home shows now, or `null`: the reading is
/// valid, the time of the device is in its window, the plan of the household
/// is in its audience and it was not hidden on this device. Worked out again
/// each time Home is built and when the app comes back to the foreground.

final class AnnouncementToShowNowProvider
    extends $FunctionalProvider<Announcement?, Announcement?, Announcement?>
    with $Provider<Announcement?> {
  /// The announcement the banner on Home shows now, or `null`: the reading is
  /// valid, the time of the device is in its window, the plan of the household
  /// is in its audience and it was not hidden on this device. Worked out again
  /// each time Home is built and when the app comes back to the foreground.
  AnnouncementToShowNowProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'announcementToShowNowProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$announcementToShowNowHash();

  @$internal
  @override
  $ProviderElement<Announcement?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  Announcement? create(Ref ref) {
    return announcementToShowNow(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Announcement? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Announcement?>(value),
    );
  }
}

String _$announcementToShowNowHash() =>
    r'6879aac1aaf072a5a5c711c853726b1d3178f278';

/// The app's single [AnnouncementTracker].

@ProviderFor(announcementTracker)
final announcementTrackerProvider = AnnouncementTrackerProvider._();

/// The app's single [AnnouncementTracker].

final class AnnouncementTrackerProvider
    extends
        $FunctionalProvider<
          AnnouncementTracker,
          AnnouncementTracker,
          AnnouncementTracker
        >
    with $Provider<AnnouncementTracker> {
  /// The app's single [AnnouncementTracker].
  AnnouncementTrackerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'announcementTrackerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$announcementTrackerHash();

  @$internal
  @override
  $ProviderElement<AnnouncementTracker> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  AnnouncementTracker create(Ref ref) {
    return announcementTracker(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AnnouncementTracker value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AnnouncementTracker>(value),
    );
  }
}

String _$announcementTrackerHash() =>
    r'2c3e54fbcb3d3ab0bbe26f5ebd465fee4bd5f20c';

/// Keeps this device in the right announcement topic and the Android channel
/// made, from the sign-in, the language and the setting: on Android the
/// device subscribes itself (the topic of the language while someone is
/// signed in and the setting is on, none otherwise, so sign-out leaves it);
/// on the web, once the browser has a push token in its device document, the
/// `setAnnouncementTopic` Command does it. A call that failed (offline) runs
/// again when the connection returns or the app starts. It never asks for the
/// notification permission.
///
/// Watched by the root widget, so it lives as long as the app.

@ProviderFor(announcementTopicSync)
final announcementTopicSyncProvider = AnnouncementTopicSyncProvider._();

/// Keeps this device in the right announcement topic and the Android channel
/// made, from the sign-in, the language and the setting: on Android the
/// device subscribes itself (the topic of the language while someone is
/// signed in and the setting is on, none otherwise, so sign-out leaves it);
/// on the web, once the browser has a push token in its device document, the
/// `setAnnouncementTopic` Command does it. A call that failed (offline) runs
/// again when the connection returns or the app starts. It never asks for the
/// notification permission.
///
/// Watched by the root widget, so it lives as long as the app.

final class AnnouncementTopicSyncProvider
    extends $FunctionalProvider<void, void, void>
    with $Provider<void> {
  /// Keeps this device in the right announcement topic and the Android channel
  /// made, from the sign-in, the language and the setting: on Android the
  /// device subscribes itself (the topic of the language while someone is
  /// signed in and the setting is on, none otherwise, so sign-out leaves it);
  /// on the web, once the browser has a push token in its device document, the
  /// `setAnnouncementTopic` Command does it. A call that failed (offline) runs
  /// again when the connection returns or the app starts. It never asks for the
  /// notification permission.
  ///
  /// Watched by the root widget, so it lives as long as the app.
  AnnouncementTopicSyncProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'announcementTopicSyncProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$announcementTopicSyncHash();

  @$internal
  @override
  $ProviderElement<void> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  void create(Ref ref) {
    return announcementTopicSync(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$announcementTopicSyncHash() =>
    r'03c6908b57937c605b943de34a1a22df16bf2d58';

/// Whether the system lets the app show notifications now; refreshed after the
/// permission was asked.

@ProviderFor(announcementPermission)
final announcementPermissionProvider = AnnouncementPermissionProvider._();

/// Whether the system lets the app show notifications now; refreshed after the
/// permission was asked.

final class AnnouncementPermissionProvider
    extends $FunctionalProvider<AsyncValue<bool>, bool, FutureOr<bool>>
    with $FutureModifier<bool>, $FutureProvider<bool> {
  /// Whether the system lets the app show notifications now; refreshed after the
  /// permission was asked.
  AnnouncementPermissionProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'announcementPermissionProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$announcementPermissionHash();

  @$internal
  @override
  $FutureProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<bool> create(Ref ref) {
    return announcementPermission(ref);
  }
}

String _$announcementPermissionHash() =>
    r'deb94828372ff16b768397e665c1d83b00361021';

/// Turns "Thông báo từ OurMoney" on or off from S34 (Story 12.9).
///
/// Turning it on asks for the notification permission only when the user taps
/// the switch (never at start); a refusal leaves it off and never asks again
/// by itself. On Android the setting is kept on the device; on the web it is
/// `announcements_enabled` of the device document, and turning it on also
/// registers the browser for Web Push and saves the token, which stays while
/// the reminder or the announcements need it. Whichever way, the topic sync
/// then subscribes or leaves the topic.

@ProviderFor(AnnouncementController)
final announcementControllerProvider = AnnouncementControllerProvider._();

/// Turns "Thông báo từ OurMoney" on or off from S34 (Story 12.9).
///
/// Turning it on asks for the notification permission only when the user taps
/// the switch (never at start); a refusal leaves it off and never asks again
/// by itself. On Android the setting is kept on the device; on the web it is
/// `announcements_enabled` of the device document, and turning it on also
/// registers the browser for Web Push and saves the token, which stays while
/// the reminder or the announcements need it. Whichever way, the topic sync
/// then subscribes or leaves the topic.
final class AnnouncementControllerProvider
    extends $NotifierProvider<AnnouncementController, AnnouncementUiState> {
  /// Turns "Thông báo từ OurMoney" on or off from S34 (Story 12.9).
  ///
  /// Turning it on asks for the notification permission only when the user taps
  /// the switch (never at start); a refusal leaves it off and never asks again
  /// by itself. On Android the setting is kept on the device; on the web it is
  /// `announcements_enabled` of the device document, and turning it on also
  /// registers the browser for Web Push and saves the token, which stays while
  /// the reminder or the announcements need it. Whichever way, the topic sync
  /// then subscribes or leaves the topic.
  AnnouncementControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'announcementControllerProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$announcementControllerHash();

  @$internal
  @override
  AnnouncementController create() => AnnouncementController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AnnouncementUiState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AnnouncementUiState>(value),
    );
  }
}

String _$announcementControllerHash() =>
    r'1c9eb0aeb067add295458bdf5123002ccd64fe1a';

/// Turns "Thông báo từ OurMoney" on or off from S34 (Story 12.9).
///
/// Turning it on asks for the notification permission only when the user taps
/// the switch (never at start); a refusal leaves it off and never asks again
/// by itself. On Android the setting is kept on the device; on the web it is
/// `announcements_enabled` of the device document, and turning it on also
/// registers the browser for Web Push and saves the token, which stays while
/// the reminder or the announcements need it. Whichever way, the topic sync
/// then subscribes or leaves the topic.

abstract class _$AnnouncementController extends $Notifier<AnnouncementUiState> {
  AnnouncementUiState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AnnouncementUiState, AnnouncementUiState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AnnouncementUiState, AnnouncementUiState>,
              AnnouncementUiState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
