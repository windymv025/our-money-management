// What the Quick Settings tile "Ghi Chi" shows (Story 12.7): two fixed words,
// one flag and one location, nothing from the ledger. Pure Dart.

import 'dart:convert';

import 'package:meta/meta.dart';

/// The tile: its [label], the line "Chỉ xem" it shows while [canRecord] is
/// false, and the [location] a tap opens. It never carries an amount, a note,
/// or the name of an account, category, fund or household.
@immutable
final class QuickTileData {
  /// Creates the data.
  const new({
    required this.label,
    required this.viewOnly,
    required this.canRecord,
    required this.location,
  });

  /// Reads the data from [source], or `null` when it is not valid JSON of
  /// this shape.
  static QuickTileData? fromJsonString(String? source) {
    if (source == null || source.isEmpty) return null;
    try {
      final json = jsonDecode(source);
      if (json is! Map<String, Object?>) return null;
      final label = json['label'];
      final viewOnly = json['view_only'];
      final canRecord = json['can_record'];
      final location = json['location'];
      if (label is! String ||
          viewOnly is! String ||
          canRecord is! bool ||
          location is! String) {
        return null;
      }
      return QuickTileData(
        label: label,
        viewOnly: viewOnly,
        canRecord: canRecord,
        location: location,
      );
    } on FormatException {
      return null;
    }
  }

  /// The label of the tile, "Ghi Chi".
  final String label;

  /// The secondary line while the user cannot record, "Chỉ xem".
  final String viewOnly;

  /// Whether the user may record: signed in, has a household, and may record.
  /// When false the tile shows [viewOnly], yet a tap still opens the app so
  /// the router gates choose the screen.
  final bool canRecord;

  /// The location a tap opens (AD-28).
  final String location;

  /// The data as the JSON the native side stores.
  String toJsonString() => jsonEncode({
    'label': label,
    'view_only': viewOnly,
    'can_record': canRecord,
    'location': location,
  });

  @override
  bool operator ==(Object other) =>
      other is QuickTileData && other.toJsonString() == toJsonString();

  @override
  int get hashCode => toJsonString().hashCode;
}
