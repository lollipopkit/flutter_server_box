// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'virt.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$VirtNode {

 String get name; bool get online;/// Fraction of [maxCpu] in use, 0..1.
 double? get cpu; int? get maxCpu; int? get memUsed; int? get memTotal; Duration? get uptime;
/// Create a copy of VirtNode
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$VirtNodeCopyWith<VirtNode> get copyWith => _$VirtNodeCopyWithImpl<VirtNode>(this as VirtNode, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as VirtNode;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is VirtNode&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.online, _this.online) || other.online == _this.online)&&(identical(other.cpu, _this.cpu) || other.cpu == _this.cpu)&&(identical(other.maxCpu, _this.maxCpu) || other.maxCpu == _this.maxCpu)&&(identical(other.memUsed, _this.memUsed) || other.memUsed == _this.memUsed)&&(identical(other.memTotal, _this.memTotal) || other.memTotal == _this.memTotal)&&(identical(other.uptime, _this.uptime) || other.uptime == _this.uptime));
}


@override
int get hashCode {
  final _this = this as VirtNode;
  return Object.hash(runtimeType,_this.name,_this.online,_this.cpu,_this.maxCpu,_this.memUsed,_this.memTotal,_this.uptime);
}

@override
String toString() {
  final _this = this as VirtNode;
  return 'VirtNode(name: ${_this.name}, online: ${_this.online}, cpu: ${_this.cpu}, maxCpu: ${_this.maxCpu}, memUsed: ${_this.memUsed}, memTotal: ${_this.memTotal}, uptime: ${_this.uptime})';
}


}

/// @nodoc
abstract mixin class $VirtNodeCopyWith<$Res>  {
  factory $VirtNodeCopyWith(VirtNode value, $Res Function(VirtNode) _then) = _$VirtNodeCopyWithImpl;
@useResult
$Res call({
 String name, bool online, double? cpu, int? maxCpu, int? memUsed, int? memTotal, Duration? uptime
});




}
/// @nodoc
class _$VirtNodeCopyWithImpl<$Res>
    implements $VirtNodeCopyWith<$Res> {
  _$VirtNodeCopyWithImpl(this._self, this._then);

  final VirtNode _self;
  final $Res Function(VirtNode) _then;

/// Create a copy of VirtNode
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? name = null,Object? online = null,Object? cpu = freezed,Object? maxCpu = freezed,Object? memUsed = freezed,Object? memTotal = freezed,Object? uptime = freezed,}) {
  return _then(VirtNode(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,online: null == online ? _self.online : online // ignore: cast_nullable_to_non_nullable
as bool,cpu: freezed == cpu ? _self.cpu : cpu // ignore: cast_nullable_to_non_nullable
as double?,maxCpu: freezed == maxCpu ? _self.maxCpu : maxCpu // ignore: cast_nullable_to_non_nullable
as int?,memUsed: freezed == memUsed ? _self.memUsed : memUsed // ignore: cast_nullable_to_non_nullable
as int?,memTotal: freezed == memTotal ? _self.memTotal : memTotal // ignore: cast_nullable_to_non_nullable
as int?,uptime: freezed == uptime ? _self.uptime : uptime // ignore: cast_nullable_to_non_nullable
as Duration?,
  ));
}

}


/// Adds pattern-matching-related methods to [VirtNode].
extension VirtNodePatterns on VirtNode {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _VirtNode value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _VirtNode() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _VirtNode value)  $default,){
final _that = this;
switch (_that) {
case _VirtNode():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _VirtNode value)?  $default,){
final _that = this;
switch (_that) {
case _VirtNode() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String name,  bool online,  double? cpu,  int? maxCpu,  int? memUsed,  int? memTotal,  Duration? uptime)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _VirtNode() when $default != null:
return $default(_that.name,_that.online,_that.cpu,_that.maxCpu,_that.memUsed,_that.memTotal,_that.uptime);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String name,  bool online,  double? cpu,  int? maxCpu,  int? memUsed,  int? memTotal,  Duration? uptime)  $default,) {final _that = this;
switch (_that) {
case _VirtNode():
return $default(_that.name,_that.online,_that.cpu,_that.maxCpu,_that.memUsed,_that.memTotal,_that.uptime);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String name,  bool online,  double? cpu,  int? maxCpu,  int? memUsed,  int? memTotal,  Duration? uptime)?  $default,) {final _that = this;
switch (_that) {
case _VirtNode() when $default != null:
return $default(_that.name,_that.online,_that.cpu,_that.maxCpu,_that.memUsed,_that.memTotal,_that.uptime);case _:
  return null;

}
}

}

