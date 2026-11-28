import 'package:meta/meta.dart';
import 'package:our_money/app/providers.dart';
import 'package:our_money/domain/consent/consent.dart';
import 'package:our_money/domain/core/failure.dart';
import 'package:our_money/domain/core/result.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'consent_controller.g.dart';

/// What the consent screen (S2) shows: the two optional switches, whether
/// saving is running, and the last failure.
@immutable
final class ConsentFormState {
  /// Creates a state. Both switches are off by default.
  const new({
    this.choices = const ConsentChoices(),
    this.busy = false,
    this.failure,
  });

  /// The optional choices as the switches show them.
  final ConsentChoices choices;

  /// Whether the consent is being saved. While set, the button is off.
  final bool busy;

  /// Why the last save failed, if it did.
  final Failure? failure;

  /// A copy with the given fields replaced; [failure] is cleared unless
  /// given.
  ConsentFormState copyWith({
    ConsentChoices? choices,
    bool? busy,
    Failure? failure,
  }) => ConsentFormState(
    choices: choices ?? this.choices,
    busy: busy ?? this.busy,
    failure: failure,
  );
}

/// Runs the consent screen: the switches start from the user's latest
/// choices (both off the first time), and "Đồng ý và tiếp tục" records the
/// consent through the `ConsentRepository`.
///
/// A successful save needs no navigation here: the router follows the
/// consent state. Unexpected failures are reported by the repository
/// adapter, with their error code, not here.
@riverpod
class ConsentController extends _$ConsentController {
  /// The language of the last failed save, for "Thử lại".
  String? _retryLocale;

  @override
  ConsentFormState build() {
    // Read once: a later change of the state must not reset the switches.
    final previous = ref.read(consentStateProvider).value?.previousChoices;
    return ConsentFormState(choices: previous ?? const ConsentChoices());
  }

  /// Turns the usage statistics switch on or off.
  void setAnalytics({required bool value}) {
    if (state.busy) return;
    state = state.copyWith(
      choices: ConsentChoices(
        analytics: value,
        errorReports: state.choices.errorReports,
      ),
      failure: state.failure,
    );
  }

  /// Turns the error reports switch on or off.
  void setErrorReports({required bool value}) {
    if (state.busy) return;
    state = state.copyWith(
      choices: ConsentChoices(
        analytics: state.choices.analytics,
        errorReports: value,
      ),
      failure: state.failure,
    );
  }

  /// Records consent with the current choices, for the current terms,
  /// shown in [locale]. Returns whether it was saved.
  ///
  /// After a successful save the button stays off: the router leaves S2
  /// once the new records arrive.
  Future<bool> submit(String locale) async {
    if (state.busy) return false;
    final choices = state.choices;
    final policyVersion =
        ref.read(consentStateProvider).value?.policy.version ??
        defaultPolicyVersion;
    state = state.copyWith(busy: true);
    final result = await ref
        .read(consentRepositoryProvider)
        .record(choices: choices, policyVersion: policyVersion, locale: locale);
    if (!ref.mounted) return result.isOk;
    // A failed consent stream holds no records and maybe an old terms
    // version; read it again so the next step sees the server's state.
    if (ref.read(consentStateProvider).hasError) {
      ref.invalidate(consentStateProvider);
    }
    switch (result) {
      case Ok():
        _retryLocale = null;
        return true;
      case Err(:final error):
        _retryLocale = locale;
        state = state.copyWith(busy: false, failure: error);
        return false;
    }
  }

  /// Saves again after a failure ("Thử lại"), with the switches and the
  /// terms version as they are now. Returns whether it was saved; `false`
  /// when there is nothing to retry.
  Future<bool> retry() {
    final locale = _retryLocale;
    if (locale == null) return Future.value(false);
    return submit(locale);
  }
}
