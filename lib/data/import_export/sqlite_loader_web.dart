import 'package:sqlite3/wasm.dart';

Future<WasmSqlite3>? _loaded;

/// SQLite on the web: the WebAssembly build in `web/sqlite3.wasm`, fetched
/// the first time a backup is read, never at start-up (Story 9.5).
Future<CommonSqlite3> loadSqlite() async {
  final loading = _loaded ??= WasmSqlite3.loadFromUrl(
    Uri.parse('sqlite3.wasm'),
  );
  try {
    return await loading;
  } on Object {
    // A failed load (offline) must not stay cached: the next try fetches
    // the file again.
    _loaded = null;
    rethrow;
  }
}