/// @nodoc


class _VirtNode implements VirtNode {
  const _VirtNode({required this.name, this.online = true, this.cpu, this.maxCpu, this.memUsed, this.memTotal, this.uptime});
  

@override final  String name;
@override@JsonKey() final  bool online;
/// Fraction of [maxCpu] in use, 0..1.
@override final  double? cpu;
@override final  int? maxCpu;
@override final  int? memUsed;
@override final  int? memTotal;
@override final  Duration? uptime;

/// Create a copy of VirtNode
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$VirtNodeCopyWith<_VirtNode> get copyWith => __$VirtNodeCopyWithImpl<_VirtNode>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _VirtNode&&(identical(other.name, name) || other.name == name)&&(identical(other.online, online) || other.online == online)&&(identical(other.cpu, cpu) || other.cpu == cpu)&&(identical(other.maxCpu, maxCpu) || other.maxCpu == maxCpu)&&(identical(other.memUsed, memUsed) || other.memUsed == memUsed)&&(identical(other.memTotal, memTotal) || other.memTotal == memTotal)&&(identical(other.uptime, uptime) || other.uptime == uptime));
}


@override
int get hashCode {
    return Object.hash(runtimeType,name,online,cpu,maxCpu,memUsed,memTotal,uptime);
}

@override
String toString() {
    return 'VirtNode(name: $name, online: $online, cpu: $cpu, maxCpu: $maxCpu, memUsed: $memUsed, memTotal: $memTotal, uptime: $uptime)';
}


}

/// @nodoc
abstract mixin class _$VirtNodeCopyWith<$Res> implements $VirtNodeCopyWith<$Res> {
  factory _$VirtNodeCopyWith(_VirtNode value, $Res Function(_VirtNode) _then) = __$VirtNodeCopyWithImpl;
@override @useResult
$Res call({
 String name, bool online, double? cpu, int? maxCpu, int? memUsed, int? memTotal, Duration? uptime
});




}
/// @nodoc
class __$VirtNodeCopyWithImpl<$Res>
    implements _$VirtNodeCopyWith<$Res> {
  __$VirtNodeCopyWithImpl(this._self, this._then);

  final _VirtNode _self;
  final $Res Function(_VirtNode) _then;

/// Create a copy of VirtNode
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? name = null,Object? online = null,Object? cpu = freezed,Object? maxCpu = freezed,Object? memUsed = freezed,Object? memTotal = freezed,Object? uptime = freezed,}) {
  return _then(_VirtNode(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,online: null == online ? _self.online : online // ignore: cast_nullable_to_non_nullable
as bool,cpu: freezed == cpu ? _self.cpu : cpu // ignore: cast_nullable_to_non_nullable
as double?,maxCpu: freezed == maxCpu ? _self.maxCpu : maxCpu // ignore: cast_nullable_to_non_nullable
as int?,memUsed: freezed == memUsed ? _self.memUsed : memUsed // ignore: cast_nullable_to_non_nullable
as int?,memTotal: freezed == memTotal ? _self.memTotal : memTotal // ignore: cast_nullable_to_non_nullable
as int?,uptime: freezed == uptime ? _self.uptime : uptime // ignore: cast_nullable_to_non_nullable
as Duration?,
  ));
}


}

/// @nodoc
mixin _$VirtHost {

 String get serverId; VirtHostKind get kind;/// PVE's release (`8.2`), or libvirt's library version (`10.0.0`).
 String? get version;/// The hypervisor as the host names it, e.g. `QEMU 8.2.2`. libvirt only.
 String? get hypervisor; List<VirtNode> get nodes;
/// Create a copy of VirtHost
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$VirtHostCopyWith<VirtHost> get copyWith => _$VirtHostCopyWithImpl<VirtHost>(this as VirtHost, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as VirtHost;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is VirtHost&&(identical(other.serverId, _this.serverId) || other.serverId == _this.serverId)&&(identical(other.kind, _this.kind) || other.kind == _this.kind)&&(identical(other.version, _this.version) || other.version == _this.version)&&(identical(other.hypervisor, _this.hypervisor) || other.hypervisor == _this.hypervisor)&&const DeepCollectionEquality().equals(other.nodes, _this.nodes));
}


@override
int get hashCode {
  final _this = this as VirtHost;
  return Object.hash(runtimeType,_this.serverId,_this.kind,_this.version,_this.hypervisor,const DeepCollectionEquality().hash(_this.nodes));
}

@override
String toString() {
  final _this = this as VirtHost;
  return 'VirtHost(serverId: ${_this.serverId}, kind: ${_this.kind}, version: ${_this.version}, hypervisor: ${_this.hypervisor}, nodes: ${_this.nodes})';
}


}

