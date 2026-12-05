// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'virt_view.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$Capabilities {

 bool get lxc; bool get pause; bool get snapshots; bool get snapshotMemoryRequired; bool get snapshotExternal; bool get snapshotSupported; bool get storage; bool get network; bool get backup; bool get clone; bool get linkedClone; bool get template; bool get cloneTarget; bool get backupJobs; bool get cluster; bool get serialConsole; bool get vncConsole; bool get termConsole; bool get storedHistory; bool get create; bool get deleteKeepsDisks; bool get hardware; bool get hardwareRevert; bool get hardwareRevertPending; bool get storageEdit; List<String> get poolTypes; bool get poolAutostart; bool get poolDeleteStorage; bool get volumeResize; bool get volumeClone; bool get upload; bool get networkEdit; List<String> get networkModes; bool get networkStart; bool get networkApply; bool get networkEditExisting; bool get networkRestart;
/// Create a copy of Capabilities
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CapabilitiesCopyWith<Capabilities> get copyWith => _$CapabilitiesCopyWithImpl<Capabilities>(this as Capabilities, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as Capabilities;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Capabilities&&(identical(other.lxc, _this.lxc) || other.lxc == _this.lxc)&&(identical(other.pause, _this.pause) || other.pause == _this.pause)&&(identical(other.snapshots, _this.snapshots) || other.snapshots == _this.snapshots)&&(identical(other.snapshotMemoryRequired, _this.snapshotMemoryRequired) || other.snapshotMemoryRequired == _this.snapshotMemoryRequired)&&(identical(other.snapshotExternal, _this.snapshotExternal) || other.snapshotExternal == _this.snapshotExternal)&&(identical(other.snapshotSupported, _this.snapshotSupported) || other.snapshotSupported == _this.snapshotSupported)&&(identical(other.storage, _this.storage) || other.storage == _this.storage)&&(identical(other.network, _this.network) || other.network == _this.network)&&(identical(other.backup, _this.backup) || other.backup == _this.backup)&&(identical(other.clone, _this.clone) || other.clone == _this.clone)&&(identical(other.linkedClone, _this.linkedClone) || other.linkedClone == _this.linkedClone)&&(identical(other.template, _this.template) || other.template == _this.template)&&(identical(other.cloneTarget, _this.cloneTarget) || other.cloneTarget == _this.cloneTarget)&&(identical(other.backupJobs, _this.backupJobs) || other.backupJobs == _this.backupJobs)&&(identical(other.cluster, _this.cluster) || other.cluster == _this.cluster)&&(identical(other.serialConsole, _this.serialConsole) || other.serialConsole == _this.serialConsole)&&(identical(other.vncConsole, _this.vncConsole) || other.vncConsole == _this.vncConsole)&&(identical(other.termConsole, _this.termConsole) || other.termConsole == _this.termConsole)&&(identical(other.storedHistory, _this.storedHistory) || other.storedHistory == _this.storedHistory)&&(identical(other.create, _this.create) || other.create == _this.create)&&(identical(other.deleteKeepsDisks, _this.deleteKeepsDisks) || other.deleteKeepsDisks == _this.deleteKeepsDisks)&&(identical(other.hardware, _this.hardware) || other.hardware == _this.hardware)&&(identical(other.hardwareRevert, _this.hardwareRevert) || other.hardwareRevert == _this.hardwareRevert)&&(identical(other.hardwareRevertPending, _this.hardwareRevertPending) || other.hardwareRevertPending == _this.hardwareRevertPending)&&(identical(other.storageEdit, _this.storageEdit) || other.storageEdit == _this.storageEdit)&&const DeepCollectionEquality().equals(other.poolTypes, _this.poolTypes)&&(identical(other.poolAutostart, _this.poolAutostart) || other.poolAutostart == _this.poolAutostart)&&(identical(other.poolDeleteStorage, _this.poolDeleteStorage) || other.poolDeleteStorage == _this.poolDeleteStorage)&&(identical(other.volumeResize, _this.volumeResize) || other.volumeResize == _this.volumeResize)&&(identical(other.volumeClone, _this.volumeClone) || other.volumeClone == _this.volumeClone)&&(identical(other.upload, _this.upload) || other.upload == _this.upload)&&(identical(other.networkEdit, _this.networkEdit) || other.networkEdit == _this.networkEdit)&&const DeepCollectionEquality().equals(other.networkModes, _this.networkModes)&&(identical(other.networkStart, _this.networkStart) || other.networkStart == _this.networkStart)&&(identical(other.networkApply, _this.networkApply) || other.networkApply == _this.networkApply)&&(identical(other.networkEditExisting, _this.networkEditExisting) || other.networkEditExisting == _this.networkEditExisting)&&(identical(other.networkRestart, _this.networkRestart) || other.networkRestart == _this.networkRestart));
}


@override
int get hashCode {
  final _this = this as Capabilities;
  return Object.hashAll([runtimeType,_this.lxc,_this.pause,_this.snapshots,_this.snapshotMemoryRequired,_this.snapshotExternal,_this.snapshotSupported,_this.storage,_this.network,_this.backup,_this.clone,_this.linkedClone,_this.template,_this.cloneTarget,_this.backupJobs,_this.cluster,_this.serialConsole,_this.vncConsole,_this.termConsole,_this.storedHistory,_this.create,_this.deleteKeepsDisks,_this.hardware,_this.hardwareRevert,_this.hardwareRevertPending,_this.storageEdit,const DeepCollectionEquality().hash(_this.poolTypes),_this.poolAutostart,_this.poolDeleteStorage,_this.volumeResize,_this.volumeClone,_this.upload,_this.networkEdit,const DeepCollectionEquality().hash(_this.networkModes),_this.networkStart,_this.networkApply,_this.networkEditExisting,_this.networkRestart]);
}

@override
String toString() {
  final _this = this as Capabilities;
  return 'Capabilities(lxc: ${_this.lxc}, pause: ${_this.pause}, snapshots: ${_this.snapshots}, snapshotMemoryRequired: ${_this.snapshotMemoryRequired}, snapshotExternal: ${_this.snapshotExternal}, snapshotSupported: ${_this.snapshotSupported}, storage: ${_this.storage}, network: ${_this.network}, backup: ${_this.backup}, clone: ${_this.clone}, linkedClone: ${_this.linkedClone}, template: ${_this.template}, cloneTarget: ${_this.cloneTarget}, backupJobs: ${_this.backupJobs}, cluster: ${_this.cluster}, serialConsole: ${_this.serialConsole}, vncConsole: ${_this.vncConsole}, termConsole: ${_this.termConsole}, storedHistory: ${_this.storedHistory}, create: ${_this.create}, deleteKeepsDisks: ${_this.deleteKeepsDisks}, hardware: ${_this.hardware}, hardwareRevert: ${_this.hardwareRevert}, hardwareRevertPending: ${_this.hardwareRevertPending}, storageEdit: ${_this.storageEdit}, poolTypes: ${_this.poolTypes}, poolAutostart: ${_this.poolAutostart}, poolDeleteStorage: ${_this.poolDeleteStorage}, volumeResize: ${_this.volumeResize}, volumeClone: ${_this.volumeClone}, upload: ${_this.upload}, networkEdit: ${_this.networkEdit}, networkModes: ${_this.networkModes}, networkStart: ${_this.networkStart}, networkApply: ${_this.networkApply}, networkEditExisting: ${_this.networkEditExisting}, networkRestart: ${_this.networkRestart})';
}


}

