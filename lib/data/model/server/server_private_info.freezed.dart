// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'server_private_info.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$Spi {

 String get name;/// How to reach this server over SSH, or null if it isn't configured for
/// SSH at all. A peer of [monitorHttp] — see `ServerConnectCredential`.
///
/// Nested rather than flat (as `ip`/`port`/`user`/... used to be) so that
/// "has SSH" is expressible. While they were flat and non-nullable, a
/// monitor-only server had to invent an address and a user named
/// `monitor` to satisfy them.
 SshCredential? get ssh;/// Reach this server via a `monitor` instance's HTTP API. A peer of
/// [ssh]; a server may carry either one, or both.
 MonitorHttpCredential? get monitorHttp;/// Whether [ssh] is dialled at all.
///
/// Off is not the same as absent, which is why this exists: turning a
/// method off used to mean the editor dropped its fields on save, so
/// coming back to it meant typing the host, the port, the account and the
/// key again. Off keeps all of that and stops the app using it.
///
/// Read through [Spix.sshOn] and [Spix.monitorOn], never on their own: a
/// switch that is on for a method with nothing configured means nothing,
/// and the pair of questions is one question.
///
/// True for every record written before the switches existed, which is
/// what those servers were doing.
 bool get sshEnabled; bool get monitorEnabled;/// This server is the device the app runs on: commands are processes
/// started here, the terminal is a local pty and the files are this
/// device's own.
///
/// Excludes the other two rather than joining the order. "This device"
/// needs no address and no credential, and a record that is local and
/// also dials an address would be two machines under one name. [ssh] and
/// [monitorHttp] are kept when this is on, the same way a switched-off
/// method keeps its fields, so turning it off does not mean retyping them;
/// [Spix.sshOn] and [Spix.monitorOn] are what stop them being dialled.
///
/// Means whichever device reads the record. A backup restored or a sync
/// pulled on another machine shows that machine, and on a platform
/// without `LocalServer.isSupported` the server reports that it cannot be
/// read rather than reaching for an address.
 bool get local;/// Which of the two is tried first, when both are configured.
///
/// Null on every server with only one way in, which is most of them, and
/// on every record written before the two could coexist. Read through
/// [Spix.transport], which resolves that.
///
/// A name this build does not know reads as null rather than throwing.
/// Without that, one unrecognised word makes `Spi.fromJson` fail and takes
/// the *whole server record* with it — through a backup restore, a sync,
/// or a shared QR code. A build that grows a third transport writes a word
/// this one has never seen, and losing a server over it would be a far
/// worse answer than falling back to the resolution [Spix.transport]
/// already does for a preference that names nothing configured.
@JsonKey(includeIfNull: false, unknownEnumValue: JsonKey.nullForUndefinedEnumValue) ServerTransport? get preferredTransport; List<String>? get tags; bool get autoConnect; ServerCustom? get custom; WakeOnLanCfg? get wolCfg;/// It only applies to SSH terminal.
 Map<String, String>? get envs;@JsonKey(fromJson: Spi.parseId) String get id;/// Custom system type (unix or windows). If set, skip auto-detection.
@JsonKey(includeIfNull: false) SystemType? get customSystemType;/// Disabled command types for this server
@JsonKey(includeIfNull: false) List<String>? get disabledCmdTypes;/// Ordered destination nodes used to reach this server (#2107).
 List<ServerRoute> get routes;/// Per-server dial strategy override; null defers to the global setting.
