import 'package:sqlite3/sqlite3.dart';

/// SQLite on Android and the desktop: the native library (FFI).
Future<CommonSqlite3> loadSqlite() async => sqlite3;
