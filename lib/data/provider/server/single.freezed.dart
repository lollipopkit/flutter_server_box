// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'single.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$ServerState {

 Spi get spi; ServerStatus get status; ServerConn get conn;/// How long the last successful status read took, in milliseconds.
///
/// The read, not the connect: a handshake happens once and then never
/// again, so showing it would pin a number taken minutes ago — and over a
/// jump chain it measures the whole chain rather than this server.
///
/// What the read *is* differs by transport, and the two figures are not
/// interchangeable. Over SSH it is the status script running on the
/// machine, so it carries that machine's load as well as the network; over
/// a monitor agent it is one HTTP request for a sample the agent had
/// already taken, so it carries little but the network. A server reachable
/// both ways reports whichever transport led that poll. What neither
/// includes is the work of turning the answer into a [ServerStatus], which
/// happens on the isolate drawing frames and is not the machine's doing.
///
/// Null when there has been no successful read since the server was last
/// reachable. Every path that gives up on a connection clears it, and so
/// does publishing a status that carries an error, because a latency left
/// behind reads as a live measurement of a machine that is no longer
/// answering — and survives an edit pointing the server at a different
/// host.
 int? get latencyMs; SSHClient? get client;/// What the agent said it allows, or null before it has been asked.
///
/// Asked rather than configured: whether this app can reach the machine
/// without SSH is the agent's decision, it re-checks that decision when a
/// request arrives, and it already answers the question over an
/// authenticated endpoint. Putting the same question to the user meant
/// asking them to assert something the server knows — and being wrong
/// either way, since a "yes" the agent refuses is a row of dead buttons
/// and a "no" it would have allowed hides features that are there.
 MonitorAccess? get agentAccess;/// The agent's version, as it reported it, or null for a server with no
/// agent — and for an agent built before it said so.
 String? get agentVersion;/// What the agent said it can answer for: how long it keeps readings and
/// the oldest one it still has.
///
/// What a window picker may offer is this, rather than a list of fixed
/// windows the app decided on: an agent keeping three days and one keeping
/// ninety are both ordinary, and offering "30 d" to the first draws an
/// empty chart and calls it a machine that was idle.
 MonitorCapabilities? get agentCapabilities;/// The transport that answered the last successful status poll, or null
/// when none has answered since this server last disconnected or failed.
///
/// Used so dual-transport features (terminal, files, exec) can follow an
/// active failover without paying the dead primary's connect timeout again.
 ServerTransport? get activeTransport;/// Destination node id of the active winning route, or null before any
/// route has answered or after disconnect / network change (#2107).
 String? get activeRouteNodeId;/// Whether the active winning route traverses a hop (`destination.via != null`).
 bool get activeRouteHasVia;/// Whether [client] itself was dialled through an upstream hop
/// (`destination.via != null`). Bound to [client]'s lifetime so network
/// changes or Monitor failover do not erase it while [client] remains open
/// for terminal adoption (#2107).
 bool get clientViaHop;
/// Create a copy of ServerState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ServerStateCopyWith<ServerState> get copyWith => _$ServerStateCopyWithImpl<ServerState>(this as ServerState, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ServerState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ServerState&&(identical(other.spi, _this.spi) || other.spi == _this.spi)&&(identical(other.status, _this.status) || other.status == _this.status)&&(identical(other.conn, _this.conn) || other.conn == _this.conn)&&(identical(other.latencyMs, _this.latencyMs) || other.latencyMs == _this.latencyMs)&&(identical(other.client, _this.client) || other.client == _this.client)&&(identical(other.agentAccess, _this.agentAccess) || other.agentAccess == _this.agentAccess)&&(identical(other.agentVersion, _this.agentVersion) || other.agentVersion == _this.agentVersion)&&(identical(other.agentCapabilities, _this.agentCapabilities) || other.agentCapabilities == _this.agentCapabilities)&&(identical(other.activeTransport, _this.activeTransport) || other.activeTransport == _this.activeTransport)&&(identical(other.activeRouteNodeId, _this.activeRouteNodeId) || other.activeRouteNodeId == _this.activeRouteNodeId)&&(identical(other.activeRouteHasVia, _this.activeRouteHasVia) || other.activeRouteHasVia == _this.activeRouteHasVia)&&(identical(other.clientViaHop, _this.clientViaHop) || other.clientViaHop == _this.clientViaHop));
}


@override
int get hashCode {
  final _this = this as ServerState;
  return Object.hash(runtimeType,_this.spi,_this.status,_this.conn,_this.latencyMs,_this.client,_this.agentAccess,_this.agentVersion,_this.agentCapabilities,_this.activeTransport,_this.activeRouteNodeId,_this.activeRouteHasVia,_this.clientViaHop);
}

