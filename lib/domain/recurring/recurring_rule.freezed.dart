// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'recurring_rule.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$RecurringRule {

 String get id;/// Income, expense or transfer; never changes once created.
 TransactionKind get kind;/// The account of an income or expense, or the source of a transfer.
 String get accountId;/// What each occurrence moves: not zero, above zero for a transfer.
 Money get amount;/// Repeat every this many [unit]s, 1 to [maxRecurrenceInterval].
 int get interval; RecurrenceUnit get unit;/// The day of the first occurrence.
 CalendarDay get startOn; RecurrenceShowMode get showMode;/// The day the current schedule applies from: [startOn] when created,
/// the day of the change when the schedule is edited.
 CalendarDay get effectiveFrom;/// 1 when created, +1 each time the schedule changes.
 int get version;/// The destination of a transfer; `null` for income and expense.
 String? get toAccountId;/// The category of an income or expense; `null` for a transfer.
 String? get categoryId; String get note; List<String> get tags;/// The user who created the rule; the writer stamps it on create.
 String get createdBy;/// When the rule was deleted (soft delete), or `null`.
 DateTime? get deletedAt;
/// Create a copy of RecurringRule
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RecurringRuleCopyWith<RecurringRule> get copyWith => _$RecurringRuleCopyWithImpl<RecurringRule>(this as RecurringRule, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as RecurringRule;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RecurringRule&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.kind, _this.kind) || other.kind == _this.kind)&&(identical(other.accountId, _this.accountId) || other.accountId == _this.accountId)&&(identical(other.amount, _this.amount) || other.amount == _this.amount)&&(identical(other.interval, _this.interval) || other.interval == _this.interval)&&(identical(other.unit, _this.unit) || other.unit == _this.unit)&&(identical(other.startOn, _this.startOn) || other.startOn == _this.startOn)&&(identical(other.showMode, _this.showMode) || other.showMode == _this.showMode)&&(identical(other.effectiveFrom, _this.effectiveFrom) || other.effectiveFrom == _this.effectiveFrom)&&(identical(other.version, _this.version) || other.version == _this.version)&&(identical(other.toAccountId, _this.toAccountId) || other.toAccountId == _this.toAccountId)&&(identical(other.categoryId, _this.categoryId) || other.categoryId == _this.categoryId)&&(identical(other.note, _this.note) || other.note == _this.note)&&const DeepCollectionEquality().equals(other.tags, _this.tags)&&(identical(other.createdBy, _this.createdBy) || other.createdBy == _this.createdBy)&&(identical(other.deletedAt, _this.deletedAt) || other.deletedAt == _this.deletedAt));
}


@override
int get hashCode {
  final _this = this as RecurringRule;
  return Object.hash(runtimeType,_this.id,_this.kind,_this.accountId,_this.amount,_this.interval,_this.unit,_this.startOn,_this.showMode,_this.effectiveFrom,_this.version,_this.toAccountId,_this.categoryId,_this.note,const DeepCollectionEquality().hash(_this.tags),_this.createdBy,_this.deletedAt);
}

@override
String toString() {
  final _this = this as RecurringRule;
  return 'RecurringRule(id: ${_this.id}, kind: ${_this.kind}, accountId: ${_this.accountId}, amount: ${_this.amount}, interval: ${_this.interval}, unit: ${_this.unit}, startOn: ${_this.startOn}, showMode: ${_this.showMode}, effectiveFrom: ${_this.effectiveFrom}, version: ${_this.version}, toAccountId: ${_this.toAccountId}, categoryId: ${_this.categoryId}, note: ${_this.note}, tags: ${_this.tags}, createdBy: ${_this.createdBy}, deletedAt: ${_this.deletedAt})';
}


}