/// @nodoc
abstract mixin class $CapabilitiesCopyWith<$Res>  {
  factory $CapabilitiesCopyWith(Capabilities value, $Res Function(Capabilities) _then) = _$CapabilitiesCopyWithImpl;
@useResult
$Res call({
 bool lxc, bool pause, bool snapshots, bool snapshotMemoryRequired, bool snapshotExternal, bool snapshotSupported, bool storage, bool network, bool backup, bool clone, bool linkedClone, bool template, bool cloneTarget, bool backupJobs, bool cluster, bool serialConsole, bool vncConsole, bool termConsole, bool storedHistory, bool create, bool deleteKeepsDisks, bool hardware, bool hardwareRevert, bool hardwareRevertPending, bool storageEdit, List<String> poolTypes, bool poolAutostart, bool poolDeleteStorage, bool volumeResize, bool volumeClone, bool upload, bool networkEdit, List<String> networkModes, bool networkStart, bool networkApply, bool networkEditExisting, bool networkRestart
});




}
/// @nodoc
class _$CapabilitiesCopyWithImpl<$Res>
    implements $CapabilitiesCopyWith<$Res> {
  _$CapabilitiesCopyWithImpl(this._self, this._then);

  final Capabilities _self;
  final $Res Function(Capabilities) _then;

/// Create a copy of Capabilities
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? lxc = null,Object? pause = null,Object? snapshots = null,Object? snapshotMemoryRequired = null,Object? snapshotExternal = null,Object? snapshotSupported = null,Object? storage = null,Object? network = null,Object? backup = null,Object? clone = null,Object? linkedClone = null,Object? template = null,Object? cloneTarget = null,Object? backupJobs = null,Object? cluster = null,Object? serialConsole = null,Object? vncConsole = null,Object? termConsole = null,Object? storedHistory = null,Object? create = null,Object? deleteKeepsDisks = null,Object? hardware = null,Object? hardwareRevert = null,Object? hardwareRevertPending = null,Object? storageEdit = null,Object? poolTypes = null,Object? poolAutostart = null,Object? poolDeleteStorage = null,Object? volumeResize = null,Object? volumeClone = null,Object? upload = null,Object? networkEdit = null,Object? networkModes = null,Object? networkStart = null,Object? networkApply = null,Object? networkEditExisting = null,Object? networkRestart = null,}) {
  return _then(Capabilities(
lxc: null == lxc ? _self.lxc : lxc // ignore: cast_nullable_to_non_nullable
as bool,pause: null == pause ? _self.pause : pause // ignore: cast_nullable_to_non_nullable
as bool,snapshots: null == snapshots ? _self.snapshots : snapshots // ignore: cast_nullable_to_non_nullable
as bool,snapshotMemoryRequired: null == snapshotMemoryRequired ? _self.snapshotMemoryRequired : snapshotMemoryRequired // ignore: cast_nullable_to_non_nullable
as bool,snapshotExternal: null == snapshotExternal ? _self.snapshotExternal : snapshotExternal // ignore: cast_nullable_to_non_nullable
as bool,snapshotSupported: null == snapshotSupported ? _self.snapshotSupported : snapshotSupported // ignore: cast_nullable_to_non_nullable
as bool,storage: null == storage ? _self.storage : storage // ignore: cast_nullable_to_non_nullable
as bool,network: null == network ? _self.network : network // ignore: cast_nullable_to_non_nullable
as bool,backup: null == backup ? _self.backup : backup // ignore: cast_nullable_to_non_nullable
as bool,clone: null == clone ? _self.clone : clone // ignore: cast_nullable_to_non_nullable
as bool,linkedClone: null == linkedClone ? _self.linkedClone : linkedClone // ignore: cast_nullable_to_non_nullable
as bool,template: null == template ? _self.template : template // ignore: cast_nullable_to_non_nullable
as bool,cloneTarget: null == cloneTarget ? _self.cloneTarget : cloneTarget // ignore: cast_nullable_to_non_nullable
as bool,backupJobs: null == backupJobs ? _self.backupJobs : backupJobs // ignore: cast_nullable_to_non_nullable
as bool,cluster: null == cluster ? _self.cluster : cluster // ignore: cast_nullable_to_non_nullable
as bool,serialConsole: null == serialConsole ? _self.serialConsole : serialConsole // ignore: cast_nullable_to_non_nullable
as bool,vncConsole: null == vncConsole ? _self.vncConsole : vncConsole // ignore: cast_nullable_to_non_nullable
as bool,termConsole: null == termConsole ? _self.termConsole : termConsole // ignore: cast_nullable_to_non_nullable
as bool,storedHistory: null == storedHistory ? _self.storedHistory : storedHistory // ignore: cast_nullable_to_non_nullable
as bool,create: null == create ? _self.create : create // ignore: cast_nullable_to_non_nullable
as bool,deleteKeepsDisks: null == deleteKeepsDisks ? _self.deleteKeepsDisks : deleteKeepsDisks // ignore: cast_nullable_to_non_nullable
as bool,hardware: null == hardware ? _self.hardware : hardware // ignore: cast_nullable_to_non_nullable
as bool,hardwareRevert: null == hardwareRevert ? _self.hardwareRevert : hardwareRevert // ignore: cast_nullable_to_non_nullable
as bool,hardwareRevertPending: null == hardwareRevertPending ? _self.hardwareRevertPending : hardwareRevertPending // ignore: cast_nullable_to_non_nullable
as bool,storageEdit: null == storageEdit ? _self.storageEdit : storageEdit // ignore: cast_nullable_to_non_nullable
as bool,poolTypes: null == poolTypes ? _self.poolTypes : poolTypes // ignore: cast_nullable_to_non_nullable
as List<String>,poolAutostart: null == poolAutostart ? _self.poolAutostart : poolAutostart // ignore: cast_nullable_to_non_nullable
as bool,poolDeleteStorage: null == poolDeleteStorage ? _self.poolDeleteStorage : poolDeleteStorage // ignore: cast_nullable_to_non_nullable
as bool,volumeResize: null == volumeResize ? _self.volumeResize : volumeResize // ignore: cast_nullable_to_non_nullable
as bool,volumeClone: null == volumeClone ? _self.volumeClone : volumeClone // ignore: cast_nullable_to_non_nullable
as bool,upload: null == upload ? _self.upload : upload // ignore: cast_nullable_to_non_nullable
as bool,networkEdit: null == networkEdit ? _self.networkEdit : networkEdit // ignore: cast_nullable_to_non_nullable
as bool,networkModes: null == networkModes ? _self.networkModes : networkModes // ignore: cast_nullable_to_non_nullable
as List<String>,networkStart: null == networkStart ? _self.networkStart : networkStart // ignore: cast_nullable_to_non_nullable
as bool,networkApply: null == networkApply ? _self.networkApply : networkApply // ignore: cast_nullable_to_non_nullable
as bool,networkEditExisting: null == networkEditExisting ? _self.networkEditExisting : networkEditExisting // ignore: cast_nullable_to_non_nullable
as bool,networkRestart: null == networkRestart ? _self.networkRestart : networkRestart // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [Capabilities].
extension CapabilitiesPatterns on Capabilities {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Capabilities value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Capabilities() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Capabilities value)  $default,){
final _that = this;
switch (_that) {
case _Capabilities():
return $default(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Capabilities value)?  $default,){
final _that = this;
switch (_that) {
case _Capabilities() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( bool lxc,  bool pause,  bool snapshots,  bool snapshotMemoryRequired,  bool snapshotExternal,  bool snapshotSupported,  bool storage,  bool network,  bool backup,  bool clone,  bool linkedClone,  bool template,  bool cloneTarget,  bool backupJobs,  bool cluster,  bool serialConsole,  bool vncConsole,  bool termConsole,  bool storedHistory,  bool create,  bool deleteKeepsDisks,  bool hardware,  bool hardwareRevert,  bool hardwareRevertPending,  bool storageEdit,  List<String> poolTypes,  bool poolAutostart,  bool poolDeleteStorage,  bool volumeResize,  bool volumeClone,  bool upload,  bool networkEdit,  List<String> networkModes,  bool networkStart,  bool networkApply,  bool networkEditExisting,  bool networkRestart)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Capabilities() when $default != null:
return $default(_that.lxc,_that.pause,_that.snapshots,_that.snapshotMemoryRequired,_that.snapshotExternal,_that.snapshotSupported,_that.storage,_that.network,_that.backup,_that.clone,_that.linkedClone,_that.template,_that.cloneTarget,_that.backupJobs,_that.cluster,_that.serialConsole,_that.vncConsole,_that.termConsole,_that.storedHistory,_that.create,_that.deleteKeepsDisks,_that.hardware,_that.hardwareRevert,_that.hardwareRevertPending,_that.storageEdit,_that.poolTypes,_that.poolAutostart,_that.poolDeleteStorage,_that.volumeResize,_that.volumeClone,_that.upload,_that.networkEdit,_that.networkModes,_that.networkStart,_that.networkApply,_that.networkEditExisting,_that.networkRestart);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( bool lxc,  bool pause,  bool snapshots,  bool snapshotMemoryRequired,  bool snapshotExternal,  bool snapshotSupported,  bool storage,  bool network,  bool backup,  bool clone,  bool linkedClone,  bool template,  bool cloneTarget,  bool backupJobs,  bool cluster,  bool serialConsole,  bool vncConsole,  bool termConsole,  bool storedHistory,  bool create,  bool deleteKeepsDisks,  bool hardware,  bool hardwareRevert,  bool hardwareRevertPending,  bool storageEdit,  List<String> poolTypes,  bool poolAutostart,  bool poolDeleteStorage,  bool volumeResize,  bool volumeClone,  bool upload,  bool networkEdit,  List<String> networkModes,  bool networkStart,  bool networkApply,  bool networkEditExisting,  bool networkRestart)  $default,) {final _that = this;
switch (_that) {
case _Capabilities():
return $default(_that.lxc,_that.pause,_that.snapshots,_that.snapshotMemoryRequired,_that.snapshotExternal,_that.snapshotSupported,_that.storage,_that.network,_that.backup,_that.clone,_that.linkedClone,_that.template,_that.cloneTarget,_that.backupJobs,_that.cluster,_that.serialConsole,_that.vncConsole,_that.termConsole,_that.storedHistory,_that.create,_that.deleteKeepsDisks,_that.hardware,_that.hardwareRevert,_that.hardwareRevertPending,_that.storageEdit,_that.poolTypes,_that.poolAutostart,_that.poolDeleteStorage,_that.volumeResize,_that.volumeClone,_that.upload,_that.networkEdit,_that.networkModes,_that.networkStart,_that.networkApply,_that.networkEditExisting,_that.networkRestart);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( bool lxc,  bool pause,  bool snapshots,  bool snapshotMemoryRequired,  bool snapshotExternal,  bool snapshotSupported,  bool storage,  bool network,  bool backup,  bool clone,  bool linkedClone,  bool template,  bool cloneTarget,  bool backupJobs,  bool cluster,  bool serialConsole,  bool vncConsole,  bool termConsole,  bool storedHistory,  bool create,  bool deleteKeepsDisks,  bool hardware,  bool hardwareRevert,  bool hardwareRevertPending,  bool storageEdit,  List<String> poolTypes,  bool poolAutostart,  bool poolDeleteStorage,  bool volumeResize,  bool volumeClone,  bool upload,  bool networkEdit,  List<String> networkModes,  bool networkStart,  bool networkApply,  bool networkEditExisting,  bool networkRestart)?  $default,) {final _that = this;
switch (_that) {
case _Capabilities() when $default != null:
return $default(_that.lxc,_that.pause,_that.snapshots,_that.snapshotMemoryRequired,_that.snapshotExternal,_that.snapshotSupported,_that.storage,_that.network,_that.backup,_that.clone,_that.linkedClone,_that.template,_that.cloneTarget,_that.backupJobs,_that.cluster,_that.serialConsole,_that.vncConsole,_that.termConsole,_that.storedHistory,_that.create,_that.deleteKeepsDisks,_that.hardware,_that.hardwareRevert,_that.hardwareRevertPending,_that.storageEdit,_that.poolTypes,_that.poolAutostart,_that.poolDeleteStorage,_that.volumeResize,_that.volumeClone,_that.upload,_that.networkEdit,_that.networkModes,_that.networkStart,_that.networkApply,_that.networkEditExisting,_that.networkRestart);case _:
  return null;

}
}

}

/// @nodoc


class _Capabilities implements Capabilities {
  const _Capabilities({this.lxc = false, this.pause = false, this.snapshots = false, this.snapshotMemoryRequired = false, this.snapshotExternal = false, this.snapshotSupported = false, this.storage = false, this.network = false, this.backup = false, this.clone = false, this.linkedClone = false, this.template = false, this.cloneTarget = false, this.backupJobs = false, this.cluster = false, this.serialConsole = false, this.vncConsole = false, this.termConsole = false, this.storedHistory = false, this.create = false, this.deleteKeepsDisks = false, this.hardware = false, this.hardwareRevert = false, this.hardwareRevertPending = false, this.storageEdit = false,  List<String> poolTypes = const <String>[], this.poolAutostart = false, this.poolDeleteStorage = false, this.volumeResize = false, this.volumeClone = false, this.upload = false, this.networkEdit = false,  List<String> networkModes = const <String>[], this.networkStart = false, this.networkApply = false, this.networkEditExisting = false, this.networkRestart = false}): _poolTypes = poolTypes,_networkModes = networkModes;
  

@override@JsonKey() final  bool lxc;
@override@JsonKey() final  bool pause;
@override@JsonKey() final  bool snapshots;
@override@JsonKey() final  bool snapshotMemoryRequired;
@override@JsonKey() final  bool snapshotExternal;
@override@JsonKey() final  bool snapshotSupported;
@override@JsonKey() final  bool storage;
@override@JsonKey() final  bool network;
@override@JsonKey() final  bool backup;
@override@JsonKey() final  bool clone;
@override@JsonKey() final  bool linkedClone;
@override@JsonKey() final  bool template;
@override@JsonKey() final  bool cloneTarget;
@override@JsonKey() final  bool backupJobs;
@override@JsonKey() final  bool cluster;
@override@JsonKey() final  bool serialConsole;
@override@JsonKey() final  bool vncConsole;
@override@JsonKey() final  bool termConsole;
@override@JsonKey() final  bool storedHistory;
@override@JsonKey() final  bool create;
@override@JsonKey() final  bool deleteKeepsDisks;
@override@JsonKey() final  bool hardware;
@override@JsonKey() final  bool hardwareRevert;
@override@JsonKey() final  bool hardwareRevertPending;
@override@JsonKey() final  bool storageEdit;
 final  List<String> _poolTypes;
@override@JsonKey() List<String> get poolTypes {
  if (_poolTypes is EqualUnmodifiableListView) return _poolTypes;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_poolTypes);
}

@override@JsonKey() final  bool poolAutostart;
@override@JsonKey() final  bool poolDeleteStorage;
@override@JsonKey() final  bool volumeResize;
@override@JsonKey() final  bool volumeClone;
@override@JsonKey() final  bool upload;
@override@JsonKey() final  bool networkEdit;
 final  List<String> _networkModes;
@override@JsonKey() List<String> get networkModes {
  if (_networkModes is EqualUnmodifiableListView) return _networkModes;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_networkModes);
}

@override@JsonKey() final  bool networkStart;
@override@JsonKey() final  bool networkApply;
@override@JsonKey() final  bool networkEditExisting;
@override@JsonKey() final  bool networkRestart;

/// Create a copy of Capabilities
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CapabilitiesCopyWith<_Capabilities> get copyWith => __$CapabilitiesCopyWithImpl<_Capabilities>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Capabilities&&(identical(other.lxc, lxc) || other.lxc == lxc)&&(identical(other.pause, pause) || other.pause == pause)&&(identical(other.snapshots, snapshots) || other.snapshots == snapshots)&&(identical(other.snapshotMemoryRequired, snapshotMemoryRequired) || other.snapshotMemoryRequired == snapshotMemoryRequired)&&(identical(other.snapshotExternal, snapshotExternal) || other.snapshotExternal == snapshotExternal)&&(identical(other.snapshotSupported, snapshotSupported) || other.snapshotSupported == snapshotSupported)&&(identical(other.storage, storage) || other.storage == storage)&&(identical(other.network, network) || other.network == network)&&(identical(other.backup, backup) || other.backup == backup)&&(identical(other.clone, clone) || other.clone == clone)&&(identical(other.linkedClone, linkedClone) || other.linkedClone == linkedClone)&&(identical(other.template, template) || other.template == template)&&(identical(other.cloneTarget, cloneTarget) || other.cloneTarget == cloneTarget)&&(identical(other.backupJobs, backupJobs) || other.backupJobs == backupJobs)&&(identical(other.cluster, cluster) || other.cluster == cluster)&&(identical(other.serialConsole, serialConsole) || other.serialConsole == serialConsole)&&(identical(other.vncConsole, vncConsole) || other.vncConsole == vncConsole)&&(identical(other.termConsole, termConsole) || other.termConsole == termConsole)&&(identical(other.storedHistory, storedHistory) || other.storedHistory == storedHistory)&&(identical(other.create, create) || other.create == create)&&(identical(other.deleteKeepsDisks, deleteKeepsDisks) || other.deleteKeepsDisks == deleteKeepsDisks)&&(identical(other.hardware, hardware) || other.hardware == hardware)&&(identical(other.hardwareRevert, hardwareRevert) || other.hardwareRevert == hardwareRevert)&&(identical(other.hardwareRevertPending, hardwareRevertPending) || other.hardwareRevertPending == hardwareRevertPending)&&(identical(other.storageEdit, storageEdit) || other.storageEdit == storageEdit)&&const DeepCollectionEquality().equals(other.poolTypes, _poolTypes)&&(identical(other.poolAutostart, poolAutostart) || other.poolAutostart == poolAutostart)&&(identical(other.poolDeleteStorage, poolDeleteStorage) || other.poolDeleteStorage == poolDeleteStorage)&&(identical(other.volumeResize, volumeResize) || other.volumeResize == volumeResize)&&(identical(other.volumeClone, volumeClone) || other.volumeClone == volumeClone)&&(identical(other.upload, upload) || other.upload == upload)&&(identical(other.networkEdit, networkEdit) || other.networkEdit == networkEdit)&&const DeepCollectionEquality().equals(other.networkModes, _networkModes)&&(identical(other.networkStart, networkStart) || other.networkStart == networkStart)&&(identical(other.networkApply, networkApply) || other.networkApply == networkApply)&&(identical(other.networkEditExisting, networkEditExisting) || other.networkEditExisting == networkEditExisting)&&(identical(other.networkRestart, networkRestart) || other.networkRestart == networkRestart));
}


@override
int get hashCode {
    return Object.hashAll([runtimeType,lxc,pause,snapshots,snapshotMemoryRequired,snapshotExternal,snapshotSupported,storage,network,backup,clone,linkedClone,template,cloneTarget,backupJobs,cluster,serialConsole,vncConsole,termConsole,storedHistory,create,deleteKeepsDisks,hardware,hardwareRevert,hardwareRevertPending,storageEdit,const DeepCollectionEquality().hash(_poolTypes),poolAutostart,poolDeleteStorage,volumeResize,volumeClone,upload,networkEdit,const DeepCollectionEquality().hash(_networkModes),networkStart,networkApply,networkEditExisting,networkRestart]);
}

@override
String toString() {
    return 'Capabilities(lxc: $lxc, pause: $pause, snapshots: $snapshots, snapshotMemoryRequired: $snapshotMemoryRequired, snapshotExternal: $snapshotExternal, snapshotSupported: $snapshotSupported, storage: $storage, network: $network, backup: $backup, clone: $clone, linkedClone: $linkedClone, template: $template, cloneTarget: $cloneTarget, backupJobs: $backupJobs, cluster: $cluster, serialConsole: $serialConsole, vncConsole: $vncConsole, termConsole: $termConsole, storedHistory: $storedHistory, create: $create, deleteKeepsDisks: $deleteKeepsDisks, hardware: $hardware, hardwareRevert: $hardwareRevert, hardwareRevertPending: $hardwareRevertPending, storageEdit: $storageEdit, poolTypes: $poolTypes, poolAutostart: $poolAutostart, poolDeleteStorage: $poolDeleteStorage, volumeResize: $volumeResize, volumeClone: $volumeClone, upload: $upload, networkEdit: $networkEdit, networkModes: $networkModes, networkStart: $networkStart, networkApply: $networkApply, networkEditExisting: $networkEditExisting, networkRestart: $networkRestart)';
}


}