@override
String toString() {
  final _this = this as ServerState;
  return 'ServerState(spi: ${_this.spi}, status: ${_this.status}, conn: ${_this.conn}, latencyMs: ${_this.latencyMs}, client: ${_this.client}, agentAccess: ${_this.agentAccess}, agentVersion: ${_this.agentVersion}, agentCapabilities: ${_this.agentCapabilities}, activeTransport: ${_this.activeTransport}, activeRouteNodeId: ${_this.activeRouteNodeId}, activeRouteHasVia: ${_this.activeRouteHasVia}, clientViaHop: ${_this.clientViaHop})';
}


}

/// @nodoc
abstract mixin class $ServerStateCopyWith<$Res>  {
  factory $ServerStateCopyWith(ServerState value, $Res Function(ServerState) _then) = _$ServerStateCopyWithImpl;
@useResult
$Res call({
 Spi spi, ServerStatus status, ServerConn conn, int? latencyMs, SSHClient? client, MonitorAccess? agentAccess, String? agentVersion, MonitorCapabilities? agentCapabilities, ServerTransport? activeTransport, String? activeRouteNodeId, bool activeRouteHasVia, bool clientViaHop
});


$SpiCopyWith<$Res> get spi;

}
/// @nodoc
class _$ServerStateCopyWithImpl<$Res>
    implements $ServerStateCopyWith<$Res> {
  _$ServerStateCopyWithImpl(this._self, this._then);

  final ServerState _self;
  final $Res Function(ServerState) _then;

/// Create a copy of ServerState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? spi = null,Object? status = null,Object? conn = null,Object? latencyMs = freezed,Object? client = freezed,Object? agentAccess = freezed,Object? agentVersion = freezed,Object? agentCapabilities = freezed,Object? activeTransport = freezed,Object? activeRouteNodeId = freezed,Object? activeRouteHasVia = null,Object? clientViaHop = null,}) {
  return _then(ServerState(
spi: null == spi ? _self.spi : spi // ignore: cast_nullable_to_non_nullable
as Spi,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as ServerStatus,conn: null == conn ? _self.conn : conn // ignore: cast_nullable_to_non_nullable
as ServerConn,latencyMs: freezed == latencyMs ? _self.latencyMs : latencyMs // ignore: cast_nullable_to_non_nullable
as int?,client: freezed == client ? _self.client : client // ignore: cast_nullable_to_non_nullable
as SSHClient?,agentAccess: freezed == agentAccess ? _self.agentAccess : agentAccess // ignore: cast_nullable_to_non_nullable
as MonitorAccess?,agentVersion: freezed == agentVersion ? _self.agentVersion : agentVersion // ignore: cast_nullable_to_non_nullable
as String?,agentCapabilities: freezed == agentCapabilities ? _self.agentCapabilities : agentCapabilities // ignore: cast_nullable_to_non_nullable
as MonitorCapabilities?,activeTransport: freezed == activeTransport ? _self.activeTransport : activeTransport // ignore: cast_nullable_to_non_nullable
as ServerTransport?,activeRouteNodeId: freezed == activeRouteNodeId ? _self.activeRouteNodeId : activeRouteNodeId // ignore: cast_nullable_to_non_nullable
as String?,activeRouteHasVia: null == activeRouteHasVia ? _self.activeRouteHasVia : activeRouteHasVia // ignore: cast_nullable_to_non_nullable
as bool,clientViaHop: null == clientViaHop ? _self.clientViaHop : clientViaHop // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}
/// Create a copy of ServerState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$SpiCopyWith<$Res> get spi {
  
  return $SpiCopyWith<$Res>(_self.spi, (value) {
    return _then(_self.copyWith(spi: value));
  });
}
}


/// Adds pattern-matching-related methods to [ServerState].
extension ServerStatePatterns on ServerState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ServerState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ServerState() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ServerState value)  $default,){
final _that = this;
switch (_that) {
case _ServerState():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ServerState value)?  $default,){
final _that = this;
switch (_that) {
case _ServerState() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( Spi spi,  ServerStatus status,  ServerConn conn,  int? latencyMs,  SSHClient? client,  MonitorAccess? agentAccess,  String? agentVersion,  MonitorCapabilities? agentCapabilities,  ServerTransport? activeTransport,  String? activeRouteNodeId,  bool activeRouteHasVia,  bool clientViaHop)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ServerState() when $default != null:
return $default(_that.spi,_that.status,_that.conn,_that.latencyMs,_that.client,_that.agentAccess,_that.agentVersion,_that.agentCapabilities,_that.activeTransport,_that.activeRouteNodeId,_that.activeRouteHasVia,_that.clientViaHop);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( Spi spi,  ServerStatus status,  ServerConn conn,  int? latencyMs,  SSHClient? client,  MonitorAccess? agentAccess,  String? agentVersion,  MonitorCapabilities? agentCapabilities,  ServerTransport? activeTransport,  String? activeRouteNodeId,  bool activeRouteHasVia,  bool clientViaHop)  $default,) {final _that = this;
switch (_that) {
case _ServerState():
return $default(_that.spi,_that.status,_that.conn,_that.latencyMs,_that.client,_that.agentAccess,_that.agentVersion,_that.agentCapabilities,_that.activeTransport,_that.activeRouteNodeId,_that.activeRouteHasVia,_that.clientViaHop);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( Spi spi,  ServerStatus status,  ServerConn conn,  int? latencyMs,  SSHClient? client,  MonitorAccess? agentAccess,  String? agentVersion,  MonitorCapabilities? agentCapabilities,  ServerTransport? activeTransport,  String? activeRouteNodeId,  bool activeRouteHasVia,  bool clientViaHop)?  $default,) {final _that = this;
switch (_that) {
case _ServerState() when $default != null:
return $default(_that.spi,_that.status,_that.conn,_that.latencyMs,_that.client,_that.agentAccess,_that.agentVersion,_that.agentCapabilities,_that.activeTransport,_that.activeRouteNodeId,_that.activeRouteHasVia,_that.clientViaHop);case _:
  return null;

}
}

}

/// @nodoc


class _ServerState extends ServerState {
  const _ServerState({required this.spi, required this.status, this.conn = ServerConn.disconnected, this.latencyMs, this.client, this.agentAccess, this.agentVersion, this.agentCapabilities, this.activeTransport, this.activeRouteNodeId, this.activeRouteHasVia = false, this.clientViaHop = false}): super._();
  

@override final  Spi spi;
@override final  ServerStatus status;
@override@JsonKey() final  ServerConn conn;
/// How long the last successful status read took, in milliseconds.
///
/// The read, not the connect: a handshake happens once and then never
/// again, so showing it would pin a number taken minutes ago — and over a
/// jump chain it measures the whole chain rather than this server.
///
/// What the read *is* differs by transport, and the two figures are not
/// interchangeable. Over SSH it is the status script running on the
/// machine, so it carries that machine's load as well as the network; over
/// a monitor agent it is one HTTP request for a sample the agent had
/// already taken, so it carries little but the network. A server reachable
/// both ways reports whichever transport led that poll. What neither
/// includes is the work of turning the answer into a [ServerStatus], which
/// happens on the isolate drawing frames and is not the machine's doing.
///
/// Null when there has been no successful read since the server was last
/// reachable. Every path that gives up on a connection clears it, and so
/// does publishing a status that carries an error, because a latency left
/// behind reads as a live measurement of a machine that is no longer
/// answering — and survives an edit pointing the server at a different
/// host.
@override final  int? latencyMs;
@override final  SSHClient? client;
/// What the agent said it allows, or null before it has been asked.
///
/// Asked rather than configured: whether this app can reach the machine
/// without SSH is the agent's decision, it re-checks that decision when a
/// request arrives, and it already answers the question over an
/// authenticated endpoint. Putting the same question to the user meant
/// asking them to assert something the server knows — and being wrong
/// either way, since a "yes" the agent refuses is a row of dead buttons
/// and a "no" it would have allowed hides features that are there.
@override final  MonitorAccess? agentAccess;
/// The agent's version, as it reported it, or null for a server with no
/// agent — and for an agent built before it said so.
@override final  String? agentVersion;
/// What the agent said it can answer for: how long it keeps readings and
/// the oldest one it still has.
///
/// What a window picker may offer is this, rather than a list of fixed
/// windows the app decided on: an agent keeping three days and one keeping
/// ninety are both ordinary, and offering "30 d" to the first draws an
/// empty chart and calls it a machine that was idle.
@override final  MonitorCapabilities? agentCapabilities;
/// The transport that answered the last successful status poll, or null
/// when none has answered since this server last disconnected or failed.
///
/// Used so dual-transport features (terminal, files, exec) can follow an
/// active failover without paying the dead primary's connect timeout again.
@override final  ServerTransport? activeTransport;
/// Destination node id of the active winning route, or null before any
/// route has answered or after disconnect / network change (#2107).
@override final  String? activeRouteNodeId;
/// Whether the active winning route traverses a hop (`destination.via != null`).
@override@JsonKey() final  bool activeRouteHasVia;
/// Whether [client] itself was dialled through an upstream hop
/// (`destination.via != null`). Bound to [client]'s lifetime so network
/// changes or Monitor failover do not erase it while [client] remains open
/// for terminal adoption (#2107).
@override@JsonKey() final  bool clientViaHop;

/// Create a copy of ServerState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ServerStateCopyWith<_ServerState> get copyWith => __$ServerStateCopyWithImpl<_ServerState>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ServerState&&(identical(other.spi, spi) || other.spi == spi)&&(identical(other.status, status) || other.status == status)&&(identical(other.conn, conn) || other.conn == conn)&&(identical(other.latencyMs, latencyMs) || other.latencyMs == latencyMs)&&(identical(other.client, client) || other.client == client)&&(identical(other.agentAccess, agentAccess) || other.agentAccess == agentAccess)&&(identical(other.agentVersion, agentVersion) || other.agentVersion == agentVersion)&&(identical(other.agentCapabilities, agentCapabilities) || other.agentCapabilities == agentCapabilities)&&(identical(other.activeTransport, activeTransport) || other.activeTransport == activeTransport)&&(identical(other.activeRouteNodeId, activeRouteNodeId) || other.activeRouteNodeId == activeRouteNodeId)&&(identical(other.activeRouteHasVia, activeRouteHasVia) || other.activeRouteHasVia == activeRouteHasVia)&&(identical(other.clientViaHop, clientViaHop) || other.clientViaHop == clientViaHop));
}


@override
int get hashCode {
    return Object.hash(runtimeType,spi,status,conn,latencyMs,client,agentAccess,agentVersion,agentCapabilities,activeTransport,activeRouteNodeId,activeRouteHasVia,clientViaHop);
}

@override
String toString() {
    return 'ServerState(spi: $spi, status: $status, conn: $conn, latencyMs: $latencyMs, client: $client, agentAccess: $agentAccess, agentVersion: $agentVersion, agentCapabilities: $agentCapabilities, activeTransport: $activeTransport, activeRouteNodeId: $activeRouteNodeId, activeRouteHasVia: $activeRouteHasVia, clientViaHop: $clientViaHop)';
}


}

