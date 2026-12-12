// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'private_zone.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$PrivateZone {

/// The membership the zone belongs to; also the document ID.
 String get membershipId;/// The private fund that receives incoming transfers (Quỹ nhận mặc
/// định), or `null` when there is none. It may name a fund that is no
/// longer valid (deleted or archived on another device): read it
/// through `receivingFundOf`.
 String? get defaultReceivingFundId;
/// Create a copy of PrivateZone
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PrivateZoneCopyWith<PrivateZone> get copyWith => _$PrivateZoneCopyWithImpl<PrivateZone>(this as PrivateZone, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as PrivateZone;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PrivateZone&&(identical(other.membershipId, _this.membershipId) || other.membershipId == _this.membershipId)&&(identical(other.defaultReceivingFundId, _this.defaultReceivingFundId) || other.defaultReceivingFundId == _this.defaultReceivingFundId));
}


@override
int get hashCode {
  final _this = this as PrivateZone;
  return Object.hash(runtimeType,_this.membershipId,_this.defaultReceivingFundId);
}

@override
String toString() {
  final _this = this as PrivateZone;
  return 'PrivateZone(membershipId: ${_this.membershipId}, defaultReceivingFundId: ${_this.defaultReceivingFundId})';
}


}

/// @nodoc
abstract mixin class $PrivateZoneCopyWith<$Res>  {
  factory $PrivateZoneCopyWith(PrivateZone value, $Res Function(PrivateZone) _then) = _$PrivateZoneCopyWithImpl;
@useResult
$Res call({
 String membershipId, String? defaultReceivingFundId
});




}
/// @nodoc
class _$PrivateZoneCopyWithImpl<$Res>
    implements $PrivateZoneCopyWith<$Res> {
  _$PrivateZoneCopyWithImpl(this._self, this._then);

  final PrivateZone _self;
  final $Res Function(PrivateZone) _then;

/// Create a copy of PrivateZone
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? membershipId = null,Object? defaultReceivingFundId = freezed,}) {
  return _then(PrivateZone(
membershipId: null == membershipId ? _self.membershipId : membershipId // ignore: cast_nullable_to_non_nullable
as String,defaultReceivingFundId: freezed == defaultReceivingFundId ? _self.defaultReceivingFundId : defaultReceivingFundId // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [PrivateZone].
extension PrivateZonePatterns on PrivateZone {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PrivateZone value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PrivateZone() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PrivateZone value)  $default,){
final _that = this;
switch (_that) {
case _PrivateZone():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PrivateZone value)?  $default,){
final _that = this;
switch (_that) {
case _PrivateZone() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String membershipId,  String? defaultReceivingFundId)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PrivateZone() when $default != null:
return $default(_that.membershipId,_that.defaultReceivingFundId);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String membershipId,  String? defaultReceivingFundId)  $default,) {final _that = this;
switch (_that) {
case _PrivateZone():
return $default(_that.membershipId,_that.defaultReceivingFundId);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String membershipId,  String? defaultReceivingFundId)?  $default,) {final _that = this;
switch (_that) {
case _PrivateZone() when $default != null:
return $default(_that.membershipId,_that.defaultReceivingFundId);case _:
  return null;

}
}

}

/// @nodoc


class _PrivateZone implements PrivateZone {
  const _PrivateZone({required this.membershipId, this.defaultReceivingFundId});
  

/// The membership the zone belongs to; also the document ID.
@override final  String membershipId;
/// The private fund that receives incoming transfers (Quỹ nhận mặc
/// định), or `null` when there is none. It may name a fund that is no
/// longer valid (deleted or archived on another device): read it
/// through `receivingFundOf`.
@override final  String? defaultReceivingFundId;

/// Create a copy of PrivateZone
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PrivateZoneCopyWith<_PrivateZone> get copyWith => __$PrivateZoneCopyWithImpl<_PrivateZone>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _PrivateZone&&(identical(other.membershipId, membershipId) || other.membershipId == membershipId)&&(identical(other.defaultReceivingFundId, defaultReceivingFundId) || other.defaultReceivingFundId == defaultReceivingFundId));
}


@override
int get hashCode {
    return Object.hash(runtimeType,membershipId,defaultReceivingFundId);
}

@override
String toString() {
    return 'PrivateZone(membershipId: $membershipId, defaultReceivingFundId: $defaultReceivingFundId)';
}


}

/// @nodoc
abstract mixin class _$PrivateZoneCopyWith<$Res> implements $PrivateZoneCopyWith<$Res> {
  factory _$PrivateZoneCopyWith(_PrivateZone value, $Res Function(_PrivateZone) _then) = __$PrivateZoneCopyWithImpl;
@override @useResult
$Res call({
 String membershipId, String? defaultReceivingFundId
});




}
/// @nodoc
class __$PrivateZoneCopyWithImpl<$Res>
    implements _$PrivateZoneCopyWith<$Res> {
  __$PrivateZoneCopyWithImpl(this._self, this._then);

  final _PrivateZone _self;
  final $Res Function(_PrivateZone) _then;

/// Create a copy of PrivateZone
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? membershipId = null,Object? defaultReceivingFundId = freezed,}) {
  return _then(_PrivateZone(
membershipId: null == membershipId ? _self.membershipId : membershipId // ignore: cast_nullable_to_non_nullable
as String,defaultReceivingFundId: freezed == defaultReceivingFundId ? _self.defaultReceivingFundId : defaultReceivingFundId // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

// dart format on
