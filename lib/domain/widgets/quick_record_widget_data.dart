// What the Android quick-record widget shows (Story 12.4): one plain value
// the app writes to the store the widget reads. Pure Dart; no amounts.

import 'dart:convert';

import 'package:meta/meta.dart';
import 'package:our_money/domain/settings/user_settings.dart';
import 'package:our_money/domain/templates/template.dart';

/// The most Mẫu the widget shows.
const int quickRecordWidgetMaxTemplates = 4;

/// The first [quickRecordWidgetMaxTemplates] of [templates], which come
/// already in the order of S31 (`liveTemplates`).
List<TransactionTemplate> quickRecordWidgetTemplates(
  Iterable<TransactionTemplate> templates,
) => List.unmodifiable(templates.take(quickRecordWidgetMaxTemplates));

/// One button of the widget: what it says, what a screen reader says, and
/// the location it sends to the app (AD-28).
@immutable
final class QuickRecordWidgetButton {
  /// Creates a button.
  const new({
    required this.text,
    required this.description,
    required this.location,
  });

  /// Reads a button from [json], or `null` when it is not one.
  static QuickRecordWidgetButton? fromJson(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final text = json['text'];
    final description = json['description'];
    final location = json['location'];
    if (text is! String || description is! String || location is! String) {
      return null;
    }
    return QuickRecordWidgetButton(
      text: text,
      description: description,
      location: location,
    );
  }

  /// The text on the button.
  final String text;

  /// The label a screen reader reads, such as "Ghi Chi".
  final String description;

  /// The location the button opens.
  final String location;

  /// The button as JSON.
  Map<String, Object?> toJson() => {
    'text': text,
    'description': description,
    'location': location,
  };

  @override
  bool operator ==(Object other) =>
      other is QuickRecordWidgetButton &&
      other.text == text &&
      other.description == description &&
      other.location == location;

  @override
  int get hashCode => Object.hash(text, description, location);
}

/// The colours of the widget for one brightness, as ARGB integers, taken
/// from the colour theme the user chose.
@immutable
final class QuickRecordWidgetPalette {
  /// Creates a palette.
  const new({
    required this.primary,
    required this.onPrimary,
    required this.outline,
    required this.surface,
    required this.onSurface,
  });

  /// Reads a palette from [json], or `null` when it is not one.
  static QuickRecordWidgetPalette? fromJson(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final primary = json['primary'];
    final onPrimary = json['on_primary'];
    final outline = json['outline'];
    final surface = json['surface'];
    final onSurface = json['on_surface'];
    if (primary is! int ||
        onPrimary is! int ||
        outline is! int ||
        surface is! int ||
        onSurface is! int) {
      return null;
    }
    return QuickRecordWidgetPalette(
      primary: primary,
      onPrimary: onPrimary,
      outline: outline,
      surface: surface,
      onSurface: onSurface,
    );
  }

  /// `primary`: the fill of the expense button.
  final int primary;

  /// `on-primary`: the text on it.
  final int onPrimary;

  /// `outline`: no longer drawn (the other buttons are tonal); kept in the
  /// store so older widget builds read it.
  final int outline;

  /// `surface`: the background of the widget and of the other buttons.
  final int surface;

  /// `on-surface`: the text of a message.
  final int onSurface;

  /// The palette as JSON.
  Map<String, Object?> toJson() => {
    'primary': primary,
    'on_primary': onPrimary,
    'outline': outline,
    'surface': surface,
    'on_surface': onSurface,
  };

  @override
  bool operator ==(Object other) =>
      other is QuickRecordWidgetPalette &&
      other.primary == primary &&
      other.onPrimary == onPrimary &&
      other.outline == outline &&
      other.surface == surface &&
      other.onSurface == onSurface;

  @override
  int get hashCode =>
      Object.hash(primary, onPrimary, outline, surface, onSurface);
}

/// Everything the widget shows. Without [canRecord] it shows [appName] and
/// [viewOnly] only.
@immutable
final class QuickRecordWidgetData {
  /// Creates the data.
  const new({
    required this.appName,
    required this.viewOnly,
    required this.canRecord,
    required this.light,
    required this.dark,
    this.expense,
    this.income,
    this.transfer,
    this.templates = const [],
    this.opacityPercent = widgetMaxOpacityPercent,
  });

  /// Reads the data from [source], or `null` when it is empty or broken (the
  /// widget then shows the app name only).
  static QuickRecordWidgetData? fromJsonString(String? source) {
    if (source == null || source.isEmpty) return null;
    try {
      final json = jsonDecode(source);
      if (json is! Map<String, Object?>) return null;
      final appName = json['app_name'];
      final viewOnly = json['view_only'];
      final canRecord = json['can_record'];
      final light = QuickRecordWidgetPalette.fromJson(json['light']);
      final dark = QuickRecordWidgetPalette.fromJson(json['dark']);
      if (appName is! String ||
          viewOnly is! String ||
          canRecord is! bool ||
          light == null ||
          dark == null) {
        return null;
      }
      final templates = json['templates'];
      return QuickRecordWidgetData(
        appName: appName,
        viewOnly: viewOnly,
        canRecord: canRecord,
        light: light,
        dark: dark,
        expense: QuickRecordWidgetButton.fromJson(json['expense']),
        income: QuickRecordWidgetButton.fromJson(json['income']),
        transfer: QuickRecordWidgetButton.fromJson(json['transfer']),
        templates: [
          if (templates is List<Object?>)
            for (final template in templates)
              ?QuickRecordWidgetButton.fromJson(template),
        ].take(quickRecordWidgetMaxTemplates).toList(growable: false),
        opacityPercent: widgetOpacityPercentFrom(json['opacity']),
      );
    } on FormatException {
      return null;
    }
  }

  /// The name of the app, in the language of the app.
  final String appName;

  /// "Chỉ xem".
  final String viewOnly;

  /// Whether the user may record: signed in, in a household, and the role
  /// records. When `false` the buttons are not shown.
  final bool canRecord;

  /// The colours for the light mode.
  final QuickRecordWidgetPalette light;

  /// The colours for the dark mode.
  final QuickRecordWidgetPalette dark;

  /// The expense button (primary).
  final QuickRecordWidgetButton? expense;

  /// The income button (tonal).
  final QuickRecordWidgetButton? income;

  /// The transfer button (outlined).
  final QuickRecordWidgetButton? transfer;

  /// The Mẫu buttons, at most [quickRecordWidgetMaxTemplates].
  final List<QuickRecordWidgetButton> templates;

  /// The opacity of the widget background in percent; the buttons stay
  /// opaque.
  final int opacityPercent;

  /// The data as the JSON the widget reads.
  String toJsonString() => jsonEncode({
    'app_name': appName,
    'view_only': viewOnly,
    'can_record': canRecord,
    'light': light.toJson(),
    'dark': dark.toJson(),
    'expense': expense?.toJson(),
    'income': income?.toJson(),
    'transfer': transfer?.toJson(),
    'templates': [for (final template in templates) template.toJson()],
    'opacity': opacityPercent,
  });

  @override
  bool operator ==(Object other) =>
      other is QuickRecordWidgetData && other.toJsonString() == toJsonString();

  @override
  int get hashCode => toJsonString().hashCode;
}