/// @nodoc
abstract mixin class $VirtHostCopyWith<$Res>  {
  factory $VirtHostCopyWith(VirtHost value, $Res Function(VirtHost) _then) = _$VirtHostCopyWithImpl;
@useResult
$Res call({
 String serverId, VirtHostKind kind, String? version, String? hypervisor, List<VirtNode> nodes
});




}
/// @nodoc
class _$VirtHostCopyWithImpl<$Res>
    implements $VirtHostCopyWith<$Res> {
  _$VirtHostCopyWithImpl(this._self, this._then);

  final VirtHost _self;
  final $Res Function(VirtHost) _then;

/// Create a copy of VirtHost
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? serverId = null,Object? kind = null,Object? version = freezed,Object? hypervisor = freezed,Object? nodes = null,}) {
  return _then(VirtHost(
serverId: null == serverId ? _self.serverId : serverId // ignore: cast_nullable_to_non_nullable
as String,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as VirtHostKind,version: freezed == version ? _self.version : version // ignore: cast_nullable_to_non_nullable
as String?,hypervisor: freezed == hypervisor ? _self.hypervisor : hypervisor // ignore: cast_nullable_to_non_nullable
as String?,nodes: null == nodes ? _self.nodes : nodes // ignore: cast_nullable_to_non_nullable
as List<VirtNode>,
  ));
}

}


/// Adds pattern-matching-related methods to [VirtHost].
extension VirtHostPatterns on VirtHost {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _VirtHost value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _VirtHost() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _VirtHost value)  $default,){
final _that = this;
switch (_that) {
case _VirtHost():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _VirtHost value)?  $default,){
final _that = this;
switch (_that) {
case _VirtHost() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String serverId,  VirtHostKind kind,  String? version,  String? hypervisor,  List<VirtNode> nodes)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _VirtHost() when $default != null:
return $default(_that.serverId,_that.kind,_that.version,_that.hypervisor,_that.nodes);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String serverId,  VirtHostKind kind,  String? version,  String? hypervisor,  List<VirtNode> nodes)  $default,) {final _that = this;
switch (_that) {
case _VirtHost():
return $default(_that.serverId,_that.kind,_that.version,_that.hypervisor,_that.nodes);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String serverId,  VirtHostKind kind,  String? version,  String? hypervisor,  List<VirtNode> nodes)?  $default,) {final _that = this;
switch (_that) {
case _VirtHost() when $default != null:
return $default(_that.serverId,_that.kind,_that.version,_that.hypervisor,_that.nodes);case _:
  return null;

}
}

}

/// @nodoc


class _VirtHost extends VirtHost {
  const _VirtHost({required this.serverId, required this.kind, this.version, this.hypervisor,  List<VirtNode> nodes = const <VirtNode>[]}): _nodes = nodes,super._();
  

@override final  String serverId;
@override final  VirtHostKind kind;
/// PVE's release (`8.2`), or libvirt's library version (`10.0.0`).
@override final  String? version;
/// The hypervisor as the host names it, e.g. `QEMU 8.2.2`. libvirt only.
@override final  String? hypervisor;
 final  List<VirtNode> _nodes;
@override@JsonKey() List<VirtNode> get nodes {
  if (_nodes is EqualUnmodifiableListView) return _nodes;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_nodes);
}


/// Create a copy of VirtHost
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$VirtHostCopyWith<_VirtHost> get copyWith => __$VirtHostCopyWithImpl<_VirtHost>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _VirtHost&&(identical(other.serverId, serverId) || other.serverId == serverId)&&(identical(other.kind, kind) || other.kind == kind)&&(identical(other.version, version) || other.version == version)&&(identical(other.hypervisor, hypervisor) || other.hypervisor == hypervisor)&&const DeepCollectionEquality().equals(other.nodes, _nodes));
}


@override
int get hashCode {
    return Object.hash(runtimeType,serverId,kind,version,hypervisor,const DeepCollectionEquality().hash(_nodes));
}

@override
String toString() {
    return 'VirtHost(serverId: $serverId, kind: $kind, version: $version, hypervisor: $hypervisor, nodes: $nodes)';
}


}

