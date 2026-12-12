// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'server_share.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$ServerShare {

 int get version;/// Already made portable by [ServerShare.of] — see [ServerShareOmission]
/// for what that means.
 Spi get spi;/// The private keys [spi] refers to, by value. Normally zero or one; a
/// list because the field is what makes the payload self-contained and a
/// server growing a second key reference should not need a format change.
 List<PrivateKeyInfo> get keys;/// [spi]'s PVE configuration, which is a table of its own rather than
/// part of [Spi].
 PveConfig? get pve;/// [spi]'s linked BMC endpoint, stripped of its device-local credential id.
 BmcCfg? get bmc;/// [spi]'s SSH proxy, carried by value in legacy v3/v4 payloads.
 SshProxy? get proxy;/// Self-contained route credentials (v5+ payloads), serialized as JSON maps.
 List<Map<String, dynamic>> get credentials;/// Self-contained route nodes (v5+ payloads), serialized as JSON maps.
 List<Map<String, dynamic>> get nodes;/// Decoded legacy v1–v4 server payload carried for backward-compatible
/// import after [Spi] dropped its legacy connection fields (#2107).
@JsonKey(includeFromJson: false, includeToJson: false) LegacySpiData? get legacySpi;/// Unix milliseconds, or null for a payload with no deadline.
///
/// Set for the QR flavour and not for the file one, which is the whole
/// difference between them: a QR is shown on a screen in a room, and the
/// realistic way it leaks is a photograph. A deadline does not make the
/// six-digit code longer, it bounds how long guessing it is worth doing.
/// A file the user deliberately saved has no such moment to expire from.
 int? get expiresAt;
/// Create a copy of ServerShare
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ServerShareCopyWith<ServerShare> get copyWith => _$ServerShareCopyWithImpl<ServerShare>(this as ServerShare, _$identity);

  /// Serializes this ServerShare to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as ServerShare;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ServerShare&&(identical(other.version, _this.version) || other.version == _this.version)&&(identical(other.spi, _this.spi) || other.spi == _this.spi)&&const DeepCollectionEquality().equals(other.keys, _this.keys)&&(identical(other.pve, _this.pve) || other.pve == _this.pve)&&(identical(other.bmc, _this.bmc) || other.bmc == _this.bmc)&&(identical(other.proxy, _this.proxy) || other.proxy == _this.proxy)&&const DeepCollectionEquality().equals(other.credentials, _this.credentials)&&const DeepCollectionEquality().equals(other.nodes, _this.nodes)&&(identical(other.legacySpi, _this.legacySpi) || other.legacySpi == _this.legacySpi)&&(identical(other.expiresAt, _this.expiresAt) || other.expiresAt == _this.expiresAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as ServerShare;
  return Object.hash(runtimeType,_this.version,_this.spi,const DeepCollectionEquality().hash(_this.keys),_this.pve,_this.bmc,_this.proxy,const DeepCollectionEquality().hash(_this.credentials),const DeepCollectionEquality().hash(_this.nodes),_this.legacySpi,_this.expiresAt);
}

@override
String toString() {
  final _this = this as ServerShare;
  return 'ServerShare(version: ${_this.version}, spi: ${_this.spi}, keys: ${_this.keys}, pve: ${_this.pve}, bmc: ${_this.bmc}, proxy: ${_this.proxy}, credentials: ${_this.credentials}, nodes: ${_this.nodes}, legacySpi: ${_this.legacySpi}, expiresAt: ${_this.expiresAt})';
}


}