@JsonKey(includeIfNull: false, unknownEnumValue: JsonKey.nullForUndefinedEnumValue) DialMode? get dialMode;/// SSH session preferences independent of how the connection is routed
/// (file transport and Mosh settings).
@JsonKey(includeIfNull: false) SshUsage? get sshUsage;
/// Create a copy of Spi
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SpiCopyWith<Spi> get copyWith => _$SpiCopyWithImpl<Spi>(this as Spi, _$identity);

  /// Serializes this Spi to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as Spi;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Spi&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.ssh, _this.ssh) || other.ssh == _this.ssh)&&(identical(other.monitorHttp, _this.monitorHttp) || other.monitorHttp == _this.monitorHttp)&&(identical(other.sshEnabled, _this.sshEnabled) || other.sshEnabled == _this.sshEnabled)&&(identical(other.monitorEnabled, _this.monitorEnabled) || other.monitorEnabled == _this.monitorEnabled)&&(identical(other.local, _this.local) || other.local == _this.local)&&(identical(other.preferredTransport, _this.preferredTransport) || other.preferredTransport == _this.preferredTransport)&&const DeepCollectionEquality().equals(other.tags, _this.tags)&&(identical(other.autoConnect, _this.autoConnect) || other.autoConnect == _this.autoConnect)&&(identical(other.custom, _this.custom) || other.custom == _this.custom)&&(identical(other.wolCfg, _this.wolCfg) || other.wolCfg == _this.wolCfg)&&const DeepCollectionEquality().equals(other.envs, _this.envs)&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.customSystemType, _this.customSystemType) || other.customSystemType == _this.customSystemType)&&const DeepCollectionEquality().equals(other.disabledCmdTypes, _this.disabledCmdTypes)&&const DeepCollectionEquality().equals(other.routes, _this.routes)&&(identical(other.dialMode, _this.dialMode) || other.dialMode == _this.dialMode)&&(identical(other.sshUsage, _this.sshUsage) || other.sshUsage == _this.sshUsage));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as Spi;
  return Object.hash(runtimeType,_this.name,_this.ssh,_this.monitorHttp,_this.sshEnabled,_this.monitorEnabled,_this.local,_this.preferredTransport,const DeepCollectionEquality().hash(_this.tags),_this.autoConnect,_this.custom,_this.wolCfg,const DeepCollectionEquality().hash(_this.envs),_this.id,_this.customSystemType,const DeepCollectionEquality().hash(_this.disabledCmdTypes),const DeepCollectionEquality().hash(_this.routes),_this.dialMode,_this.sshUsage);
}



}

/// @nodoc
abstract mixin class $SpiCopyWith<$Res>  {
  factory $SpiCopyWith(Spi value, $Res Function(Spi) _then) = _$SpiCopyWithImpl;
@useResult
$Res call({
 String name, SshCredential? ssh, MonitorHttpCredential? monitorHttp, bool sshEnabled, bool monitorEnabled, bool local,@JsonKey(includeIfNull: false, unknownEnumValue: JsonKey.nullForUndefinedEnumValue) ServerTransport? preferredTransport, List<String>? tags, bool autoConnect, ServerCustom? custom, WakeOnLanCfg? wolCfg, Map<String, String>? envs,@JsonKey(fromJson: Spi.parseId) String id,@JsonKey(includeIfNull: false) SystemType? customSystemType,@JsonKey(includeIfNull: false) List<String>? disabledCmdTypes, List<ServerRoute> routes,@JsonKey(includeIfNull: false, unknownEnumValue: JsonKey.nullForUndefinedEnumValue) DialMode? dialMode,@JsonKey(includeIfNull: false) SshUsage? sshUsage
});




}
/// @nodoc
class _$SpiCopyWithImpl<$Res>
    implements $SpiCopyWith<$Res> {
  _$SpiCopyWithImpl(this._self, this._then);

  final Spi _self;
  final $Res Function(Spi) _then;

/// Create a copy of Spi
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? name = null,Object? ssh = freezed,Object? monitorHttp = freezed,Object? sshEnabled = null,Object? monitorEnabled = null,Object? local = null,Object? preferredTransport = freezed,Object? tags = freezed,Object? autoConnect = null,Object? custom = freezed,Object? wolCfg = freezed,Object? envs = freezed,Object? id = null,Object? customSystemType = freezed,Object? disabledCmdTypes = freezed,Object? routes = null,Object? dialMode = freezed,Object? sshUsage = freezed,}) {
  return _then(Spi(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,ssh: freezed == ssh ? _self.ssh : ssh // ignore: cast_nullable_to_non_nullable
as SshCredential?,monitorHttp: freezed == monitorHttp ? _self.monitorHttp : monitorHttp // ignore: cast_nullable_to_non_nullable
as MonitorHttpCredential?,sshEnabled: null == sshEnabled ? _self.sshEnabled : sshEnabled // ignore: cast_nullable_to_non_nullable
as bool,monitorEnabled: null == monitorEnabled ? _self.monitorEnabled : monitorEnabled // ignore: cast_nullable_to_non_nullable
as bool,local: null == local ? _self.local : local // ignore: cast_nullable_to_non_nullable
as bool,preferredTransport: freezed == preferredTransport ? _self.preferredTransport : preferredTransport // ignore: cast_nullable_to_non_nullable
as ServerTransport?,tags: freezed == tags ? _self.tags : tags // ignore: cast_nullable_to_non_nullable
as List<String>?,autoConnect: null == autoConnect ? _self.autoConnect : autoConnect // ignore: cast_nullable_to_non_nullable
as bool,custom: freezed == custom ? _self.custom : custom // ignore: cast_nullable_to_non_nullable
as ServerCustom?,wolCfg: freezed == wolCfg ? _self.wolCfg : wolCfg // ignore: cast_nullable_to_non_nullable
as WakeOnLanCfg?,envs: freezed == envs ? _self.envs : envs // ignore: cast_nullable_to_non_nullable
as Map<String, String>?,id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,customSystemType: freezed == customSystemType ? _self.customSystemType : customSystemType // ignore: cast_nullable_to_non_nullable
as SystemType?,disabledCmdTypes: freezed == disabledCmdTypes ? _self.disabledCmdTypes : disabledCmdTypes // ignore: cast_nullable_to_non_nullable
as List<String>?,routes: null == routes ? _self.routes : routes // ignore: cast_nullable_to_non_nullable
as List<ServerRoute>,dialMode: freezed == dialMode ? _self.dialMode : dialMode // ignore: cast_nullable_to_non_nullable
as DialMode?,sshUsage: freezed == sshUsage ? _self.sshUsage : sshUsage // ignore: cast_nullable_to_non_nullable
as SshUsage?,
  ));
}

}