/// @nodoc
abstract mixin class _$VirtHostCopyWith<$Res> implements $VirtHostCopyWith<$Res> {
  factory _$VirtHostCopyWith(_VirtHost value, $Res Function(_VirtHost) _then) = __$VirtHostCopyWithImpl;
@override @useResult
$Res call({
 String serverId, VirtHostKind kind, String? version, String? hypervisor, List<VirtNode> nodes
});




}
/// @nodoc
class __$VirtHostCopyWithImpl<$Res>
    implements _$VirtHostCopyWith<$Res> {
  __$VirtHostCopyWithImpl(this._self, this._then);

  final _VirtHost _self;
  final $Res Function(_VirtHost) _then;

/// Create a copy of VirtHost
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? serverId = null,Object? kind = null,Object? version = freezed,Object? hypervisor = freezed,Object? nodes = null,}) {
  return _then(_VirtHost(
serverId: null == serverId ? _self.serverId : serverId // ignore: cast_nullable_to_non_nullable
as String,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as VirtHostKind,version: freezed == version ? _self.version : version // ignore: cast_nullable_to_non_nullable
as String?,hypervisor: freezed == hypervisor ? _self.hypervisor : hypervisor // ignore: cast_nullable_to_non_nullable
as String?,nodes: null == nodes ? _self._nodes : nodes // ignore: cast_nullable_to_non_nullable
as List<VirtNode>,
  ));
}


}

/// @nodoc
mixin _$VirtGuest {

/// Stable within the host: PVE `qemu/100`, libvirt the domain's UUID.
 String get id; String get name; VirtGuestKind get kind; VirtGuestState get state;/// The raw detail behind [state], for display and for decisions the
/// state alone cannot make: PVE's `lock` (`backup`, `snapshot`, ...) or
/// QEMU status (`prelaunch`, `io-error`), libvirt's reason (`crashed`,
/// `pmsuspended`, `user`, ...). Null when there is nothing to add.
 String? get stateReason;/// PVE's numeric id.
 int? get vmid;/// The PVE node the guest is on.
 String? get node; int? get vcpu;/// Memory assigned to the guest, bytes.
 int? get memBytes; Duration? get uptime; List<String> get tags;/// A PVE template: not a guest that runs, and offers no actions.
 bool get template;/// Starts with the host (libvirt autostart, PVE `onboot` is not in the
/// resource list and is left null).
 bool? get autostart;/// The power actions this guest offers now.
 Set<VirtPowerAction> get actions;
/// Create a copy of VirtGuest
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$VirtGuestCopyWith<VirtGuest> get copyWith => _$VirtGuestCopyWithImpl<VirtGuest>(this as VirtGuest, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as VirtGuest;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is VirtGuest&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.kind, _this.kind) || other.kind == _this.kind)&&(identical(other.state, _this.state) || other.state == _this.state)&&(identical(other.stateReason, _this.stateReason) || other.stateReason == _this.stateReason)&&(identical(other.vmid, _this.vmid) || other.vmid == _this.vmid)&&(identical(other.node, _this.node) || other.node == _this.node)&&(identical(other.vcpu, _this.vcpu) || other.vcpu == _this.vcpu)&&(identical(other.memBytes, _this.memBytes) || other.memBytes == _this.memBytes)&&(identical(other.uptime, _this.uptime) || other.uptime == _this.uptime)&&const DeepCollectionEquality().equals(other.tags, _this.tags)&&(identical(other.template, _this.template) || other.template == _this.template)&&(identical(other.autostart, _this.autostart) || other.autostart == _this.autostart)&&const DeepCollectionEquality().equals(other.actions, _this.actions));
}


@override
int get hashCode {
  final _this = this as VirtGuest;
  return Object.hash(runtimeType,_this.id,_this.name,_this.kind,_this.state,_this.stateReason,_this.vmid,_this.node,_this.vcpu,_this.memBytes,_this.uptime,const DeepCollectionEquality().hash(_this.tags),_this.template,_this.autostart,const DeepCollectionEquality().hash(_this.actions));
}

@override
String toString() {
  final _this = this as VirtGuest;
  return 'VirtGuest(id: ${_this.id}, name: ${_this.name}, kind: ${_this.kind}, state: ${_this.state}, stateReason: ${_this.stateReason}, vmid: ${_this.vmid}, node: ${_this.node}, vcpu: ${_this.vcpu}, memBytes: ${_this.memBytes}, uptime: ${_this.uptime}, tags: ${_this.tags}, template: ${_this.template}, autostart: ${_this.autostart}, actions: ${_this.actions})';
}


}

