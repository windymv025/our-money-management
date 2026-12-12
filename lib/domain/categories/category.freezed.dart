// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'category.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$Category {

 String get id; String get name; CategoryKind get kind;/// The parent category, or `null` for a top-level category.
 String? get parentId;/// Where the category shows among its siblings: categories sort by
/// (`sortOrder`, name, id). Every member sees the same order.
 int get sortOrder;/// The key of the category's icon in the app's category icon catalog, or
/// `null` for none. A key the app does not know shows the first letter.
 String? get icon;/// Whether the category is hidden from the pickers for new
/// transactions. Its transactions keep its name and still count.
 bool get hidden;/// When the category was deleted (soft delete), or `null`.
 DateTime? get deletedAt;/// For a deleted category: the category that takes over its
/// transactions (AD-27), or `null` when none does. Always `null` for a
/// live category.
 String? get replacedBy;
/// Create a copy of Category
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CategoryCopyWith<Category> get copyWith => _$CategoryCopyWithImpl<Category>(this as Category, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as Category;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Category&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.kind, _this.kind) || other.kind == _this.kind)&&(identical(other.parentId, _this.parentId) || other.parentId == _this.parentId)&&(identical(other.sortOrder, _this.sortOrder) || other.sortOrder == _this.sortOrder)&&(identical(other.icon, _this.icon) || other.icon == _this.icon)&&(identical(other.hidden, _this.hidden) || other.hidden == _this.hidden)&&(identical(other.deletedAt, _this.deletedAt) || other.deletedAt == _this.deletedAt)&&(identical(other.replacedBy, _this.replacedBy) || other.replacedBy == _this.replacedBy));
}


@override
int get hashCode {
  final _this = this as Category;
  return Object.hash(runtimeType,_this.id,_this.name,_this.kind,_this.parentId,_this.sortOrder,_this.icon,_this.hidden,_this.deletedAt,_this.replacedBy);
}

@override
String toString() {
  final _this = this as Category;
  return 'Category(id: ${_this.id}, name: ${_this.name}, kind: ${_this.kind}, parentId: ${_this.parentId}, sortOrder: ${_this.sortOrder}, icon: ${_this.icon}, hidden: ${_this.hidden}, deletedAt: ${_this.deletedAt}, replacedBy: ${_this.replacedBy})';
}


}

/// @nodoc
abstract mixin class $CategoryCopyWith<$Res>  {
  factory $CategoryCopyWith(Category value, $Res Function(Category) _then) = _$CategoryCopyWithImpl;
@useResult
$Res call({
 String id, String name, CategoryKind kind, String? parentId, int sortOrder, String? icon, bool hidden, DateTime? deletedAt, String? replacedBy
});




}
/// @nodoc
class _$CategoryCopyWithImpl<$Res>
    implements $CategoryCopyWith<$Res> {
  _$CategoryCopyWithImpl(this._self, this._then);

  final Category _self;
  final $Res Function(Category) _then;

/// Create a copy of Category
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? kind = null,Object? parentId = freezed,Object? sortOrder = null,Object? icon = freezed,Object? hidden = null,Object? deletedAt = freezed,Object? replacedBy = freezed,}) {
  return _then(Category(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as CategoryKind,parentId: freezed == parentId ? _self.parentId : parentId // ignore: cast_nullable_to_non_nullable
as String?,sortOrder: null == sortOrder ? _self.sortOrder : sortOrder // ignore: cast_nullable_to_non_nullable
as int,icon: freezed == icon ? _self.icon : icon // ignore: cast_nullable_to_non_nullable
as String?,hidden: null == hidden ? _self.hidden : hidden // ignore: cast_nullable_to_non_nullable
as bool,deletedAt: freezed == deletedAt ? _self.deletedAt : deletedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,replacedBy: freezed == replacedBy ? _self.replacedBy : replacedBy // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [Category].
extension CategoryPatterns on Category {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Category value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Category() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Category value)  $default,){
final _that = this;
switch (_that) {
case _Category():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Category value)?  $default,){
final _that = this;
switch (_that) {
case _Category() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String name,  CategoryKind kind,  String? parentId,  int sortOrder,  String? icon,  bool hidden,  DateTime? deletedAt,  String? replacedBy)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Category() when $default != null:
return $default(_that.id,_that.name,_that.kind,_that.parentId,_that.sortOrder,_that.icon,_that.hidden,_that.deletedAt,_that.replacedBy);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String name,  CategoryKind kind,  String? parentId,  int sortOrder,  String? icon,  bool hidden,  DateTime? deletedAt,  String? replacedBy)  $default,) {final _that = this;
switch (_that) {
case _Category():
return $default(_that.id,_that.name,_that.kind,_that.parentId,_that.sortOrder,_that.icon,_that.hidden,_that.deletedAt,_that.replacedBy);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String name,  CategoryKind kind,  String? parentId,  int sortOrder,  String? icon,  bool hidden,  DateTime? deletedAt,  String? replacedBy)?  $default,) {final _that = this;
switch (_that) {
case _Category() when $default != null:
return $default(_that.id,_that.name,_that.kind,_that.parentId,_that.sortOrder,_that.icon,_that.hidden,_that.deletedAt,_that.replacedBy);case _:
  return null;

}
}

}