/// Adds pattern-matching-related methods to [Spi].
extension SpiPatterns on Spi {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Spi value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Spi() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Spi value)  $default,){
final _that = this;
switch (_that) {
case _Spi():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Spi value)?  $default,){
final _that = this;
switch (_that) {
case _Spi() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String name,  SshCredential? ssh,  MonitorHttpCredential? monitorHttp,  bool sshEnabled,  bool monitorEnabled,  bool local, @JsonKey(includeIfNull: false, unknownEnumValue: JsonKey.nullForUndefinedEnumValue)  ServerTransport? preferredTransport,  List<String>? tags,  bool autoConnect,  ServerCustom? custom,  WakeOnLanCfg? wolCfg,  Map<String, String>? envs, @JsonKey(fromJson: Spi.parseId)  String id, @JsonKey(includeIfNull: false)  SystemType? customSystemType, @JsonKey(includeIfNull: false)  List<String>? disabledCmdTypes,  List<ServerRoute> routes, @JsonKey(includeIfNull: false, unknownEnumValue: JsonKey.nullForUndefinedEnumValue)  DialMode? dialMode, @JsonKey(includeIfNull: false)  SshUsage? sshUsage)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Spi() when $default != null:
return $default(_that.name,_that.ssh,_that.monitorHttp,_that.sshEnabled,_that.monitorEnabled,_that.local,_that.preferredTransport,_that.tags,_that.autoConnect,_that.custom,_that.wolCfg,_that.envs,_that.id,_that.customSystemType,_that.disabledCmdTypes,_that.routes,_that.dialMode,_that.sshUsage);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String name,  SshCredential? ssh,  MonitorHttpCredential? monitorHttp,  bool sshEnabled,  bool monitorEnabled,  bool local, @JsonKey(includeIfNull: false, unknownEnumValue: JsonKey.nullForUndefinedEnumValue)  ServerTransport? preferredTransport,  List<String>? tags,  bool autoConnect,  ServerCustom? custom,  WakeOnLanCfg? wolCfg,  Map<String, String>? envs, @JsonKey(fromJson: Spi.parseId)  String id, @JsonKey(includeIfNull: false)  SystemType? customSystemType, @JsonKey(includeIfNull: false)  List<String>? disabledCmdTypes,  List<ServerRoute> routes, @JsonKey(includeIfNull: false, unknownEnumValue: JsonKey.nullForUndefinedEnumValue)  DialMode? dialMode, @JsonKey(includeIfNull: false)  SshUsage? sshUsage)  $default,) {final _that = this;
switch (_that) {
case _Spi():
return $default(_that.name,_that.ssh,_that.monitorHttp,_that.sshEnabled,_that.monitorEnabled,_that.local,_that.preferredTransport,_that.tags,_that.autoConnect,_that.custom,_that.wolCfg,_that.envs,_that.id,_that.customSystemType,_that.disabledCmdTypes,_that.routes,_that.dialMode,_that.sshUsage);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String name,  SshCredential? ssh,  MonitorHttpCredential? monitorHttp,  bool sshEnabled,  bool monitorEnabled,  bool local, @JsonKey(includeIfNull: false, unknownEnumValue: JsonKey.nullForUndefinedEnumValue)  ServerTransport? preferredTransport,  List<String>? tags,  bool autoConnect,  ServerCustom? custom,  WakeOnLanCfg? wolCfg,  Map<String, String>? envs, @JsonKey(fromJson: Spi.parseId)  String id, @JsonKey(includeIfNull: false)  SystemType? customSystemType, @JsonKey(includeIfNull: false)  List<String>? disabledCmdTypes,  List<ServerRoute> routes, @JsonKey(includeIfNull: false, unknownEnumValue: JsonKey.nullForUndefinedEnumValue)  DialMode? dialMode, @JsonKey(includeIfNull: false)  SshUsage? sshUsage)?  $default,) {final _that = this;
switch (_that) {
case _Spi() when $default != null:
return $default(_that.name,_that.ssh,_that.monitorHttp,_that.sshEnabled,_that.monitorEnabled,_that.local,_that.preferredTransport,_that.tags,_that.autoConnect,_that.custom,_that.wolCfg,_that.envs,_that.id,_that.customSystemType,_that.disabledCmdTypes,_that.routes,_that.dialMode,_that.sshUsage);case _:
  return null;

}
}

}