/// @nodoc
abstract mixin class $VirtGuestCopyWith<$Res>  {
  factory $VirtGuestCopyWith(VirtGuest value, $Res Function(VirtGuest) _then) = _$VirtGuestCopyWithImpl;
@useResult
$Res call({
 String id, String name, VirtGuestKind kind, VirtGuestState state, String? stateReason, int? vmid, String? node, int? vcpu, int? memBytes, Duration? uptime, List<String> tags, bool template, bool? autostart, Set<VirtPowerAction> actions
});




}
/// @nodoc
class _$VirtGuestCopyWithImpl<$Res>
    implements $VirtGuestCopyWith<$Res> {
  _$VirtGuestCopyWithImpl(this._self, this._then);

  final VirtGuest _self;
  final $Res Function(VirtGuest) _then;

/// Create a copy of VirtGuest
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? kind = null,Object? state = null,Object? stateReason = freezed,Object? vmid = freezed,Object? node = freezed,Object? vcpu = freezed,Object? memBytes = freezed,Object? uptime = freezed,Object? tags = null,Object? template = null,Object? autostart = freezed,Object? actions = null,}) {
  return _then(VirtGuest(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as VirtGuestKind,state: null == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as VirtGuestState,stateReason: freezed == stateReason ? _self.stateReason : stateReason // ignore: cast_nullable_to_non_nullable
as String?,vmid: freezed == vmid ? _self.vmid : vmid // ignore: cast_nullable_to_non_nullable
as int?,node: freezed == node ? _self.node : node // ignore: cast_nullable_to_non_nullable
as String?,vcpu: freezed == vcpu ? _self.vcpu : vcpu // ignore: cast_nullable_to_non_nullable
as int?,memBytes: freezed == memBytes ? _self.memBytes : memBytes // ignore: cast_nullable_to_non_nullable
as int?,uptime: freezed == uptime ? _self.uptime : uptime // ignore: cast_nullable_to_non_nullable
as Duration?,tags: null == tags ? _self.tags : tags // ignore: cast_nullable_to_non_nullable
as List<String>,template: null == template ? _self.template : template // ignore: cast_nullable_to_non_nullable
as bool,autostart: freezed == autostart ? _self.autostart : autostart // ignore: cast_nullable_to_non_nullable
as bool?,actions: null == actions ? _self.actions : actions // ignore: cast_nullable_to_non_nullable
as Set<VirtPowerAction>,
  ));
}

}


/// Adds pattern-matching-related methods to [VirtGuest].
extension VirtGuestPatterns on VirtGuest {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _VirtGuest value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _VirtGuest() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _VirtGuest value)  $default,){
final _that = this;
switch (_that) {
case _VirtGuest():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _VirtGuest value)?  $default,){
final _that = this;
switch (_that) {
case _VirtGuest() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String name,  VirtGuestKind kind,  VirtGuestState state,  String? stateReason,  int? vmid,  String? node,  int? vcpu,  int? memBytes,  Duration? uptime,  List<String> tags,  bool template,  bool? autostart,  Set<VirtPowerAction> actions)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _VirtGuest() when $default != null:
return $default(_that.id,_that.name,_that.kind,_that.state,_that.stateReason,_that.vmid,_that.node,_that.vcpu,_that.memBytes,_that.uptime,_that.tags,_that.template,_that.autostart,_that.actions);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String name,  VirtGuestKind kind,  VirtGuestState state,  String? stateReason,  int? vmid,  String? node,  int? vcpu,  int? memBytes,  Duration? uptime,  List<String> tags,  bool template,  bool? autostart,  Set<VirtPowerAction> actions)  $default,) {final _that = this;
switch (_that) {
case _VirtGuest():
return $default(_that.id,_that.name,_that.kind,_that.state,_that.stateReason,_that.vmid,_that.node,_that.vcpu,_that.memBytes,_that.uptime,_that.tags,_that.template,_that.autostart,_that.actions);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String name,  VirtGuestKind kind,  VirtGuestState state,  String? stateReason,  int? vmid,  String? node,  int? vcpu,  int? memBytes,  Duration? uptime,  List<String> tags,  bool template,  bool? autostart,  Set<VirtPowerAction> actions)?  $default,) {final _that = this;
switch (_that) {
case _VirtGuest() when $default != null:
return $default(_that.id,_that.name,_that.kind,_that.state,_that.stateReason,_that.vmid,_that.node,_that.vcpu,_that.memBytes,_that.uptime,_that.tags,_that.template,_that.autostart,_that.actions);case _:
  return null;

}
}

}

/// @nodoc