/// @nodoc
abstract mixin class _$CapabilitiesCopyWith<$Res> implements $CapabilitiesCopyWith<$Res> {
  factory _$CapabilitiesCopyWith(_Capabilities value, $Res Function(_Capabilities) _then) = __$CapabilitiesCopyWithImpl;
@override @useResult
$Res call({
 bool lxc, bool pause, bool snapshots, bool snapshotMemoryRequired, bool snapshotExternal, bool snapshotSupported, bool storage, bool network, bool backup, bool clone, bool linkedClone, bool template, bool cloneTarget, bool backupJobs, bool cluster, bool serialConsole, bool vncConsole, bool termConsole, bool storedHistory, bool create, bool deleteKeepsDisks, bool hardware, bool hardwareRevert, bool hardwareRevertPending, bool storageEdit, List<String> poolTypes, bool poolAutostart, bool poolDeleteStorage, bool volumeResize, bool volumeClone, bool upload, bool networkEdit, List<String> networkModes, bool networkStart, bool networkApply, bool networkEditExisting, bool networkRestart
});




}
/// @nodoc
class __$CapabilitiesCopyWithImpl<$Res>
    implements _$CapabilitiesCopyWith<$Res> {
  __$CapabilitiesCopyWithImpl(this._self, this._then);

  final _Capabilities _self;
  final $Res Function(_Capabilities) _then;

/// Create a copy of Capabilities
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? lxc = null,Object? pause = null,Object? snapshots = null,Object? snapshotMemoryRequired = null,Object? snapshotExternal = null,Object? snapshotSupported = null,Object? storage = null,Object? network = null,Object? backup = null,Object? clone = null,Object? linkedClone = null,Object? template = null,Object? cloneTarget = null,Object? backupJobs = null,Object? cluster = null,Object? serialConsole = null,Object? vncConsole = null,Object? termConsole = null,Object? storedHistory = null,Object? create = null,Object? deleteKeepsDisks = null,Object? hardware = null,Object? hardwareRevert = null,Object? hardwareRevertPending = null,Object? storageEdit = null,Object? poolTypes = null,Object? poolAutostart = null,Object? poolDeleteStorage = null,Object? volumeResize = null,Object? volumeClone = null,Object? upload = null,Object? networkEdit = null,Object? networkModes = null,Object? networkStart = null,Object? networkApply = null,Object? networkEditExisting = null,Object? networkRestart = null,}) {
  return _then(_Capabilities(
lxc: null == lxc ? _self.lxc : lxc // ignore: cast_nullable_to_non_nullable
as bool,pause: null == pause ? _self.pause : pause // ignore: cast_nullable_to_non_nullable
as bool,snapshots: null == snapshots ? _self.snapshots : snapshots // ignore: cast_nullable_to_non_nullable
as bool,snapshotMemoryRequired: null == snapshotMemoryRequired ? _self.snapshotMemoryRequired : snapshotMemoryRequired // ignore: cast_nullable_to_non_nullable
as bool,snapshotExternal: null == snapshotExternal ? _self.snapshotExternal : snapshotExternal // ignore: cast_nullable_to_non_nullable
as bool,snapshotSupported: null == snapshotSupported ? _self.snapshotSupported : snapshotSupported // ignore: cast_nullable_to_non_nullable
as bool,storage: null == storage ? _self.storage : storage // ignore: cast_nullable_to_non_nullable
as bool,network: null == network ? _self.network : network // ignore: cast_nullable_to_non_nullable
as bool,backup: null == backup ? _self.backup : backup // ignore: cast_nullable_to_non_nullable
as bool,clone: null == clone ? _self.clone : clone // ignore: cast_nullable_to_non_nullable
as bool,linkedClone: null == linkedClone ? _self.linkedClone : linkedClone // ignore: cast_nullable_to_non_nullable
as bool,template: null == template ? _self.template : template // ignore: cast_nullable_to_non_nullable
as bool,cloneTarget: null == cloneTarget ? _self.cloneTarget : cloneTarget // ignore: cast_nullable_to_non_nullable
as bool,backupJobs: null == backupJobs ? _self.backupJobs : backupJobs // ignore: cast_nullable_to_non_nullable
as bool,cluster: null == cluster ? _self.cluster : cluster // ignore: cast_nullable_to_non_nullable
as bool,serialConsole: null == serialConsole ? _self.serialConsole : serialConsole // ignore: cast_nullable_to_non_nullable
as bool,vncConsole: null == vncConsole ? _self.vncConsole : vncConsole // ignore: cast_nullable_to_non_nullable
as bool,termConsole: null == termConsole ? _self.termConsole : termConsole // ignore: cast_nullable_to_non_nullable
as bool,storedHistory: null == storedHistory ? _self.storedHistory : storedHistory // ignore: cast_nullable_to_non_nullable
as bool,create: null == create ? _self.create : create // ignore: cast_nullable_to_non_nullable
as bool,deleteKeepsDisks: null == deleteKeepsDisks ? _self.deleteKeepsDisks : deleteKeepsDisks // ignore: cast_nullable_to_non_nullable
as bool,hardware: null == hardware ? _self.hardware : hardware // ignore: cast_nullable_to_non_nullable
as bool,hardwareRevert: null == hardwareRevert ? _self.hardwareRevert : hardwareRevert // ignore: cast_nullable_to_non_nullable
as bool,hardwareRevertPending: null == hardwareRevertPending ? _self.hardwareRevertPending : hardwareRevertPending // ignore: cast_nullable_to_non_nullable
as bool,storageEdit: null == storageEdit ? _self.storageEdit : storageEdit // ignore: cast_nullable_to_non_nullable
as bool,poolTypes: null == poolTypes ? _self._poolTypes : poolTypes // ignore: cast_nullable_to_non_nullable
as List<String>,poolAutostart: null == poolAutostart ? _self.poolAutostart : poolAutostart // ignore: cast_nullable_to_non_nullable
as bool,poolDeleteStorage: null == poolDeleteStorage ? _self.poolDeleteStorage : poolDeleteStorage // ignore: cast_nullable_to_non_nullable
as bool,volumeResize: null == volumeResize ? _self.volumeResize : volumeResize // ignore: cast_nullable_to_non_nullable
as bool,volumeClone: null == volumeClone ? _self.volumeClone : volumeClone // ignore: cast_nullable_to_non_nullable
as bool,upload: null == upload ? _self.upload : upload // ignore: cast_nullable_to_non_nullable
as bool,networkEdit: null == networkEdit ? _self.networkEdit : networkEdit // ignore: cast_nullable_to_non_nullable
as bool,networkModes: null == networkModes ? _self._networkModes : networkModes // ignore: cast_nullable_to_non_nullable
as List<String>,networkStart: null == networkStart ? _self.networkStart : networkStart // ignore: cast_nullable_to_non_nullable
as bool,networkApply: null == networkApply ? _self.networkApply : networkApply // ignore: cast_nullable_to_non_nullable
as bool,networkEditExisting: null == networkEditExisting ? _self.networkEditExisting : networkEditExisting // ignore: cast_nullable_to_non_nullable
as bool,networkRestart: null == networkRestart ? _self.networkRestart : networkRestart // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc
mixin _$Display {

 String get uri; String get protocol; String? get host; int? get port; int? get tlsPort; String? get socket;
/// Create a copy of Display
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$DisplayCopyWith<Display> get copyWith => _$DisplayCopyWithImpl<Display>(this as Display, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as Display;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Display&&(identical(other.uri, _this.uri) || other.uri == _this.uri)&&(identical(other.protocol, _this.protocol) || other.protocol == _this.protocol)&&(identical(other.host, _this.host) || other.host == _this.host)&&(identical(other.port, _this.port) || other.port == _this.port)&&(identical(other.tlsPort, _this.tlsPort) || other.tlsPort == _this.tlsPort)&&(identical(other.socket, _this.socket) || other.socket == _this.socket));
}


@override
int get hashCode {
  final _this = this as Display;
  return Object.hash(runtimeType,_this.uri,_this.protocol,_this.host,_this.port,_this.tlsPort,_this.socket);
}

@override
String toString() {
  final _this = this as Display;
  return 'Display(uri: ${_this.uri}, protocol: ${_this.protocol}, host: ${_this.host}, port: ${_this.port}, tlsPort: ${_this.tlsPort}, socket: ${_this.socket})';
}


}

/// @nodoc
abstract mixin class $DisplayCopyWith<$Res>  {
  factory $DisplayCopyWith(Display value, $Res Function(Display) _then) = _$DisplayCopyWithImpl;
@useResult
$Res call({
 String uri, String protocol, String? host, int? port, int? tlsPort, String? socket
});




}
/// @nodoc
class _$DisplayCopyWithImpl<$Res>
    implements $DisplayCopyWith<$Res> {
  _$DisplayCopyWithImpl(this._self, this._then);

  final Display _self;
  final $Res Function(Display) _then;

/// Create a copy of Display
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? uri = null,Object? protocol = null,Object? host = freezed,Object? port = freezed,Object? tlsPort = freezed,Object? socket = freezed,}) {
  return _then(Display(
uri: null == uri ? _self.uri : uri // ignore: cast_nullable_to_non_nullable
as String,protocol: null == protocol ? _self.protocol : protocol // ignore: cast_nullable_to_non_nullable
as String,host: freezed == host ? _self.host : host // ignore: cast_nullable_to_non_nullable
as String?,port: freezed == port ? _self.port : port // ignore: cast_nullable_to_non_nullable
as int?,tlsPort: freezed == tlsPort ? _self.tlsPort : tlsPort // ignore: cast_nullable_to_non_nullable
as int?,socket: freezed == socket ? _self.socket : socket // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [Display].
extension DisplayPatterns on Display {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Display value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Display() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Display value)  $default,){
final _that = this;
switch (_that) {
case _Display():
return $default(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Display value)?  $default,){
final _that = this;
switch (_that) {
case _Display() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String uri,  String protocol,  String? host,  int? port,  int? tlsPort,  String? socket)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Display() when $default != null:
return $default(_that.uri,_that.protocol,_that.host,_that.port,_that.tlsPort,_that.socket);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String uri,  String protocol,  String? host,  int? port,  int? tlsPort,  String? socket)  $default,) {final _that = this;
switch (_that) {
case _Display():
return $default(_that.uri,_that.protocol,_that.host,_that.port,_that.tlsPort,_that.socket);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String uri,  String protocol,  String? host,  int? port,  int? tlsPort,  String? socket)?  $default,) {final _that = this;
switch (_that) {
case _Display() when $default != null:
return $default(_that.uri,_that.protocol,_that.host,_that.port,_that.tlsPort,_that.socket);case _:
  return null;

}
}

}

/// @nodoc


class _Display implements Display {
  const _Display({required this.uri, required this.protocol, this.host, this.port, this.tlsPort, this.socket});
  

@override final  String uri;
@override final  String protocol;
@override final  String? host;
@override final  int? port;
@override final  int? tlsPort;
@override final  String? socket;

/// Create a copy of Display
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$DisplayCopyWith<_Display> get copyWith => __$DisplayCopyWithImpl<_Display>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Display&&(identical(other.uri, uri) || other.uri == uri)&&(identical(other.protocol, protocol) || other.protocol == protocol)&&(identical(other.host, host) || other.host == host)&&(identical(other.port, port) || other.port == port)&&(identical(other.tlsPort, tlsPort) || other.tlsPort == tlsPort)&&(identical(other.socket, socket) || other.socket == socket));
}


@override
int get hashCode {
    return Object.hash(runtimeType,uri,protocol,host,port,tlsPort,socket);
}

@override
String toString() {
    return 'Display(uri: $uri, protocol: $protocol, host: $host, port: $port, tlsPort: $tlsPort, socket: $socket)';
}


}

