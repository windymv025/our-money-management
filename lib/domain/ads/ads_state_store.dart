import 'package:meta/meta.dart';

/// What this device remembers about ads for one user (not synced).
@immutable
final class AdsState {
  /// Creates the state.
  const new({
    this.saveCount = 0,
    this.lastInterstitialAt,
    this.interstitialDay,
    this.interstitialsToday = 0,
    this.nativeDismissedAt,
  });

  /// No state.
  static const AdsState empty = AdsState();

  /// Valid saves since the last interstitial.
  final int saveCount;

  /// When the last interstitial showed.
  final DateTime? lastInterstitialAt;

  /// The Vietnam day (`YYYY-MM-DD`) of [interstitialsToday].
  final String? interstitialDay;

  /// Interstitials shown on [interstitialDay].
  final int interstitialsToday;

  /// When the user hid the native cards.
  final DateTime? nativeDismissedAt;

  /// Whether this holds nothing.
  bool get isEmpty => this == empty;

  /// A copy with the given fields replaced.
  AdsState copyWith({
    int? saveCount,
    DateTime? lastInterstitialAt,
    String? interstitialDay,
    int? interstitialsToday,
    DateTime? nativeDismissedAt,
  }) => AdsState(
    saveCount: saveCount ?? this.saveCount,
    lastInterstitialAt: lastInterstitialAt ?? this.lastInterstitialAt,
    interstitialDay: interstitialDay ?? this.interstitialDay,
    interstitialsToday: interstitialsToday ?? this.interstitialsToday,
    nativeDismissedAt: nativeDismissedAt ?? this.nativeDismissedAt,
  );

  @override
  bool operator ==(Object other) =>
      other is AdsState &&
      other.saveCount == saveCount &&
      other.lastInterstitialAt == lastInterstitialAt &&
      other.interstitialDay == interstitialDay &&
      other.interstitialsToday == interstitialsToday &&
      other.nativeDismissedAt == nativeDismissedAt;

  @override
  int get hashCode => Object.hash(
    saveCount,
    lastInterstitialAt,
    interstitialDay,
    interstitialsToday,
    nativeDismissedAt,
  );
}

/// Where a device keeps its [AdsState], per user ID. Not synced; cleared on
/// sign-out and account deletion (AD-15). Holds no ledger data.
abstract interface class AdsStateStore {
  /// The state of [uid]; [AdsState.empty] when none or unreadable. Never
  /// throws.
  Future<AdsState> read(String uid);

  /// Replaces the state of [uid]. Never throws.
  Future<void> write(String uid, AdsState state);

  /// Removes the state of every user. Never throws.
  Future<void> clear();
}
