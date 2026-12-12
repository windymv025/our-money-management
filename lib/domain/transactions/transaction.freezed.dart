// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'transaction.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$Transaction {

 String get id; Money get amount; CalendarDay get occurredOn; DateTime get occurredAt; String get createdBy; DateTime get createdAt; String get updatedBy; DateTime get editedAt; String get note; List<String> get tags; TransactionOrigin get origin; String? get fxToMain; String? get ruleId; int? get ruleVersion; String? get generatedBy; String? get importBatchId; String? get proposalId; DateTime? get deletedAt;
/// Create a copy of Transaction
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$TransactionCopyWith<Transaction> get copyWith => _$TransactionCopyWithImpl<Transaction>(this as Transaction, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as Transaction;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Transaction&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.amount, _this.amount) || other.amount == _this.amount)&&(identical(other.occurredOn, _this.occurredOn) || other.occurredOn == _this.occurredOn)&&(identical(other.occurredAt, _this.occurredAt) || other.occurredAt == _this.occurredAt)&&(identical(other.createdBy, _this.createdBy) || other.createdBy == _this.createdBy)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&(identical(other.updatedBy, _this.updatedBy) || other.updatedBy == _this.updatedBy)&&(identical(other.editedAt, _this.editedAt) || other.editedAt == _this.editedAt)&&(identical(other.note, _this.note) || other.note == _this.note)&&const DeepCollectionEquality().equals(other.tags, _this.tags)&&(identical(other.origin, _this.origin) || other.origin == _this.origin)&&(identical(other.fxToMain, _this.fxToMain) || other.fxToMain == _this.fxToMain)&&(identical(other.ruleId, _this.ruleId) || other.ruleId == _this.ruleId)&&(identical(other.ruleVersion, _this.ruleVersion) || other.ruleVersion == _this.ruleVersion)&&(identical(other.generatedBy, _this.generatedBy) || other.generatedBy == _this.generatedBy)&&(identical(other.importBatchId, _this.importBatchId) || other.importBatchId == _this.importBatchId)&&(identical(other.proposalId, _this.proposalId) || other.proposalId == _this.proposalId)&&(identical(other.deletedAt, _this.deletedAt) || other.deletedAt == _this.deletedAt));
}


@override
int get hashCode {
  final _this = this as Transaction;
  return Object.hash(runtimeType,_this.id,_this.amount,_this.occurredOn,_this.occurredAt,_this.createdBy,_this.createdAt,_this.updatedBy,_this.editedAt,_this.note,const DeepCollectionEquality().hash(_this.tags),_this.origin,_this.fxToMain,_this.ruleId,_this.ruleVersion,_this.generatedBy,_this.importBatchId,_this.proposalId,_this.deletedAt);
}

@override
String toString() {
  final _this = this as Transaction;
  return 'Transaction(id: ${_this.id}, amount: ${_this.amount}, occurredOn: ${_this.occurredOn}, occurredAt: ${_this.occurredAt}, createdBy: ${_this.createdBy}, createdAt: ${_this.createdAt}, updatedBy: ${_this.updatedBy}, editedAt: ${_this.editedAt}, note: ${_this.note}, tags: ${_this.tags}, origin: ${_this.origin}, fxToMain: ${_this.fxToMain}, ruleId: ${_this.ruleId}, ruleVersion: ${_this.ruleVersion}, generatedBy: ${_this.generatedBy}, importBatchId: ${_this.importBatchId}, proposalId: ${_this.proposalId}, deletedAt: ${_this.deletedAt})';
}


}