/// @nodoc
abstract mixin class _$DisplayCopyWith<$Res> implements $DisplayCopyWith<$Res> {
  factory _$DisplayCopyWith(_Display value, $Res Function(_Display) _then) = __$DisplayCopyWithImpl;
@override @useResult
$Res call({
 String uri, String protocol, String? host, int? port, int? tlsPort, String? socket
});




}
/// @nodoc
class __$DisplayCopyWithImpl<$Res>
    implements _$DisplayCopyWith<$Res> {
  __$DisplayCopyWithImpl(this._self, this._then);

  final _Display _self;
  final $Res Function(_Display) _then;

/// Create a copy of Display
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? uri = null,Object? protocol = null,Object? host = freezed,Object? port = freezed,Object? tlsPort = freezed,Object? socket = freezed,}) {
  return _then(_Display(
uri: null == uri ? _self.uri : uri // ignore: cast_nullable_to_non_nullable
as String,protocol: null == protocol ? _self.protocol : protocol // ignore: cast_nullable_to_non_nullable
as String,host: freezed == host ? _self.host : host // ignore: cast_nullable_to_non_nullable
as String?,port: freezed == port ? _self.port : port // ignore: cast_nullable_to_non_nullable
as int?,tlsPort: freezed == tlsPort ? _self.tlsPort : tlsPort // ignore: cast_nullable_to_non_nullable
as int?,socket: freezed == socket ? _self.socket : socket // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc
mixin _$Graphics {

 String get kind; int? get port; int? get tlsPort; bool get autoport; String? get listen; String? get socket;
/// Create a copy of Graphics
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GraphicsCopyWith<Graphics> get copyWith => _$GraphicsCopyWithImpl<Graphics>(this as Graphics, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as Graphics;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Graphics&&(identical(other.kind, _this.kind) || other.kind == _this.kind)&&(identical(other.port, _this.port) || other.port == _this.port)&&(identical(other.tlsPort, _this.tlsPort) || other.tlsPort == _this.tlsPort)&&(identical(other.autoport, _this.autoport) || other.autoport == _this.autoport)&&(identical(other.listen, _this.listen) || other.listen == _this.listen)&&(identical(other.socket, _this.socket) || other.socket == _this.socket));
}


@override
int get hashCode {
  final _this = this as Graphics;
  return Object.hash(runtimeType,_this.kind,_this.port,_this.tlsPort,_this.autoport,_this.listen,_this.socket);
}

@override
String toString() {
  final _this = this as Graphics;
  return 'Graphics(kind: ${_this.kind}, port: ${_this.port}, tlsPort: ${_this.tlsPort}, autoport: ${_this.autoport}, listen: ${_this.listen}, socket: ${_this.socket})';
}


}

/// @nodoc
abstract mixin class $GraphicsCopyWith<$Res>  {
  factory $GraphicsCopyWith(Graphics value, $Res Function(Graphics) _then) = _$GraphicsCopyWithImpl;
@useResult
$Res call({
 String kind, int? port, int? tlsPort, bool autoport, String? listen, String? socket
});




}
/// @nodoc
class _$GraphicsCopyWithImpl<$Res>
    implements $GraphicsCopyWith<$Res> {
  _$GraphicsCopyWithImpl(this._self, this._then);

  final Graphics _self;
  final $Res Function(Graphics) _then;

/// Create a copy of Graphics
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? kind = null,Object? port = freezed,Object? tlsPort = freezed,Object? autoport = null,Object? listen = freezed,Object? socket = freezed,}) {
  return _then(Graphics(
kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as String,port: freezed == port ? _self.port : port // ignore: cast_nullable_to_non_nullable
as int?,tlsPort: freezed == tlsPort ? _self.tlsPort : tlsPort // ignore: cast_nullable_to_non_nullable
as int?,autoport: null == autoport ? _self.autoport : autoport // ignore: cast_nullable_to_non_nullable
as bool,listen: freezed == listen ? _self.listen : listen // ignore: cast_nullable_to_non_nullable
as String?,socket: freezed == socket ? _self.socket : socket // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [Graphics].
extension GraphicsPatterns on Graphics {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Graphics value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Graphics() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Graphics value)  $default,){
final _that = this;
switch (_that) {
case _Graphics():
return $default(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Graphics value)?  $default,){
final _that = this;
switch (_that) {
case _Graphics() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String kind,  int? port,  int? tlsPort,  bool autoport,  String? listen,  String? socket)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Graphics() when $default != null:
return $default(_that.kind,_that.port,_that.tlsPort,_that.autoport,_that.listen,_that.socket);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String kind,  int? port,  int? tlsPort,  bool autoport,  String? listen,  String? socket)  $default,) {final _that = this;
switch (_that) {
case _Graphics():
return $default(_that.kind,_that.port,_that.tlsPort,_that.autoport,_that.listen,_that.socket);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String kind,  int? port,  int? tlsPort,  bool autoport,  String? listen,  String? socket)?  $default,) {final _that = this;
switch (_that) {
case _Graphics() when $default != null:
return $default(_that.kind,_that.port,_that.tlsPort,_that.autoport,_that.listen,_that.socket);case _:
  return null;

}
}

}

/// @nodoc


class _Graphics implements Graphics {
  const _Graphics({this.kind = r"", this.port, this.tlsPort, this.autoport = false, this.listen, this.socket});
  

@override@JsonKey() final  String kind;
@override final  int? port;
@override final  int? tlsPort;
@override@JsonKey() final  bool autoport;
@override final  String? listen;
@override final  String? socket;

/// Create a copy of Graphics
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$GraphicsCopyWith<_Graphics> get copyWith => __$GraphicsCopyWithImpl<_Graphics>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Graphics&&(identical(other.kind, kind) || other.kind == kind)&&(identical(other.port, port) || other.port == port)&&(identical(other.tlsPort, tlsPort) || other.tlsPort == tlsPort)&&(identical(other.autoport, autoport) || other.autoport == autoport)&&(identical(other.listen, listen) || other.listen == listen)&&(identical(other.socket, socket) || other.socket == socket));
}


@override
int get hashCode {
    return Object.hash(runtimeType,kind,port,tlsPort,autoport,listen,socket);
}

@override
String toString() {
    return 'Graphics(kind: $kind, port: $port, tlsPort: $tlsPort, autoport: $autoport, listen: $listen, socket: $socket)';
}


}