class _VirtGuest extends VirtGuest {
  const _VirtGuest({required this.id, required this.name, required this.kind, required this.state, this.stateReason, this.vmid, this.node, this.vcpu, this.memBytes, this.uptime,  List<String> tags = const <String>[], this.template = false, this.autostart,  Set<VirtPowerAction> actions = const <VirtPowerAction>{}}): _tags = tags,_actions = actions,super._();
  

/// Stable within the host: PVE `qemu/100`, libvirt the domain's UUID.
@override final  String id;
@override final  String name;
@override final  VirtGuestKind kind;
@override final  VirtGuestState state;
/// The raw detail behind [state], for display and for decisions the
/// state alone cannot make: PVE's `lock` (`backup`, `snapshot`, ...) or
/// QEMU status (`prelaunch`, `io-error`), libvirt's reason (`crashed`,
/// `pmsuspended`, `user`, ...). Null when there is nothing to add.
@override final  String? stateReason;
/// PVE's numeric id.
@override final  int? vmid;
/// The PVE node the guest is on.
@override final  String? node;
@override final  int? vcpu;
/// Memory assigned to the guest, bytes.
@override final  int? memBytes;
@override final  Duration? uptime;
 final  List<String> _tags;
@override@JsonKey() List<String> get tags {
  if (_tags is EqualUnmodifiableListView) return _tags;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_tags);
}

/// A PVE template: not a guest that runs, and offers no actions.
@override@JsonKey() final  bool template;
/// Starts with the host (libvirt autostart, PVE `onboot` is not in the
/// resource list and is left null).
@override final  bool? autostart;
/// The power actions this guest offers now.
 final  Set<VirtPowerAction> _actions;
/// The power actions this guest offers now.
@override@JsonKey() Set<VirtPowerAction> get actions {
  if (_actions is EqualUnmodifiableSetView) return _actions;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableSetView(_actions);
}


/// Create a copy of VirtGuest
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$VirtGuestCopyWith<_VirtGuest> get copyWith => __$VirtGuestCopyWithImpl<_VirtGuest>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _VirtGuest&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.kind, kind) || other.kind == kind)&&(identical(other.state, state) || other.state == state)&&(identical(other.stateReason, stateReason) || other.stateReason == stateReason)&&(identical(other.vmid, vmid) || other.vmid == vmid)&&(identical(other.node, node) || other.node == node)&&(identical(other.vcpu, vcpu) || other.vcpu == vcpu)&&(identical(other.memBytes, memBytes) || other.memBytes == memBytes)&&(identical(other.uptime, uptime) || other.uptime == uptime)&&const DeepCollectionEquality().equals(other.tags, _tags)&&(identical(other.template, template) || other.template == template)&&(identical(other.autostart, autostart) || other.autostart == autostart)&&const DeepCollectionEquality().equals(other.actions, _actions));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,name,kind,state,stateReason,vmid,node,vcpu,memBytes,uptime,const DeepCollectionEquality().hash(_tags),template,autostart,const DeepCollectionEquality().hash(_actions));
}

@override
String toString() {
    return 'VirtGuest(id: $id, name: $name, kind: $kind, state: $state, stateReason: $stateReason, vmid: $vmid, node: $node, vcpu: $vcpu, memBytes: $memBytes, uptime: $uptime, tags: $tags, template: $template, autostart: $autostart, actions: $actions)';
}


}

/// @nodoc
abstract mixin class _$VirtGuestCopyWith<$Res> implements $VirtGuestCopyWith<$Res> {
  factory _$VirtGuestCopyWith(_VirtGuest value, $Res Function(_VirtGuest) _then) = __$VirtGuestCopyWithImpl;
@override @useResult
$Res call({
 String id, String name, VirtGuestKind kind, VirtGuestState state, String? stateReason, int? vmid, String? node, int? vcpu, int? memBytes, Duration? uptime, List<String> tags, bool template, bool? autostart, Set<VirtPowerAction> actions
});




}
/// @nodoc
class __$VirtGuestCopyWithImpl<$Res>
    implements _$VirtGuestCopyWith<$Res> {
  __$VirtGuestCopyWithImpl(this._self, this._then);

  final _VirtGuest _self;
  final $Res Function(_VirtGuest) _then;

/// Create a copy of VirtGuest
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? kind = null,Object? state = null,Object? stateReason = freezed,Object? vmid = freezed,Object? node = freezed,Object? vcpu = freezed,Object? memBytes = freezed,Object? uptime = freezed,Object? tags = null,Object? template = null,Object? autostart = freezed,Object? actions = null,}) {
  return _then(_VirtGuest(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as VirtGuestKind,state: null == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as VirtGuestState,stateReason: freezed == stateReason ? _self.stateReason : stateReason // ignore: cast_nullable_to_non_nullable
as String?,vmid: freezed == vmid ? _self.vmid : vmid // ignore: cast_nullable_to_non_nullable
as int?,node: freezed == node ? _self.node : node // ignore: cast_nullable_to_non_nullable
as String?,vcpu: freezed == vcpu ? _self.vcpu : vcpu // ignore: cast_nullable_to_non_nullable
as int?,memBytes: freezed == memBytes ? _self.memBytes : memBytes // ignore: cast_nullable_to_non_nullable
as int?,uptime: freezed == uptime ? _self.uptime : uptime // ignore: cast_nullable_to_non_nullable
as Duration?,tags: null == tags ? _self._tags : tags // ignore: cast_nullable_to_non_nullable
as List<String>,template: null == template ? _self.template : template // ignore: cast_nullable_to_non_nullable
as bool,autostart: freezed == autostart ? _self.autostart : autostart // ignore: cast_nullable_to_non_nullable
as bool?,actions: null == actions ? _self._actions : actions // ignore: cast_nullable_to_non_nullable
as Set<VirtPowerAction>,
  ));
}


}