/// @nodoc
abstract mixin class $TransactionCopyWith<$Res>  {
  factory $TransactionCopyWith(Transaction value, $Res Function(Transaction) _then) = _$TransactionCopyWithImpl;
@useResult
$Res call({
 String id, Money amount, CalendarDay occurredOn, DateTime occurredAt, String createdBy, DateTime createdAt, String updatedBy, DateTime editedAt, String note, List<String> tags, TransactionOrigin origin, String? fxToMain, String? ruleId, int? ruleVersion, String? generatedBy, String? importBatchId, String? proposalId, DateTime? deletedAt
});




}
/// @nodoc
class _$TransactionCopyWithImpl<$Res>
    implements $TransactionCopyWith<$Res> {
  _$TransactionCopyWithImpl(this._self, this._then);

  final Transaction _self;
  final $Res Function(Transaction) _then;

/// Create a copy of Transaction
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? amount = null,Object? occurredOn = null,Object? occurredAt = null,Object? createdBy = null,Object? createdAt = null,Object? updatedBy = null,Object? editedAt = null,Object? note = null,Object? tags = null,Object? origin = null,Object? fxToMain = freezed,Object? ruleId = freezed,Object? ruleVersion = freezed,Object? generatedBy = freezed,Object? importBatchId = freezed,Object? proposalId = freezed,Object? deletedAt = freezed,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,amount: null == amount ? _self.amount : amount // ignore: cast_nullable_to_non_nullable
as Money,occurredOn: null == occurredOn ? _self.occurredOn : occurredOn // ignore: cast_nullable_to_non_nullable
as CalendarDay,occurredAt: null == occurredAt ? _self.occurredAt : occurredAt // ignore: cast_nullable_to_non_nullable
as DateTime,createdBy: null == createdBy ? _self.createdBy : createdBy // ignore: cast_nullable_to_non_nullable
as String,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,updatedBy: null == updatedBy ? _self.updatedBy : updatedBy // ignore: cast_nullable_to_non_nullable
as String,editedAt: null == editedAt ? _self.editedAt : editedAt // ignore: cast_nullable_to_non_nullable
as DateTime,note: null == note ? _self.note : note // ignore: cast_nullable_to_non_nullable
as String,tags: null == tags ? _self.tags : tags // ignore: cast_nullable_to_non_nullable
as List<String>,origin: null == origin ? _self.origin : origin // ignore: cast_nullable_to_non_nullable
as TransactionOrigin,fxToMain: freezed == fxToMain ? _self.fxToMain : fxToMain // ignore: cast_nullable_to_non_nullable
as String?,ruleId: freezed == ruleId ? _self.ruleId : ruleId // ignore: cast_nullable_to_non_nullable
as String?,ruleVersion: freezed == ruleVersion ? _self.ruleVersion : ruleVersion // ignore: cast_nullable_to_non_nullable
as int?,generatedBy: freezed == generatedBy ? _self.generatedBy : generatedBy // ignore: cast_nullable_to_non_nullable
as String?,importBatchId: freezed == importBatchId ? _self.importBatchId : importBatchId // ignore: cast_nullable_to_non_nullable
as String?,proposalId: freezed == proposalId ? _self.proposalId : proposalId // ignore: cast_nullable_to_non_nullable
as String?,deletedAt: freezed == deletedAt ? _self.deletedAt : deletedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [Transaction].
extension TransactionPatterns on Transaction {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( Income value)?  income,TResult Function( Expense value)?  expense,TResult Function( Transfer value)?  transfer,required TResult orElse(),}){
final _that = this;
switch (_that) {
case Income() when income != null:
return income(_that);case Expense() when expense != null:
return expense(_that);case Transfer() when transfer != null:
return transfer(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( Income value)  income,required TResult Function( Expense value)  expense,required TResult Function( Transfer value)  transfer,}){
final _that = this;
switch (_that) {
case Income():
return income(_that);case Expense():
return expense(_that);case Transfer():
return transfer(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( Income value)?  income,TResult? Function( Expense value)?  expense,TResult? Function( Transfer value)?  transfer,}){
final _that = this;
switch (_that) {
case Income() when income != null:
return income(_that);case Expense() when expense != null:
return expense(_that);case Transfer() when transfer != null:
return transfer(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( String id,  Money amount,  CalendarDay occurredOn,  DateTime occurredAt,  AccountRef account,  String categoryId,  String createdBy,  DateTime createdAt,  String updatedBy,  DateTime editedAt,  String note,  List<String> tags,  TransactionOrigin origin,  String? fxToMain,  String? ruleId,  int? ruleVersion,  String? generatedBy,  String? importBatchId,  String? proposalId,  String? eventId,  DateTime? deletedAt)?  income,TResult Function( String id,  Money amount,  CalendarDay occurredOn,  DateTime occurredAt,  AccountRef account,  String categoryId,  String createdBy,  DateTime createdAt,  String updatedBy,  DateTime editedAt,  String note,  List<String> tags,  TransactionOrigin origin,  String? fxToMain,  String? feeOf,  String? ruleId,  int? ruleVersion,  String? generatedBy,  String? importBatchId,  String? proposalId,  String? eventId,  DateTime? deletedAt)?  expense,TResult Function( String id,  Money amount,  CalendarDay occurredOn,  DateTime occurredAt,  AccountRef from,  AccountRef to,  String createdBy,  DateTime createdAt,  String updatedBy,  DateTime editedAt,  String note,  List<String> tags,  TransactionOrigin origin,  String? fxToMain,  Money? toAmount,  String? toFxToMain,  String? ruleId,  int? ruleVersion,  String? generatedBy,  String? importBatchId,  String? proposalId,  DateTime? deletedAt)?  transfer,required TResult orElse(),}) {final _that = this;
switch (_that) {
case Income() when income != null:
return income(_that.id,_that.amount,_that.occurredOn,_that.occurredAt,_that.account,_that.categoryId,_that.createdBy,_that.createdAt,_that.updatedBy,_that.editedAt,_that.note,_that.tags,_that.origin,_that.fxToMain,_that.ruleId,_that.ruleVersion,_that.generatedBy,_that.importBatchId,_that.proposalId,_that.eventId,_that.deletedAt);case Expense() when expense != null:
return expense(_that.id,_that.amount,_that.occurredOn,_that.occurredAt,_that.account,_that.categoryId,_that.createdBy,_that.createdAt,_that.updatedBy,_that.editedAt,_that.note,_that.tags,_that.origin,_that.fxToMain,_that.feeOf,_that.ruleId,_that.ruleVersion,_that.generatedBy,_that.importBatchId,_that.proposalId,_that.eventId,_that.deletedAt);case Transfer() when transfer != null:
return transfer(_that.id,_that.amount,_that.occurredOn,_that.occurredAt,_that.from,_that.to,_that.createdBy,_that.createdAt,_that.updatedBy,_that.editedAt,_that.note,_that.tags,_that.origin,_that.fxToMain,_that.toAmount,_that.toFxToMain,_that.ruleId,_that.ruleVersion,_that.generatedBy,_that.importBatchId,_that.proposalId,_that.deletedAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( String id,  Money amount,  CalendarDay occurredOn,  DateTime occurredAt,  AccountRef account,  String categoryId,  String createdBy,  DateTime createdAt,  String updatedBy,  DateTime editedAt,  String note,  List<String> tags,  TransactionOrigin origin,  String? fxToMain,  String? ruleId,  int? ruleVersion,  String? generatedBy,  String? importBatchId,  String? proposalId,  String? eventId,  DateTime? deletedAt)  income,required TResult Function( String id,  Money amount,  CalendarDay occurredOn,  DateTime occurredAt,  AccountRef account,  String categoryId,  String createdBy,  DateTime createdAt,  String updatedBy,  DateTime editedAt,  String note,  List<String> tags,  TransactionOrigin origin,  String? fxToMain,  String? feeOf,  String? ruleId,  int? ruleVersion,  String? generatedBy,  String? importBatchId,  String? proposalId,  String? eventId,  DateTime? deletedAt)  expense,required TResult Function( String id,  Money amount,  CalendarDay occurredOn,  DateTime occurredAt,  AccountRef from,  AccountRef to,  String createdBy,  DateTime createdAt,  String updatedBy,  DateTime editedAt,  String note,  List<String> tags,  TransactionOrigin origin,  String? fxToMain,  Money? toAmount,  String? toFxToMain,  String? ruleId,  int? ruleVersion,  String? generatedBy,  String? importBatchId,  String? proposalId,  DateTime? deletedAt)  transfer,}) {final _that = this;
switch (_that) {
case Income():
return income(_that.id,_that.amount,_that.occurredOn,_that.occurredAt,_that.account,_that.categoryId,_that.createdBy,_that.createdAt,_that.updatedBy,_that.editedAt,_that.note,_that.tags,_that.origin,_that.fxToMain,_that.ruleId,_that.ruleVersion,_that.generatedBy,_that.importBatchId,_that.proposalId,_that.eventId,_that.deletedAt);case Expense():
return expense(_that.id,_that.amount,_that.occurredOn,_that.occurredAt,_that.account,_that.categoryId,_that.createdBy,_that.createdAt,_that.updatedBy,_that.editedAt,_that.note,_that.tags,_that.origin,_that.fxToMain,_that.feeOf,_that.ruleId,_that.ruleVersion,_that.generatedBy,_that.importBatchId,_that.proposalId,_that.eventId,_that.deletedAt);case Transfer():
return transfer(_that.id,_that.amount,_that.occurredOn,_that.occurredAt,_that.from,_that.to,_that.createdBy,_that.createdAt,_that.updatedBy,_that.editedAt,_that.note,_that.tags,_that.origin,_that.fxToMain,_that.toAmount,_that.toFxToMain,_that.ruleId,_that.ruleVersion,_that.generatedBy,_that.importBatchId,_that.proposalId,_that.deletedAt);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( String id,  Money amount,  CalendarDay occurredOn,  DateTime occurredAt,  AccountRef account,  String categoryId,  String createdBy,  DateTime createdAt,  String updatedBy,  DateTime editedAt,  String note,  List<String> tags,  TransactionOrigin origin,  String? fxToMain,  String? ruleId,  int? ruleVersion,  String? generatedBy,  String? importBatchId,  String? proposalId,  String? eventId,  DateTime? deletedAt)?  income,TResult? Function( String id,  Money amount,  CalendarDay occurredOn,  DateTime occurredAt,  AccountRef account,  String categoryId,  String createdBy,  DateTime createdAt,  String updatedBy,  DateTime editedAt,  String note,  List<String> tags,  TransactionOrigin origin,  String? fxToMain,  String? feeOf,  String? ruleId,  int? ruleVersion,  String? generatedBy,  String? importBatchId,  String? proposalId,  String? eventId,  DateTime? deletedAt)?  expense,TResult? Function( String id,  Money amount,  CalendarDay occurredOn,  DateTime occurredAt,  AccountRef from,  AccountRef to,  String createdBy,  DateTime createdAt,  String updatedBy,  DateTime editedAt,  String note,  List<String> tags,  TransactionOrigin origin,  String? fxToMain,  Money? toAmount,  String? toFxToMain,  String? ruleId,  int? ruleVersion,  String? generatedBy,  String? importBatchId,  String? proposalId,  DateTime? deletedAt)?  transfer,}) {final _that = this;
switch (_that) {
case Income() when income != null:
return income(_that.id,_that.amount,_that.occurredOn,_that.occurredAt,_that.account,_that.categoryId,_that.createdBy,_that.createdAt,_that.updatedBy,_that.editedAt,_that.note,_that.tags,_that.origin,_that.fxToMain,_that.ruleId,_that.ruleVersion,_that.generatedBy,_that.importBatchId,_that.proposalId,_that.eventId,_that.deletedAt);case Expense() when expense != null:
return expense(_that.id,_that.amount,_that.occurredOn,_that.occurredAt,_that.account,_that.categoryId,_that.createdBy,_that.createdAt,_that.updatedBy,_that.editedAt,_that.note,_that.tags,_that.origin,_that.fxToMain,_that.feeOf,_that.ruleId,_that.ruleVersion,_that.generatedBy,_that.importBatchId,_that.proposalId,_that.eventId,_that.deletedAt);case Transfer() when transfer != null:
return transfer(_that.id,_that.amount,_that.occurredOn,_that.occurredAt,_that.from,_that.to,_that.createdBy,_that.createdAt,_that.updatedBy,_that.editedAt,_that.note,_that.tags,_that.origin,_that.fxToMain,_that.toAmount,_that.toFxToMain,_that.ruleId,_that.ruleVersion,_that.generatedBy,_that.importBatchId,_that.proposalId,_that.deletedAt);case _:
  return null;

}
}

}

/// @nodoc


class Income extends Transaction {
  const Income({required this.id, required this.amount, required this.occurredOn, required this.occurredAt, required this.account, required this.categoryId, required this.createdBy, required this.createdAt, required this.updatedBy, required this.editedAt, this.note = '',  List<String> tags = const <String>[], this.origin = TransactionOrigin.normal, this.fxToMain, this.ruleId, this.ruleVersion, this.generatedBy, this.importBatchId, this.proposalId, this.eventId, this.deletedAt}): _tags = tags,super._();
  

@override final  String id;
@override final  Money amount;
@override final  CalendarDay occurredOn;
@override final  DateTime occurredAt;
 final  AccountRef account;
 final  String categoryId;
@override final  String createdBy;
@override final  DateTime createdAt;
@override final  String updatedBy;
@override final  DateTime editedAt;
@override@JsonKey() final  String note;
 final  List<String> _tags;
@override@JsonKey() List<String> get tags {
  if (_tags is EqualUnmodifiableListView) return _tags;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_tags);
}

@override@JsonKey() final  TransactionOrigin origin;
@override final  String? fxToMain;
@override final  String? ruleId;
@override final  int? ruleVersion;
@override final  String? generatedBy;
@override final  String? importBatchId;
@override final  String? proposalId;
 final  String? eventId;
@override final  DateTime? deletedAt;

/// Create a copy of Transaction
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$IncomeCopyWith<Income> get copyWith => _$IncomeCopyWithImpl<Income>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is Income&&(identical(other.id, id) || other.id == id)&&(identical(other.amount, amount) || other.amount == amount)&&(identical(other.occurredOn, occurredOn) || other.occurredOn == occurredOn)&&(identical(other.occurredAt, occurredAt) || other.occurredAt == occurredAt)&&(identical(other.account, account) || other.account == account)&&(identical(other.categoryId, categoryId) || other.categoryId == categoryId)&&(identical(other.createdBy, createdBy) || other.createdBy == createdBy)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.updatedBy, updatedBy) || other.updatedBy == updatedBy)&&(identical(other.editedAt, editedAt) || other.editedAt == editedAt)&&(identical(other.note, note) || other.note == note)&&const DeepCollectionEquality().equals(other.tags, _tags)&&(identical(other.origin, origin) || other.origin == origin)&&(identical(other.fxToMain, fxToMain) || other.fxToMain == fxToMain)&&(identical(other.ruleId, ruleId) || other.ruleId == ruleId)&&(identical(other.ruleVersion, ruleVersion) || other.ruleVersion == ruleVersion)&&(identical(other.generatedBy, generatedBy) || other.generatedBy == generatedBy)&&(identical(other.importBatchId, importBatchId) || other.importBatchId == importBatchId)&&(identical(other.proposalId, proposalId) || other.proposalId == proposalId)&&(identical(other.eventId, eventId) || other.eventId == eventId)&&(identical(other.deletedAt, deletedAt) || other.deletedAt == deletedAt));
}


