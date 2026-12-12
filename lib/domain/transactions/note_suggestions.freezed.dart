// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'note_suggestions.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$NoteSuggestion {

/// A UUID v7 (AD-7: not one of the UUID v5 cases).
 String get id;/// The household whose transactions used the note.
 String get householdId;/// The note as used last, trimmed.
 String get text;/// The `editedAt` (UTC) of the latest transaction with the note.
 DateTime get lastUsedAt;
/// Create a copy of NoteSuggestion
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$NoteSuggestionCopyWith<NoteSuggestion> get copyWith => _$NoteSuggestionCopyWithImpl<NoteSuggestion>(this as NoteSuggestion, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as NoteSuggestion;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is NoteSuggestion&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.householdId, _this.householdId) || other.householdId == _this.householdId)&&(identical(other.text, _this.text) || other.text == _this.text)&&(identical(other.lastUsedAt, _this.lastUsedAt) || other.lastUsedAt == _this.lastUsedAt));
}


@override
int get hashCode {
  final _this = this as NoteSuggestion;
  return Object.hash(runtimeType,_this.id,_this.householdId,_this.text,_this.lastUsedAt);
}

@override
String toString() {
  final _this = this as NoteSuggestion;
  return 'NoteSuggestion(id: ${_this.id}, householdId: ${_this.householdId}, text: ${_this.text}, lastUsedAt: ${_this.lastUsedAt})';
}


}

/// @nodoc
abstract mixin class $NoteSuggestionCopyWith<$Res>  {
  factory $NoteSuggestionCopyWith(NoteSuggestion value, $Res Function(NoteSuggestion) _then) = _$NoteSuggestionCopyWithImpl;
@useResult
$Res call({
 String id, String householdId, String text, DateTime lastUsedAt
});




}
/// @nodoc
class _$NoteSuggestionCopyWithImpl<$Res>
    implements $NoteSuggestionCopyWith<$Res> {
  _$NoteSuggestionCopyWithImpl(this._self, this._then);

  final NoteSuggestion _self;
  final $Res Function(NoteSuggestion) _then;

/// Create a copy of NoteSuggestion
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? householdId = null,Object? text = null,Object? lastUsedAt = null,}) {
  return _then(NoteSuggestion(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,householdId: null == householdId ? _self.householdId : householdId // ignore: cast_nullable_to_non_nullable
as String,text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,lastUsedAt: null == lastUsedAt ? _self.lastUsedAt : lastUsedAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

}


/// Adds pattern-matching-related methods to [NoteSuggestion].
extension NoteSuggestionPatterns on NoteSuggestion {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _NoteSuggestion value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _NoteSuggestion() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _NoteSuggestion value)  $default,){
final _that = this;
switch (_that) {
case _NoteSuggestion():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _NoteSuggestion value)?  $default,){
final _that = this;
switch (_that) {
case _NoteSuggestion() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String householdId,  String text,  DateTime lastUsedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _NoteSuggestion() when $default != null:
return $default(_that.id,_that.householdId,_that.text,_that.lastUsedAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String householdId,  String text,  DateTime lastUsedAt)  $default,) {final _that = this;
switch (_that) {
case _NoteSuggestion():
return $default(_that.id,_that.householdId,_that.text,_that.lastUsedAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String householdId,  String text,  DateTime lastUsedAt)?  $default,) {final _that = this;
switch (_that) {
case _NoteSuggestion() when $default != null:
return $default(_that.id,_that.householdId,_that.text,_that.lastUsedAt);case _:
  return null;

}
}

}

/// @nodoc


class _NoteSuggestion implements NoteSuggestion {
  const _NoteSuggestion({required this.id, required this.householdId, required this.text, required this.lastUsedAt});
  

/// A UUID v7 (AD-7: not one of the UUID v5 cases).
@override final  String id;
/// The household whose transactions used the note.
@override final  String householdId;
/// The note as used last, trimmed.
@override final  String text;
/// The `editedAt` (UTC) of the latest transaction with the note.
@override final  DateTime lastUsedAt;

/// Create a copy of NoteSuggestion
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$NoteSuggestionCopyWith<_NoteSuggestion> get copyWith => __$NoteSuggestionCopyWithImpl<_NoteSuggestion>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _NoteSuggestion&&(identical(other.id, id) || other.id == id)&&(identical(other.householdId, householdId) || other.householdId == householdId)&&(identical(other.text, text) || other.text == text)&&(identical(other.lastUsedAt, lastUsedAt) || other.lastUsedAt == lastUsedAt));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,householdId,text,lastUsedAt);
}

@override
String toString() {
    return 'NoteSuggestion(id: $id, householdId: $householdId, text: $text, lastUsedAt: $lastUsedAt)';
}


}

/// @nodoc
abstract mixin class _$NoteSuggestionCopyWith<$Res> implements $NoteSuggestionCopyWith<$Res> {
  factory _$NoteSuggestionCopyWith(_NoteSuggestion value, $Res Function(_NoteSuggestion) _then) = __$NoteSuggestionCopyWithImpl;
@override @useResult
$Res call({
 String id, String householdId, String text, DateTime lastUsedAt
});




}
/// @nodoc
class __$NoteSuggestionCopyWithImpl<$Res>
    implements _$NoteSuggestionCopyWith<$Res> {
  __$NoteSuggestionCopyWithImpl(this._self, this._then);

  final _NoteSuggestion _self;
  final $Res Function(_NoteSuggestion) _then;

/// Create a copy of NoteSuggestion
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? householdId = null,Object? text = null,Object? lastUsedAt = null,}) {
  return _then(_NoteSuggestion(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,householdId: null == householdId ? _self.householdId : householdId // ignore: cast_nullable_to_non_nullable
as String,text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,lastUsedAt: null == lastUsedAt ? _self.lastUsedAt : lastUsedAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}


}

// dart format on