/// @nodoc

@JsonSerializable(includeIfNull: false, explicitToJson: true)
class _Spi extends Spi {
  const _Spi({required this.name, this.ssh, this.monitorHttp, this.sshEnabled = true, this.monitorEnabled = true, this.local = false, @JsonKey(includeIfNull: false, unknownEnumValue: JsonKey.nullForUndefinedEnumValue) this.preferredTransport,  List<String>? tags, this.autoConnect = true, this.custom, this.wolCfg,  Map<String, String>? envs, @JsonKey(fromJson: Spi.parseId) this.id = '', @JsonKey(includeIfNull: false) this.customSystemType, @JsonKey(includeIfNull: false)  List<String>? disabledCmdTypes,  List<ServerRoute> routes = const <ServerRoute>[], @JsonKey(includeIfNull: false, unknownEnumValue: JsonKey.nullForUndefinedEnumValue) this.dialMode, @JsonKey(includeIfNull: false) this.sshUsage}): _tags = tags,_envs = envs,_disabledCmdTypes = disabledCmdTypes,_routes = routes,super._();
  factory _Spi.fromJson(Map<String, dynamic> json) => _$SpiFromJson(json);

@override final  String name;
/// How to reach this server over SSH, or null if it isn't configured for
/// SSH at all. A peer of [monitorHttp] — see `ServerConnectCredential`.
///
/// Nested rather than flat (as `ip`/`port`/`user`/... used to be) so that
/// "has SSH" is expressible. While they were flat and non-nullable, a
/// monitor-only server had to invent an address and a user named
/// `monitor` to satisfy them.
@override final  SshCredential? ssh;
/// Reach this server via a `monitor` instance's HTTP API. A peer of
/// [ssh]; a server may carry either one, or both.
@override final  MonitorHttpCredential? monitorHttp;
/// Whether [ssh] is dialled at all.
///
/// Off is not the same as absent, which is why this exists: turning a
/// method off used to mean the editor dropped its fields on save, so
/// coming back to it meant typing the host, the port, the account and the
/// key again. Off keeps all of that and stops the app using it.
///
/// Read through [Spix.sshOn] and [Spix.monitorOn], never on their own: a
/// switch that is on for a method with nothing configured means nothing,
/// and the pair of questions is one question.
///
/// True for every record written before the switches existed, which is
/// what those servers were doing.
@override@JsonKey() final  bool sshEnabled;
@override@JsonKey() final  bool monitorEnabled;
/// This server is the device the app runs on: commands are processes
/// started here, the terminal is a local pty and the files are this
/// device's own.
///
/// Excludes the other two rather than joining the order. "This device"
/// needs no address and no credential, and a record that is local and
/// also dials an address would be two machines under one name. [ssh] and
/// [monitorHttp] are kept when this is on, the same way a switched-off
/// method keeps its fields, so turning it off does not mean retyping them;
/// [Spix.sshOn] and [Spix.monitorOn] are what stop them being dialled.
///
/// Means whichever device reads the record. A backup restored or a sync
/// pulled on another machine shows that machine, and on a platform
/// without `LocalServer.isSupported` the server reports that it cannot be
/// read rather than reaching for an address.
@override@JsonKey() final  bool local;
/// Which of the two is tried first, when both are configured.
///
/// Null on every server with only one way in, which is most of them, and
/// on every record written before the two could coexist. Read through
/// [Spix.transport], which resolves that.
///
/// A name this build does not know reads as null rather than throwing.
/// Without that, one unrecognised word makes `Spi.fromJson` fail and takes
/// the *whole server record* with it — through a backup restore, a sync,
/// or a shared QR code. A build that grows a third transport writes a word
/// this one has never seen, and losing a server over it would be a far
/// worse answer than falling back to the resolution [Spix.transport]
/// already does for a preference that names nothing configured.
@override@JsonKey(includeIfNull: false, unknownEnumValue: JsonKey.nullForUndefinedEnumValue) final  ServerTransport? preferredTransport;
 final  List<String>? _tags;
@override List<String>? get tags {
  final value = _tags;
  if (value == null) return null;
  if (_tags is EqualUnmodifiableListView) return _tags;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(value);
}

@override@JsonKey() final  bool autoConnect;
@override final  ServerCustom? custom;
@override final  WakeOnLanCfg? wolCfg;
/// It only applies to SSH terminal.
 final  Map<String, String>? _envs;
/// It only applies to SSH terminal.
@override Map<String, String>? get envs {
  final value = _envs;
  if (value == null) return null;
  if (_envs is EqualUnmodifiableMapView) return _envs;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(value);
}

@override@JsonKey(fromJson: Spi.parseId) final  String id;
/// Custom system type (unix or windows). If set, skip auto-detection.
@override@JsonKey(includeIfNull: false) final  SystemType? customSystemType;
/// Disabled command types for this server
 final  List<String>? _disabledCmdTypes;
/// Disabled command types for this server
@override@JsonKey(includeIfNull: false) List<String>? get disabledCmdTypes {
  final value = _disabledCmdTypes;
  if (value == null) return null;
  if (_disabledCmdTypes is EqualUnmodifiableListView) return _disabledCmdTypes;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(value);
}

/// Ordered destination nodes used to reach this server (#2107).
 final  List<ServerRoute> _routes;
/// Ordered destination nodes used to reach this server (#2107).
@override@JsonKey() List<ServerRoute> get routes {
  if (_routes is EqualUnmodifiableListView) return _routes;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_routes);
}

