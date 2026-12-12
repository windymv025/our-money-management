// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'account.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$AccountVisibility {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is AccountVisibility);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'AccountVisibility()';
}


}

/// @nodoc
class $AccountVisibilityCopyWith<$Res>  {
$AccountVisibilityCopyWith(AccountVisibility _, $Res Function(AccountVisibility) __);
}


/// Adds pattern-matching-related methods to [AccountVisibility].
extension AccountVisibilityPatterns on AccountVisibility {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( SharedVisibility value)?  shared,TResult Function( PrivateVisibility value)?  private,required TResult orElse(),}){
final _that = this;
switch (_that) {
case SharedVisibility() when shared != null:
return shared(_that);case PrivateVisibility() when private != null:
return private(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( SharedVisibility value)  shared,required TResult Function( PrivateVisibility value)  private,}){
final _that = this;
switch (_that) {
case SharedVisibility():
return shared(_that);case PrivateVisibility():
return private(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( SharedVisibility value)?  shared,TResult? Function( PrivateVisibility value)?  private,}){
final _that = this;
switch (_that) {
case SharedVisibility() when shared != null:
return shared(_that);case PrivateVisibility() when private != null:
return private(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function()?  shared,TResult Function( String membershipId)?  private,required TResult orElse(),}) {final _that = this;
switch (_that) {
case SharedVisibility() when shared != null:
return shared();case PrivateVisibility() when private != null:
return private(_that.membershipId);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function()  shared,required TResult Function( String membershipId)  private,}) {final _that = this;
switch (_that) {
case SharedVisibility():
return shared();case PrivateVisibility():
return private(_that.membershipId);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function()?  shared,TResult? Function( String membershipId)?  private,}) {final _that = this;
switch (_that) {
case SharedVisibility() when shared != null:
return shared();case PrivateVisibility() when private != null:
return private(_that.membershipId);case _:
  return null;

}
}

}

/// @nodoc


class SharedVisibility implements AccountVisibility {
  const SharedVisibility();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is SharedVisibility);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'AccountVisibility.shared()';
}


}




/// @nodoc


class PrivateVisibility implements AccountVisibility {
  const PrivateVisibility(this.membershipId);
  

 final  String membershipId;

/// Create a copy of AccountVisibility
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PrivateVisibilityCopyWith<PrivateVisibility> get copyWith => _$PrivateVisibilityCopyWithImpl<PrivateVisibility>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PrivateVisibility&&(identical(other.membershipId, membershipId) || other.membershipId == membershipId));
}


@override
int get hashCode {
    return Object.hash(runtimeType,membershipId);
}

@override
String toString() {
    return 'AccountVisibility.private(membershipId: $membershipId)';
}


}

