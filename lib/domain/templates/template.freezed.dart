// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'template.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$TransactionTemplate {

 String get id; String get name;/// Income, expense or transfer; never changes once created.
 TransactionKind get kind;/// The account of an income or expense, or the source of a transfer.
 String get accountId;/// The amount, or `null` when the user types it each time.
 Money? get amount;/// The destination of a transfer; `null` for income and expense.
 String? get toAccountId;/// The category of an income or expense; `null` for a transfer.
 String? get categoryId; String get note; List<String> get tags;/// Where the template shows: templates sort by (`sortOrder`, name, id).
 int get sortOrder;/// When the template was deleted (soft delete), or `null`.
 DateTime? get deletedAt;
/// Create a copy of TransactionTemplate
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$TransactionTemplateCopyWith<TransactionTemplate> get copyWith => _$TransactionTemplateCopyWithImpl<TransactionTemplate>(this as TransactionTemplate, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as TransactionTemplate;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is TransactionTemplate&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.kind, _this.kind) || other.kind == _this.kind)&&(identical(other.accountId, _this.accountId) || other.accountId == _this.accountId)&&(identical(other.amount, _this.amount) || other.amount == _this.amount)&&(identical(other.toAccountId, _this.toAccountId) || other.toAccountId == _this.toAccountId)&&(identical(other.categoryId, _this.categoryId) || other.categoryId == _this.categoryId)&&(identical(other.note, _this.note) || other.note == _this.note)&&const DeepCollectionEquality().equals(other.tags, _this.tags)&&(identical(other.sortOrder, _this.sortOrder) || other.sortOrder == _this.sortOrder)&&(identical(other.deletedAt, _this.deletedAt) || other.deletedAt == _this.deletedAt));
}


@override
int get hashCode {
  final _this = this as TransactionTemplate;
  return Object.hash(runtimeType,_this.id,_this.name,_this.kind,_this.accountId,_this.amount,_this.toAccountId,_this.categoryId,_this.note,const DeepCollectionEquality().hash(_this.tags),_this.sortOrder,_this.deletedAt);
}

@override
String toString() {
  final _this = this as TransactionTemplate;
  return 'TransactionTemplate(id: ${_this.id}, name: ${_this.name}, kind: ${_this.kind}, accountId: ${_this.accountId}, amount: ${_this.amount}, toAccountId: ${_this.toAccountId}, categoryId: ${_this.categoryId}, note: ${_this.note}, tags: ${_this.tags}, sortOrder: ${_this.sortOrder}, deletedAt: ${_this.deletedAt})';
}


}

