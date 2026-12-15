import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/app/router.dart' show AppRoutes;
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/household.dart' show MemberStatus;
import 'package:our_money/domain/household/household_member.dart';
import 'package:our_money/domain/household/permissions.dart';
import 'package:our_money/domain/nutrition/energy_plan.dart';
import 'package:our_money/domain/nutrition/nutrition_profile.dart';
import 'package:our_money/domain/nutrition/profile_rules.dart';
import 'package:our_money/domain/nutrition/profile_use_cases.dart';
import 'package:our_money/domain/period/calendar_day.dart';
import 'package:our_money/domain/period/day_format.dart';
import 'package:our_money/l10n/gen/app_localizations.dart';
import 'package:our_money/presentation/auth/account_deletion_controller.dart'
    show membersOfHouseholdProvider;
import 'package:our_money/presentation/common/confirm_dialog.dart';
import 'package:our_money/presentation/common/danger_zone.dart';
import 'package:our_money/presentation/common/empty_state.dart';
import 'package:our_money/presentation/common/failure_message.dart';
import 'package:our_money/presentation/common/field_error.dart';
import 'package:our_money/presentation/common/tonal_button.dart';
import 'package:our_money/presentation/common/write_access_gate.dart';
import 'package:our_money/presentation/nutrition/nutrition_format.dart';
import 'package:our_money/presentation/nutrition/nutrition_profile_purge_dialog.dart';
import 'package:our_money/presentation/nutrition/nutrition_providers.dart';
import 'package:our_money/presentation/nutrition/nutrition_targets_card.dart';
import 'package:our_money/presentation/record/record_fields.dart';
import 'package:our_money/presentation/shell/app_destination.dart';
import 'package:our_money/presentation/shell/destination_page.dart';
import 'package:our_money/presentation/shell/window_class.dart';
import 'package:our_money/presentation/theme/app_theme.dart';
import 'package:our_money/presentation/theme/app_typography.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// Key of the field of [name] (`name`, `age`, `height`, `start-weight`,
/// `goal-weight`, `plan-weeks`, `min-kcal`, `tolerance`, `protein`, `fat`).
ValueKey<String> mealsProfileFieldKey(String name) =>
    ValueKey('meals-profile-$name');

/// Key of the error line under the field [name].
ValueKey<String> mealsProfileErrorKey(String name) =>
    ValueKey('meals-profile-$name-error');

/// Key of the chip of the sex [wireName].
ValueKey<String> mealsProfileSexKey(String wireName) =>
    ValueKey('meals-profile-sex-$wireName');

/// Key of the chip of the activity level [wireName].
ValueKey<String> mealsProfileActivityKey(String wireName) =>
    ValueKey('meals-profile-activity-$wireName');

/// Key of the consent checkbox.
const ValueKey<String> mealsProfileConsentKey = ValueKey(
  'meals-profile-consent',
);

/// Key of the "Đây là hồ sơ của tôi" switch.
const ValueKey<String> mealsProfileLinkKey = ValueKey('meals-profile-link');

/// Key of the start day field.
const ValueKey<String> mealsProfileStartDayKey = ValueKey(
  'meals-profile-start-day',
);

/// Key of the "Lưu" button.
const ValueKey<String> mealsProfileSaveKey = ValueKey('meals-profile-save');

/// Key of the line "Cần mạng để lập hồ sơ".
const ValueKey<String> mealsProfileOfflineKey = ValueKey(
  'meals-profile-offline',
);

/// Key of the "Xoá hồ sơ" button of the danger zone.
const ValueKey<String> mealsProfileDeleteKey = ValueKey('meals-profile-delete');

/// Key of the "Xoá hẳn hồ sơ và dữ liệu" button of the danger zone.
const ValueKey<String> mealsProfilePurgeKey = ValueKey('meals-profile-purge');

