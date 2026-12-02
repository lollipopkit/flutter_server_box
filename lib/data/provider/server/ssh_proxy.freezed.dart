// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'ssh_proxy.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$SshProxyState {

 List<SshProxy> get proxies;
/// Create a copy of SshProxyState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SshProxyStateCopyWith<SshProxyState> get copyWith => _$SshProxyStateCopyWithImpl<SshProxyState>(this as SshProxyState, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as SshProxyState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SshProxyState&&const DeepCollectionEquality().equals(other.proxies, _this.proxies));
}


@override
int get hashCode {
  final _this = this as SshProxyState;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.proxies));
}

@override
String toString() {
  final _this = this as SshProxyState;
  return 'SshProxyState(proxies: ${_this.proxies})';
}


}

/// @nodoc
abstract mixin class $SshProxyStateCopyWith<$Res>  {
  factory $SshProxyStateCopyWith(SshProxyState value, $Res Function(SshProxyState) _then) = _$SshProxyStateCopyWithImpl;
@useResult
$Res call({
 List<SshProxy> proxies
});




}
/// @nodoc
class _$SshProxyStateCopyWithImpl<$Res>
    implements $SshProxyStateCopyWith<$Res> {
  _$SshProxyStateCopyWithImpl(this._self, this._then);

  final SshProxyState _self;
  final $Res Function(SshProxyState) _then;

/// Create a copy of SshProxyState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? proxies = null,}) {
  return _then(SshProxyState(
proxies: null == proxies ? _self.proxies : proxies // ignore: cast_nullable_to_non_nullable
as List<SshProxy>,
  ));
}

}


/// Adds pattern-matching-related methods to [SshProxyState].
extension SshProxyStatePatterns on SshProxyState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _SshProxyState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _SshProxyState() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _SshProxyState value)  $default,){
final _that = this;
switch (_that) {
case _SshProxyState():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _SshProxyState value)?  $default,){
final _that = this;
switch (_that) {
case _SshProxyState() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( List<SshProxy> proxies)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _SshProxyState() when $default != null:
return $default(_that.proxies);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( List<SshProxy> proxies)  $default,) {final _that = this;
switch (_that) {
case _SshProxyState():
return $default(_that.proxies);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( List<SshProxy> proxies)?  $default,) {final _that = this;
switch (_that) {
case _SshProxyState() when $default != null:
return $default(_that.proxies);case _:
  return null;

}
}

}

/// @nodoc


class _SshProxyState implements SshProxyState {
  const _SshProxyState({ List<SshProxy> proxies = const <SshProxy>[]}): _proxies = proxies;
  

 final  List<SshProxy> _proxies;
@override@JsonKey() List<SshProxy> get proxies {
  if (_proxies is EqualUnmodifiableListView) return _proxies;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_proxies);
}


/// Create a copy of SshProxyState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$SshProxyStateCopyWith<_SshProxyState> get copyWith => __$SshProxyStateCopyWithImpl<_SshProxyState>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _SshProxyState&&const DeepCollectionEquality().equals(other.proxies, _proxies));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_proxies));
}

@override
String toString() {
    return 'SshProxyState(proxies: $proxies)';
}


}

/// @nodoc
abstract mixin class _$SshProxyStateCopyWith<$Res> implements $SshProxyStateCopyWith<$Res> {
  factory _$SshProxyStateCopyWith(_SshProxyState value, $Res Function(_SshProxyState) _then) = __$SshProxyStateCopyWithImpl;
@override @useResult
$Res call({
 List<SshProxy> proxies
});




}
/// @nodoc
class __$SshProxyStateCopyWithImpl<$Res>
    implements _$SshProxyStateCopyWith<$Res> {
  __$SshProxyStateCopyWithImpl(this._self, this._then);

  final _SshProxyState _self;
  final $Res Function(_SshProxyState) _then;

/// Create a copy of SshProxyState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? proxies = null,}) {
  return _then(_SshProxyState(
proxies: null == proxies ? _self._proxies : proxies // ignore: cast_nullable_to_non_nullable
as List<SshProxy>,
  ));
}


}

// dart format on