/// @nodoc
abstract mixin class _$GraphicsCopyWith<$Res> implements $GraphicsCopyWith<$Res> {
  factory _$GraphicsCopyWith(_Graphics value, $Res Function(_Graphics) _then) = __$GraphicsCopyWithImpl;
@override @useResult
$Res call({
 String kind, int? port, int? tlsPort, bool autoport, String? listen, String? socket
});




}
/// @nodoc
class __$GraphicsCopyWithImpl<$Res>
    implements _$GraphicsCopyWith<$Res> {
  __$GraphicsCopyWithImpl(this._self, this._then);

  final _Graphics _self;
  final $Res Function(_Graphics) _then;

/// Create a copy of Graphics
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? kind = null,Object? port = freezed,Object? tlsPort = freezed,Object? autoport = null,Object? listen = freezed,Object? socket = freezed,}) {
  return _then(_Graphics(
kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as String,port: freezed == port ? _self.port : port // ignore: cast_nullable_to_non_nullable
as int?,tlsPort: freezed == tlsPort ? _self.tlsPort : tlsPort // ignore: cast_nullable_to_non_nullable
as int?,autoport: null == autoport ? _self.autoport : autoport // ignore: cast_nullable_to_non_nullable
as bool,listen: freezed == listen ? _self.listen : listen // ignore: cast_nullable_to_non_nullable
as String?,socket: freezed == socket ? _self.socket : socket // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc
mixin _$Nic {

 String get kind; String? get mac; String? get source; String? get model; String? get target;
/// Create a copy of Nic
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$NicCopyWith<Nic> get copyWith => _$NicCopyWithImpl<Nic>(this as Nic, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as Nic;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Nic&&(identical(other.kind, _this.kind) || other.kind == _this.kind)&&(identical(other.mac, _this.mac) || other.mac == _this.mac)&&(identical(other.source, _this.source) || other.source == _this.source)&&(identical(other.model, _this.model) || other.model == _this.model)&&(identical(other.target, _this.target) || other.target == _this.target));
}


@override
int get hashCode {
  final _this = this as Nic;
  return Object.hash(runtimeType,_this.kind,_this.mac,_this.source,_this.model,_this.target);
}

@override
String toString() {
  final _this = this as Nic;
  return 'Nic(kind: ${_this.kind}, mac: ${_this.mac}, source: ${_this.source}, model: ${_this.model}, target: ${_this.target})';
}


}

/// @nodoc
abstract mixin class $NicCopyWith<$Res>  {
  factory $NicCopyWith(Nic value, $Res Function(Nic) _then) = _$NicCopyWithImpl;
@useResult
$Res call({
 String kind, String? mac, String? source, String? model, String? target
});




}
/// @nodoc
class _$NicCopyWithImpl<$Res>
    implements $NicCopyWith<$Res> {
  _$NicCopyWithImpl(this._self, this._then);

  final Nic _self;
  final $Res Function(Nic) _then;

/// Create a copy of Nic
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? kind = null,Object? mac = freezed,Object? source = freezed,Object? model = freezed,Object? target = freezed,}) {
  return _then(Nic(
kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as String,mac: freezed == mac ? _self.mac : mac // ignore: cast_nullable_to_non_nullable
as String?,source: freezed == source ? _self.source : source // ignore: cast_nullable_to_non_nullable
as String?,model: freezed == model ? _self.model : model // ignore: cast_nullable_to_non_nullable
as String?,target: freezed == target ? _self.target : target // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [Nic].
extension NicPatterns on Nic {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Nic value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Nic() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Nic value)  $default,){
final _that = this;
switch (_that) {
case _Nic():
return $default(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Nic value)?  $default,){
final _that = this;
switch (_that) {
case _Nic() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String kind,  String? mac,  String? source,  String? model,  String? target)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Nic() when $default != null:
return $default(_that.kind,_that.mac,_that.source,_that.model,_that.target);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String kind,  String? mac,  String? source,  String? model,  String? target)  $default,) {final _that = this;
switch (_that) {
case _Nic():
return $default(_that.kind,_that.mac,_that.source,_that.model,_that.target);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String kind,  String? mac,  String? source,  String? model,  String? target)?  $default,) {final _that = this;
switch (_that) {
case _Nic() when $default != null:
return $default(_that.kind,_that.mac,_that.source,_that.model,_that.target);case _:
  return null;

}
}

}

/// @nodoc


class _Nic implements Nic {
  const _Nic({this.kind = r"", this.mac, this.source, this.model, this.target});
  

@override@JsonKey() final  String kind;
@override final  String? mac;
@override final  String? source;
@override final  String? model;
@override final  String? target;

/// Create a copy of Nic
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$NicCopyWith<_Nic> get copyWith => __$NicCopyWithImpl<_Nic>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Nic&&(identical(other.kind, kind) || other.kind == kind)&&(identical(other.mac, mac) || other.mac == mac)&&(identical(other.source, source) || other.source == source)&&(identical(other.model, model) || other.model == model)&&(identical(other.target, target) || other.target == target));
}


@override
int get hashCode {
    return Object.hash(runtimeType,kind,mac,source,model,target);
}

@override
String toString() {
    return 'Nic(kind: $kind, mac: $mac, source: $source, model: $model, target: $target)';
}


}