/// Key of the confirm button of the delete dialog.
const ValueKey<String> mealsProfileDeleteConfirmKey = ValueKey(
  'meals-profile-delete-confirm',
);

/// Key of the "Bắt đầu chặng mới" button.
const ValueKey<String> mealsProfileNewStretchKey = ValueKey(
  'meals-profile-new-stretch',
);

/// Key of the confirm button of the new stretch dialog.
const ValueKey<String> mealsProfileNewStretchConfirmKey = ValueKey(
  'meals-profile-new-stretch-confirm',
);

/// Key of the state shown when the profile is gone.
const ValueKey<String> mealsProfileGoneKey = ValueKey('meals-profile-gone');

/// Key of the line that says the household has the most profiles.
const ValueKey<String> mealsProfileLimitKey = ValueKey('meals-profile-limit');

/// S66, the form of a nutrition profile (UX-DR519, FR-73): create one when
/// [profileId] is `null`, otherwise edit that profile.
///
/// Creating needs the network and the consent of the person: the "Lưu"
/// button is off until the box is ticked and while offline; the use case
/// records the `nutrition_profile` consent first and the profile carries its
/// ID. Editing works offline. Ranges are those of AD-35; an error shows in
/// place and nothing is written. A live preview of the ★ target follows the
/// numbers. Editing adds "Bắt đầu chặng mới" (when a weigh-in exists) and the
/// danger zone "Xoá hồ sơ" (soft delete, undo in a snackbar).
class NutritionProfileFormScreen extends ConsumerStatefulWidget {
  /// Creates the form for a new profile, or for the profile [profileId].
  const new({super.key, this.profileId});

  /// The profile edited, or `null` to create one.
  final String? profileId;

  @override
  ConsumerState<NutritionProfileFormScreen> createState() =>
      _NutritionProfileFormScreenState();
}