/// @nodoc
abstract mixin class $RecurringRuleCopyWith<$Res>  {
  factory $RecurringRuleCopyWith(RecurringRule value, $Res Function(RecurringRule) _then) = _$RecurringRuleCopyWithImpl;
@useResult
$Res call({
 String id, TransactionKind kind, String accountId, Money amount, int interval, RecurrenceUnit unit, CalendarDay startOn, RecurrenceShowMode showMode, CalendarDay effectiveFrom, int version, String? toAccountId, String? categoryId, String note, List<String> tags, String createdBy, DateTime? deletedAt
});




}
/// @nodoc
class _$RecurringRuleCopyWithImpl<$Res>
    implements $RecurringRuleCopyWith<$Res> {
  _$RecurringRuleCopyWithImpl(this._self, this._then);

  final RecurringRule _self;
  final $Res Function(RecurringRule) _then;

/// Create a copy of RecurringRule
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? kind = null,Object? accountId = null,Object? amount = null,Object? interval = null,Object? unit = null,Object? startOn = null,Object? showMode = null,Object? effectiveFrom = null,Object? version = null,Object? toAccountId = freezed,Object? categoryId = freezed,Object? note = null,Object? tags = null,Object? createdBy = null,Object? deletedAt = freezed,}) {
  return _then(RecurringRule(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as TransactionKind,accountId: null == accountId ? _self.accountId : accountId // ignore: cast_nullable_to_non_nullable
as String,amount: null == amount ? _self.amount : amount // ignore: cast_nullable_to_non_nullable
as Money,interval: null == interval ? _self.interval : interval // ignore: cast_nullable_to_non_nullable
as int,unit: null == unit ? _self.unit : unit // ignore: cast_nullable_to_non_nullable
as RecurrenceUnit,startOn: null == startOn ? _self.startOn : startOn // ignore: cast_nullable_to_non_nullable
as CalendarDay,showMode: null == showMode ? _self.showMode : showMode // ignore: cast_nullable_to_non_nullable
as RecurrenceShowMode,effectiveFrom: null == effectiveFrom ? _self.effectiveFrom : effectiveFrom // ignore: cast_nullable_to_non_nullable
as CalendarDay,version: null == version ? _self.version : version // ignore: cast_nullable_to_non_nullable
as int,toAccountId: freezed == toAccountId ? _self.toAccountId : toAccountId // ignore: cast_nullable_to_non_nullable
as String?,categoryId: freezed == categoryId ? _self.categoryId : categoryId // ignore: cast_nullable_to_non_nullable
as String?,note: null == note ? _self.note : note // ignore: cast_nullable_to_non_nullable
as String,tags: null == tags ? _self.tags : tags // ignore: cast_nullable_to_non_nullable
as List<String>,createdBy: null == createdBy ? _self.createdBy : createdBy // ignore: cast_nullable_to_non_nullable
as String,deletedAt: freezed == deletedAt ? _self.deletedAt : deletedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [RecurringRule].
extension RecurringRulePatterns on RecurringRule {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _RecurringRule value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _RecurringRule() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _RecurringRule value)  $default,){
final _that = this;
switch (_that) {
case _RecurringRule():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _RecurringRule value)?  $default,){
final _that = this;
switch (_that) {
case _RecurringRule() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  TransactionKind kind,  String accountId,  Money amount,  int interval,  RecurrenceUnit unit,  CalendarDay startOn,  RecurrenceShowMode showMode,  CalendarDay effectiveFrom,  int version,  String? toAccountId,  String? categoryId,  String note,  List<String> tags,  String createdBy,  DateTime? deletedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _RecurringRule() when $default != null:
return $default(_that.id,_that.kind,_that.accountId,_that.amount,_that.interval,_that.unit,_that.startOn,_that.showMode,_that.effectiveFrom,_that.version,_that.toAccountId,_that.categoryId,_that.note,_that.tags,_that.createdBy,_that.deletedAt);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  TransactionKind kind,  String accountId,  Money amount,  int interval,  RecurrenceUnit unit,  CalendarDay startOn,  RecurrenceShowMode showMode,  CalendarDay effectiveFrom,  int version,  String? toAccountId,  String? categoryId,  String note,  List<String> tags,  String createdBy,  DateTime? deletedAt)  $default,) {final _that = this;
switch (_that) {
case _RecurringRule():
return $default(_that.id,_that.kind,_that.accountId,_that.amount,_that.interval,_that.unit,_that.startOn,_that.showMode,_that.effectiveFrom,_that.version,_that.toAccountId,_that.categoryId,_that.note,_that.tags,_that.createdBy,_that.deletedAt);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  TransactionKind kind,  String accountId,  Money amount,  int interval,  RecurrenceUnit unit,  CalendarDay startOn,  RecurrenceShowMode showMode,  CalendarDay effectiveFrom,  int version,  String? toAccountId,  String? categoryId,  String note,  List<String> tags,  String createdBy,  DateTime? deletedAt)?  $default,) {final _that = this;
switch (_that) {
case _RecurringRule() when $default != null:
return $default(_that.id,_that.kind,_that.accountId,_that.amount,_that.interval,_that.unit,_that.startOn,_that.showMode,_that.effectiveFrom,_that.version,_that.toAccountId,_that.categoryId,_that.note,_that.tags,_that.createdBy,_that.deletedAt);case _:
  return null;

}
}

}

/// @nodoc


class _RecurringRule implements RecurringRule {
  const _RecurringRule({required this.id, required this.kind, required this.accountId, required this.amount, required this.interval, required this.unit, required this.startOn, required this.showMode, required this.effectiveFrom, required this.version, this.toAccountId, this.categoryId, this.note = '',  List<String> tags = const <String>[], this.createdBy = '', this.deletedAt}): _tags = tags;
  

@override final  String id;
/// Income, expense or transfer; never changes once created.
@override final  TransactionKind kind;
/// The account of an income or expense, or the source of a transfer.
@override final  String accountId;
/// What each occurrence moves: not zero, above zero for a transfer.
@override final  Money amount;
/// Repeat every this many [unit]s, 1 to [maxRecurrenceInterval].
@override final  int interval;
@override final  RecurrenceUnit unit;
/// The day of the first occurrence.
@override final  CalendarDay startOn;
@override final  RecurrenceShowMode showMode;
/// The day the current schedule applies from: [startOn] when created,
/// the day of the change when the schedule is edited.
@override final  CalendarDay effectiveFrom;
/// 1 when created, +1 each time the schedule changes.
@override final  int version;
/// The destination of a transfer; `null` for income and expense.
@override final  String? toAccountId;
/// The category of an income or expense; `null` for a transfer.
@override final  String? categoryId;
@override@JsonKey() final  String note;
 final  List<String> _tags;
@override@JsonKey() List<String> get tags {
  if (_tags is EqualUnmodifiableListView) return _tags;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_tags);
}

/// The user who created the rule; the writer stamps it on create.
@override@JsonKey() final  String createdBy;
/// When the rule was deleted (soft delete), or `null`.
@override final  DateTime? deletedAt;

/// Create a copy of RecurringRule
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$RecurringRuleCopyWith<_RecurringRule> get copyWith => __$RecurringRuleCopyWithImpl<_RecurringRule>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _RecurringRule&&(identical(other.id, id) || other.id == id)&&(identical(other.kind, kind) || other.kind == kind)&&(identical(other.accountId, accountId) || other.accountId == accountId)&&(identical(other.amount, amount) || other.amount == amount)&&(identical(other.interval, interval) || other.interval == interval)&&(identical(other.unit, unit) || other.unit == unit)&&(identical(other.startOn, startOn) || other.startOn == startOn)&&(identical(other.showMode, showMode) || other.showMode == showMode)&&(identical(other.effectiveFrom, effectiveFrom) || other.effectiveFrom == effectiveFrom)&&(identical(other.version, version) || other.version == version)&&(identical(other.toAccountId, toAccountId) || other.toAccountId == toAccountId)&&(identical(other.categoryId, categoryId) || other.categoryId == categoryId)&&(identical(other.note, note) || other.note == note)&&const DeepCollectionEquality().equals(other.tags, _tags)&&(identical(other.createdBy, createdBy) || other.createdBy == createdBy)&&(identical(other.deletedAt, deletedAt) || other.deletedAt == deletedAt));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,kind,accountId,amount,interval,unit,startOn,showMode,effectiveFrom,version,toAccountId,categoryId,note,const DeepCollectionEquality().hash(_tags),createdBy,deletedAt);
}

