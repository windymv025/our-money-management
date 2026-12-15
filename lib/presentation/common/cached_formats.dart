import 'package:intl/intl.dart';

final Map<String, NumberFormat> _numberFormats = {};
final Map<String, DateFormat> _dateFormats = {};

/// The decimal number format of [locale], created once and reused
/// (riverpod-guide §7: never a formatter per call or per row).
NumberFormat decimalFormatOf(String locale) =>
    _numberFormats[locale] ??= NumberFormat.decimalPattern(locale);

/// The `yMd` date format of [locale], created once and reused.
DateFormat dateYMdFormatOf(String locale) =>
    _dateFormats['yMd|$locale'] ??= DateFormat.yMd(locale);

/// The `yMMMd` date format of [locale], created once and reused.
DateFormat dateYMMMdFormatOf(String locale) =>
    _dateFormats['yMMMd|$locale'] ??= DateFormat.yMMMd(locale);