@override
int get hashCode {
    return Object.hashAll([runtimeType,id,amount,occurredOn,occurredAt,account,categoryId,createdBy,createdAt,updatedBy,editedAt,note,const DeepCollectionEquality().hash(_tags),origin,fxToMain,ruleId,ruleVersion,generatedBy,importBatchId,proposalId,eventId,deletedAt]);
}

@override
String toString() {
    return 'Transaction.income(id: $id, amount: $amount, occurredOn: $occurredOn, occurredAt: $occurredAt, account: $account, categoryId: $categoryId, createdBy: $createdBy, createdAt: $createdAt, updatedBy: $updatedBy, editedAt: $editedAt, note: $note, tags: $tags, origin: $origin, fxToMain: $fxToMain, ruleId: $ruleId, ruleVersion: $ruleVersion, generatedBy: $generatedBy, importBatchId: $importBatchId, proposalId: $proposalId, eventId: $eventId, deletedAt: $deletedAt)';
}


}

/// @nodoc
abstract mixin class $IncomeCopyWith<$Res> implements $TransactionCopyWith<$Res> {
  factory $IncomeCopyWith(Income value, $Res Function(Income) _then) = _$IncomeCopyWithImpl;
@override @useResult
$Res call({
 String id, Money amount, CalendarDay occurredOn, DateTime occurredAt, AccountRef account, String categoryId, String createdBy, DateTime createdAt, String updatedBy, DateTime editedAt, String note, List<String> tags, TransactionOrigin origin, String? fxToMain, String? ruleId, int? ruleVersion, String? generatedBy, String? importBatchId, String? proposalId, String? eventId, DateTime? deletedAt
});


$AccountRefCopyWith<$Res> get account;

}
/// @nodoc
class _$IncomeCopyWithImpl<$Res>
    implements $IncomeCopyWith<$Res> {
  _$IncomeCopyWithImpl(this._self, this._then);

  final Income _self;
  final $Res Function(Income) _then;

/// Create a copy of Transaction
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? amount = null,Object? occurredOn = null,Object? occurredAt = null,Object? account = null,Object? categoryId = null,Object? createdBy = null,Object? createdAt = null,Object? updatedBy = null,Object? editedAt = null,Object? note = null,Object? tags = null,Object? origin = null,Object? fxToMain = freezed,Object? ruleId = freezed,Object? ruleVersion = freezed,Object? generatedBy = freezed,Object? importBatchId = freezed,Object? proposalId = freezed,Object? eventId = freezed,Object? deletedAt = freezed,}) {
  return _then(Income(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,amount: null == amount ? _self.amount : amount // ignore: cast_nullable_to_non_nullable
as Money,occurredOn: null == occurredOn ? _self.occurredOn : occurredOn // ignore: cast_nullable_to_non_nullable
as CalendarDay,occurredAt: null == occurredAt ? _self.occurredAt : occurredAt // ignore: cast_nullable_to_non_nullable
as DateTime,account: null == account ? _self.account : account // ignore: cast_nullable_to_non_nullable
as AccountRef,categoryId: null == categoryId ? _self.categoryId : categoryId // ignore: cast_nullable_to_non_nullable
as String,createdBy: null == createdBy ? _self.createdBy : createdBy // ignore: cast_nullable_to_non_nullable
as String,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,updatedBy: null == updatedBy ? _self.updatedBy : updatedBy // ignore: cast_nullable_to_non_nullable
as String,editedAt: null == editedAt ? _self.editedAt : editedAt // ignore: cast_nullable_to_non_nullable
as DateTime,note: null == note ? _self.note : note // ignore: cast_nullable_to_non_nullable
as String,tags: null == tags ? _self._tags : tags // ignore: cast_nullable_to_non_nullable
as List<String>,origin: null == origin ? _self.origin : origin // ignore: cast_nullable_to_non_nullable
as TransactionOrigin,fxToMain: freezed == fxToMain ? _self.fxToMain : fxToMain // ignore: cast_nullable_to_non_nullable
as String?,ruleId: freezed == ruleId ? _self.ruleId : ruleId // ignore: cast_nullable_to_non_nullable
as String?,ruleVersion: freezed == ruleVersion ? _self.ruleVersion : ruleVersion // ignore: cast_nullable_to_non_nullable
as int?,generatedBy: freezed == generatedBy ? _self.generatedBy : generatedBy // ignore: cast_nullable_to_non_nullable
as String?,importBatchId: freezed == importBatchId ? _self.importBatchId : importBatchId // ignore: cast_nullable_to_non_nullable
as String?,proposalId: freezed == proposalId ? _self.proposalId : proposalId // ignore: cast_nullable_to_non_nullable
as String?,eventId: freezed == eventId ? _self.eventId : eventId // ignore: cast_nullable_to_non_nullable
as String?,deletedAt: freezed == deletedAt ? _self.deletedAt : deletedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

/// Create a copy of Transaction
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AccountRefCopyWith<$Res> get account {
  
  return $AccountRefCopyWith<$Res>(_self.account, (value) {
    return _then(_self.copyWith(account: value));
  });
}
}

/// @nodoc


class Expense extends Transaction {
  const Expense({required this.id, required this.amount, required this.occurredOn, required this.occurredAt, required this.account, required this.categoryId, required this.createdBy, required this.createdAt, required this.updatedBy, required this.editedAt, this.note = '',  List<String> tags = const <String>[], this.origin = TransactionOrigin.normal, this.fxToMain, this.feeOf, this.ruleId, this.ruleVersion, this.generatedBy, this.importBatchId, this.proposalId, this.eventId, this.deletedAt}): _tags = tags,super._();
  

@override final  String id;
@override final  Money amount;
@override final  CalendarDay occurredOn;
@override final  DateTime occurredAt;
 final  AccountRef account;
 final  String categoryId;
@override final  String createdBy;
@override final  DateTime createdAt;
@override final  String updatedBy;
@override final  DateTime editedAt;
@override@JsonKey() final  String note;
 final  List<String> _tags;
@override@JsonKey() List<String> get tags {
  if (_tags is EqualUnmodifiableListView) return _tags;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_tags);
}

@override@JsonKey() final  TransactionOrigin origin;
@override final  String? fxToMain;
 final  String? feeOf;
@override final  String? ruleId;
@override final  int? ruleVersion;
@override final  String? generatedBy;
@override final  String? importBatchId;
@override final  String? proposalId;
 final  String? eventId;
@override final  DateTime? deletedAt;

/// Create a copy of Transaction
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ExpenseCopyWith<Expense> get copyWith => _$ExpenseCopyWithImpl<Expense>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is Expense&&(identical(other.id, id) || other.id == id)&&(identical(other.amount, amount) || other.amount == amount)&&(identical(other.occurredOn, occurredOn) || other.occurredOn == occurredOn)&&(identical(other.occurredAt, occurredAt) || other.occurredAt == occurredAt)&&(identical(other.account, account) || other.account == account)&&(identical(other.categoryId, categoryId) || other.categoryId == categoryId)&&(identical(other.createdBy, createdBy) || other.createdBy == createdBy)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.updatedBy, updatedBy) || other.updatedBy == updatedBy)&&(identical(other.editedAt, editedAt) || other.editedAt == editedAt)&&(identical(other.note, note) || other.note == note)&&const DeepCollectionEquality().equals(other.tags, _tags)&&(identical(other.origin, origin) || other.origin == origin)&&(identical(other.fxToMain, fxToMain) || other.fxToMain == fxToMain)&&(identical(other.feeOf, feeOf) || other.feeOf == feeOf)&&(identical(other.ruleId, ruleId) || other.ruleId == ruleId)&&(identical(other.ruleVersion, ruleVersion) || other.ruleVersion == ruleVersion)&&(identical(other.generatedBy, generatedBy) || other.generatedBy == generatedBy)&&(identical(other.importBatchId, importBatchId) || other.importBatchId == importBatchId)&&(identical(other.proposalId, proposalId) || other.proposalId == proposalId)&&(identical(other.eventId, eventId) || other.eventId == eventId)&&(identical(other.deletedAt, deletedAt) || other.deletedAt == deletedAt));
}


