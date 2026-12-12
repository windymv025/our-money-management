// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'account_ref.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$AccountRef {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is AccountRef);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'AccountRef()';
}


}

/// @nodoc
class $AccountRefCopyWith<$Res>  {
$AccountRefCopyWith(AccountRef _, $Res Function(AccountRef) __);
}


/// Adds pattern-matching-related methods to [AccountRef].
extension AccountRefPatterns on AccountRef {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( Owned value)?  owned,TResult Function( PrivateFundOf value)?  privateFundOf,required TResult orElse(),}){
final _that = this;
switch (_that) {
case Owned() when owned != null:
return owned(_that);case PrivateFundOf() when privateFundOf != null:
return privateFundOf(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( Owned value)  owned,required TResult Function( PrivateFundOf value)  privateFundOf,}){
final _that = this;
switch (_that) {
case Owned():
return owned(_that);case PrivateFundOf():
return privateFundOf(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( Owned value)?  owned,TResult? Function( PrivateFundOf value)?  privateFundOf,}){
final _that = this;
switch (_that) {
case Owned() when owned != null:
return owned(_that);case PrivateFundOf() when privateFundOf != null:
return privateFundOf(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( String accountId)?  owned,TResult Function( String membershipId)?  privateFundOf,required TResult orElse(),}) {final _that = this;
switch (_that) {
case Owned() when owned != null:
return owned(_that.accountId);case PrivateFundOf() when privateFundOf != null:
return privateFundOf(_that.membershipId);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( String accountId)  owned,required TResult Function( String membershipId)  privateFundOf,}) {final _that = this;
switch (_that) {
case Owned():
return owned(_that.accountId);case PrivateFundOf():
return privateFundOf(_that.membershipId);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( String accountId)?  owned,TResult? Function( String membershipId)?  privateFundOf,}) {final _that = this;
switch (_that) {
case Owned() when owned != null:
return owned(_that.accountId);case PrivateFundOf() when privateFundOf != null:
return privateFundOf(_that.membershipId);case _:
  return null;

}
}

}

/// @nodoc


class Owned implements AccountRef {
  const Owned(this.accountId);
  

 final  String accountId;

/// Create a copy of AccountRef
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$OwnedCopyWith<Owned> get copyWith => _$OwnedCopyWithImpl<Owned>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is Owned&&(identical(other.accountId, accountId) || other.accountId == accountId));
}


@override
int get hashCode {
    return Object.hash(runtimeType,accountId);
}

@override
String toString() {
    return 'AccountRef.owned(accountId: $accountId)';
}


}

/// @nodoc
abstract mixin class $OwnedCopyWith<$Res> implements $AccountRefCopyWith<$Res> {
  factory $OwnedCopyWith(Owned value, $Res Function(Owned) _then) = _$OwnedCopyWithImpl;
@useResult
$Res call({
 String accountId
});




}
/// @nodoc
class _$OwnedCopyWithImpl<$Res>
    implements $OwnedCopyWith<$Res> {
  _$OwnedCopyWithImpl(this._self, this._then);

  final Owned _self;
  final $Res Function(Owned) _then;

/// Create a copy of AccountRef
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? accountId = null,}) {
  return _then(Owned(
null == accountId ? _self.accountId : accountId // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class PrivateFundOf implements AccountRef {
  const PrivateFundOf(this.membershipId);
  

 final  String membershipId;

/// Create a copy of AccountRef
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PrivateFundOfCopyWith<PrivateFundOf> get copyWith => _$PrivateFundOfCopyWithImpl<PrivateFundOf>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PrivateFundOf&&(identical(other.membershipId, membershipId) || other.membershipId == membershipId));
}


@override
int get hashCode {
    return Object.hash(runtimeType,membershipId);
}

@override
String toString() {
    return 'AccountRef.privateFundOf(membershipId: $membershipId)';
}


}

/// @nodoc
abstract mixin class $PrivateFundOfCopyWith<$Res> implements $AccountRefCopyWith<$Res> {
  factory $PrivateFundOfCopyWith(PrivateFundOf value, $Res Function(PrivateFundOf) _then) = _$PrivateFundOfCopyWithImpl;
@useResult
$Res call({
 String membershipId
});




}
/// @nodoc
class _$PrivateFundOfCopyWithImpl<$Res>
    implements $PrivateFundOfCopyWith<$Res> {
  _$PrivateFundOfCopyWithImpl(this._self, this._then);

  final PrivateFundOf _self;
  final $Res Function(PrivateFundOf) _then;

/// Create a copy of AccountRef
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? membershipId = null,}) {
  return _then(PrivateFundOf(
null == membershipId ? _self.membershipId : membershipId // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

// dart format on