/// @nodoc
abstract mixin class $ServerShareCopyWith<$Res>  {
  factory $ServerShareCopyWith(ServerShare value, $Res Function(ServerShare) _then) = _$ServerShareCopyWithImpl;
@useResult
$Res call({
 int version, Spi spi, List<PrivateKeyInfo> keys, PveConfig? pve, BmcCfg? bmc, SshProxy? proxy, List<Map<String, dynamic>> credentials, List<Map<String, dynamic>> nodes,@JsonKey(includeFromJson: false, includeToJson: false) LegacySpiData? legacySpi, int? expiresAt
});


$SpiCopyWith<$Res> get spi;$PveConfigCopyWith<$Res>? get pve;

}
/// @nodoc
class _$ServerShareCopyWithImpl<$Res>
    implements $ServerShareCopyWith<$Res> {
  _$ServerShareCopyWithImpl(this._self, this._then);

  final ServerShare _self;
  final $Res Function(ServerShare) _then;

/// Create a copy of ServerShare
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? version = null,Object? spi = null,Object? keys = null,Object? pve = freezed,Object? bmc = freezed,Object? proxy = freezed,Object? credentials = null,Object? nodes = null,Object? legacySpi = freezed,Object? expiresAt = freezed,}) {
  return _then(ServerShare(
version: null == version ? _self.version : version // ignore: cast_nullable_to_non_nullable
as int,spi: null == spi ? _self.spi : spi // ignore: cast_nullable_to_non_nullable
as Spi,keys: null == keys ? _self.keys : keys // ignore: cast_nullable_to_non_nullable
as List<PrivateKeyInfo>,pve: freezed == pve ? _self.pve : pve // ignore: cast_nullable_to_non_nullable
as PveConfig?,bmc: freezed == bmc ? _self.bmc : bmc // ignore: cast_nullable_to_non_nullable
as BmcCfg?,proxy: freezed == proxy ? _self.proxy : proxy // ignore: cast_nullable_to_non_nullable
as SshProxy?,credentials: null == credentials ? _self.credentials : credentials // ignore: cast_nullable_to_non_nullable
as List<Map<String, dynamic>>,nodes: null == nodes ? _self.nodes : nodes // ignore: cast_nullable_to_non_nullable
as List<Map<String, dynamic>>,legacySpi: freezed == legacySpi ? _self.legacySpi : legacySpi // ignore: cast_nullable_to_non_nullable
as LegacySpiData?,expiresAt: freezed == expiresAt ? _self.expiresAt : expiresAt // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}
/// Create a copy of ServerShare
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$SpiCopyWith<$Res> get spi {
  
  return $SpiCopyWith<$Res>(_self.spi, (value) {
    return _then(_self.copyWith(spi: value));
  });
}/// Create a copy of ServerShare
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$PveConfigCopyWith<$Res>? get pve {
    if (_self.pve == null) {
    return null;
  }

  return $PveConfigCopyWith<$Res>(_self.pve!, (value) {
    return _then(_self.copyWith(pve: value));
  });
}
}


/// Adds pattern-matching-related methods to [ServerShare].
extension ServerSharePatterns on ServerShare {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ServerShare value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ServerShare() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ServerShare value)  $default,){
final _that = this;
switch (_that) {
case _ServerShare():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ServerShare value)?  $default,){
final _that = this;
switch (_that) {
case _ServerShare() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int version,  Spi spi,  List<PrivateKeyInfo> keys,  PveConfig? pve,  BmcCfg? bmc,  SshProxy? proxy,  List<Map<String, dynamic>> credentials,  List<Map<String, dynamic>> nodes, @JsonKey(includeFromJson: false, includeToJson: false)  LegacySpiData? legacySpi,  int? expiresAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ServerShare() when $default != null:
return $default(_that.version,_that.spi,_that.keys,_that.pve,_that.bmc,_that.proxy,_that.credentials,_that.nodes,_that.legacySpi,_that.expiresAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int version,  Spi spi,  List<PrivateKeyInfo> keys,  PveConfig? pve,  BmcCfg? bmc,  SshProxy? proxy,  List<Map<String, dynamic>> credentials,  List<Map<String, dynamic>> nodes, @JsonKey(includeFromJson: false, includeToJson: false)  LegacySpiData? legacySpi,  int? expiresAt)  $default,) {final _that = this;
switch (_that) {
case _ServerShare():
return $default(_that.version,_that.spi,_that.keys,_that.pve,_that.bmc,_that.proxy,_that.credentials,_that.nodes,_that.legacySpi,_that.expiresAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int version,  Spi spi,  List<PrivateKeyInfo> keys,  PveConfig? pve,  BmcCfg? bmc,  SshProxy? proxy,  List<Map<String, dynamic>> credentials,  List<Map<String, dynamic>> nodes, @JsonKey(includeFromJson: false, includeToJson: false)  LegacySpiData? legacySpi,  int? expiresAt)?  $default,) {final _that = this;
switch (_that) {
case _ServerShare() when $default != null:
return $default(_that.version,_that.spi,_that.keys,_that.pve,_that.bmc,_that.proxy,_that.credentials,_that.nodes,_that.legacySpi,_that.expiresAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ServerShare extends ServerShare {
  const _ServerShare({required this.version, required this.spi,  List<PrivateKeyInfo> keys = const <PrivateKeyInfo>[], this.pve, this.bmc, this.proxy,  List<Map<String, dynamic>> credentials = const <Map<String, dynamic>>[],  List<Map<String, dynamic>> nodes = const <Map<String, dynamic>>[], @JsonKey(includeFromJson: false, includeToJson: false) this.legacySpi, this.expiresAt}): _keys = keys,_credentials = credentials,_nodes = nodes,super._();
  factory _ServerShare.fromJson(Map<String, dynamic> json) => _$ServerShareFromJson(json);

@override final  int version;
/// Already made portable by [ServerShare.of] — see [ServerShareOmission]
/// for what that means.
@override final  Spi spi;
/// The private keys [spi] refers to, by value. Normally zero or one; a
/// list because the field is what makes the payload self-contained and a
/// server growing a second key reference should not need a format change.
 final  List<PrivateKeyInfo> _keys;
/// The private keys [spi] refers to, by value. Normally zero or one; a
/// list because the field is what makes the payload self-contained and a
/// server growing a second key reference should not need a format change.
@override@JsonKey() List<PrivateKeyInfo> get keys {
  if (_keys is EqualUnmodifiableListView) return _keys;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_keys);
}

/// [spi]'s PVE configuration, which is a table of its own rather than
/// part of [Spi].
@override final  PveConfig? pve;
/// [spi]'s linked BMC endpoint, stripped of its device-local credential id.
@override final  BmcCfg? bmc;
/// [spi]'s SSH proxy, carried by value in legacy v3/v4 payloads.
@override final  SshProxy? proxy;
/// Self-contained route credentials (v5+ payloads), serialized as JSON maps.
 final  List<Map<String, dynamic>> _credentials;
/// Self-contained route credentials (v5+ payloads), serialized as JSON maps.
@override@JsonKey() List<Map<String, dynamic>> get credentials {
  if (_credentials is EqualUnmodifiableListView) return _credentials;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_credentials);
}

/// Self-contained route nodes (v5+ payloads), serialized as JSON maps.
 final  List<Map<String, dynamic>> _nodes;
/// Self-contained route nodes (v5+ payloads), serialized as JSON maps.
@override@JsonKey() List<Map<String, dynamic>> get nodes {
  if (_nodes is EqualUnmodifiableListView) return _nodes;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_nodes);
}

/// Decoded legacy v1–v4 server payload carried for backward-compatible
/// import after [Spi] dropped its legacy connection fields (#2107).
@override@JsonKey(includeFromJson: false, includeToJson: false) final  LegacySpiData? legacySpi;
/// Unix milliseconds, or null for a payload with no deadline.
///
/// Set for the QR flavour and not for the file one, which is the whole
/// difference between them: a QR is shown on a screen in a room, and the
/// realistic way it leaks is a photograph. A deadline does not make the
/// six-digit code longer, it bounds how long guessing it is worth doing.
/// A file the user deliberately saved has no such moment to expire from.
@override final  int? expiresAt;

/// Create a copy of ServerShare
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ServerShareCopyWith<_ServerShare> get copyWith => __$ServerShareCopyWithImpl<_ServerShare>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ServerShareToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ServerShare&&(identical(other.version, version) || other.version == version)&&(identical(other.spi, spi) || other.spi == spi)&&const DeepCollectionEquality().equals(other.keys, _keys)&&(identical(other.pve, pve) || other.pve == pve)&&(identical(other.bmc, bmc) || other.bmc == bmc)&&(identical(other.proxy, proxy) || other.proxy == proxy)&&const DeepCollectionEquality().equals(other.credentials, _credentials)&&const DeepCollectionEquality().equals(other.nodes, _nodes)&&(identical(other.legacySpi, legacySpi) || other.legacySpi == legacySpi)&&(identical(other.expiresAt, expiresAt) || other.expiresAt == expiresAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,version,spi,const DeepCollectionEquality().hash(_keys),pve,bmc,proxy,const DeepCollectionEquality().hash(_credentials),const DeepCollectionEquality().hash(_nodes),legacySpi,expiresAt);
}

@override
String toString() {
    return 'ServerShare(version: $version, spi: $spi, keys: $keys, pve: $pve, bmc: $bmc, proxy: $proxy, credentials: $credentials, nodes: $nodes, legacySpi: $legacySpi, expiresAt: $expiresAt)';
}


}

/// @nodoc
abstract mixin class _$ServerShareCopyWith<$Res> implements $ServerShareCopyWith<$Res> {
  factory _$ServerShareCopyWith(_ServerShare value, $Res Function(_ServerShare) _then) = __$ServerShareCopyWithImpl;
@override @useResult
$Res call({
 int version, Spi spi, List<PrivateKeyInfo> keys, PveConfig? pve, BmcCfg? bmc, SshProxy? proxy, List<Map<String, dynamic>> credentials, List<Map<String, dynamic>> nodes,@JsonKey(includeFromJson: false, includeToJson: false) LegacySpiData? legacySpi, int? expiresAt
});


@override $SpiCopyWith<$Res> get spi;@override $PveConfigCopyWith<$Res>? get pve;

}
/// @nodoc
class __$ServerShareCopyWithImpl<$Res>
    implements _$ServerShareCopyWith<$Res> {
  __$ServerShareCopyWithImpl(this._self, this._then);

  final _ServerShare _self;
  final $Res Function(_ServerShare) _then;

/// Create a copy of ServerShare
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? version = null,Object? spi = null,Object? keys = null,Object? pve = freezed,Object? bmc = freezed,Object? proxy = freezed,Object? credentials = null,Object? nodes = null,Object? legacySpi = freezed,Object? expiresAt = freezed,}) {
  return _then(_ServerShare(
version: null == version ? _self.version : version // ignore: cast_nullable_to_non_nullable
as int,spi: null == spi ? _self.spi : spi // ignore: cast_nullable_to_non_nullable
as Spi,keys: null == keys ? _self._keys : keys // ignore: cast_nullable_to_non_nullable
as List<PrivateKeyInfo>,pve: freezed == pve ? _self.pve : pve // ignore: cast_nullable_to_non_nullable
as PveConfig?,bmc: freezed == bmc ? _self.bmc : bmc // ignore: cast_nullable_to_non_nullable
as BmcCfg?,proxy: freezed == proxy ? _self.proxy : proxy // ignore: cast_nullable_to_non_nullable
as SshProxy?,credentials: null == credentials ? _self._credentials : credentials // ignore: cast_nullable_to_non_nullable
as List<Map<String, dynamic>>,nodes: null == nodes ? _self._nodes : nodes // ignore: cast_nullable_to_non_nullable
as List<Map<String, dynamic>>,legacySpi: freezed == legacySpi ? _self.legacySpi : legacySpi // ignore: cast_nullable_to_non_nullable
as LegacySpiData?,expiresAt: freezed == expiresAt ? _self.expiresAt : expiresAt // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}

/// Create a copy of ServerShare
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$SpiCopyWith<$Res> get spi {
  
  return $SpiCopyWith<$Res>(_self.spi, (value) {
    return _then(_self.copyWith(spi: value));
  });
}/// Create a copy of ServerShare
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$PveConfigCopyWith<$Res>? get pve {
    if (_self.pve == null) {
    return null;
  }

  return $PveConfigCopyWith<$Res>(_self.pve!, (value) {
    return _then(_self.copyWith(pve: value));
  });
}
}

// dart format on