@override
String toString() {
    return 'RecurringRule(id: $id, kind: $kind, accountId: $accountId, amount: $amount, interval: $interval, unit: $unit, startOn: $startOn, showMode: $showMode, effectiveFrom: $effectiveFrom, version: $version, toAccountId: $toAccountId, categoryId: $categoryId, note: $note, tags: $tags, createdBy: $createdBy, deletedAt: $deletedAt)';
}


}

/// @nodoc
abstract mixin class _$RecurringRuleCopyWith<$Res> implements $RecurringRuleCopyWith<$Res> {
  factory _$RecurringRuleCopyWith(_RecurringRule value, $Res Function(_RecurringRule) _then) = __$RecurringRuleCopyWithImpl;
@override @useResult
$Res call({
 String id, TransactionKind kind, String accountId, Money amount, int interval, RecurrenceUnit unit, CalendarDay startOn, RecurrenceShowMode showMode, CalendarDay effectiveFrom, int version, String? toAccountId, String? categoryId, String note, List<String> tags, String createdBy, DateTime? deletedAt
});




}
/// @nodoc
class __$RecurringRuleCopyWithImpl<$Res>
    implements _$RecurringRuleCopyWith<$Res> {
  __$RecurringRuleCopyWithImpl(this._self, this._then);

  final _RecurringRule _self;
  final $Res Function(_RecurringRule) _then;

/// Create a copy of RecurringRule
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? kind = null,Object? accountId = null,Object? amount = null,Object? interval = null,Object? unit = null,Object? startOn = null,Object? showMode = null,Object? effectiveFrom = null,Object? version = null,Object? toAccountId = freezed,Object? categoryId = freezed,Object? note = null,Object? tags = null,Object? createdBy = null,Object? deletedAt = freezed,}) {
  return _then(_RecurringRule(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as TransactionKind,accountId: null == accountId ? _self.accountId : accountId // ignore: cast_nullable_to_non_nullable
as String,amount: null == amount ? _self.amount : amount // ignore: cast_nullable_to_non_nullable
as Money,interval: null == interval ? _self.interval : interval // ignore: cast_nullable_to_non_nullable
as int,unit: null == unit ? _self.unit : unit // ignore: cast_nullable_to_non_nullable
as RecurrenceUnit,startOn: null == startOn ? _self.startOn : startOn // ignore: cast_nullable_to_non_nullable
as CalendarDay,showMode: null == showMode ? _self.showMode : showMode // ignore: cast_nullable_to_non_nullable
as RecurrenceShowMode,effectiveFrom: null == effectiveFrom ? _self.effectiveFrom : effectiveFrom // ignore: cast_nullable_to_non_nullable
as CalendarDay,version: null == version ? _self.version : version // ignore: cast_nullable_to_non_nullable
as int,toAccountId: freezed == toAccountId ? _self.toAccountId : toAccountId // ignore: cast_nullable_to_non_nullable
as String?,categoryId: freezed == categoryId ? _self.categoryId : categoryId // ignore: cast_nullable_to_non_nullable
as String?,note: null == note ? _self.note : note // ignore: cast_nullable_to_non_nullable
as String,tags: null == tags ? _self._tags : tags // ignore: cast_nullable_to_non_nullable
as List<String>,createdBy: null == createdBy ? _self.createdBy : createdBy // ignore: cast_nullable_to_non_nullable
as String,deletedAt: freezed == deletedAt ? _self.deletedAt : deletedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

// dart format on
