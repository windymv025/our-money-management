import 'package:meta/meta.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/ids.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:our_money/domain/household/create_household.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'create_household_controller.g.dart';

/// What S3 (create a household) holds besides the name field: the new
/// household's ID, the two choices, whether creating is running, and the
/// last failure.
@immutable
final class CreateHouseholdFormState {
  /// Creates a state with the suggested choices.
  const new({
    required this.householdId,
    this.periodStartDay = defaultPeriodStartDay,
    this.mainCurrency = defaultMainCurrency,
    this.busy = false,
    this.failure,
  });

  /// The ID the household gets, made once per visit of S3 and kept for
  /// "Thử lại", so a repeated call never makes a second household.
  final String householdId;

  /// The chosen period start day, 1 to 28.
  final int periodStartDay;

  /// The chosen main currency.
  final String mainCurrency;

  /// Whether the household is being created. While set, the form is off.
  final bool busy;

  /// Why the last attempt failed, if it did.
  final Failure? failure;

  /// A copy with the given fields replaced; [failure] is cleared unless
  /// given.
  CreateHouseholdFormState copyWith({
    int? periodStartDay,
    String? mainCurrency,
    bool? busy,
    Failure? failure,
  }) => CreateHouseholdFormState(
    householdId: householdId,
    periodStartDay: periodStartDay ?? this.periodStartDay,
    mainCurrency: mainCurrency ?? this.mainCurrency,
    busy: busy ?? this.busy,
    failure: failure,
  );
}

/// Runs S3: makes the household ID once when the screen opens, keeps the
/// choices, and creates the household through the `HouseholdRepository`.
///
/// A successful creation makes the new household the household of the
/// session ([PreferredHouseholdId.set]); S3 then goes to the book once the app
/// shows it. Unexpected failures are reported by the repository adapter,
/// with their error code, not here.
@riverpod
class CreateHouseholdController extends _$CreateHouseholdController {
  @override
  CreateHouseholdFormState build() =>
      CreateHouseholdFormState(householdId: newId());

  /// Chooses the day each period starts on.
  void setPeriodStartDay(int day) {
    if (state.busy || !isPeriodStartDay(day)) return;
    state = state.copyWith(periodStartDay: day, failure: state.failure);
  }

  /// Chooses the main currency.
  void setMainCurrency(String currency) {
    if (state.busy || !mainCurrencyChoices.contains(currency)) return;
    state = state.copyWith(mainCurrency: currency, failure: state.failure);
  }

  /// Creates the household [name] with the current choices; its default
  /// categories are in [language], the language the app is shown in.
  /// Returns whether it was created; `false` without a call when [name] is
  /// not valid ([validateHouseholdName]) or a call is running.
  ///
  /// Every call uses the same household ID. After a successful creation the
  /// new household becomes the household of the session and the form stays
  /// off: S3 leaves once the household arrives.
  Future<bool> submit({
    required String name,
    required AppLanguage language,
  }) async {
    if (state.busy || validateHouseholdName(name) != null) return false;
    final request = CreateHouseholdRequest(
      householdId: state.householdId,
      name: name,
      periodStartDay: state.periodStartDay,
      mainCurrency: state.mainCurrency,
      language: language,
    );
    state = state.copyWith(busy: true);
    final result = await ref.read(householdRepositoryProvider).create(request);
    if (!ref.mounted) return result.isOk;
    switch (result) {
      case Ok():
        ref
            .read(preferredHouseholdIdProvider.notifier)
            .set(request.householdId);
        return true;
      case Err(:final error):
        state = state.copyWith(busy: false, failure: error);
        return false;
    }
  }
}