@override
int get hashCode {
    return Object.hashAll([runtimeType,id,amount,occurredOn,occurredAt,account,categoryId,createdBy,createdAt,updatedBy,editedAt,note,const DeepCollectionEquality().hash(_tags),origin,fxToMain,feeOf,ruleId,ruleVersion,generatedBy,importBatchId,proposalId,eventId,deletedAt]);
}

@override
String toString() {
    return 'Transaction.expense(id: $id, amount: $amount, occurredOn: $occurredOn, occurredAt: $occurredAt, account: $account, categoryId: $categoryId, createdBy: $createdBy, createdAt: $createdAt, updatedBy: $updatedBy, editedAt: $editedAt, note: $note, tags: $tags, origin: $origin, fxToMain: $fxToMain, feeOf: $feeOf, ruleId: $ruleId, ruleVersion: $ruleVersion, generatedBy: $generatedBy, importBatchId: $importBatchId, proposalId: $proposalId, eventId: $eventId, deletedAt: $deletedAt)';
}


}

/// @nodoc
abstract mixin class $ExpenseCopyWith<$Res> implements $TransactionCopyWith<$Res> {
  factory $ExpenseCopyWith(Expense value, $Res Function(Expense) _then) = _$ExpenseCopyWithImpl;
@override @useResult
$Res call({
 String id, Money amount, CalendarDay occurredOn, DateTime occurredAt, AccountRef account, String categoryId, String createdBy, DateTime createdAt, String updatedBy, DateTime editedAt, String note, List<String> tags, TransactionOrigin origin, String? fxToMain, String? feeOf, String? ruleId, int? ruleVersion, String? generatedBy, String? importBatchId, String? proposalId, String? eventId, DateTime? deletedAt
});


$AccountRefCopyWith<$Res> get account;

}
/// @nodoc
class _$ExpenseCopyWithImpl<$Res>
    implements $ExpenseCopyWith<$Res> {
  _$ExpenseCopyWithImpl(this._self, this._then);

  final Expense _self;
  final $Res Function(Expense) _then;

/// Create a copy of Transaction
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? amount = null,Object? occurredOn = null,Object? occurredAt = null,Object? account = null,Object? categoryId = null,Object? createdBy = null,Object? createdAt = null,Object? updatedBy = null,Object? editedAt = null,Object? note = null,Object? tags = null,Object? origin = null,Object? fxToMain = freezed,Object? feeOf = freezed,Object? ruleId = freezed,Object? ruleVersion = freezed,Object? generatedBy = freezed,Object? importBatchId = freezed,Object? proposalId = freezed,Object? eventId = freezed,Object? deletedAt = freezed,}) {
  return _then(Expense(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,amount: null == amount ? _self.amount : amount // ignore: cast_nullable_to_non_nullable
as Money,occurredOn: null == occurredOn ? _self.occurredOn : occurredOn // ignore: cast_nullable_to_non_nullable
as CalendarDay,occurredAt: null == occurredAt ? _self.occurredAt : occurredAt // ignore: cast_nullable_to_non_nullable
as DateTime,account: null == account ? _self.account : account // ignore: cast_nullable_to_non_nullable
as AccountRef,categoryId: null == categoryId ? _self.categoryId : categoryId // ignore: cast_nullable_to_non_nullable
as String,createdBy: null == createdBy ? _self.createdBy : createdBy // ignore: cast_nullable_to_non_nullable
as String,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,updatedBy: null == updatedBy ? _self.updatedBy : updatedBy // ignore: cast_nullable_to_non_nullable
as String,editedAt: null == editedAt ? _self.editedAt : editedAt // ignore: cast_nullable_to_non_nullable
as DateTime,note: null == note ? _self.note : note // ignore: cast_nullable_to_non_nullable
as String,tags: null == tags ? _self._tags : tags // ignore: cast_nullable_to_non_nullable
as List<String>,origin: null == origin ? _self.origin : origin // ignore: cast_nullable_to_non_nullable
as TransactionOrigin,fxToMain: freezed == fxToMain ? _self.fxToMain : fxToMain // ignore: cast_nullable_to_non_nullable
as String?,feeOf: freezed == feeOf ? _self.feeOf : feeOf // ignore: cast_nullable_to_non_nullable
as String?,ruleId: freezed == ruleId ? _self.ruleId : ruleId // ignore: cast_nullable_to_non_nullable
as String?,ruleVersion: freezed == ruleVersion ? _self.ruleVersion : ruleVersion // ignore: cast_nullable_to_non_nullable
as int?,generatedBy: freezed == generatedBy ? _self.generatedBy : generatedBy // ignore: cast_nullable_to_non_nullable
as String?,importBatchId: freezed == importBatchId ? _self.importBatchId : importBatchId // ignore: cast_nullable_to_non_nullable
as String?,proposalId: freezed == proposalId ? _self.proposalId : proposalId // ignore: cast_nullable_to_non_nullable
as String?,eventId: freezed == eventId ? _self.eventId : eventId // ignore: cast_nullable_to_non_nullable
as String?,deletedAt: freezed == deletedAt ? _self.deletedAt : deletedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

/// Create a copy of Transaction
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AccountRefCopyWith<$Res> get account {
  
  return $AccountRefCopyWith<$Res>(_self.account, (value) {
    return _then(_self.copyWith(account: value));
  });
}
}

/// @nodoc


class Transfer extends Transaction {
  const Transfer({required this.id, required this.amount, required this.occurredOn, required this.occurredAt, required this.from, required this.to, required this.createdBy, required this.createdAt, required this.updatedBy, required this.editedAt, this.note = '',  List<String> tags = const <String>[], this.origin = TransactionOrigin.normal, this.fxToMain, this.toAmount, this.toFxToMain, this.ruleId, this.ruleVersion, this.generatedBy, this.importBatchId, this.proposalId, this.deletedAt}): _tags = tags,super._();
  

@override final  String id;
@override final  Money amount;
@override final  CalendarDay occurredOn;
@override final  DateTime occurredAt;
 final  AccountRef from;
 final  AccountRef to;
@override final  String createdBy;
@override final  DateTime createdAt;
@override final  String updatedBy;
@override final  DateTime editedAt;
@override@JsonKey() final  String note;
 final  List<String> _tags;
@override@JsonKey() List<String> get tags {
  if (_tags is EqualUnmodifiableListView) return _tags;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_tags);
}

@override@JsonKey() final  TransactionOrigin origin;
@override final  String? fxToMain;
 final  Money? toAmount;
 final  String? toFxToMain;
@override final  String? ruleId;
@override final  int? ruleVersion;
@override final  String? generatedBy;
@override final  String? importBatchId;
@override final  String? proposalId;
@override final  DateTime? deletedAt;

/// Create a copy of Transaction
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$TransferCopyWith<Transfer> get copyWith => _$TransferCopyWithImpl<Transfer>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is Transfer&&(identical(other.id, id) || other.id == id)&&(identical(other.amount, amount) || other.amount == amount)&&(identical(other.occurredOn, occurredOn) || other.occurredOn == occurredOn)&&(identical(other.occurredAt, occurredAt) || other.occurredAt == occurredAt)&&(identical(other.from, from) || other.from == from)&&(identical(other.to, to) || other.to == to)&&(identical(other.createdBy, createdBy) || other.createdBy == createdBy)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.updatedBy, updatedBy) || other.updatedBy == updatedBy)&&(identical(other.editedAt, editedAt) || other.editedAt == editedAt)&&(identical(other.note, note) || other.note == note)&&const DeepCollectionEquality().equals(other.tags, _tags)&&(identical(other.origin, origin) || other.origin == origin)&&(identical(other.fxToMain, fxToMain) || other.fxToMain == fxToMain)&&(identical(other.toAmount, toAmount) || other.toAmount == toAmount)&&(identical(other.toFxToMain, toFxToMain) || other.toFxToMain == toFxToMain)&&(identical(other.ruleId, ruleId) || other.ruleId == ruleId)&&(identical(other.ruleVersion, ruleVersion) || other.ruleVersion == ruleVersion)&&(identical(other.generatedBy, generatedBy) || other.generatedBy == generatedBy)&&(identical(other.importBatchId, importBatchId) || other.importBatchId == importBatchId)&&(identical(other.proposalId, proposalId) || other.proposalId == proposalId)&&(identical(other.deletedAt, deletedAt) || other.deletedAt == deletedAt));
}