/// @nodoc
abstract mixin class $TransactionTemplateCopyWith<$Res>  {
  factory $TransactionTemplateCopyWith(TransactionTemplate value, $Res Function(TransactionTemplate) _then) = _$TransactionTemplateCopyWithImpl;
@useResult
$Res call({
 String id, String name, TransactionKind kind, String accountId, Money? amount, String? toAccountId, String? categoryId, String note, List<String> tags, int sortOrder, DateTime? deletedAt
});




}
/// @nodoc
class _$TransactionTemplateCopyWithImpl<$Res>
    implements $TransactionTemplateCopyWith<$Res> {
  _$TransactionTemplateCopyWithImpl(this._self, this._then);

  final TransactionTemplate _self;
  final $Res Function(TransactionTemplate) _then;

/// Create a copy of TransactionTemplate
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? kind = null,Object? accountId = null,Object? amount = freezed,Object? toAccountId = freezed,Object? categoryId = freezed,Object? note = null,Object? tags = null,Object? sortOrder = null,Object? deletedAt = freezed,}) {
  return _then(TransactionTemplate(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as TransactionKind,accountId: null == accountId ? _self.accountId : accountId // ignore: cast_nullable_to_non_nullable
as String,amount: freezed == amount ? _self.amount : amount // ignore: cast_nullable_to_non_nullable
as Money?,toAccountId: freezed == toAccountId ? _self.toAccountId : toAccountId // ignore: cast_nullable_to_non_nullable
as String?,categoryId: freezed == categoryId ? _self.categoryId : categoryId // ignore: cast_nullable_to_non_nullable
as String?,note: null == note ? _self.note : note // ignore: cast_nullable_to_non_nullable
as String,tags: null == tags ? _self.tags : tags // ignore: cast_nullable_to_non_nullable
as List<String>,sortOrder: null == sortOrder ? _self.sortOrder : sortOrder // ignore: cast_nullable_to_non_nullable
as int,deletedAt: freezed == deletedAt ? _self.deletedAt : deletedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [TransactionTemplate].
extension TransactionTemplatePatterns on TransactionTemplate {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _TransactionTemplate value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _TransactionTemplate() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _TransactionTemplate value)  $default,){
final _that = this;
switch (_that) {
case _TransactionTemplate():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _TransactionTemplate value)?  $default,){
final _that = this;
switch (_that) {
case _TransactionTemplate() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String name,  TransactionKind kind,  String accountId,  Money? amount,  String? toAccountId,  String? categoryId,  String note,  List<String> tags,  int sortOrder,  DateTime? deletedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _TransactionTemplate() when $default != null:
return $default(_that.id,_that.name,_that.kind,_that.accountId,_that.amount,_that.toAccountId,_that.categoryId,_that.note,_that.tags,_that.sortOrder,_that.deletedAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String name,  TransactionKind kind,  String accountId,  Money? amount,  String? toAccountId,  String? categoryId,  String note,  List<String> tags,  int sortOrder,  DateTime? deletedAt)  $default,) {final _that = this;
switch (_that) {
case _TransactionTemplate():
return $default(_that.id,_that.name,_that.kind,_that.accountId,_that.amount,_that.toAccountId,_that.categoryId,_that.note,_that.tags,_that.sortOrder,_that.deletedAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String name,  TransactionKind kind,  String accountId,  Money? amount,  String? toAccountId,  String? categoryId,  String note,  List<String> tags,  int sortOrder,  DateTime? deletedAt)?  $default,) {final _that = this;
switch (_that) {
case _TransactionTemplate() when $default != null:
return $default(_that.id,_that.name,_that.kind,_that.accountId,_that.amount,_that.toAccountId,_that.categoryId,_that.note,_that.tags,_that.sortOrder,_that.deletedAt);case _:
  return null;

}
}

}

/// @nodoc


class _TransactionTemplate implements TransactionTemplate {
  const _TransactionTemplate({required this.id, required this.name, required this.kind, required this.accountId, this.amount, this.toAccountId, this.categoryId, this.note = '',  List<String> tags = const <String>[], this.sortOrder = 0, this.deletedAt}): _tags = tags;
  

@override final  String id;
@override final  String name;
/// Income, expense or transfer; never changes once created.
@override final  TransactionKind kind;
/// The account of an income or expense, or the source of a transfer.
@override final  String accountId;
/// The amount, or `null` when the user types it each time.
@override final  Money? amount;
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

/// Where the template shows: templates sort by (`sortOrder`, name, id).
@override@JsonKey() final  int sortOrder;
/// When the template was deleted (soft delete), or `null`.
@override final  DateTime? deletedAt;

/// Create a copy of TransactionTemplate
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$TransactionTemplateCopyWith<_TransactionTemplate> get copyWith => __$TransactionTemplateCopyWithImpl<_TransactionTemplate>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _TransactionTemplate&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.kind, kind) || other.kind == kind)&&(identical(other.accountId, accountId) || other.accountId == accountId)&&(identical(other.amount, amount) || other.amount == amount)&&(identical(other.toAccountId, toAccountId) || other.toAccountId == toAccountId)&&(identical(other.categoryId, categoryId) || other.categoryId == categoryId)&&(identical(other.note, note) || other.note == note)&&const DeepCollectionEquality().equals(other.tags, _tags)&&(identical(other.sortOrder, sortOrder) || other.sortOrder == sortOrder)&&(identical(other.deletedAt, deletedAt) || other.deletedAt == deletedAt));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,name,kind,accountId,amount,toAccountId,categoryId,note,const DeepCollectionEquality().hash(_tags),sortOrder,deletedAt);
}

@override
String toString() {
    return 'TransactionTemplate(id: $id, name: $name, kind: $kind, accountId: $accountId, amount: $amount, toAccountId: $toAccountId, categoryId: $categoryId, note: $note, tags: $tags, sortOrder: $sortOrder, deletedAt: $deletedAt)';
}


}

/// @nodoc
abstract mixin class _$TransactionTemplateCopyWith<$Res> implements $TransactionTemplateCopyWith<$Res> {
  factory _$TransactionTemplateCopyWith(_TransactionTemplate value, $Res Function(_TransactionTemplate) _then) = __$TransactionTemplateCopyWithImpl;
@override @useResult
$Res call({
 String id, String name, TransactionKind kind, String accountId, Money? amount, String? toAccountId, String? categoryId, String note, List<String> tags, int sortOrder, DateTime? deletedAt
});




}
/// @nodoc
class __$TransactionTemplateCopyWithImpl<$Res>
    implements _$TransactionTemplateCopyWith<$Res> {
  __$TransactionTemplateCopyWithImpl(this._self, this._then);

  final _TransactionTemplate _self;
  final $Res Function(_TransactionTemplate) _then;

/// Create a copy of TransactionTemplate
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? kind = null,Object? accountId = null,Object? amount = freezed,Object? toAccountId = freezed,Object? categoryId = freezed,Object? note = null,Object? tags = null,Object? sortOrder = null,Object? deletedAt = freezed,}) {
  return _then(_TransactionTemplate(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as TransactionKind,accountId: null == accountId ? _self.accountId : accountId // ignore: cast_nullable_to_non_nullable
as String,amount: freezed == amount ? _self.amount : amount // ignore: cast_nullable_to_non_nullable
as Money?,toAccountId: freezed == toAccountId ? _self.toAccountId : toAccountId // ignore: cast_nullable_to_non_nullable
as String?,categoryId: freezed == categoryId ? _self.categoryId : categoryId // ignore: cast_nullable_to_non_nullable
as String?,note: null == note ? _self.note : note // ignore: cast_nullable_to_non_nullable
as String,tags: null == tags ? _self._tags : tags // ignore: cast_nullable_to_non_nullable
as List<String>,sortOrder: null == sortOrder ? _self.sortOrder : sortOrder // ignore: cast_nullable_to_non_nullable
as int,deletedAt: freezed == deletedAt ? _self.deletedAt : deletedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

// dart format on