class _NutritionProfileFormScreenState
    extends ConsumerState<NutritionProfileFormScreen> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _age = TextEditingController();
  final TextEditingController _height = TextEditingController();
  final TextEditingController _startWeight = TextEditingController();
  final TextEditingController _goalWeight = TextEditingController();
  final TextEditingController _planWeeks = TextEditingController(text: '12');
  final TextEditingController _minKcal = TextEditingController();
  final TextEditingController _tolerance = TextEditingController(text: '10');
  final TextEditingController _protein = TextEditingController(text: '1.6');
  final TextEditingController _fat = TextEditingController(text: '25');
  NutritionSex? _sex;
  NutritionActivity _activity = NutritionActivity.moderate;
  CalendarDay _startOn = CalendarDay(1970, 1, 1);
  String? _linkedMembershipId;
  bool _consent = false;
  bool _busy = false;
  bool _showErrors = false;
  bool _canWrite = false;
  bool _closing = false;
  NutritionProfile? _stored;
  String? _initial;
  bool _loaded = false;

  bool get _editing => widget.profileId != null;

  List<TextEditingController> get _controllers => [
    _name,
    _age,
    _height,
    _startWeight,
    _goalWeight,
    _planWeeks,
    _minKcal,
    _tolerance,
    _protein,
    _fat,
  ];

  @override
  void initState() {
    super.initState();
    for (final controller in _controllers) {
      controller.addListener(_changed);
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  String get _signature => [
    for (final controller in _controllers) controller.text,
    _sex,
    _activity,
    _startOn,
    _linkedMembershipId,
  ].join('|');

  bool get _dirty => _loaded && _initial != _signature;

  static String _plain(double value) =>
      value == value.roundToDouble() ? '${value.round()}' : '$value';

  /// Fills the form once: from [profile] when editing, otherwise from the
  /// defaults and today.
  void _load(NutritionProfile? profile) {
    _loaded = true;
    if (profile == null) {
      _startOn = CalendarDay.localDateOf(ref.read(appClockProvider)());
    } else {
      _stored = profile;
      _name.text = profile.displayName;
      _sex = profile.sex;
      _age.text = '${profile.age}';
      _height.text = _plain(profile.heightCm);
      _startWeight.text = _plain(profile.startWeightKg);
      _goalWeight.text = _plain(profile.goalWeightKg);
      _planWeeks.text = '${profile.planWeeks}';
      _activity = profile.activity;
      _startOn = profile.planStartOn;
      _minKcal.text = profile.minKcalOverride == null
          ? ''
          : _plain(profile.minKcalOverride!);
      _tolerance.text = _plain(profile.tolerancePct);
      _protein.text = _plain(profile.proteinGPerKg);
      _fat.text = _plain(profile.fatPct);
    }
    _initial = _signature;
  }

  static double? _parse(String text) =>
      double.tryParse(text.trim().replaceAll(',', '.'));

  /// The profile typed, or `null` while any field is empty or out of range.
  NutritionProfile? _draft() {
    final sex = _sex;
    final age = int.tryParse(_age.text.trim());
    final height = _parse(_height.text);
    final startWeight = _parse(_startWeight.text);
    final goalWeight = _parse(_goalWeight.text);
    final planWeeks = int.tryParse(_planWeeks.text.trim());
    final tolerance = _parse(_tolerance.text);
    final protein = _parse(_protein.text);
    final fat = _parse(_fat.text);
    final minKcalText = _minKcal.text.trim();
    final minKcal = minKcalText.isEmpty ? null : _parse(minKcalText);
    if (sex == null ||
        age == null ||
        height == null ||
        startWeight == null ||
        goalWeight == null ||
        planWeeks == null ||
        tolerance == null ||
        protein == null ||
        fat == null ||
        (minKcalText.isNotEmpty && minKcal == null)) {
      return null;
    }
    final stored = _stored;
    final profile = NutritionProfile(
      id: stored?.id ?? 'draft',
      displayName: _name.text.trim(),
      sex: sex,
      age: age,
      heightCm: height,
      startWeightKg: startWeight,
      activity: _activity,
      planStartOn: _startOn,
      goalWeightKg: goalWeight,
      planWeeks: planWeeks,
      tolerancePct: tolerance,
      proteinGPerKg: protein,
      fatPct: fat,
      consentId: stored?.consentId ?? '',
      editedAt: ref.read(appClockProvider)(),
      membershipId: stored != null ? stored.membershipId : _linkedMembershipId,
      minKcalOverride: minKcal,
    );
    return profileIssues(profile).isEmpty ? profile : null;
  }

  Future<void> _close() async {
    if (_closing) return;
    if (_dirty) {
      final l10n = AppLocalizations.of(context);
      final discard = await showDialog<bool>(
        context: context,
        builder: (context) => ConfirmDialog(
          title: l10n.discardChangesTitle,
          body: l10n.discardChangesBody,
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(l10n.discardChangesKeepEditing),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(l10n.discardChangesDiscard),
            ),
          ],
        ),
      );
      if (discard != true || !mounted) return;
    }
    _leave();
  }

  void _leave() {
    _closing = true;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.mealsMe);
    }
  }

  void _showFailure(Failure failure) {
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(failureMessage(l10n, failure))));
  }

  Future<void> _pickDay() async {
    final first = DateTime(2000);
    final last = DateTime(2100, 12, 31);
    var initial = DateTime(_startOn.year, _startOn.month, _startOn.day);
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(last)) initial = last;
    final day = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
    );
    if (!mounted || day == null) return;
    setState(() => _startOn = CalendarDay(day.year, day.month, day.day));
  }

  Future<void> _save() async {
    if (_busy || _closing || !_canWrite) return;
    final draft = _draft();
    if (draft == null || _sex == null) {
      setState(() => _showErrors = true);
      return;
    }
    final useCases = ref.read(nutritionProfileUseCasesProvider);
    if (useCases == null) {
      _showFailure(const NotFoundFailure());
      return;
    }
    final stored = _stored;
    final Future<Result<NutritionProfile, Failure>> pending;
    if (stored != null) {
      pending = useCases.update(stored, draft);
    } else {
      final consent = ref.read(consentStateProvider).value;
      if (consent == null) return;
      pending = useCases.create(
        draft,
        existing:
            readyNutrition(ref.read(nutritionStateProvider))?.profiles.values ??
            const [],
        ownMembershipId: ref.read(ownMembershipIdProvider),
        policyVersion: consent.policy.version,
        locale: Localizations.localeOf(context).languageCode,
      );
    }
    setState(() => _busy = true);
    final result = await pending;
    if (!mounted) return;
    switch (result) {
      case Ok(:final value):
        _closing = true;
        if (stored == null) {
          ref.read(selectedMealsProfileProvider.notifier).select(value.id);
          context.go(AppRoutes.mealsMe);
        } else if (context.canPop()) {
          context.pop();
        } else {
          context.go(AppRoutes.mealsMe);
        }
      case Err(:final error):
        setState(() => _busy = false);
        _showFailure(error);
    }
  }

  Future<void> _startNewStretch() async {
    final stored = _stored;
    final latest = stored == null
        ? null
        : ref.read(latestWeighInOfProvider(stored.id));
    if (stored == null || latest == null || _busy || !_canWrite) return;
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => ConfirmDialog(
        title: l10n.mealsProfileNewStretchTitle,
        body: l10n.mealsProfileNewStretchBody,
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            key: mealsProfileNewStretchConfirmKey,
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.mealsProfileNewStretchConfirm),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final useCases = ref.read(nutritionProfileUseCasesProvider);
    if (useCases == null) {
      _showFailure(const NotFoundFailure());
      return;
    }
    setState(() => _busy = true);
    final result = await useCases.startNewStretch(stored, latest);
    if (!mounted) return;
    switch (result) {
      case Ok():
        _leave();
      case Err(:final error):
        setState(() => _busy = false);
        _showFailure(error);
    }
  }

  Future<void> _delete() async {
    final stored = _stored;
    if (stored == null || _busy || _closing || !_canWrite) return;
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => ConfirmDialog(
        title: l10n.mealsProfileDeleteTitle,
        body: l10n.mealsProfileDeleteBody,
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            key: mealsProfileDeleteConfirmKey,
            style: TextButton.styleFrom(foregroundColor: colors.error),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final useCases = ref.read(nutritionProfileUseCasesProvider);
    if (useCases == null) {
      _showFailure(const NotFoundFailure());
      return;
    }
    // The form is gone when Undo is tapped: keep what that needs.
    final container = ProviderScope.containerOf(context);
    setState(() => _busy = true);
    final result = await useCases.delete(stored);
    if (!mounted) return;
    switch (result) {
      case Ok(:final value):
        _closing = true;
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(l10n.mealsProfileDeleted),
              action: SnackBarAction(
                label: l10n.mealsProfileUndo,
                onPressed: () => unawaited(
                  _undoDelete(container, messenger, l10n, useCases, value),
                ),
              ),
            ),
          );
        _leave();
      case Err(:final error):
        setState(() => _busy = false);
        _showFailure(error);
    }
  }

  /// Deletes the profile and its data for good after the name is typed
  /// (Story 23.4). The server decides who may; the button shows for the owner
  /// and the member the profile is linked to.
  Future<void> _purge() async {
    final stored = _stored;
    if (stored == null || _busy || _closing) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) =>
          NutritionProfilePurgeDialog(profileName: stored.displayName),
    );
    if (confirmed != true || !mounted) return;
    final useCases = ref.read(nutritionProfileUseCasesProvider);
    if (useCases == null) {
      _showFailure(const NotFoundFailure());
      return;
    }
    // Closing first, so the "profile is gone" view does not flash when the
    // store drops the profile before this call returns.
    _closing = true;
    setState(() => _busy = true);
    final result = await useCases.purge(stored);
    if (!mounted) return;
    switch (result) {
      case Ok():
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(l10n.mealsProfilePurged)));
        _leave();
      case Err(:final error):
        _closing = false;
        setState(() => _busy = false);
        _showFailure(error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final id = widget.profileId;
    final loaded = ref.watch(nutritionLoadedProvider);
    final stored = id == null ? null : ref.watch(nutritionProfileProvider(id));
    final Widget Function(BuildContext, EdgeInsets) body;
    if (!loaded) {
      body = (context, padding) =>
          const Center(child: CircularProgressIndicator());
    } else if (id != null &&
        !_loaded &&
        (stored == null || stored.deletedAt != null)) {
      body = (context, padding) => EmptyState(
        key: mealsProfileGoneKey,
        icon: AppDestination.meals.icon,
        title: l10n.mealsProfileGoneTitle,
        body: l10n.mealsProfileGoneBody,
        padding: padding,
        action: FilledButton(
          onPressed: _leave,
          child: Text(l10n.mealsProfileGoneBack),
        ),
      );
    } else {
      if (!_loaded) _load(stored);
      body = (context, padding) => WriteAccessGate(
        permission: HouseholdPermission.recordTransactions,
        builder: (context, canWrite) {
          _canWrite = canWrite;
          return _buildForm(context, padding, canWrite: canWrite);
        },
      );
    }
    return PopScope(
      canPop: !_dirty || _closing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_close());
      },
      child: DestinationPage(
        destination: AppDestination.meals,
        title: _editing
            ? l10n.mealsProfileEditTitle
            : l10n.mealsProfileNewTitle,
        body: body,
      ),
    );
  }

  Widget _gap([double height = AppSpacing.spaceMd]) => SizedBox(height: height);

  String _rangeMessage(
    AppLocalizations l10n,
    String locale,
    ProfileField field,
  ) {
    final range = profileRangeOf(field)!;
    return l10n.mealsProfileErrorRange(
      formatOneDecimal(range.min, locale),
      formatOneDecimal(range.max, locale),
    );
  }

  /// The error of a numeric field, or `null`. An empty required field shows
  /// its error only after a save was tried.
  String? _numberError(
    AppLocalizations l10n,
    String locale,
    ProfileField field,
    TextEditingController controller, {
    bool required = true,
  }) {
    final text = controller.text.trim();
    if (text.isEmpty) {
      return required && _showErrors
          ? _rangeMessage(l10n, locale, field)
          : null;
    }
    final whole = field == ProfileField.age || field == ProfileField.planWeeks;
    final value = whole ? int.tryParse(text) : _parse(text);
    return value == null || !profileValueInRange(field, value)
        ? _rangeMessage(l10n, locale, field)
        : null;
  }

  Widget _buildForm(
    BuildContext context,
    EdgeInsets padding, {
    required bool canWrite,
  }) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final locale = Localizations.localeOf(context).toString();
    final language = ref.watch(appLanguageProvider);
    final enabled = !_busy;
    final creating = !_editing;
    final offline = ref.watch(
      isOnlineProvider.select((online) => online.value == false),
    );
    final consentReady = ref.watch(
      consentStateProvider.select((state) => state.value != null),
    );
    final ownId = ref.watch(ownMembershipIdProvider);
    final isOwner = ref.watch(isHouseholdOwnerProvider);
    final existing = ref.watch(
      nutritionStateProvider.select((state) => readyNutrition(state)?.profiles),
    );
    final live = existing?.values ?? const <NutritionProfile>[];
    final limitReached = creating && profileLimitReached(live);
    final members = ref.watch(
      membersOfHouseholdProvider(
        ref.watch(
          nutritionScopeProvider.select((scope) => scope?.householdId ?? ''),
        ),
      ),
    );
    // Active members without a live profile (a profile links one member).
    final linkable = [
      for (final member in members.value ?? const <HouseholdMember>[])
        if (member.status == MemberStatus.active &&
            member.membershipId != null &&
            !memberHasProfile(live, member.membershipId!))
          member,
    ];
    final linkedValid =
        _linkedMembershipId == null ||
        linkable.any((member) => member.membershipId == _linkedMembershipId);
    if (!linkedValid && members.hasValue) {
      // The member got a profile (or left) while the form was open.
      _linkedMembershipId = null;
    }
    final consentText = _linkedMembershipId == null
        ? l10n.mealsProfileConsentGuardian
        : _linkedMembershipId == ownId
        ? l10n.mealsProfileConsentSelf
        : l10n.mealsProfileConsent;
    final latest = _stored == null
        ? null
        : ref.watch(latestWeighInOfProvider(_stored!.id));
    final draft = _draft();
    final nameError = _showErrors && !profileNameValid(_name.text)
        ? l10n.mealsProfileErrorName(profileNameMaxLength)
        : null;
    final sexError = _showErrors && _sex == null
        ? l10n.mealsProfileErrorSex
        : null;

    Widget errorLine(String name, String? message) => message == null
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: AppSpacing.spaceXs),
            child: Semantics(
              liveRegion: true,
              child: FieldError(
                key: mealsProfileErrorKey(name),
                message: message,
              ),
            ),
          );

    Widget textField({
      required String name,
      required TextEditingController controller,
      required String label,
      required int maxLength,
      TextInputType? keyboardType,
      List<TextInputFormatter> formatters = const [],
      String? error,
      TextCapitalization capitalization = TextCapitalization.none,
    }) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: mealsProfileFieldKey(name),
          controller: controller,
          enabled: enabled,
          keyboardType: keyboardType,
          textCapitalization: capitalization,
          inputFormatters: [
            ...formatters,
            LengthLimitingTextInputFormatter(maxLength),
          ],
          decoration: recordFieldDecoration(label),
        ),
        errorLine(name, error),
      ],
    );

    final decimalFormatter = FilteringTextInputFormatter.allow(
      RegExp('[0-9.,]'),
    );
    final wholeFormatter = FilteringTextInputFormatter.digitsOnly;
    const decimalKeyboard = TextInputType.numberWithOptions(decimal: true);
    const wholeKeyboard = TextInputType.number;

    Widget number(
      String name,
      TextEditingController controller,
      String label,
      ProfileField field, {
      bool whole = false,
      bool required = true,
    }) => textField(
      name: name,
      controller: controller,
      label: label,
      maxLength: 7,
      keyboardType: whole ? wholeKeyboard : decimalKeyboard,
      formatters: [if (whole) wholeFormatter else decimalFormatter],
      error: _numberError(l10n, locale, field, controller, required: required),
    );

    final children = <Widget>[
      textField(
        name: 'name',
        controller: _name,
        label: l10n.mealsProfileFieldName,
        maxLength: profileNameMaxLength,
        capitalization: TextCapitalization.words,
        error: nameError,
      ),
      _gap(),
      Semantics(
        container: true,
        label: l10n.mealsProfileFieldSex,
        child: Wrap(
          spacing: AppSpacing.spaceSm,
          runSpacing: AppSpacing.spaceSm,
          children: [
            for (final sex in NutritionSex.values)
              ChoiceChip(
                key: mealsProfileSexKey(sex.wireName),
                label: Text(
                  sex == NutritionSex.male
                      ? l10n.mealsProfileSexMale
                      : l10n.mealsProfileSexFemale,
                ),
                selected: _sex == sex,
                onSelected: enabled ? (_) => setState(() => _sex = sex) : null,
              ),
          ],
        ),
      ),
      errorLine('sex', sexError),
      _gap(),
      number(
        'age',
        _age,
        l10n.mealsProfileFieldAge,
        ProfileField.age,
        whole: true,
      ),
      _gap(),
      number(
        'height',
        _height,
        l10n.mealsProfileFieldHeight,
        ProfileField.height,
      ),
      _gap(),
      number(
        'start-weight',
        _startWeight,
        l10n.mealsProfileFieldStartWeight,
        ProfileField.startWeight,
      ),
      _gap(),
      number(
        'goal-weight',
        _goalWeight,
        l10n.mealsProfileFieldGoalWeight,
        ProfileField.goalWeight,
      ),
      _gap(),
      Semantics(
        container: true,
        label: l10n.mealsProfileFieldActivity,
        child: Wrap(
          spacing: AppSpacing.spaceSm,
          runSpacing: AppSpacing.spaceSm,
          children: [
            for (final activity in NutritionActivity.values)
              ChoiceChip(
                key: mealsProfileActivityKey(activity.wireName),
                label: Text(activityText(l10n, activity)),
                selected: _activity == activity,
                onSelected: enabled
                    ? (_) => setState(() => _activity = activity)
                    : null,
              ),
          ],
        ),
      ),
      _gap(),
      RecordPickerField(
        key: mealsProfileStartDayKey,
        label: l10n.mealsProfileFieldStartDay,
        value: formatDay(_startOn.year, _startOn.month, _startOn.day, language),
        placeholder: '',
        onTap: enabled ? () => unawaited(_pickDay()) : null,
      ),
      _gap(),
      number(
        'plan-weeks',
        _planWeeks,
        l10n.mealsProfileFieldPlanWeeks,
        ProfileField.planWeeks,
        whole: true,
      ),
      _gap(AppSpacing.spaceLg),
      Semantics(
        header: true,
        child: Text(
          l10n.mealsProfileAdvancedTitle,
          style: AppTypography.groupTitle.copyWith(color: colors.groupTitle),
        ),
      ),
      _gap(AppSpacing.spaceSm),
      number(
        'min-kcal',
        _minKcal,
        l10n.mealsProfileFieldMinKcal,
        ProfileField.minKcal,
        required: false,
      ),
      _gap(),
      number(
        'tolerance',
        _tolerance,
        l10n.mealsProfileFieldTolerance,
        ProfileField.tolerance,
      ),
      _gap(),
      number(
        'protein',
        _protein,
        l10n.mealsProfileFieldProtein,
        ProfileField.protein,
      ),
      _gap(),
      number('fat', _fat, l10n.mealsProfileFieldFat, ProfileField.fat),
      _gap(AppSpacing.spaceLg),
      NutritionTargetsPreview(plan: draft == null ? null : energyPlan(draft)),
    ];

    if (creating) {
      children
        ..add(_gap(AppSpacing.spaceLg))
        ..add(
          DropdownButtonFormField<String?>(
            key: mealsProfileLinkKey,
            initialValue: linkedValid ? _linkedMembershipId : null,
            isExpanded: true,
            decoration: InputDecoration(labelText: l10n.mealsProfileLink),
            items: [
              DropdownMenuItem<String?>(child: Text(l10n.mealsProfileLinkNone)),
              for (final member in linkable)
                DropdownMenuItem<String?>(
                  value: member.membershipId,
                  child: Text(
                    member.membershipId == ownId
                        ? l10n.mealsProfileLinkYou
                        : (member.displayName?.trim().isNotEmpty ?? false)
                        ? member.displayName!.trim()
                        : l10n.mealsProfileLinkMember,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: enabled
                ? (value) => setState(() {
                    _linkedMembershipId = value;
                    // The consent wording follows the link: ask again.
                    _consent = false;
                  })
                : null,
          ),
        )
        ..add(_gap())
        ..add(
          CheckboxListTile(
            key: mealsProfileConsentKey,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(consentText),
            value: _consent,
            onChanged: enabled
                ? (value) => setState(() => _consent = value ?? false)
                : null,
          ),
        );
      if (!_consent) {
        children.add(
          Text(
            l10n.mealsProfileConsentRequired,
            style: AppTypography.bodySm.copyWith(color: colors.onSurfaceMuted),
          ),
        );
      }
      if (offline) {
        children
          ..add(_gap(AppSpacing.spaceSm))
          ..add(
            Text(
              l10n.mealsProfileNeedsNetwork,
              key: mealsProfileOfflineKey,
              style: AppTypography.bodyMd.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          );
      }
      if (limitReached) {
        children
          ..add(_gap(AppSpacing.spaceSm))
          ..add(
            Semantics(
              liveRegion: true,
              child: FieldError(
                key: mealsProfileLimitKey,
                message: l10n.mealsProfileErrorLimit(maxNutritionProfiles),
              ),
            ),
          );
      }
    }

    final canSave =
        canWrite &&
        enabled &&
        (!creating || (_consent && !offline && consentReady && !limitReached));
    children
      ..add(_gap(AppSpacing.spaceLg))
      ..add(
        FilledButton(
          key: mealsProfileSaveKey,
          onPressed: canSave ? () => unawaited(_save()) : null,
          child: Text(l10n.commonSave, textAlign: TextAlign.center),
        ),
      );

    if (!creating) {
      if (latest != null) {
        children
          ..add(_gap(AppSpacing.spaceLg))
          ..add(
            Text(
              l10n.mealsProfileNewStretchHelper,
              style: AppTypography.bodySm.copyWith(
                color: colors.onSurfaceMuted,
              ),
            ),
          )
          ..add(_gap(AppSpacing.spaceSm))
          ..add(
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TonalButton(
                key: mealsProfileNewStretchKey,
                onPressed: canWrite && enabled
                    ? () => unawaited(_startNewStretch())
                    : null,
                child: Text(l10n.mealsProfileNewStretch),
              ),
            ),
          );
      }
      final shown = _stored;
      final canPurge =
          shown != null &&
          shown.deletedAt == null &&
          (isOwner || (ownId != null && shown.membershipId == ownId));
      if (canWrite || canPurge) {
        children
          ..add(_gap(GroupedListTokens.dangerZoneGap))
          ..add(
            DangerZone(
              actions: [
                if (canWrite)
                  DangerZoneAction(
                    title: l10n.mealsProfileDeleteAction,
                    description: l10n.mealsProfileDeleteConsequence,
                    buttonLabel: l10n.mealsProfileDeleteAction,
                    icon: const Icon(Symbols.delete_rounded),
                    buttonKey: mealsProfileDeleteKey,
                    onPressed: enabled ? () => unawaited(_delete()) : null,
                  ),
                if (canPurge)
                  DangerZoneAction(
                    title: l10n.mealsProfilePurgeAction,
                    description: l10n.mealsProfilePurgeConsequence,
                    buttonLabel: l10n.mealsProfilePurgeConfirm,
                    icon: const Icon(Symbols.delete_forever_rounded),
                    buttonKey: mealsProfilePurgeKey,
                    onPressed: enabled ? () => unawaited(_purge()) : null,
                  ),
              ],
            ),
          );
      }
    }

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: mediumMaxContentWidth),
        child: ListView(
          padding: padding.copyWith(
            top: padding.top + AppSpacing.spaceMd,
            bottom: padding.bottom + AppSpacing.spaceLg,
          ),
          children: [
            FocusTraversalGroup(
              policy: WidgetOrderTraversalPolicy(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> _undoDelete(
  ProviderContainer container,
  ScaffoldMessengerState messenger,
  AppLocalizations l10n,
  NutritionProfileUseCases useCases,
  NutritionProfile deleted,
) async {
  final result = await useCases.restore(
    deleted,
    existing:
        readyNutrition(container.read(nutritionStateProvider))
            ?.profiles
            .values ??
        const [],
  );
  if (result case Err(:final error)) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(failureMessage(l10n, error))));
  }
}