/// @nodoc
mixin _$VirtSnapshot {

 VirtHost get host; List<VirtGuest> get guests;/// By [VirtGuest.id]. A guest missing here has nothing measured yet.
 Map<String, VirtStats> get stats; VirtCapabilities get capabilities;
/// Create a copy of VirtSnapshot
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$VirtSnapshotCopyWith<VirtSnapshot> get copyWith => _$VirtSnapshotCopyWithImpl<VirtSnapshot>(this as VirtSnapshot, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as VirtSnapshot;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is VirtSnapshot&&(identical(other.host, _this.host) || other.host == _this.host)&&const DeepCollectionEquality().equals(other.guests, _this.guests)&&const DeepCollectionEquality().equals(other.stats, _this.stats)&&(identical(other.capabilities, _this.capabilities) || other.capabilities == _this.capabilities));
}


@override
int get hashCode {
  final _this = this as VirtSnapshot;
  return Object.hash(runtimeType,_this.host,const DeepCollectionEquality().hash(_this.guests),const DeepCollectionEquality().hash(_this.stats),_this.capabilities);
}

@override
String toString() {
  final _this = this as VirtSnapshot;
  return 'VirtSnapshot(host: ${_this.host}, guests: ${_this.guests}, stats: ${_this.stats}, capabilities: ${_this.capabilities})';
}


}

/// @nodoc
abstract mixin class $VirtSnapshotCopyWith<$Res>  {
  factory $VirtSnapshotCopyWith(VirtSnapshot value, $Res Function(VirtSnapshot) _then) = _$VirtSnapshotCopyWithImpl;
@useResult
$Res call({
 VirtHost host, List<VirtGuest> guests, Map<String, VirtStats> stats, VirtCapabilities capabilities
});


$VirtHostCopyWith<$Res> get host;$CapabilitiesCopyWith<$Res> get capabilities;

}
/// @nodoc
class _$VirtSnapshotCopyWithImpl<$Res>
    implements $VirtSnapshotCopyWith<$Res> {
  _$VirtSnapshotCopyWithImpl(this._self, this._then);

  final VirtSnapshot _self;
  final $Res Function(VirtSnapshot) _then;

/// Create a copy of VirtSnapshot
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? host = null,Object? guests = null,Object? stats = null,Object? capabilities = null,}) {
  return _then(VirtSnapshot(
host: null == host ? _self.host : host // ignore: cast_nullable_to_non_nullable
as VirtHost,guests: null == guests ? _self.guests : guests // ignore: cast_nullable_to_non_nullable
as List<VirtGuest>,stats: null == stats ? _self.stats : stats // ignore: cast_nullable_to_non_nullable
as Map<String, VirtStats>,capabilities: null == capabilities ? _self.capabilities : capabilities // ignore: cast_nullable_to_non_nullable
as VirtCapabilities,
  ));
}
/// Create a copy of VirtSnapshot
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$VirtHostCopyWith<$Res> get host {
  
  return $VirtHostCopyWith<$Res>(_self.host, (value) {
    return _then(_self.copyWith(host: value));
  });
}/// Create a copy of VirtSnapshot
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$CapabilitiesCopyWith<$Res> get capabilities {
  
  return $CapabilitiesCopyWith<$Res>(_self.capabilities, (value) {
    return _then(_self.copyWith(capabilities: value));
  });
}
}


