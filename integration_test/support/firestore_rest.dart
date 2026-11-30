import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:our_money/services/backend_target.dart';

/// The Firestore Emulator's REST API with `Bearer owner`, which skips the
/// rules as the Admin SDK of a Command does. Only for seeding and reading
/// the server in tests; never a real project.
final class FirestoreRest {
  /// Talks to the Firestore Emulator at [host].
  new(this.host);

  /// The Emulator host, for example `10.0.2.2` on the Android emulator.
  final String host;

  String get _documents =>
      'http://$host:${EmulatorPorts.firestore}/v1/projects/'
      '$emulatorProjectId/databases/(default)/documents';

  static const Map<String, String> _headers = {
    'Authorization': 'Bearer owner',
    'Content-Type': 'application/json',
  };

  /// The document at [path] with moments as UTC `DateTime`s, or `null`.
  Future<Map<String, Object?>?> get(String path) async {
    final response = await http.get(
      Uri.parse('$_documents/$path'),
      headers: _headers,
    );
    if (response.statusCode == 404) return null;
    _check(response);
    final body = jsonDecode(response.body) as Map<String, Object?>;
    return _decodeFields(body['fields'] as Map<String, Object?>?);
  }

  /// The IDs of every document of the collection at [path].
  Future<List<String>> listIds(String path) async {
    final ids = <String>[];
    String? pageToken;
    do {
      final page = pageToken == null
          ? ''
          : '&pageToken=${Uri.encodeQueryComponent(pageToken)}';
      final response = await http.get(
        Uri.parse('$_documents/$path?pageSize=300$page'),
        headers: _headers,
      );
      _check(response);
      final body = jsonDecode(response.body) as Map<String, Object?>;
      for (final document in body['documents'] as List<Object?>? ?? const []) {
        final name = (document! as Map<String, Object?>)['name']! as String;
        ids.add(name.substring(name.lastIndexOf('/') + 1));
      }
      pageToken = body['nextPageToken'] as String?;
    } while (pageToken != null);
    return ids;
  }

  /// Replaces the document at [path] with [fields], creating it when
  /// missing.
  Future<void> set(String path, Map<String, Object?> fields) async {
    _check(
      await http.patch(
        Uri.parse('$_documents/$path'),
        headers: _headers,
        body: jsonEncode({'fields': _encodeFields(fields)}),
      ),
    );
  }

  /// Merges [fields] into the document at [path], creating it when
  /// missing; other fields stay as they are.
  Future<void> merge(String path, Map<String, Object?> fields) async {
    final mask = fields.keys
        .map((key) => 'updateMask.fieldPaths=${Uri.encodeQueryComponent(key)}')
        .join('&');
    _check(
      await http.patch(
        Uri.parse('$_documents/$path?$mask'),
        headers: _headers,
        body: jsonEncode({'fields': _encodeFields(fields)}),
      ),
    );
  }

  /// Merges [fields] into the document at [path], creating it when
  /// missing, and sets `server_updated_at` to the server time
  /// (`REQUEST_TIME`), as another device's write would.
  Future<void> mergeWithServerTime(
    String path,
    Map<String, Object?> fields,
  ) async {
    final name =
        'projects/$emulatorProjectId/databases/(default)/documents/$path';
    _check(
      await http.post(
        Uri.parse('$_documents:commit'),
        headers: _headers,
        body: jsonEncode({
          'writes': [
            {
              'update': {'name': name, 'fields': _encodeFields(fields)},
              'updateMask': {'fieldPaths': fields.keys.toList()},
              'updateTransforms': [
                {
                  'fieldPath': 'server_updated_at',
                  'setToServerValue': 'REQUEST_TIME',
                },
              ],
            },
          ],
        }),
      ),
    );
  }

  static void _check(http.Response response) {
    if (response.statusCode != 200) {
      throw StateError(
        'Firestore REST ${response.statusCode}: '
        '${response.body}',
      );
    }
  }
}

Map<String, Object?> _encodeFields(Map<String, Object?> fields) => {
  for (final entry in fields.entries) entry.key: _encode(entry.value),
};

Map<String, Object?> _encode(Object? value) => switch (value) {
  null => {'nullValue': null},
  final bool value => {'booleanValue': value},
  final int value => {'integerValue': '$value'},
  final double value => {'doubleValue': value},
  final String value => {'stringValue': value},
  final DateTime value => {'timestampValue': value.toUtc().toIso8601String()},
  final List<Object?> value => {
    'arrayValue': {'values': value.map(_encode).toList()},
  },
  final Map<String, Object?> value => {
    'mapValue': {'fields': _encodeFields(value)},
  },
  _ => throw ArgumentError.value(value, 'value', 'not a Firestore value'),
};

Map<String, Object?> _decodeFields(Map<String, Object?>? fields) => {
  for (final entry in (fields ?? const {}).entries)
    entry.key: _decode(entry.value! as Map<String, Object?>),
};

Object? _decode(Map<String, Object?> value) {
  if (value.containsKey('nullValue')) return null;
  if (value['booleanValue'] case final bool flag) return flag;
  if (value['integerValue'] case final String digits) return int.parse(digits);
  if (value['doubleValue'] case final num number) return number.toDouble();
  if (value['stringValue'] case final String text) return text;
  if (value['timestampValue'] case final String moment) {
    return DateTime.parse(moment).toUtc();
  }
  if (value['arrayValue'] case final Map<String, Object?> array) {
    final values = array['values'] as List<Object?>? ?? const [];
    return [for (final item in values) _decode(item! as Map<String, Object?>)];
  }
  if (value['mapValue'] case final Map<String, Object?> map) {
    return _decodeFields(map['fields'] as Map<String, Object?>?);
  }
  throw ArgumentError.value(value, 'value', 'unknown Firestore value');
}
