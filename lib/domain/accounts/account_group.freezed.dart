// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'account_group.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$AccountGroup {

 String get id; String get name;/// Where the group shows: groups sort by (`sortOrder`, name, id).
 int get sortOrder;/// The account type this group is the default group of, or `null` for
/// a group the owner made. New accounts of that type go to the first
/// live group with it.
 AccountType? get defaultForType;/// When the group was deleted (soft delete), or `null`.
 DateTime? get deletedAt;
/// Create a copy of AccountGroup
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AccountGroupCopyWith<AccountGroup> get copyWith => _$AccountGroupCopyWithImpl<AccountGroup>(this as AccountGroup, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as AccountGroup;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AccountGroup&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.sortOrder, _this.sortOrder) || other.sortOrder == _this.sortOrder)&&(identical(other.defaultForType, _this.defaultForType) || other.defaultForType == _this.defaultForType)&&(identical(other.deletedAt, _this.deletedAt) || other.deletedAt == _this.deletedAt));
}


@override
int get hashCode {
  final _this = this as AccountGroup;
  return Object.hash(runtimeType,_this.id,_this.name,_this.sortOrder,_this.defaultForType,_this.deletedAt);
}

@override
String toString() {
  final _this = this as AccountGroup;
  return 'AccountGroup(id: ${_this.id}, name: ${_this.name}, sortOrder: ${_this.sortOrder}, defaultForType: ${_this.defaultForType}, deletedAt: ${_this.deletedAt})';
}


}

/// @nodoc
abstract mixin class $AccountGroupCopyWith<$Res>  {
  factory $AccountGroupCopyWith(AccountGroup value, $Res Function(AccountGroup) _then) = _$AccountGroupCopyWithImpl;
@useResult
$Res call({
 String id, String name, int sortOrder, AccountType? defaultForType, DateTime? deletedAt
});




}
/// @nodoc
class _$AccountGroupCopyWithImpl<$Res>
    implements $AccountGroupCopyWith<$Res> {
  _$AccountGroupCopyWithImpl(this._self, this._then);

  final AccountGroup _self;
  final $Res Function(AccountGroup) _then;

/// Create a copy of AccountGroup
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? sortOrder = null,Object? defaultForType = freezed,Object? deletedAt = freezed,}) {
  return _then(AccountGroup(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,sortOrder: null == sortOrder ? _self.sortOrder : sortOrder // ignore: cast_nullable_to_non_nullable
as int,defaultForType: freezed == defaultForType ? _self.defaultForType : defaultForType // ignore: cast_nullable_to_non_nullable
as AccountType?,deletedAt: freezed == deletedAt ? _self.deletedAt : deletedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [AccountGroup].
extension AccountGroupPatterns on AccountGroup {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AccountGroup value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AccountGroup() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AccountGroup value)  $default,){
final _that = this;
switch (_that) {
case _AccountGroup():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AccountGroup value)?  $default,){
final _that = this;
switch (_that) {
case _AccountGroup() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String name,  int sortOrder,  AccountType? defaultForType,  DateTime? deletedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AccountGroup() when $default != null:
return $default(_that.id,_that.name,_that.sortOrder,_that.defaultForType,_that.deletedAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String name,  int sortOrder,  AccountType? defaultForType,  DateTime? deletedAt)  $default,) {final _that = this;
switch (_that) {
case _AccountGroup():
return $default(_that.id,_that.name,_that.sortOrder,_that.defaultForType,_that.deletedAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String name,  int sortOrder,  AccountType? defaultForType,  DateTime? deletedAt)?  $default,) {final _that = this;
switch (_that) {
case _AccountGroup() when $default != null:
return $default(_that.id,_that.name,_that.sortOrder,_that.defaultForType,_that.deletedAt);case _:
  return null;

}
}

}

/// @nodoc


class _AccountGroup implements AccountGroup {
  const _AccountGroup({required this.id, required this.name, this.sortOrder = 0, this.defaultForType, this.deletedAt});
  

@override final  String id;
@override final  String name;
/// Where the group shows: groups sort by (`sortOrder`, name, id).
@override@JsonKey() final  int sortOrder;
/// The account type this group is the default group of, or `null` for
/// a group the owner made. New accounts of that type go to the first
/// live group with it.
@override final  AccountType? defaultForType;
/// When the group was deleted (soft delete), or `null`.
@override final  DateTime? deletedAt;

/// Create a copy of AccountGroup
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AccountGroupCopyWith<_AccountGroup> get copyWith => __$AccountGroupCopyWithImpl<_AccountGroup>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AccountGroup&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.sortOrder, sortOrder) || other.sortOrder == sortOrder)&&(identical(other.defaultForType, defaultForType) || other.defaultForType == defaultForType)&&(identical(other.deletedAt, deletedAt) || other.deletedAt == deletedAt));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,name,sortOrder,defaultForType,deletedAt);
}

@override
String toString() {
    return 'AccountGroup(id: $id, name: $name, sortOrder: $sortOrder, defaultForType: $defaultForType, deletedAt: $deletedAt)';
}


}

/// @nodoc
abstract mixin class _$AccountGroupCopyWith<$Res> implements $AccountGroupCopyWith<$Res> {
  factory _$AccountGroupCopyWith(_AccountGroup value, $Res Function(_AccountGroup) _then) = __$AccountGroupCopyWithImpl;
@override @useResult
$Res call({
 String id, String name, int sortOrder, AccountType? defaultForType, DateTime? deletedAt
});




}
/// @nodoc
class __$AccountGroupCopyWithImpl<$Res>
    implements _$AccountGroupCopyWith<$Res> {
  __$AccountGroupCopyWithImpl(this._self, this._then);

  final _AccountGroup _self;
  final $Res Function(_AccountGroup) _then;

/// Create a copy of AccountGroup
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? sortOrder = null,Object? defaultForType = freezed,Object? deletedAt = freezed,}) {
  return _then(_AccountGroup(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,sortOrder: null == sortOrder ? _self.sortOrder : sortOrder // ignore: cast_nullable_to_non_nullable
as int,defaultForType: freezed == defaultForType ? _self.defaultForType : defaultForType // ignore: cast_nullable_to_non_nullable
as AccountType?,deletedAt: freezed == deletedAt ? _self.deletedAt : deletedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

// dart format on