/// @nodoc
abstract mixin class _$NicCopyWith<$Res> implements $NicCopyWith<$Res> {
  factory _$NicCopyWith(_Nic value, $Res Function(_Nic) _then) = __$NicCopyWithImpl;
@override @useResult
$Res call({
 String kind, String? mac, String? source, String? model, String? target
});




}
/// @nodoc
class __$NicCopyWithImpl<$Res>
    implements _$NicCopyWith<$Res> {
  __$NicCopyWithImpl(this._self, this._then);

  final _Nic _self;
  final $Res Function(_Nic) _then;

/// Create a copy of Nic
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? kind = null,Object? mac = freezed,Object? source = freezed,Object? model = freezed,Object? target = freezed,}) {
  return _then(_Nic(
kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as String,mac: freezed == mac ? _self.mac : mac // ignore: cast_nullable_to_non_nullable
as String?,source: freezed == source ? _self.source : source // ignore: cast_nullable_to_non_nullable
as String?,model: freezed == model ? _self.model : model // ignore: cast_nullable_to_non_nullable
as String?,target: freezed == target ? _self.target : target // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc
mixin _$Stats {

 PlatformInt64 get at; double? get cpu; BigInt? get memUsed; BigInt? get memTotal; BigInt? get diskUsed; BigInt? get diskTotal; double? get diskRead; double? get diskWrite; double? get netIn; double? get netOut;
/// Create a copy of Stats
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$StatsCopyWith<Stats> get copyWith => _$StatsCopyWithImpl<Stats>(this as Stats, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as Stats;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Stats&&(identical(other.at, _this.at) || other.at == _this.at)&&(identical(other.cpu, _this.cpu) || other.cpu == _this.cpu)&&(identical(other.memUsed, _this.memUsed) || other.memUsed == _this.memUsed)&&(identical(other.memTotal, _this.memTotal) || other.memTotal == _this.memTotal)&&(identical(other.diskUsed, _this.diskUsed) || other.diskUsed == _this.diskUsed)&&(identical(other.diskTotal, _this.diskTotal) || other.diskTotal == _this.diskTotal)&&(identical(other.diskRead, _this.diskRead) || other.diskRead == _this.diskRead)&&(identical(other.diskWrite, _this.diskWrite) || other.diskWrite == _this.diskWrite)&&(identical(other.netIn, _this.netIn) || other.netIn == _this.netIn)&&(identical(other.netOut, _this.netOut) || other.netOut == _this.netOut));
}


@override
int get hashCode {
  final _this = this as Stats;
  return Object.hash(runtimeType,_this.at,_this.cpu,_this.memUsed,_this.memTotal,_this.diskUsed,_this.diskTotal,_this.diskRead,_this.diskWrite,_this.netIn,_this.netOut);
}

@override
String toString() {
  final _this = this as Stats;
  return 'Stats(at: ${_this.at}, cpu: ${_this.cpu}, memUsed: ${_this.memUsed}, memTotal: ${_this.memTotal}, diskUsed: ${_this.diskUsed}, diskTotal: ${_this.diskTotal}, diskRead: ${_this.diskRead}, diskWrite: ${_this.diskWrite}, netIn: ${_this.netIn}, netOut: ${_this.netOut})';
}


}

/// @nodoc
abstract mixin class $StatsCopyWith<$Res>  {
  factory $StatsCopyWith(Stats value, $Res Function(Stats) _then) = _$StatsCopyWithImpl;
@useResult
$Res call({
 PlatformInt64 at, double? cpu, BigInt? memUsed, BigInt? memTotal, BigInt? diskUsed, BigInt? diskTotal, double? diskRead, double? diskWrite, double? netIn, double? netOut
});




}
/// @nodoc
class _$StatsCopyWithImpl<$Res>
    implements $StatsCopyWith<$Res> {
  _$StatsCopyWithImpl(this._self, this._then);

  final Stats _self;
  final $Res Function(Stats) _then;

/// Create a copy of Stats
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? at = null,Object? cpu = freezed,Object? memUsed = freezed,Object? memTotal = freezed,Object? diskUsed = freezed,Object? diskTotal = freezed,Object? diskRead = freezed,Object? diskWrite = freezed,Object? netIn = freezed,Object? netOut = freezed,}) {
  return _then(Stats(
at: null == at ? _self.at : at // ignore: cast_nullable_to_non_nullable
as PlatformInt64,cpu: freezed == cpu ? _self.cpu : cpu // ignore: cast_nullable_to_non_nullable
as double?,memUsed: freezed == memUsed ? _self.memUsed : memUsed // ignore: cast_nullable_to_non_nullable
as BigInt?,memTotal: freezed == memTotal ? _self.memTotal : memTotal // ignore: cast_nullable_to_non_nullable
as BigInt?,diskUsed: freezed == diskUsed ? _self.diskUsed : diskUsed // ignore: cast_nullable_to_non_nullable
as BigInt?,diskTotal: freezed == diskTotal ? _self.diskTotal : diskTotal // ignore: cast_nullable_to_non_nullable
as BigInt?,diskRead: freezed == diskRead ? _self.diskRead : diskRead // ignore: cast_nullable_to_non_nullable
as double?,diskWrite: freezed == diskWrite ? _self.diskWrite : diskWrite // ignore: cast_nullable_to_non_nullable
as double?,netIn: freezed == netIn ? _self.netIn : netIn // ignore: cast_nullable_to_non_nullable
as double?,netOut: freezed == netOut ? _self.netOut : netOut // ignore: cast_nullable_to_non_nullable
as double?,
  ));
}

}


/// Adds pattern-matching-related methods to [Stats].
extension StatsPatterns on Stats {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Stats value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Stats() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Stats value)  $default,){
final _that = this;
switch (_that) {
case _Stats():
return $default(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Stats value)?  $default,){
final _that = this;
switch (_that) {
case _Stats() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( PlatformInt64 at,  double? cpu,  BigInt? memUsed,  BigInt? memTotal,  BigInt? diskUsed,  BigInt? diskTotal,  double? diskRead,  double? diskWrite,  double? netIn,  double? netOut)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Stats() when $default != null:
return $default(_that.at,_that.cpu,_that.memUsed,_that.memTotal,_that.diskUsed,_that.diskTotal,_that.diskRead,_that.diskWrite,_that.netIn,_that.netOut);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( PlatformInt64 at,  double? cpu,  BigInt? memUsed,  BigInt? memTotal,  BigInt? diskUsed,  BigInt? diskTotal,  double? diskRead,  double? diskWrite,  double? netIn,  double? netOut)  $default,) {final _that = this;
switch (_that) {
case _Stats():
return $default(_that.at,_that.cpu,_that.memUsed,_that.memTotal,_that.diskUsed,_that.diskTotal,_that.diskRead,_that.diskWrite,_that.netIn,_that.netOut);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( PlatformInt64 at,  double? cpu,  BigInt? memUsed,  BigInt? memTotal,  BigInt? diskUsed,  BigInt? diskTotal,  double? diskRead,  double? diskWrite,  double? netIn,  double? netOut)?  $default,) {final _that = this;
switch (_that) {
case _Stats() when $default != null:
return $default(_that.at,_that.cpu,_that.memUsed,_that.memTotal,_that.diskUsed,_that.diskTotal,_that.diskRead,_that.diskWrite,_that.netIn,_that.netOut);case _:
  return null;

}
}

}

/// @nodoc


class _Stats implements Stats {
  const _Stats({required this.at, this.cpu, this.memUsed, this.memTotal, this.diskUsed, this.diskTotal, this.diskRead, this.diskWrite, this.netIn, this.netOut});
  

@override final  PlatformInt64 at;
@override final  double? cpu;
@override final  BigInt? memUsed;
@override final  BigInt? memTotal;
@override final  BigInt? diskUsed;
@override final  BigInt? diskTotal;
@override final  double? diskRead;
@override final  double? diskWrite;
@override final  double? netIn;
@override final  double? netOut;

/// Create a copy of Stats
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$StatsCopyWith<_Stats> get copyWith => __$StatsCopyWithImpl<_Stats>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Stats&&(identical(other.at, at) || other.at == at)&&(identical(other.cpu, cpu) || other.cpu == cpu)&&(identical(other.memUsed, memUsed) || other.memUsed == memUsed)&&(identical(other.memTotal, memTotal) || other.memTotal == memTotal)&&(identical(other.diskUsed, diskUsed) || other.diskUsed == diskUsed)&&(identical(other.diskTotal, diskTotal) || other.diskTotal == diskTotal)&&(identical(other.diskRead, diskRead) || other.diskRead == diskRead)&&(identical(other.diskWrite, diskWrite) || other.diskWrite == diskWrite)&&(identical(other.netIn, netIn) || other.netIn == netIn)&&(identical(other.netOut, netOut) || other.netOut == netOut));
}


@override
int get hashCode {
    return Object.hash(runtimeType,at,cpu,memUsed,memTotal,diskUsed,diskTotal,diskRead,diskWrite,netIn,netOut);
}

@override
String toString() {
    return 'Stats(at: $at, cpu: $cpu, memUsed: $memUsed, memTotal: $memTotal, diskUsed: $diskUsed, diskTotal: $diskTotal, diskRead: $diskRead, diskWrite: $diskWrite, netIn: $netIn, netOut: $netOut)';
}


}