/// @nodoc
abstract mixin class $PrivateVisibilityCopyWith<$Res> implements $AccountVisibilityCopyWith<$Res> {
  factory $PrivateVisibilityCopyWith(PrivateVisibility value, $Res Function(PrivateVisibility) _then) = _$PrivateVisibilityCopyWithImpl;
@useResult
$Res call({
 String membershipId
});




}
/// @nodoc
class _$PrivateVisibilityCopyWithImpl<$Res>
    implements $PrivateVisibilityCopyWith<$Res> {
  _$PrivateVisibilityCopyWithImpl(this._self, this._then);

  final PrivateVisibility _self;
  final $Res Function(PrivateVisibility) _then;

/// Create a copy of AccountVisibility
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? membershipId = null,}) {
  return _then(PrivateVisibility(
null == membershipId ? _self.membershipId : membershipId // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc
mixin _$Account {

 String get id; String get name; AccountType get type;/// The balance before any transaction, in the account's currency.
 Money get initialBalance; AccountVisibility get visibility;/// The account group the account is shown in, if any.
 String? get groupId;/// For a debit card: the bank account its transactions draw on.
 String? get linkedAccountId;/// For a credit card: the account its payments come from.
 String? get payingAccountId;/// For a credit card: the day of month the statement closes (1 to 31).
 int? get statementDay;/// For a credit card: the day of month the payment is due (1 to 31).
 int? get dueDay;/// Whether the balance counts in the household's total assets.
 bool get includeInTotal;/// For savings, insurance, investment and loan: whether a transfer into
/// the account counts as an expense (Story 7.7, FR-50).
 bool get transferAsExpense;/// For an account in a secondary currency: the rate to the main currency
/// (`fx_to_main`, a decimal string) at the moment the account was
/// created, which converts its opening balance (Story 7.8); `null` for
/// an account in the main currency.
 String? get initialFxToMain;/// Whether the account is hidden from the pickers for new transactions.
/// Its transactions still show and still count.
 bool get hidden;/// Where the account shows in its group: accounts sort by
/// (`sortOrder`, name, id). Every member sees the same order.
 int get sortOrder;/// When the account was deleted (soft delete), or `null`.
 DateTime? get deletedAt;
/// Create a copy of Account
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AccountCopyWith<Account> get copyWith => _$AccountCopyWithImpl<Account>(this as Account, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as Account;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Account&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.type, _this.type) || other.type == _this.type)&&(identical(other.initialBalance, _this.initialBalance) || other.initialBalance == _this.initialBalance)&&(identical(other.visibility, _this.visibility) || other.visibility == _this.visibility)&&(identical(other.groupId, _this.groupId) || other.groupId == _this.groupId)&&(identical(other.linkedAccountId, _this.linkedAccountId) || other.linkedAccountId == _this.linkedAccountId)&&(identical(other.payingAccountId, _this.payingAccountId) || other.payingAccountId == _this.payingAccountId)&&(identical(other.statementDay, _this.statementDay) || other.statementDay == _this.statementDay)&&(identical(other.dueDay, _this.dueDay) || other.dueDay == _this.dueDay)&&(identical(other.includeInTotal, _this.includeInTotal) || other.includeInTotal == _this.includeInTotal)&&(identical(other.transferAsExpense, _this.transferAsExpense) || other.transferAsExpense == _this.transferAsExpense)&&(identical(other.initialFxToMain, _this.initialFxToMain) || other.initialFxToMain == _this.initialFxToMain)&&(identical(other.hidden, _this.hidden) || other.hidden == _this.hidden)&&(identical(other.sortOrder, _this.sortOrder) || other.sortOrder == _this.sortOrder)&&(identical(other.deletedAt, _this.deletedAt) || other.deletedAt == _this.deletedAt));
}


@override
int get hashCode {
  final _this = this as Account;
  return Object.hash(runtimeType,_this.id,_this.name,_this.type,_this.initialBalance,_this.visibility,_this.groupId,_this.linkedAccountId,_this.payingAccountId,_this.statementDay,_this.dueDay,_this.includeInTotal,_this.transferAsExpense,_this.initialFxToMain,_this.hidden,_this.sortOrder,_this.deletedAt);
}

@override
String toString() {
  final _this = this as Account;
  return 'Account(id: ${_this.id}, name: ${_this.name}, type: ${_this.type}, initialBalance: ${_this.initialBalance}, visibility: ${_this.visibility}, groupId: ${_this.groupId}, linkedAccountId: ${_this.linkedAccountId}, payingAccountId: ${_this.payingAccountId}, statementDay: ${_this.statementDay}, dueDay: ${_this.dueDay}, includeInTotal: ${_this.includeInTotal}, transferAsExpense: ${_this.transferAsExpense}, initialFxToMain: ${_this.initialFxToMain}, hidden: ${_this.hidden}, sortOrder: ${_this.sortOrder}, deletedAt: ${_this.deletedAt})';
}


}