/// Adds pattern-matching-related methods to [VirtSnapshot].
extension VirtSnapshotPatterns on VirtSnapshot {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _VirtSnapshot value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _VirtSnapshot() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _VirtSnapshot value)  $default,){
final _that = this;
switch (_that) {
case _VirtSnapshot():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _VirtSnapshot value)?  $default,){
final _that = this;
switch (_that) {
case _VirtSnapshot() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( VirtHost host,  List<VirtGuest> guests,  Map<String, VirtStats> stats,  VirtCapabilities capabilities)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _VirtSnapshot() when $default != null:
return $default(_that.host,_that.guests,_that.stats,_that.capabilities);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( VirtHost host,  List<VirtGuest> guests,  Map<String, VirtStats> stats,  VirtCapabilities capabilities)  $default,) {final _that = this;
switch (_that) {
case _VirtSnapshot():
return $default(_that.host,_that.guests,_that.stats,_that.capabilities);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( VirtHost host,  List<VirtGuest> guests,  Map<String, VirtStats> stats,  VirtCapabilities capabilities)?  $default,) {final _that = this;
switch (_that) {
case _VirtSnapshot() when $default != null:
return $default(_that.host,_that.guests,_that.stats,_that.capabilities);case _:
  return null;

}
}

}

/// @nodoc


class _VirtSnapshot implements VirtSnapshot {
  const _VirtSnapshot({required this.host, required  List<VirtGuest> guests,  Map<String, VirtStats> stats = const <String, VirtStats>{}, required this.capabilities}): _guests = guests,_stats = stats;
  

@override final  VirtHost host;
 final  List<VirtGuest> _guests;
@override List<VirtGuest> get guests {
  if (_guests is EqualUnmodifiableListView) return _guests;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_guests);
}

/// By [VirtGuest.id]. A guest missing here has nothing measured yet.
 final  Map<String, VirtStats> _stats;
/// By [VirtGuest.id]. A guest missing here has nothing measured yet.
@override@JsonKey() Map<String, VirtStats> get stats {
  if (_stats is EqualUnmodifiableMapView) return _stats;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_stats);
}

@override final  VirtCapabilities capabilities;

/// Create a copy of VirtSnapshot
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$VirtSnapshotCopyWith<_VirtSnapshot> get copyWith => __$VirtSnapshotCopyWithImpl<_VirtSnapshot>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _VirtSnapshot&&(identical(other.host, host) || other.host == host)&&const DeepCollectionEquality().equals(other.guests, _guests)&&const DeepCollectionEquality().equals(other.stats, _stats)&&(identical(other.capabilities, capabilities) || other.capabilities == capabilities));
}


@override
int get hashCode {
    return Object.hash(runtimeType,host,const DeepCollectionEquality().hash(_guests),const DeepCollectionEquality().hash(_stats),capabilities);
}

@override
String toString() {
    return 'VirtSnapshot(host: $host, guests: $guests, stats: $stats, capabilities: $capabilities)';
}


}

/// @nodoc
abstract mixin class _$VirtSnapshotCopyWith<$Res> implements $VirtSnapshotCopyWith<$Res> {
  factory _$VirtSnapshotCopyWith(_VirtSnapshot value, $Res Function(_VirtSnapshot) _then) = __$VirtSnapshotCopyWithImpl;
@override @useResult
$Res call({
 VirtHost host, List<VirtGuest> guests, Map<String, VirtStats> stats, VirtCapabilities capabilities
});


@override $VirtHostCopyWith<$Res> get host;@override $CapabilitiesCopyWith<$Res> get capabilities;

}
/// @nodoc
class __$VirtSnapshotCopyWithImpl<$Res>
    implements _$VirtSnapshotCopyWith<$Res> {
  __$VirtSnapshotCopyWithImpl(this._self, this._then);

  final _VirtSnapshot _self;
  final $Res Function(_VirtSnapshot) _then;

/// Create a copy of VirtSnapshot
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? host = null,Object? guests = null,Object? stats = null,Object? capabilities = null,}) {
  return _then(_VirtSnapshot(
host: null == host ? _self.host : host // ignore: cast_nullable_to_non_nullable
as VirtHost,guests: null == guests ? _self._guests : guests // ignore: cast_nullable_to_non_nullable
as List<VirtGuest>,stats: null == stats ? _self._stats : stats // ignore: cast_nullable_to_non_nullable
as Map<String, VirtStats>,capabilities: null == capabilities ? _self.capabilities : capabilities // ignore: cast_nullable_to_non_nullable
as VirtCapabilities,
  ));
}

/// Create a copy of VirtSnapshot
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$VirtHostCopyWith<$Res> get host {
  
  return $VirtHostCopyWith<$Res>(_self.host, (value) {
    return _then(_self.copyWith(host: value));
  });
}/// Create a copy of VirtSnapshot
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$CapabilitiesCopyWith<$Res> get capabilities {
  
  return $CapabilitiesCopyWith<$Res>(_self.capabilities, (value) {
    return _then(_self.copyWith(capabilities: value));
  });
}
}

// dart format on