/// @nodoc
abstract mixin class _$StatsCopyWith<$Res> implements $StatsCopyWith<$Res> {
  factory _$StatsCopyWith(_Stats value, $Res Function(_Stats) _then) = __$StatsCopyWithImpl;
@override @useResult
$Res call({
 PlatformInt64 at, double? cpu, BigInt? memUsed, BigInt? memTotal, BigInt? diskUsed, BigInt? diskTotal, double? diskRead, double? diskWrite, double? netIn, double? netOut
});




}
/// @nodoc
class __$StatsCopyWithImpl<$Res>
    implements _$StatsCopyWith<$Res> {
  __$StatsCopyWithImpl(this._self, this._then);

  final _Stats _self;
  final $Res Function(_Stats) _then;

/// Create a copy of Stats
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? at = null,Object? cpu = freezed,Object? memUsed = freezed,Object? memTotal = freezed,Object? diskUsed = freezed,Object? diskTotal = freezed,Object? diskRead = freezed,Object? diskWrite = freezed,Object? netIn = freezed,Object? netOut = freezed,}) {
  return _then(_Stats(
at: null == at ? _self.at : at // ignore: cast_nullable_to_non_nullable
as PlatformInt64,cpu: freezed == cpu ? _self.cpu : cpu // ignore: cast_nullable_to_non_nullable
as double?,memUsed: freezed == memUsed ? _self.memUsed : memUsed // ignore: cast_nullable_to_non_nullable
as BigInt?,memTotal: freezed == memTotal ? _self.memTotal : memTotal // ignore: cast_nullable_to_non_nullable
as BigInt?,diskUsed: freezed == diskUsed ? _self.diskUsed : diskUsed // ignore: cast_nullable_to_non_nullable
as BigInt?,diskTotal: freezed == diskTotal ? _self.diskTotal : diskTotal // ignore: cast_nullable_to_non_nullable
as BigInt?,diskRead: freezed == diskRead ? _self.diskRead : diskRead // ignore: cast_nullable_to_non_nullable
as double?,diskWrite: freezed == diskWrite ? _self.diskWrite : diskWrite // ignore: cast_nullable_to_non_nullable
as double?,netIn: freezed == netIn ? _self.netIn : netIn // ignore: cast_nullable_to_non_nullable
as double?,netOut: freezed == netOut ? _self.netOut : netOut // ignore: cast_nullable_to_non_nullable
as double?,
  ));
}


}

/// @nodoc
mixin _$VirtDiskReport {

 String get device; String? get sourceType; String? get source; String? get target; String? get bus; String? get format; bool get readonly; BigInt? get size;
/// Create a copy of VirtDiskReport
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$VirtDiskReportCopyWith<VirtDiskReport> get copyWith => _$VirtDiskReportCopyWithImpl<VirtDiskReport>(this as VirtDiskReport, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as VirtDiskReport;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is VirtDiskReport&&(identical(other.device, _this.device) || other.device == _this.device)&&(identical(other.sourceType, _this.sourceType) || other.sourceType == _this.sourceType)&&(identical(other.source, _this.source) || other.source == _this.source)&&(identical(other.target, _this.target) || other.target == _this.target)&&(identical(other.bus, _this.bus) || other.bus == _this.bus)&&(identical(other.format, _this.format) || other.format == _this.format)&&(identical(other.readonly, _this.readonly) || other.readonly == _this.readonly)&&(identical(other.size, _this.size) || other.size == _this.size));
}


@override
int get hashCode {
  final _this = this as VirtDiskReport;
  return Object.hash(runtimeType,_this.device,_this.sourceType,_this.source,_this.target,_this.bus,_this.format,_this.readonly,_this.size);
}

@override
String toString() {
  final _this = this as VirtDiskReport;
  return 'VirtDiskReport(device: ${_this.device}, sourceType: ${_this.sourceType}, source: ${_this.source}, target: ${_this.target}, bus: ${_this.bus}, format: ${_this.format}, readonly: ${_this.readonly}, size: ${_this.size})';
}


}

/// @nodoc
abstract mixin class $VirtDiskReportCopyWith<$Res>  {
  factory $VirtDiskReportCopyWith(VirtDiskReport value, $Res Function(VirtDiskReport) _then) = _$VirtDiskReportCopyWithImpl;
@useResult
$Res call({
 String device, String? sourceType, String? source, String? target, String? bus, String? format, bool readonly, BigInt? size
});




}
/// @nodoc
class _$VirtDiskReportCopyWithImpl<$Res>
    implements $VirtDiskReportCopyWith<$Res> {
  _$VirtDiskReportCopyWithImpl(this._self, this._then);

  final VirtDiskReport _self;
  final $Res Function(VirtDiskReport) _then;

/// Create a copy of VirtDiskReport
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? device = null,Object? sourceType = freezed,Object? source = freezed,Object? target = freezed,Object? bus = freezed,Object? format = freezed,Object? readonly = null,Object? size = freezed,}) {
  return _then(VirtDiskReport(
device: null == device ? _self.device : device // ignore: cast_nullable_to_non_nullable
as String,sourceType: freezed == sourceType ? _self.sourceType : sourceType // ignore: cast_nullable_to_non_nullable
as String?,source: freezed == source ? _self.source : source // ignore: cast_nullable_to_non_nullable
as String?,target: freezed == target ? _self.target : target // ignore: cast_nullable_to_non_nullable
as String?,bus: freezed == bus ? _self.bus : bus // ignore: cast_nullable_to_non_nullable
as String?,format: freezed == format ? _self.format : format // ignore: cast_nullable_to_non_nullable
as String?,readonly: null == readonly ? _self.readonly : readonly // ignore: cast_nullable_to_non_nullable
as bool,size: freezed == size ? _self.size : size // ignore: cast_nullable_to_non_nullable
as BigInt?,
  ));
}

}


/// Adds pattern-matching-related methods to [VirtDiskReport].
extension VirtDiskReportPatterns on VirtDiskReport {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _VirtDiskReport value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _VirtDiskReport() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _VirtDiskReport value)  $default,){
final _that = this;
switch (_that) {
case _VirtDiskReport():
return $default(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _VirtDiskReport value)?  $default,){
final _that = this;
switch (_that) {
case _VirtDiskReport() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String device,  String? sourceType,  String? source,  String? target,  String? bus,  String? format,  bool readonly,  BigInt? size)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _VirtDiskReport() when $default != null:
return $default(_that.device,_that.sourceType,_that.source,_that.target,_that.bus,_that.format,_that.readonly,_that.size);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String device,  String? sourceType,  String? source,  String? target,  String? bus,  String? format,  bool readonly,  BigInt? size)  $default,) {final _that = this;
switch (_that) {
case _VirtDiskReport():
return $default(_that.device,_that.sourceType,_that.source,_that.target,_that.bus,_that.format,_that.readonly,_that.size);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String device,  String? sourceType,  String? source,  String? target,  String? bus,  String? format,  bool readonly,  BigInt? size)?  $default,) {final _that = this;
switch (_that) {
case _VirtDiskReport() when $default != null:
return $default(_that.device,_that.sourceType,_that.source,_that.target,_that.bus,_that.format,_that.readonly,_that.size);case _:
  return null;

}
}

}

/// @nodoc


class _VirtDiskReport implements VirtDiskReport {
  const _VirtDiskReport({this.device = r"disk", this.sourceType, this.source, this.target, this.bus, this.format, this.readonly = false, this.size});
  

@override@JsonKey() final  String device;
@override final  String? sourceType;
@override final  String? source;
@override final  String? target;
@override final  String? bus;
@override final  String? format;
@override@JsonKey() final  bool readonly;
@override final  BigInt? size;

/// Create a copy of VirtDiskReport
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$VirtDiskReportCopyWith<_VirtDiskReport> get copyWith => __$VirtDiskReportCopyWithImpl<_VirtDiskReport>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _VirtDiskReport&&(identical(other.device, device) || other.device == device)&&(identical(other.sourceType, sourceType) || other.sourceType == sourceType)&&(identical(other.source, source) || other.source == source)&&(identical(other.target, target) || other.target == target)&&(identical(other.bus, bus) || other.bus == bus)&&(identical(other.format, format) || other.format == format)&&(identical(other.readonly, readonly) || other.readonly == readonly)&&(identical(other.size, size) || other.size == size));
}


@override
int get hashCode {
    return Object.hash(runtimeType,device,sourceType,source,target,bus,format,readonly,size);
}

@override
String toString() {
    return 'VirtDiskReport(device: $device, sourceType: $sourceType, source: $source, target: $target, bus: $bus, format: $format, readonly: $readonly, size: $size)';
}


}

/// @nodoc
abstract mixin class _$VirtDiskReportCopyWith<$Res> implements $VirtDiskReportCopyWith<$Res> {
  factory _$VirtDiskReportCopyWith(_VirtDiskReport value, $Res Function(_VirtDiskReport) _then) = __$VirtDiskReportCopyWithImpl;
@override @useResult
$Res call({
 String device, String? sourceType, String? source, String? target, String? bus, String? format, bool readonly, BigInt? size
});




}
/// @nodoc
class __$VirtDiskReportCopyWithImpl<$Res>
    implements _$VirtDiskReportCopyWith<$Res> {
  __$VirtDiskReportCopyWithImpl(this._self, this._then);

  final _VirtDiskReport _self;
  final $Res Function(_VirtDiskReport) _then;

/// Create a copy of VirtDiskReport
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? device = null,Object? sourceType = freezed,Object? source = freezed,Object? target = freezed,Object? bus = freezed,Object? format = freezed,Object? readonly = null,Object? size = freezed,}) {
  return _then(_VirtDiskReport(
device: null == device ? _self.device : device // ignore: cast_nullable_to_non_nullable
as String,sourceType: freezed == sourceType ? _self.sourceType : sourceType // ignore: cast_nullable_to_non_nullable
as String?,source: freezed == source ? _self.source : source // ignore: cast_nullable_to_non_nullable
as String?,target: freezed == target ? _self.target : target // ignore: cast_nullable_to_non_nullable
as String?,bus: freezed == bus ? _self.bus : bus // ignore: cast_nullable_to_non_nullable
as String?,format: freezed == format ? _self.format : format // ignore: cast_nullable_to_non_nullable
as String?,readonly: null == readonly ? _self.readonly : readonly // ignore: cast_nullable_to_non_nullable
as bool,size: freezed == size ? _self.size : size // ignore: cast_nullable_to_non_nullable
as BigInt?,
  ));
}


}