/// @nodoc
abstract mixin class $AccountCopyWith<$Res>  {
  factory $AccountCopyWith(Account value, $Res Function(Account) _then) = _$AccountCopyWithImpl;
@useResult
$Res call({
 String id, String name, AccountType type, Money initialBalance, AccountVisibility visibility, String? groupId, String? linkedAccountId, String? payingAccountId, int? statementDay, int? dueDay, bool includeInTotal, bool transferAsExpense, String? initialFxToMain, bool hidden, int sortOrder, DateTime? deletedAt
});


$AccountVisibilityCopyWith<$Res> get visibility;

}
/// @nodoc
class _$AccountCopyWithImpl<$Res>
    implements $AccountCopyWith<$Res> {
  _$AccountCopyWithImpl(this._self, this._then);

  final Account _self;
  final $Res Function(Account) _then;

/// Create a copy of Account
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? type = null,Object? initialBalance = null,Object? visibility = null,Object? groupId = freezed,Object? linkedAccountId = freezed,Object? payingAccountId = freezed,Object? statementDay = freezed,Object? dueDay = freezed,Object? includeInTotal = null,Object? transferAsExpense = null,Object? initialFxToMain = freezed,Object? hidden = null,Object? sortOrder = null,Object? deletedAt = freezed,}) {
  return _then(Account(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as AccountType,initialBalance: null == initialBalance ? _self.initialBalance : initialBalance // ignore: cast_nullable_to_non_nullable
as Money,visibility: null == visibility ? _self.visibility : visibility // ignore: cast_nullable_to_non_nullable
as AccountVisibility,groupId: freezed == groupId ? _self.groupId : groupId // ignore: cast_nullable_to_non_nullable
as String?,linkedAccountId: freezed == linkedAccountId ? _self.linkedAccountId : linkedAccountId // ignore: cast_nullable_to_non_nullable
as String?,payingAccountId: freezed == payingAccountId ? _self.payingAccountId : payingAccountId // ignore: cast_nullable_to_non_nullable
as String?,statementDay: freezed == statementDay ? _self.statementDay : statementDay // ignore: cast_nullable_to_non_nullable
as int?,dueDay: freezed == dueDay ? _self.dueDay : dueDay // ignore: cast_nullable_to_non_nullable
as int?,includeInTotal: null == includeInTotal ? _self.includeInTotal : includeInTotal // ignore: cast_nullable_to_non_nullable
as bool,transferAsExpense: null == transferAsExpense ? _self.transferAsExpense : transferAsExpense // ignore: cast_nullable_to_non_nullable
as bool,initialFxToMain: freezed == initialFxToMain ? _self.initialFxToMain : initialFxToMain // ignore: cast_nullable_to_non_nullable
as String?,hidden: null == hidden ? _self.hidden : hidden // ignore: cast_nullable_to_non_nullable
as bool,sortOrder: null == sortOrder ? _self.sortOrder : sortOrder // ignore: cast_nullable_to_non_nullable
as int,deletedAt: freezed == deletedAt ? _self.deletedAt : deletedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}
/// Create a copy of Account
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AccountVisibilityCopyWith<$Res> get visibility {
  
  return $AccountVisibilityCopyWith<$Res>(_self.visibility, (value) {
    return _then(_self.copyWith(visibility: value));
  });
}
}


/// Adds pattern-matching-related methods to [Account].
extension AccountPatterns on Account {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Account value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Account() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Account value)  $default,){
final _that = this;
switch (_that) {
case _Account():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Account value)?  $default,){
final _that = this;
switch (_that) {
case _Account() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String name,  AccountType type,  Money initialBalance,  AccountVisibility visibility,  String? groupId,  String? linkedAccountId,  String? payingAccountId,  int? statementDay,  int? dueDay,  bool includeInTotal,  bool transferAsExpense,  String? initialFxToMain,  bool hidden,  int sortOrder,  DateTime? deletedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Account() when $default != null:
return $default(_that.id,_that.name,_that.type,_that.initialBalance,_that.visibility,_that.groupId,_that.linkedAccountId,_that.payingAccountId,_that.statementDay,_that.dueDay,_that.includeInTotal,_that.transferAsExpense,_that.initialFxToMain,_that.hidden,_that.sortOrder,_that.deletedAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String name,  AccountType type,  Money initialBalance,  AccountVisibility visibility,  String? groupId,  String? linkedAccountId,  String? payingAccountId,  int? statementDay,  int? dueDay,  bool includeInTotal,  bool transferAsExpense,  String? initialFxToMain,  bool hidden,  int sortOrder,  DateTime? deletedAt)  $default,) {final _that = this;
switch (_that) {
case _Account():
return $default(_that.id,_that.name,_that.type,_that.initialBalance,_that.visibility,_that.groupId,_that.linkedAccountId,_that.payingAccountId,_that.statementDay,_that.dueDay,_that.includeInTotal,_that.transferAsExpense,_that.initialFxToMain,_that.hidden,_that.sortOrder,_that.deletedAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String name,  AccountType type,  Money initialBalance,  AccountVisibility visibility,  String? groupId,  String? linkedAccountId,  String? payingAccountId,  int? statementDay,  int? dueDay,  bool includeInTotal,  bool transferAsExpense,  String? initialFxToMain,  bool hidden,  int sortOrder,  DateTime? deletedAt)?  $default,) {final _that = this;
switch (_that) {
case _Account() when $default != null:
return $default(_that.id,_that.name,_that.type,_that.initialBalance,_that.visibility,_that.groupId,_that.linkedAccountId,_that.payingAccountId,_that.statementDay,_that.dueDay,_that.includeInTotal,_that.transferAsExpense,_that.initialFxToMain,_that.hidden,_that.sortOrder,_that.deletedAt);case _:
  return null;

}
}

}

/// @nodoc


class _Account extends Account {
  const _Account({required this.id, required this.name, required this.type, required this.initialBalance, required this.visibility, this.groupId, this.linkedAccountId, this.payingAccountId, this.statementDay, this.dueDay, this.includeInTotal = true, this.transferAsExpense = false, this.initialFxToMain, this.hidden = false, this.sortOrder = 0, this.deletedAt}): super._();
  

@override final  String id;
@override final  String name;
@override final  AccountType type;
/// The balance before any transaction, in the account's currency.
@override final  Money initialBalance;
@override final  AccountVisibility visibility;
/// The account group the account is shown in, if any.
@override final  String? groupId;
/// For a debit card: the bank account its transactions draw on.
@override final  String? linkedAccountId;
/// For a credit card: the account its payments come from.
@override final  String? payingAccountId;
/// For a credit card: the day of month the statement closes (1 to 31).
@override final  int? statementDay;
/// For a credit card: the day of month the payment is due (1 to 31).
@override final  int? dueDay;
/// Whether the balance counts in the household's total assets.
@override@JsonKey() final  bool includeInTotal;
/// For savings, insurance, investment and loan: whether a transfer into
/// the account counts as an expense (Story 7.7, FR-50).
@override@JsonKey() final  bool transferAsExpense;
/// For an account in a secondary currency: the rate to the main currency
/// (`fx_to_main`, a decimal string) at the moment the account was
/// created, which converts its opening balance (Story 7.8); `null` for
/// an account in the main currency.
@override final  String? initialFxToMain;
/// Whether the account is hidden from the pickers for new transactions.
/// Its transactions still show and still count.
@override@JsonKey() final  bool hidden;
/// Where the account shows in its group: accounts sort by
/// (`sortOrder`, name, id). Every member sees the same order.
@override@JsonKey() final  int sortOrder;
/// When the account was deleted (soft delete), or `null`.
@override final  DateTime? deletedAt;

/// Create a copy of Account
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AccountCopyWith<_Account> get copyWith => __$AccountCopyWithImpl<_Account>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Account&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.type, type) || other.type == type)&&(identical(other.initialBalance, initialBalance) || other.initialBalance == initialBalance)&&(identical(other.visibility, visibility) || other.visibility == visibility)&&(identical(other.groupId, groupId) || other.groupId == groupId)&&(identical(other.linkedAccountId, linkedAccountId) || other.linkedAccountId == linkedAccountId)&&(identical(other.payingAccountId, payingAccountId) || other.payingAccountId == payingAccountId)&&(identical(other.statementDay, statementDay) || other.statementDay == statementDay)&&(identical(other.dueDay, dueDay) || other.dueDay == dueDay)&&(identical(other.includeInTotal, includeInTotal) || other.includeInTotal == includeInTotal)&&(identical(other.transferAsExpense, transferAsExpense) || other.transferAsExpense == transferAsExpense)&&(identical(other.initialFxToMain, initialFxToMain) || other.initialFxToMain == initialFxToMain)&&(identical(other.hidden, hidden) || other.hidden == hidden)&&(identical(other.sortOrder, sortOrder) || other.sortOrder == sortOrder)&&(identical(other.deletedAt, deletedAt) || other.deletedAt == deletedAt));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,name,type,initialBalance,visibility,groupId,linkedAccountId,payingAccountId,statementDay,dueDay,includeInTotal,transferAsExpense,initialFxToMain,hidden,sortOrder,deletedAt);
}