/// Per-server dial strategy override; null defers to the global setting.
@override@JsonKey(includeIfNull: false, unknownEnumValue: JsonKey.nullForUndefinedEnumValue) final  DialMode? dialMode;
/// SSH session preferences independent of how the connection is routed
/// (file transport and Mosh settings).
@override@JsonKey(includeIfNull: false) final  SshUsage? sshUsage;

/// Create a copy of Spi
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$SpiCopyWith<_Spi> get copyWith => __$SpiCopyWithImpl<_Spi>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$SpiToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Spi&&(identical(other.name, name) || other.name == name)&&(identical(other.ssh, ssh) || other.ssh == ssh)&&(identical(other.monitorHttp, monitorHttp) || other.monitorHttp == monitorHttp)&&(identical(other.sshEnabled, sshEnabled) || other.sshEnabled == sshEnabled)&&(identical(other.monitorEnabled, monitorEnabled) || other.monitorEnabled == monitorEnabled)&&(identical(other.local, local) || other.local == local)&&(identical(other.preferredTransport, preferredTransport) || other.preferredTransport == preferredTransport)&&const DeepCollectionEquality().equals(other.tags, _tags)&&(identical(other.autoConnect, autoConnect) || other.autoConnect == autoConnect)&&(identical(other.custom, custom) || other.custom == custom)&&(identical(other.wolCfg, wolCfg) || other.wolCfg == wolCfg)&&const DeepCollectionEquality().equals(other.envs, _envs)&&(identical(other.id, id) || other.id == id)&&(identical(other.customSystemType, customSystemType) || other.customSystemType == customSystemType)&&const DeepCollectionEquality().equals(other.disabledCmdTypes, _disabledCmdTypes)&&const DeepCollectionEquality().equals(other.routes, _routes)&&(identical(other.dialMode, dialMode) || other.dialMode == dialMode)&&(identical(other.sshUsage, sshUsage) || other.sshUsage == sshUsage));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,name,ssh,monitorHttp,sshEnabled,monitorEnabled,local,preferredTransport,const DeepCollectionEquality().hash(_tags),autoConnect,custom,wolCfg,const DeepCollectionEquality().hash(_envs),id,customSystemType,const DeepCollectionEquality().hash(_disabledCmdTypes),const DeepCollectionEquality().hash(_routes),dialMode,sshUsage);
}



}

