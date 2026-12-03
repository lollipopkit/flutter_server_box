// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'tailscale_account.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$TailscaleAccountState {

 List<TailscaleAccount> get accounts;
/// Create a copy of TailscaleAccountState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$TailscaleAccountStateCopyWith<TailscaleAccountState> get copyWith => _$TailscaleAccountStateCopyWithImpl<TailscaleAccountState>(this as TailscaleAccountState, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as TailscaleAccountState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is TailscaleAccountState&&const DeepCollectionEquality().equals(other.accounts, _this.accounts));
}


@override
int get hashCode {
  final _this = this as TailscaleAccountState;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.accounts));
}

@override
String toString() {
  final _this = this as TailscaleAccountState;
  return 'TailscaleAccountState(accounts: ${_this.accounts})';
}


}

/// @nodoc
abstract mixin class $TailscaleAccountStateCopyWith<$Res>  {
  factory $TailscaleAccountStateCopyWith(TailscaleAccountState value, $Res Function(TailscaleAccountState) _then) = _$TailscaleAccountStateCopyWithImpl;
@useResult
$Res call({
 List<TailscaleAccount> accounts
});




}
/// @nodoc
class _$TailscaleAccountStateCopyWithImpl<$Res>
    implements $TailscaleAccountStateCopyWith<$Res> {
  _$TailscaleAccountStateCopyWithImpl(this._self, this._then);

  final TailscaleAccountState _self;
  final $Res Function(TailscaleAccountState) _then;

/// Create a copy of TailscaleAccountState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? accounts = null,}) {
  return _then(TailscaleAccountState(
accounts: null == accounts ? _self.accounts : accounts // ignore: cast_nullable_to_non_nullable
as List<TailscaleAccount>,
  ));
}

}


/// Adds pattern-matching-related methods to [TailscaleAccountState].
extension TailscaleAccountStatePatterns on TailscaleAccountState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _TailscaleAccountState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _TailscaleAccountState() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _TailscaleAccountState value)  $default,){
final _that = this;
switch (_that) {
case _TailscaleAccountState():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _TailscaleAccountState value)?  $default,){
final _that = this;
switch (_that) {
case _TailscaleAccountState() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( List<TailscaleAccount> accounts)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _TailscaleAccountState() when $default != null:
return $default(_that.accounts);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( List<TailscaleAccount> accounts)  $default,) {final _that = this;
switch (_that) {
case _TailscaleAccountState():
return $default(_that.accounts);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( List<TailscaleAccount> accounts)?  $default,) {final _that = this;
switch (_that) {
case _TailscaleAccountState() when $default != null:
return $default(_that.accounts);case _:
  return null;

}
}

}

/// @nodoc


class _TailscaleAccountState implements TailscaleAccountState {
  const _TailscaleAccountState({ List<TailscaleAccount> accounts = const <TailscaleAccount>[]}): _accounts = accounts;
  

 final  List<TailscaleAccount> _accounts;
@override@JsonKey() List<TailscaleAccount> get accounts {
  if (_accounts is EqualUnmodifiableListView) return _accounts;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_accounts);
}


/// Create a copy of TailscaleAccountState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$TailscaleAccountStateCopyWith<_TailscaleAccountState> get copyWith => __$TailscaleAccountStateCopyWithImpl<_TailscaleAccountState>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _TailscaleAccountState&&const DeepCollectionEquality().equals(other.accounts, _accounts));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_accounts));
}

@override
String toString() {
    return 'TailscaleAccountState(accounts: $accounts)';
}


}

/// @nodoc
abstract mixin class _$TailscaleAccountStateCopyWith<$Res> implements $TailscaleAccountStateCopyWith<$Res> {
  factory _$TailscaleAccountStateCopyWith(_TailscaleAccountState value, $Res Function(_TailscaleAccountState) _then) = __$TailscaleAccountStateCopyWithImpl;
@override @useResult
$Res call({
 List<TailscaleAccount> accounts
});




}
/// @nodoc
class __$TailscaleAccountStateCopyWithImpl<$Res>
    implements _$TailscaleAccountStateCopyWith<$Res> {
  __$TailscaleAccountStateCopyWithImpl(this._self, this._then);

  final _TailscaleAccountState _self;
  final $Res Function(_TailscaleAccountState) _then;

/// Create a copy of TailscaleAccountState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? accounts = null,}) {
  return _then(_TailscaleAccountState(
accounts: null == accounts ? _self._accounts : accounts // ignore: cast_nullable_to_non_nullable
as List<TailscaleAccount>,
  ));
}


}

// dart format on