@override
String toString() {
    return 'Account(id: $id, name: $name, type: $type, initialBalance: $initialBalance, visibility: $visibility, groupId: $groupId, linkedAccountId: $linkedAccountId, payingAccountId: $payingAccountId, statementDay: $statementDay, dueDay: $dueDay, includeInTotal: $includeInTotal, transferAsExpense: $transferAsExpense, initialFxToMain: $initialFxToMain, hidden: $hidden, sortOrder: $sortOrder, deletedAt: $deletedAt)';
}


}

/// @nodoc
abstract mixin class _$AccountCopyWith<$Res> implements $AccountCopyWith<$Res> {
  factory _$AccountCopyWith(_Account value, $Res Function(_Account) _then) = __$AccountCopyWithImpl;
@override @useResult
$Res call({
 String id, String name, AccountType type, Money initialBalance, AccountVisibility visibility, String? groupId, String? linkedAccountId, String? payingAccountId, int? statementDay, int? dueDay, bool includeInTotal, bool transferAsExpense, String? initialFxToMain, bool hidden, int sortOrder, DateTime? deletedAt
});


@override $AccountVisibilityCopyWith<$Res> get visibility;

}
/// @nodoc
class __$AccountCopyWithImpl<$Res>
    implements _$AccountCopyWith<$Res> {
  __$AccountCopyWithImpl(this._self, this._then);

  final _Account _self;
  final $Res Function(_Account) _then;

/// Create a copy of Account
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? type = null,Object? initialBalance = null,Object? visibility = null,Object? groupId = freezed,Object? linkedAccountId = freezed,Object? payingAccountId = freezed,Object? statementDay = freezed,Object? dueDay = freezed,Object? includeInTotal = null,Object? transferAsExpense = null,Object? initialFxToMain = freezed,Object? hidden = null,Object? sortOrder = null,Object? deletedAt = freezed,}) {
  return _then(_Account(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as AccountType,initialBalance: null == initialBalance ? _self.initialBalance : initialBalance // ignore: cast_nullable_to_non_nullable
as Money,visibility: null == visibility ? _self.visibility : visibility // ignore: cast_nullable_to_non_nullable
as AccountVisibility,groupId: freezed == groupId ? _self.groupId : groupId // ignore: cast_nullable_to_non_nullable
as String?,linkedAccountId: freezed == linkedAccountId ? _self.linkedAccountId : linkedAccountId // ignore: cast_nullable_to_non_nullable
as String?,payingAccountId: freezed == payingAccountId ? _self.payingAccountId : payingAccountId // ignore: cast_nullable_to_non_nullable
as String?,statementDay: freezed == statementDay ? _self.statementDay : statementDay // ignore: cast_nullable_to_non_nullable
as int?,dueDay: freezed == dueDay ? _self.dueDay : dueDay // ignore: cast_nullable_to_non_nullable
as int?,includeInTotal: null == includeInTotal ? _self.includeInTotal : includeInTotal // ignore: cast_nullable_to_non_nullable
as bool,transferAsExpense: null == transferAsExpense ? _self.transferAsExpense : transferAsExpense // ignore: cast_nullable_to_non_nullable
as bool,initialFxToMain: freezed == initialFxToMain ? _self.initialFxToMain : initialFxToMain // ignore: cast_nullable_to_non_nullable
as String?,hidden: null == hidden ? _self.hidden : hidden // ignore: cast_nullable_to_non_nullable
as bool,sortOrder: null == sortOrder ? _self.sortOrder : sortOrder // ignore: cast_nullable_to_non_nullable
as int,deletedAt: freezed == deletedAt ? _self.deletedAt : deletedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

/// Create a copy of Account
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AccountVisibilityCopyWith<$Res> get visibility {
  
  return $AccountVisibilityCopyWith<$Res>(_self.visibility, (value) {
    return _then(_self.copyWith(visibility: value));
  });
}
}

// dart format on