/// @nodoc
mixin _$VirtGuestDetailReport {

 List<VirtDiskReport> get disks; List<Nic> get nics; List<Graphics> get graphics; Display? get display; List<ConsoleKind> get consoles; String? get description; String? get arch; String? get machine;
/// Create a copy of VirtGuestDetailReport
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$VirtGuestDetailReportCopyWith<VirtGuestDetailReport> get copyWith => _$VirtGuestDetailReportCopyWithImpl<VirtGuestDetailReport>(this as VirtGuestDetailReport, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as VirtGuestDetailReport;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is VirtGuestDetailReport&&const DeepCollectionEquality().equals(other.disks, _this.disks)&&const DeepCollectionEquality().equals(other.nics, _this.nics)&&const DeepCollectionEquality().equals(other.graphics, _this.graphics)&&(identical(other.display, _this.display) || other.display == _this.display)&&const DeepCollectionEquality().equals(other.consoles, _this.consoles)&&(identical(other.description, _this.description) || other.description == _this.description)&&(identical(other.arch, _this.arch) || other.arch == _this.arch)&&(identical(other.machine, _this.machine) || other.machine == _this.machine));
}


@override
int get hashCode {
  final _this = this as VirtGuestDetailReport;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.disks),const DeepCollectionEquality().hash(_this.nics),const DeepCollectionEquality().hash(_this.graphics),_this.display,const DeepCollectionEquality().hash(_this.consoles),_this.description,_this.arch,_this.machine);
}

@override
String toString() {
  final _this = this as VirtGuestDetailReport;
  return 'VirtGuestDetailReport(disks: ${_this.disks}, nics: ${_this.nics}, graphics: ${_this.graphics}, display: ${_this.display}, consoles: ${_this.consoles}, description: ${_this.description}, arch: ${_this.arch}, machine: ${_this.machine})';
}


}

/// @nodoc
abstract mixin class $VirtGuestDetailReportCopyWith<$Res>  {
  factory $VirtGuestDetailReportCopyWith(VirtGuestDetailReport value, $Res Function(VirtGuestDetailReport) _then) = _$VirtGuestDetailReportCopyWithImpl;
@useResult
$Res call({
 List<VirtDiskReport> disks, List<Nic> nics, List<Graphics> graphics, Display? display, List<ConsoleKind> consoles, String? description, String? arch, String? machine
});


$DisplayCopyWith<$Res>? get display;

}
/// @nodoc
class _$VirtGuestDetailReportCopyWithImpl<$Res>
    implements $VirtGuestDetailReportCopyWith<$Res> {
  _$VirtGuestDetailReportCopyWithImpl(this._self, this._then);

  final VirtGuestDetailReport _self;
  final $Res Function(VirtGuestDetailReport) _then;

/// Create a copy of VirtGuestDetailReport
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? disks = null,Object? nics = null,Object? graphics = null,Object? display = freezed,Object? consoles = null,Object? description = freezed,Object? arch = freezed,Object? machine = freezed,}) {
  return _then(VirtGuestDetailReport(
disks: null == disks ? _self.disks : disks // ignore: cast_nullable_to_non_nullable
as List<VirtDiskReport>,nics: null == nics ? _self.nics : nics // ignore: cast_nullable_to_non_nullable
as List<Nic>,graphics: null == graphics ? _self.graphics : graphics // ignore: cast_nullable_to_non_nullable
as List<Graphics>,display: freezed == display ? _self.display : display // ignore: cast_nullable_to_non_nullable
as Display?,consoles: null == consoles ? _self.consoles : consoles // ignore: cast_nullable_to_non_nullable
as List<ConsoleKind>,description: freezed == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String?,arch: freezed == arch ? _self.arch : arch // ignore: cast_nullable_to_non_nullable
as String?,machine: freezed == machine ? _self.machine : machine // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}
/// Create a copy of VirtGuestDetailReport
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$DisplayCopyWith<$Res>? get display {
    if (_self.display == null) {
    return null;
  }

  return $DisplayCopyWith<$Res>(_self.display!, (value) {
    return _then(_self.copyWith(display: value));
  });
}
}


/// Adds pattern-matching-related methods to [VirtGuestDetailReport].
extension VirtGuestDetailReportPatterns on VirtGuestDetailReport {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _VirtGuestDetailReport value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _VirtGuestDetailReport() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _VirtGuestDetailReport value)  $default,){
final _that = this;
switch (_that) {
case _VirtGuestDetailReport():
return $default(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _VirtGuestDetailReport value)?  $default,){
final _that = this;
switch (_that) {
case _VirtGuestDetailReport() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( List<VirtDiskReport> disks,  List<Nic> nics,  List<Graphics> graphics,  Display? display,  List<ConsoleKind> consoles,  String? description,  String? arch,  String? machine)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _VirtGuestDetailReport() when $default != null:
return $default(_that.disks,_that.nics,_that.graphics,_that.display,_that.consoles,_that.description,_that.arch,_that.machine);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( List<VirtDiskReport> disks,  List<Nic> nics,  List<Graphics> graphics,  Display? display,  List<ConsoleKind> consoles,  String? description,  String? arch,  String? machine)  $default,) {final _that = this;
switch (_that) {
case _VirtGuestDetailReport():
return $default(_that.disks,_that.nics,_that.graphics,_that.display,_that.consoles,_that.description,_that.arch,_that.machine);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( List<VirtDiskReport> disks,  List<Nic> nics,  List<Graphics> graphics,  Display? display,  List<ConsoleKind> consoles,  String? description,  String? arch,  String? machine)?  $default,) {final _that = this;
switch (_that) {
case _VirtGuestDetailReport() when $default != null:
return $default(_that.disks,_that.nics,_that.graphics,_that.display,_that.consoles,_that.description,_that.arch,_that.machine);case _:
  return null;

}
}

}

/// @nodoc


class _VirtGuestDetailReport implements VirtGuestDetailReport {
  const _VirtGuestDetailReport({ List<VirtDiskReport> disks = const <VirtDiskReport>[],  List<Nic> nics = const <Nic>[],  List<Graphics> graphics = const <Graphics>[], this.display,  List<ConsoleKind> consoles = const <ConsoleKind>[], this.description, this.arch, this.machine}): _disks = disks,_nics = nics,_graphics = graphics,_consoles = consoles;
  

 final  List<VirtDiskReport> _disks;
@override@JsonKey() List<VirtDiskReport> get disks {
  if (_disks is EqualUnmodifiableListView) return _disks;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_disks);
}

 final  List<Nic> _nics;
@override@JsonKey() List<Nic> get nics {
  if (_nics is EqualUnmodifiableListView) return _nics;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_nics);
}

 final  List<Graphics> _graphics;
@override@JsonKey() List<Graphics> get graphics {
  if (_graphics is EqualUnmodifiableListView) return _graphics;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_graphics);
}

@override final  Display? display;
 final  List<ConsoleKind> _consoles;
@override@JsonKey() List<ConsoleKind> get consoles {
  if (_consoles is EqualUnmodifiableListView) return _consoles;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_consoles);
}

@override final  String? description;
@override final  String? arch;
@override final  String? machine;

/// Create a copy of VirtGuestDetailReport
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$VirtGuestDetailReportCopyWith<_VirtGuestDetailReport> get copyWith => __$VirtGuestDetailReportCopyWithImpl<_VirtGuestDetailReport>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _VirtGuestDetailReport&&const DeepCollectionEquality().equals(other.disks, _disks)&&const DeepCollectionEquality().equals(other.nics, _nics)&&const DeepCollectionEquality().equals(other.graphics, _graphics)&&(identical(other.display, display) || other.display == display)&&const DeepCollectionEquality().equals(other.consoles, _consoles)&&(identical(other.description, description) || other.description == description)&&(identical(other.arch, arch) || other.arch == arch)&&(identical(other.machine, machine) || other.machine == machine));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_disks),const DeepCollectionEquality().hash(_nics),const DeepCollectionEquality().hash(_graphics),display,const DeepCollectionEquality().hash(_consoles),description,arch,machine);
}

@override
String toString() {
    return 'VirtGuestDetailReport(disks: $disks, nics: $nics, graphics: $graphics, display: $display, consoles: $consoles, description: $description, arch: $arch, machine: $machine)';
}


}

/// @nodoc
abstract mixin class _$VirtGuestDetailReportCopyWith<$Res> implements $VirtGuestDetailReportCopyWith<$Res> {
  factory _$VirtGuestDetailReportCopyWith(_VirtGuestDetailReport value, $Res Function(_VirtGuestDetailReport) _then) = __$VirtGuestDetailReportCopyWithImpl;
@override @useResult
$Res call({
 List<VirtDiskReport> disks, List<Nic> nics, List<Graphics> graphics, Display? display, List<ConsoleKind> consoles, String? description, String? arch, String? machine
});


@override $DisplayCopyWith<$Res>? get display;

}
/// @nodoc
class __$VirtGuestDetailReportCopyWithImpl<$Res>
    implements _$VirtGuestDetailReportCopyWith<$Res> {
  __$VirtGuestDetailReportCopyWithImpl(this._self, this._then);

  final _VirtGuestDetailReport _self;
  final $Res Function(_VirtGuestDetailReport) _then;

/// Create a copy of VirtGuestDetailReport
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? disks = null,Object? nics = null,Object? graphics = null,Object? display = freezed,Object? consoles = null,Object? description = freezed,Object? arch = freezed,Object? machine = freezed,}) {
  return _then(_VirtGuestDetailReport(
disks: null == disks ? _self._disks : disks // ignore: cast_nullable_to_non_nullable
as List<VirtDiskReport>,nics: null == nics ? _self._nics : nics // ignore: cast_nullable_to_non_nullable
as List<Nic>,graphics: null == graphics ? _self._graphics : graphics // ignore: cast_nullable_to_non_nullable
as List<Graphics>,display: freezed == display ? _self.display : display // ignore: cast_nullable_to_non_nullable
as Display?,consoles: null == consoles ? _self._consoles : consoles // ignore: cast_nullable_to_non_nullable
as List<ConsoleKind>,description: freezed == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String?,arch: freezed == arch ? _self.arch : arch // ignore: cast_nullable_to_non_nullable
as String?,machine: freezed == machine ? _self.machine : machine // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

/// Create a copy of VirtGuestDetailReport
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$DisplayCopyWith<$Res>? get display {
    if (_self.display == null) {
    return null;
  }

  return $DisplayCopyWith<$Res>(_self.display!, (value) {
    return _then(_self.copyWith(display: value));
  });
}
}

// dart format on
