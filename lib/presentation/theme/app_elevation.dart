import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:our_money/presentation/theme/design_tokens.dart';

/// The DESIGN shadows of the current brightness, read through the base token
/// name (`context.appElevation.level2`).
///
/// [light] holds the light tokens and [dark] the `-dark` tokens under the same
/// keys; in dark mode the resting levels are empty.
@immutable
class AppElevation extends ThemeExtension<AppElevation> {
  /// Builds the shadows from [tokens], whose keys are the base token names
  /// followed by [suffix] (`''` for light, `-dark` for dark).
  factory fromTokens(
    Map<String, List<BoxShadow>> tokens, {
    String suffix = '',
  }) {
    assert(
      tokens.keys.every((key) => key.endsWith(suffix)),
      'every token key must end with "$suffix"',
    );
    return AppElevation._(
      Map.unmodifiable(<String, List<BoxShadow>>{
        for (final MapEntry(:key, :value) in tokens.entries)
          key.substring(0, key.length - suffix.length): List<BoxShadow>.of(
            value,
            growable: false,
          ),
      }),
    );
  }

  const new _(this._shadows);

  /// The light-mode shadows.
  static final AppElevation light = AppElevation.fromTokens(
    lightElevationTokens,
  );

  /// The dark-mode shadows (the `-dark` tokens).
  static final AppElevation dark = AppElevation.fromTokens(
    darkElevationTokens,
    suffix: darkTokenSuffix,
  );

  final Map<String, List<BoxShadow>> _shadows;

  /// The base token names, in DESIGN order.
  Iterable<String> get keys => _shadows.keys;

  /// The shadows of the base token [key], for example `level-2`.
  List<BoxShadow> operator [](String key) {
    final shadows = _shadows[key];
    if (shadows == null) {
      throw ArgumentError.value(key, 'key', 'unknown token');
    }
    return shadows;
  }

  /// `level-0`: the screen background, no shadow.
  List<BoxShadow> get level0 => this['level-0'];

  /// `level-1`: resting cards.
  List<BoxShadow> get level1 => this['level-1'];

  /// `level-1-row`: transaction rows.
  List<BoxShadow> get level1Row => this['level-1-row'];

  /// `bar-top`: top app bar and sidebar.
  List<BoxShadow> get barTop => this['bar-top'];

  /// `bar-bottom`: bottom navigation bar.
  List<BoxShadow> get barBottom => this['bar-bottom'];

  /// `level-2`: floating elements (record button, sheets, snackbar).
  List<BoxShadow> get level2 => this['level-2'];

  /// `level-hero`: the hero card (none in dark mode).
  List<BoxShadow> get levelHero => this['level-hero'];

  /// `level-3`: dialogs and the desktop record form.
  List<BoxShadow> get level3 => this['level-3'];

  @override
  AppElevation copyWith({Map<String, List<BoxShadow>>? shadows}) {
    if (shadows == null) return this;
    assert(
      shadows.keys.every(_shadows.containsKey),
      'copyWith only replaces existing tokens',
    );
    return AppElevation._(
      Map.unmodifiable(<String, List<BoxShadow>>{
        ..._shadows,
        for (final MapEntry(:key, :value) in shadows.entries)
          key: List<BoxShadow>.unmodifiable(value),
      }),
    );
  }

  @override
  AppElevation lerp(covariant AppElevation? other, double t) {
    if (other == null) return this;
    return AppElevation._(
      Map.unmodifiable(<String, List<BoxShadow>>{
        for (final MapEntry(:key, :value) in _shadows.entries)
          key: List<BoxShadow>.unmodifiable(
            BoxShadow.lerpList(value, other[key], t) ?? const <BoxShadow>[],
          ),
      }),
    );
  }

  @override
  bool operator ==(Object other) {
    if (other is! AppElevation || other._shadows.length != _shadows.length) {
      return false;
    }
    for (final MapEntry(:key, :value) in _shadows.entries) {
      final otherValue = other._shadows[key];
      if (otherValue == null || !listEquals(otherValue, value)) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAllUnordered(
    _shadows.entries.map(
      (entry) => Object.hash(entry.key, Object.hashAll(entry.value)),
    ),
  );
}