/// @nodoc
abstract mixin class _$ServerStateCopyWith<$Res> implements $ServerStateCopyWith<$Res> {
  factory _$ServerStateCopyWith(_ServerState value, $Res Function(_ServerState) _then) = __$ServerStateCopyWithImpl;
@override @useResult
$Res call({
 Spi spi, ServerStatus status, ServerConn conn, int? latencyMs, SSHClient? client, MonitorAccess? agentAccess, String? agentVersion, MonitorCapabilities? agentCapabilities, ServerTransport? activeTransport, String? activeRouteNodeId, bool activeRouteHasVia, bool clientViaHop
});


@override $SpiCopyWith<$Res> get spi;

}
/// @nodoc
class __$ServerStateCopyWithImpl<$Res>
    implements _$ServerStateCopyWith<$Res> {
  __$ServerStateCopyWithImpl(this._self, this._then);

  final _ServerState _self;
  final $Res Function(_ServerState) _then;

/// Create a copy of ServerState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? spi = null,Object? status = null,Object? conn = null,Object? latencyMs = freezed,Object? client = freezed,Object? agentAccess = freezed,Object? agentVersion = freezed,Object? agentCapabilities = freezed,Object? activeTransport = freezed,Object? activeRouteNodeId = freezed,Object? activeRouteHasVia = null,Object? clientViaHop = null,}) {
  return _then(_ServerState(
spi: null == spi ? _self.spi : spi // ignore: cast_nullable_to_non_nullable
as Spi,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as ServerStatus,conn: null == conn ? _self.conn : conn // ignore: cast_nullable_to_non_nullable
as ServerConn,latencyMs: freezed == latencyMs ? _self.latencyMs : latencyMs // ignore: cast_nullable_to_non_nullable
as int?,client: freezed == client ? _self.client : client // ignore: cast_nullable_to_non_nullable
as SSHClient?,agentAccess: freezed == agentAccess ? _self.agentAccess : agentAccess // ignore: cast_nullable_to_non_nullable
as MonitorAccess?,agentVersion: freezed == agentVersion ? _self.agentVersion : agentVersion // ignore: cast_nullable_to_non_nullable
as String?,agentCapabilities: freezed == agentCapabilities ? _self.agentCapabilities : agentCapabilities // ignore: cast_nullable_to_non_nullable
as MonitorCapabilities?,activeTransport: freezed == activeTransport ? _self.activeTransport : activeTransport // ignore: cast_nullable_to_non_nullable
as ServerTransport?,activeRouteNodeId: freezed == activeRouteNodeId ? _self.activeRouteNodeId : activeRouteNodeId // ignore: cast_nullable_to_non_nullable
as String?,activeRouteHasVia: null == activeRouteHasVia ? _self.activeRouteHasVia : activeRouteHasVia // ignore: cast_nullable_to_non_nullable
as bool,clientViaHop: null == clientViaHop ? _self.clientViaHop : clientViaHop // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

/// Create a copy of ServerState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$SpiCopyWith<$Res> get spi {
  
  return $SpiCopyWith<$Res>(_self.spi, (value) {
    return _then(_self.copyWith(spi: value));
  });
}
}

// dart format on