/// @nodoc
abstract mixin class _$SpiCopyWith<$Res> implements $SpiCopyWith<$Res> {
  factory _$SpiCopyWith(_Spi value, $Res Function(_Spi) _then) = __$SpiCopyWithImpl;
@override @useResult
$Res call({
 String name, SshCredential? ssh, MonitorHttpCredential? monitorHttp, bool sshEnabled, bool monitorEnabled, bool local,@JsonKey(includeIfNull: false, unknownEnumValue: JsonKey.nullForUndefinedEnumValue) ServerTransport? preferredTransport, List<String>? tags, bool autoConnect, ServerCustom? custom, WakeOnLanCfg? wolCfg, Map<String, String>? envs,@JsonKey(fromJson: Spi.parseId) String id,@JsonKey(includeIfNull: false) SystemType? customSystemType,@JsonKey(includeIfNull: false) List<String>? disabledCmdTypes, List<ServerRoute> routes,@JsonKey(includeIfNull: false, unknownEnumValue: JsonKey.nullForUndefinedEnumValue) DialMode? dialMode,@JsonKey(includeIfNull: false) SshUsage? sshUsage
});




}
/// @nodoc
class __$SpiCopyWithImpl<$Res>
    implements _$SpiCopyWith<$Res> {
  __$SpiCopyWithImpl(this._self, this._then);

  final _Spi _self;
  final $Res Function(_Spi) _then;

/// Create a copy of Spi
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? name = null,Object? ssh = freezed,Object? monitorHttp = freezed,Object? sshEnabled = null,Object? monitorEnabled = null,Object? local = null,Object? preferredTransport = freezed,Object? tags = freezed,Object? autoConnect = null,Object? custom = freezed,Object? wolCfg = freezed,Object? envs = freezed,Object? id = null,Object? customSystemType = freezed,Object? disabledCmdTypes = freezed,Object? routes = null,Object? dialMode = freezed,Object? sshUsage = freezed,}) {
  return _then(_Spi(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,ssh: freezed == ssh ? _self.ssh : ssh // ignore: cast_nullable_to_non_nullable
as SshCredential?,monitorHttp: freezed == monitorHttp ? _self.monitorHttp : monitorHttp // ignore: cast_nullable_to_non_nullable
as MonitorHttpCredential?,sshEnabled: null == sshEnabled ? _self.sshEnabled : sshEnabled // ignore: cast_nullable_to_non_nullable
as bool,monitorEnabled: null == monitorEnabled ? _self.monitorEnabled : monitorEnabled // ignore: cast_nullable_to_non_nullable
as bool,local: null == local ? _self.local : local // ignore: cast_nullable_to_non_nullable
as bool,preferredTransport: freezed == preferredTransport ? _self.preferredTransport : preferredTransport // ignore: cast_nullable_to_non_nullable
as ServerTransport?,tags: freezed == tags ? _self._tags : tags // ignore: cast_nullable_to_non_nullable
as List<String>?,autoConnect: null == autoConnect ? _self.autoConnect : autoConnect // ignore: cast_nullable_to_non_nullable
as bool,custom: freezed == custom ? _self.custom : custom // ignore: cast_nullable_to_non_nullable
as ServerCustom?,wolCfg: freezed == wolCfg ? _self.wolCfg : wolCfg // ignore: cast_nullable_to_non_nullable
as WakeOnLanCfg?,envs: freezed == envs ? _self._envs : envs // ignore: cast_nullable_to_non_nullable
as Map<String, String>?,id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,customSystemType: freezed == customSystemType ? _self.customSystemType : customSystemType // ignore: cast_nullable_to_non_nullable
as SystemType?,disabledCmdTypes: freezed == disabledCmdTypes ? _self._disabledCmdTypes : disabledCmdTypes // ignore: cast_nullable_to_non_nullable
as List<String>?,routes: null == routes ? _self._routes : routes // ignore: cast_nullable_to_non_nullable
as List<ServerRoute>,dialMode: freezed == dialMode ? _self.dialMode : dialMode // ignore: cast_nullable_to_non_nullable
as DialMode?,sshUsage: freezed == sshUsage ? _self.sshUsage : sshUsage // ignore: cast_nullable_to_non_nullable
as SshUsage?,
  ));
}


}

// dart format on