/// @nodoc


class _Category implements Category {
  const _Category({required this.id, required this.name, required this.kind, this.parentId, this.sortOrder = 0, this.icon, this.hidden = false, this.deletedAt, this.replacedBy});
  

@override final  String id;
@override final  String name;
@override final  CategoryKind kind;
/// The parent category, or `null` for a top-level category.
@override final  String? parentId;
/// Where the category shows among its siblings: categories sort by
/// (`sortOrder`, name, id). Every member sees the same order.
@override@JsonKey() final  int sortOrder;
/// The key of the category's icon in the app's category icon catalog, or
/// `null` for none. A key the app does not know shows the first letter.
@override final  String? icon;
/// Whether the category is hidden from the pickers for new
/// transactions. Its transactions keep its name and still count.
@override@JsonKey() final  bool hidden;
/// When the category was deleted (soft delete), or `null`.
@override final  DateTime? deletedAt;
/// For a deleted category: the category that takes over its
/// transactions (AD-27), or `null` when none does. Always `null` for a
/// live category.
@override final  String? replacedBy;

/// Create a copy of Category
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CategoryCopyWith<_Category> get copyWith => __$CategoryCopyWithImpl<_Category>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Category&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.kind, kind) || other.kind == kind)&&(identical(other.parentId, parentId) || other.parentId == parentId)&&(identical(other.sortOrder, sortOrder) || other.sortOrder == sortOrder)&&(identical(other.icon, icon) || other.icon == icon)&&(identical(other.hidden, hidden) || other.hidden == hidden)&&(identical(other.deletedAt, deletedAt) || other.deletedAt == deletedAt)&&(identical(other.replacedBy, replacedBy) || other.replacedBy == replacedBy));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,name,kind,parentId,sortOrder,icon,hidden,deletedAt,replacedBy);
}

@override
String toString() {
    return 'Category(id: $id, name: $name, kind: $kind, parentId: $parentId, sortOrder: $sortOrder, icon: $icon, hidden: $hidden, deletedAt: $deletedAt, replacedBy: $replacedBy)';
}


}

/// @nodoc
abstract mixin class _$CategoryCopyWith<$Res> implements $CategoryCopyWith<$Res> {
  factory _$CategoryCopyWith(_Category value, $Res Function(_Category) _then) = __$CategoryCopyWithImpl;
@override @useResult
$Res call({
 String id, String name, CategoryKind kind, String? parentId, int sortOrder, String? icon, bool hidden, DateTime? deletedAt, String? replacedBy
});




}
/// @nodoc
class __$CategoryCopyWithImpl<$Res>
    implements _$CategoryCopyWith<$Res> {
  __$CategoryCopyWithImpl(this._self, this._then);

  final _Category _self;
  final $Res Function(_Category) _then;

/// Create a copy of Category
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? kind = null,Object? parentId = freezed,Object? sortOrder = null,Object? icon = freezed,Object? hidden = null,Object? deletedAt = freezed,Object? replacedBy = freezed,}) {
  return _then(_Category(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as CategoryKind,parentId: freezed == parentId ? _self.parentId : parentId // ignore: cast_nullable_to_non_nullable
as String?,sortOrder: null == sortOrder ? _self.sortOrder : sortOrder // ignore: cast_nullable_to_non_nullable
as int,icon: freezed == icon ? _self.icon : icon // ignore: cast_nullable_to_non_nullable
as String?,hidden: null == hidden ? _self.hidden : hidden // ignore: cast_nullable_to_non_nullable
as bool,deletedAt: freezed == deletedAt ? _self.deletedAt : deletedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,replacedBy: freezed == replacedBy ? _self.replacedBy : replacedBy // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

// dart format on