@override
int get hashCode {
    return Object.hashAll([runtimeType,id,amount,occurredOn,occurredAt,from,to,createdBy,createdAt,updatedBy,editedAt,note,const DeepCollectionEquality().hash(_tags),origin,fxToMain,toAmount,toFxToMain,ruleId,ruleVersion,generatedBy,importBatchId,proposalId,deletedAt]);
}

@override
String toString() {
    return 'Transaction.transfer(id: $id, amount: $amount, occurredOn: $occurredOn, occurredAt: $occurredAt, from: $from, to: $to, createdBy: $createdBy, createdAt: $createdAt, updatedBy: $updatedBy, editedAt: $editedAt, note: $note, tags: $tags, origin: $origin, fxToMain: $fxToMain, toAmount: $toAmount, toFxToMain: $toFxToMain, ruleId: $ruleId, ruleVersion: $ruleVersion, generatedBy: $generatedBy, importBatchId: $importBatchId, proposalId: $proposalId, deletedAt: $deletedAt)';
}


}

/// @nodoc
abstract mixin class $TransferCopyWith<$Res> implements $TransactionCopyWith<$Res> {
  factory $TransferCopyWith(Transfer value, $Res Function(Transfer) _then) = _$TransferCopyWithImpl;
@override @useResult
$Res call({
 String id, Money amount, CalendarDay occurredOn, DateTime occurredAt, AccountRef from, AccountRef to, String createdBy, DateTime createdAt, String updatedBy, DateTime editedAt, String note, List<String> tags, TransactionOrigin origin, String? fxToMain, Money? toAmount, String? toFxToMain, String? ruleId, int? ruleVersion, String? generatedBy, String? importBatchId, String? proposalId, DateTime? deletedAt
});


$AccountRefCopyWith<$Res> get from;$AccountRefCopyWith<$Res> get to;

}
/// @nodoc
class _$TransferCopyWithImpl<$Res>
    implements $TransferCopyWith<$Res> {
  _$TransferCopyWithImpl(this._self, this._then);

  final Transfer _self;
  final $Res Function(Transfer) _then;

/// Create a copy of Transaction
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? amount = null,Object? occurredOn = null,Object? occurredAt = null,Object? from = null,Object? to = null,Object? createdBy = null,Object? createdAt = null,Object? updatedBy = null,Object? editedAt = null,Object? note = null,Object? tags = null,Object? origin = null,Object? fxToMain = freezed,Object? toAmount = freezed,Object? toFxToMain = freezed,Object? ruleId = freezed,Object? ruleVersion = freezed,Object? generatedBy = freezed,Object? importBatchId = freezed,Object? proposalId = freezed,Object? deletedAt = freezed,}) {
  return _then(Transfer(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,amount: null == amount ? _self.amount : amount // ignore: cast_nullable_to_non_nullable
as Money,occurredOn: null == occurredOn ? _self.occurredOn : occurredOn // ignore: cast_nullable_to_non_nullable
as CalendarDay,occurredAt: null == occurredAt ? _self.occurredAt : occurredAt // ignore: cast_nullable_to_non_nullable
as DateTime,from: null == from ? _self.from : from // ignore: cast_nullable_to_non_nullable
as AccountRef,to: null == to ? _self.to : to // ignore: cast_nullable_to_non_nullable
as AccountRef,createdBy: null == createdBy ? _self.createdBy : createdBy // ignore: cast_nullable_to_non_nullable
as String,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,updatedBy: null == updatedBy ? _self.updatedBy : updatedBy // ignore: cast_nullable_to_non_nullable
as String,editedAt: null == editedAt ? _self.editedAt : editedAt // ignore: cast_nullable_to_non_nullable
as DateTime,note: null == note ? _self.note : note // ignore: cast_nullable_to_non_nullable
as String,tags: null == tags ? _self._tags : tags // ignore: cast_nullable_to_non_nullable
as List<String>,origin: null == origin ? _self.origin : origin // ignore: cast_nullable_to_non_nullable
as TransactionOrigin,fxToMain: freezed == fxToMain ? _self.fxToMain : fxToMain // ignore: cast_nullable_to_non_nullable
as String?,toAmount: freezed == toAmount ? _self.toAmount : toAmount // ignore: cast_nullable_to_non_nullable
as Money?,toFxToMain: freezed == toFxToMain ? _self.toFxToMain : toFxToMain // ignore: cast_nullable_to_non_nullable
as String?,ruleId: freezed == ruleId ? _self.ruleId : ruleId // ignore: cast_nullable_to_non_nullable
as String?,ruleVersion: freezed == ruleVersion ? _self.ruleVersion : ruleVersion // ignore: cast_nullable_to_non_nullable
as int?,generatedBy: freezed == generatedBy ? _self.generatedBy : generatedBy // ignore: cast_nullable_to_non_nullable
as String?,importBatchId: freezed == importBatchId ? _self.importBatchId : importBatchId // ignore: cast_nullable_to_non_nullable
as String?,proposalId: freezed == proposalId ? _self.proposalId : proposalId // ignore: cast_nullable_to_non_nullable
as String?,deletedAt: freezed == deletedAt ? _self.deletedAt : deletedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

/// Create a copy of Transaction
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AccountRefCopyWith<$Res> get from {
  
  return $AccountRefCopyWith<$Res>(_self.from, (value) {
    return _then(_self.copyWith(from: value));
  });
}/// Create a copy of Transaction
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AccountRefCopyWith<$Res> get to {
  
  return $AccountRefCopyWith<$Res>(_self.to, (value) {
    return _then(_self.copyWith(to: value));
  });
}
}

// dart format on
