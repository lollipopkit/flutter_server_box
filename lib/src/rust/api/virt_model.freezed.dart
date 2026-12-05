// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'virt_model.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$Backup {

 String get id; String get storage; String get node; int? get vmid; PlatformInt64? get createdAt; BigInt? get size; String? get format; String? get notes; bool get protected; String? get verification; GuestKind? get kind;
/// Create a copy of Backup
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BackupCopyWith<Backup> get copyWith => _$BackupCopyWithImpl<Backup>(this as Backup, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as Backup;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Backup&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.storage, _this.storage) || other.storage == _this.storage)&&(identical(other.node, _this.node) || other.node == _this.node)&&(identical(other.vmid, _this.vmid) || other.vmid == _this.vmid)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&(identical(other.size, _this.size) || other.size == _this.size)&&(identical(other.format, _this.format) || other.format == _this.format)&&(identical(other.notes, _this.notes) || other.notes == _this.notes)&&(identical(other.protected, _this.protected) || other.protected == _this.protected)&&(identical(other.verification, _this.verification) || other.verification == _this.verification)&&(identical(other.kind, _this.kind) || other.kind == _this.kind));
}


@override
int get hashCode {
  final _this = this as Backup;
  return Object.hash(runtimeType,_this.id,_this.storage,_this.node,_this.vmid,_this.createdAt,_this.size,_this.format,_this.notes,_this.protected,_this.verification,_this.kind);
}

@override
String toString() {
  final _this = this as Backup;
  return 'Backup(id: ${_this.id}, storage: ${_this.storage}, node: ${_this.node}, vmid: ${_this.vmid}, createdAt: ${_this.createdAt}, size: ${_this.size}, format: ${_this.format}, notes: ${_this.notes}, protected: ${_this.protected}, verification: ${_this.verification}, kind: ${_this.kind})';
}


}

/// @nodoc
abstract mixin class $BackupCopyWith<$Res>  {
  factory $BackupCopyWith(Backup value, $Res Function(Backup) _then) = _$BackupCopyWithImpl;
@useResult
$Res call({
 String id, String storage, String node, int? vmid, PlatformInt64? createdAt, BigInt? size, String? format, String? notes, bool protected, String? verification, GuestKind? kind
});




}
/// @nodoc
class _$BackupCopyWithImpl<$Res>
    implements $BackupCopyWith<$Res> {
  _$BackupCopyWithImpl(this._self, this._then);

  final Backup _self;
  final $Res Function(Backup) _then;

/// Create a copy of Backup
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? storage = null,Object? node = null,Object? vmid = freezed,Object? createdAt = freezed,Object? size = freezed,Object? format = freezed,Object? notes = freezed,Object? protected = null,Object? verification = freezed,Object? kind = freezed,}) {
  return _then(Backup(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,storage: null == storage ? _self.storage : storage // ignore: cast_nullable_to_non_nullable
as String,node: null == node ? _self.node : node // ignore: cast_nullable_to_non_nullable
as String,vmid: freezed == vmid ? _self.vmid : vmid // ignore: cast_nullable_to_non_nullable
as int?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as PlatformInt64?,size: freezed == size ? _self.size : size // ignore: cast_nullable_to_non_nullable
as BigInt?,format: freezed == format ? _self.format : format // ignore: cast_nullable_to_non_nullable
as String?,notes: freezed == notes ? _self.notes : notes // ignore: cast_nullable_to_non_nullable
as String?,protected: null == protected ? _self.protected : protected // ignore: cast_nullable_to_non_nullable
as bool,verification: freezed == verification ? _self.verification : verification // ignore: cast_nullable_to_non_nullable
as String?,kind: freezed == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as GuestKind?,
  ));
}

}


/// Adds pattern-matching-related methods to [Backup].
extension BackupPatterns on Backup {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Backup value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Backup() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Backup value)  $default,){
final _that = this;
switch (_that) {
case _Backup():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Backup value)?  $default,){
final _that = this;
switch (_that) {
case _Backup() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String storage,  String node,  int? vmid,  PlatformInt64? createdAt,  BigInt? size,  String? format,  String? notes,  bool protected,  String? verification,  GuestKind? kind)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Backup() when $default != null:
return $default(_that.id,_that.storage,_that.node,_that.vmid,_that.createdAt,_that.size,_that.format,_that.notes,_that.protected,_that.verification,_that.kind);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String storage,  String node,  int? vmid,  PlatformInt64? createdAt,  BigInt? size,  String? format,  String? notes,  bool protected,  String? verification,  GuestKind? kind)  $default,) {final _that = this;
switch (_that) {
case _Backup():
return $default(_that.id,_that.storage,_that.node,_that.vmid,_that.createdAt,_that.size,_that.format,_that.notes,_that.protected,_that.verification,_that.kind);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String storage,  String node,  int? vmid,  PlatformInt64? createdAt,  BigInt? size,  String? format,  String? notes,  bool protected,  String? verification,  GuestKind? kind)?  $default,) {final _that = this;
switch (_that) {
case _Backup() when $default != null:
return $default(_that.id,_that.storage,_that.node,_that.vmid,_that.createdAt,_that.size,_that.format,_that.notes,_that.protected,_that.verification,_that.kind);case _:
  return null;

}
}

}

/// @nodoc


class _Backup implements Backup {
  const _Backup({required this.id, required this.storage, required this.node, this.vmid, this.createdAt, this.size, this.format, this.notes, this.protected = false, this.verification, this.kind});
  

@override final  String id;
@override final  String storage;
@override final  String node;
@override final  int? vmid;
@override final  PlatformInt64? createdAt;
@override final  BigInt? size;
@override final  String? format;
@override final  String? notes;
@override@JsonKey() final  bool protected;
@override final  String? verification;
@override final  GuestKind? kind;

/// Create a copy of Backup
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BackupCopyWith<_Backup> get copyWith => __$BackupCopyWithImpl<_Backup>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Backup&&(identical(other.id, id) || other.id == id)&&(identical(other.storage, storage) || other.storage == storage)&&(identical(other.node, node) || other.node == node)&&(identical(other.vmid, vmid) || other.vmid == vmid)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.size, size) || other.size == size)&&(identical(other.format, format) || other.format == format)&&(identical(other.notes, notes) || other.notes == notes)&&(identical(other.protected, protected) || other.protected == protected)&&(identical(other.verification, verification) || other.verification == verification)&&(identical(other.kind, kind) || other.kind == kind));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,storage,node,vmid,createdAt,size,format,notes,protected,verification,kind);
}

@override
String toString() {
    return 'Backup(id: $id, storage: $storage, node: $node, vmid: $vmid, createdAt: $createdAt, size: $size, format: $format, notes: $notes, protected: $protected, verification: $verification, kind: $kind)';
}


}

/// @nodoc
abstract mixin class _$BackupCopyWith<$Res> implements $BackupCopyWith<$Res> {
  factory _$BackupCopyWith(_Backup value, $Res Function(_Backup) _then) = __$BackupCopyWithImpl;
@override @useResult
$Res call({
 String id, String storage, String node, int? vmid, PlatformInt64? createdAt, BigInt? size, String? format, String? notes, bool protected, String? verification, GuestKind? kind
});




}
/// @nodoc
class __$BackupCopyWithImpl<$Res>
    implements _$BackupCopyWith<$Res> {
  __$BackupCopyWithImpl(this._self, this._then);

  final _Backup _self;
  final $Res Function(_Backup) _then;

/// Create a copy of Backup
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? storage = null,Object? node = null,Object? vmid = freezed,Object? createdAt = freezed,Object? size = freezed,Object? format = freezed,Object? notes = freezed,Object? protected = null,Object? verification = freezed,Object? kind = freezed,}) {
  return _then(_Backup(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,storage: null == storage ? _self.storage : storage // ignore: cast_nullable_to_non_nullable
as String,node: null == node ? _self.node : node // ignore: cast_nullable_to_non_nullable
as String,vmid: freezed == vmid ? _self.vmid : vmid // ignore: cast_nullable_to_non_nullable
as int?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as PlatformInt64?,size: freezed == size ? _self.size : size // ignore: cast_nullable_to_non_nullable
as BigInt?,format: freezed == format ? _self.format : format // ignore: cast_nullable_to_non_nullable
as String?,notes: freezed == notes ? _self.notes : notes // ignore: cast_nullable_to_non_nullable
as String?,protected: null == protected ? _self.protected : protected // ignore: cast_nullable_to_non_nullable
as bool,verification: freezed == verification ? _self.verification : verification // ignore: cast_nullable_to_non_nullable
as String?,kind: freezed == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as GuestKind?,
  ));
}


}

/// @nodoc
mixin _$Detail {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is Detail);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'Detail()';
}


}

/// @nodoc
class $DetailCopyWith<$Res>  {
$DetailCopyWith(Detail _, $Res Function(Detail) __);
}


/// Adds pattern-matching-related methods to [Detail].
extension DetailPatterns on Detail {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( Detail_NoUser value)?  noUser,TResult Function( Detail_PasswordRequired value)?  passwordRequired,TResult Function( Detail_TokenIncomplete value)?  tokenIncomplete,TResult Function( Detail_OtpRequired value)?  otpRequired,TResult Function( Detail_OtpEmpty value)?  otpEmpty,TResult Function( Detail_OtpRejected value)?  otpRejected,TResult Function( Detail_InvalidBody value)?  invalidBody,TResult Function( Detail_InvalidData value)?  invalidData,TResult Function( Detail_MissingTicket value)?  missingTicket,TResult Function( Detail_NoPrivileges value)?  noPrivileges,TResult Function( Detail_NotOffered value)?  notOffered,TResult Function( Detail_TaskStillRunning value)?  taskStillRunning,TResult Function( Detail_CertNotPresented value)?  certNotPresented,TResult Function( Detail_NeedsPrivilege value)?  needsPrivilege,TResult Function( Detail_Refused value)?  refused,TResult Function( Detail_CreateRefused value)?  createRefused,TResult Function( Detail_HardwareRefused value)?  hardwareRefused,TResult Function( Detail_BackupRefused value)?  backupRefused,TResult Function( Detail_ApplyTouchesManagement value)?  applyTouchesManagement,TResult Function( Detail_ApplyUnreadable value)?  applyUnreadable,required TResult orElse(),}){
final _that = this;
switch (_that) {
case Detail_NoUser() when noUser != null:
return noUser(_that);case Detail_PasswordRequired() when passwordRequired != null:
return passwordRequired(_that);case Detail_TokenIncomplete() when tokenIncomplete != null:
return tokenIncomplete(_that);case Detail_OtpRequired() when otpRequired != null:
return otpRequired(_that);case Detail_OtpEmpty() when otpEmpty != null:
return otpEmpty(_that);case Detail_OtpRejected() when otpRejected != null:
return otpRejected(_that);case Detail_InvalidBody() when invalidBody != null:
return invalidBody(_that);case Detail_InvalidData() when invalidData != null:
return invalidData(_that);case Detail_MissingTicket() when missingTicket != null:
return missingTicket(_that);case Detail_NoPrivileges() when noPrivileges != null:
return noPrivileges(_that);case Detail_NotOffered() when notOffered != null:
return notOffered(_that);case Detail_TaskStillRunning() when taskStillRunning != null:
return taskStillRunning(_that);case Detail_CertNotPresented() when certNotPresented != null:
return certNotPresented(_that);case Detail_NeedsPrivilege() when needsPrivilege != null:
return needsPrivilege(_that);case Detail_Refused() when refused != null:
return refused(_that);case Detail_CreateRefused() when createRefused != null:
return createRefused(_that);case Detail_HardwareRefused() when hardwareRefused != null:
return hardwareRefused(_that);case Detail_BackupRefused() when backupRefused != null:
return backupRefused(_that);case Detail_ApplyTouchesManagement() when applyTouchesManagement != null:
return applyTouchesManagement(_that);case Detail_ApplyUnreadable() when applyUnreadable != null:
return applyUnreadable(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( Detail_NoUser value)  noUser,required TResult Function( Detail_PasswordRequired value)  passwordRequired,required TResult Function( Detail_TokenIncomplete value)  tokenIncomplete,required TResult Function( Detail_OtpRequired value)  otpRequired,required TResult Function( Detail_OtpEmpty value)  otpEmpty,required TResult Function( Detail_OtpRejected value)  otpRejected,required TResult Function( Detail_InvalidBody value)  invalidBody,required TResult Function( Detail_InvalidData value)  invalidData,required TResult Function( Detail_MissingTicket value)  missingTicket,required TResult Function( Detail_NoPrivileges value)  noPrivileges,required TResult Function( Detail_NotOffered value)  notOffered,required TResult Function( Detail_TaskStillRunning value)  taskStillRunning,required TResult Function( Detail_CertNotPresented value)  certNotPresented,required TResult Function( Detail_NeedsPrivilege value)  needsPrivilege,required TResult Function( Detail_Refused value)  refused,required TResult Function( Detail_CreateRefused value)  createRefused,required TResult Function( Detail_HardwareRefused value)  hardwareRefused,required TResult Function( Detail_BackupRefused value)  backupRefused,required TResult Function( Detail_ApplyTouchesManagement value)  applyTouchesManagement,required TResult Function( Detail_ApplyUnreadable value)  applyUnreadable,}){
final _that = this;
switch (_that) {
case Detail_NoUser():
return noUser(_that);case Detail_PasswordRequired():
return passwordRequired(_that);case Detail_TokenIncomplete():
return tokenIncomplete(_that);case Detail_OtpRequired():
return otpRequired(_that);case Detail_OtpEmpty():
return otpEmpty(_that);case Detail_OtpRejected():
return otpRejected(_that);case Detail_InvalidBody():
return invalidBody(_that);case Detail_InvalidData():
return invalidData(_that);case Detail_MissingTicket():
return missingTicket(_that);case Detail_NoPrivileges():
return noPrivileges(_that);case Detail_NotOffered():
return notOffered(_that);case Detail_TaskStillRunning():
return taskStillRunning(_that);case Detail_CertNotPresented():
return certNotPresented(_that);case Detail_NeedsPrivilege():
return needsPrivilege(_that);case Detail_Refused():
return refused(_that);case Detail_CreateRefused():
return createRefused(_that);case Detail_HardwareRefused():
return hardwareRefused(_that);case Detail_BackupRefused():
return backupRefused(_that);case Detail_ApplyTouchesManagement():
return applyTouchesManagement(_that);case Detail_ApplyUnreadable():
return applyUnreadable(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( Detail_NoUser value)?  noUser,TResult? Function( Detail_PasswordRequired value)?  passwordRequired,TResult? Function( Detail_TokenIncomplete value)?  tokenIncomplete,TResult? Function( Detail_OtpRequired value)?  otpRequired,TResult? Function( Detail_OtpEmpty value)?  otpEmpty,TResult? Function( Detail_OtpRejected value)?  otpRejected,TResult? Function( Detail_InvalidBody value)?  invalidBody,TResult? Function( Detail_InvalidData value)?  invalidData,TResult? Function( Detail_MissingTicket value)?  missingTicket,TResult? Function( Detail_NoPrivileges value)?  noPrivileges,TResult? Function( Detail_NotOffered value)?  notOffered,TResult? Function( Detail_TaskStillRunning value)?  taskStillRunning,TResult? Function( Detail_CertNotPresented value)?  certNotPresented,TResult? Function( Detail_NeedsPrivilege value)?  needsPrivilege,TResult? Function( Detail_Refused value)?  refused,TResult? Function( Detail_CreateRefused value)?  createRefused,TResult? Function( Detail_HardwareRefused value)?  hardwareRefused,TResult? Function( Detail_BackupRefused value)?  backupRefused,TResult? Function( Detail_ApplyTouchesManagement value)?  applyTouchesManagement,TResult? Function( Detail_ApplyUnreadable value)?  applyUnreadable,}){
final _that = this;
switch (_that) {
case Detail_NoUser() when noUser != null:
return noUser(_that);case Detail_PasswordRequired() when passwordRequired != null:
return passwordRequired(_that);case Detail_TokenIncomplete() when tokenIncomplete != null:
return tokenIncomplete(_that);case Detail_OtpRequired() when otpRequired != null:
return otpRequired(_that);case Detail_OtpEmpty() when otpEmpty != null:
return otpEmpty(_that);case Detail_OtpRejected() when otpRejected != null:
return otpRejected(_that);case Detail_InvalidBody() when invalidBody != null:
return invalidBody(_that);case Detail_InvalidData() when invalidData != null:
return invalidData(_that);case Detail_MissingTicket() when missingTicket != null:
return missingTicket(_that);case Detail_NoPrivileges() when noPrivileges != null:
return noPrivileges(_that);case Detail_NotOffered() when notOffered != null:
return notOffered(_that);case Detail_TaskStillRunning() when taskStillRunning != null:
return taskStillRunning(_that);case Detail_CertNotPresented() when certNotPresented != null:
return certNotPresented(_that);case Detail_NeedsPrivilege() when needsPrivilege != null:
return needsPrivilege(_that);case Detail_Refused() when refused != null:
return refused(_that);case Detail_CreateRefused() when createRefused != null:
return createRefused(_that);case Detail_HardwareRefused() when hardwareRefused != null:
return hardwareRefused(_that);case Detail_BackupRefused() when backupRefused != null:
return backupRefused(_that);case Detail_ApplyTouchesManagement() when applyTouchesManagement != null:
return applyTouchesManagement(_that);case Detail_ApplyUnreadable() when applyUnreadable != null:
return applyUnreadable(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function()?  noUser,TResult Function()?  passwordRequired,TResult Function()?  tokenIncomplete,TResult Function()?  otpRequired,TResult Function()?  otpEmpty,TResult Function()?  otpRejected,TResult Function()?  invalidBody,TResult Function()?  invalidData,TResult Function()?  missingTicket,TResult Function( bool token,  String account,  String command)?  noPrivileges,TResult Function()?  notOffered,TResult Function( String node,  String upid,  BigInt minutes)?  taskStillRunning,TResult Function()?  certNotPresented,TResult Function( String account,  String privilege,  String path,  String command)?  needsPrivilege,TResult Function( ResourceIssue issue)?  refused,TResult Function( CreateIssue issue)?  createRefused,TResult Function( HwIssue issue)?  hardwareRefused,TResult Function( BackupIssue issue)?  backupRefused,TResult Function( List<String> ifaces)?  applyTouchesManagement,TResult Function()?  applyUnreadable,required TResult orElse(),}) {final _that = this;
switch (_that) {
case Detail_NoUser() when noUser != null:
return noUser();case Detail_PasswordRequired() when passwordRequired != null:
return passwordRequired();case Detail_TokenIncomplete() when tokenIncomplete != null:
return tokenIncomplete();case Detail_OtpRequired() when otpRequired != null:
return otpRequired();case Detail_OtpEmpty() when otpEmpty != null:
return otpEmpty();case Detail_OtpRejected() when otpRejected != null:
return otpRejected();case Detail_InvalidBody() when invalidBody != null:
return invalidBody();case Detail_InvalidData() when invalidData != null:
return invalidData();case Detail_MissingTicket() when missingTicket != null:
return missingTicket();case Detail_NoPrivileges() when noPrivileges != null:
return noPrivileges(_that.token,_that.account,_that.command);case Detail_NotOffered() when notOffered != null:
return notOffered();case Detail_TaskStillRunning() when taskStillRunning != null:
return taskStillRunning(_that.node,_that.upid,_that.minutes);case Detail_CertNotPresented() when certNotPresented != null:
return certNotPresented();case Detail_NeedsPrivilege() when needsPrivilege != null:
return needsPrivilege(_that.account,_that.privilege,_that.path,_that.command);case Detail_Refused() when refused != null:
return refused(_that.issue);case Detail_CreateRefused() when createRefused != null:
return createRefused(_that.issue);case Detail_HardwareRefused() when hardwareRefused != null:
return hardwareRefused(_that.issue);case Detail_BackupRefused() when backupRefused != null:
return backupRefused(_that.issue);case Detail_ApplyTouchesManagement() when applyTouchesManagement != null:
return applyTouchesManagement(_that.ifaces);case Detail_ApplyUnreadable() when applyUnreadable != null:
return applyUnreadable();case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function()  noUser,required TResult Function()  passwordRequired,required TResult Function()  tokenIncomplete,required TResult Function()  otpRequired,required TResult Function()  otpEmpty,required TResult Function()  otpRejected,required TResult Function()  invalidBody,required TResult Function()  invalidData,required TResult Function()  missingTicket,required TResult Function( bool token,  String account,  String command)  noPrivileges,required TResult Function()  notOffered,required TResult Function( String node,  String upid,  BigInt minutes)  taskStillRunning,required TResult Function()  certNotPresented,required TResult Function( String account,  String privilege,  String path,  String command)  needsPrivilege,required TResult Function( ResourceIssue issue)  refused,required TResult Function( CreateIssue issue)  createRefused,required TResult Function( HwIssue issue)  hardwareRefused,required TResult Function( BackupIssue issue)  backupRefused,required TResult Function( List<String> ifaces)  applyTouchesManagement,required TResult Function()  applyUnreadable,}) {final _that = this;
switch (_that) {
case Detail_NoUser():
return noUser();case Detail_PasswordRequired():
return passwordRequired();case Detail_TokenIncomplete():
return tokenIncomplete();case Detail_OtpRequired():
return otpRequired();case Detail_OtpEmpty():
return otpEmpty();case Detail_OtpRejected():
return otpRejected();case Detail_InvalidBody():
return invalidBody();case Detail_InvalidData():
return invalidData();case Detail_MissingTicket():
return missingTicket();case Detail_NoPrivileges():
return noPrivileges(_that.token,_that.account,_that.command);case Detail_NotOffered():
return notOffered();case Detail_TaskStillRunning():
return taskStillRunning(_that.node,_that.upid,_that.minutes);case Detail_CertNotPresented():
return certNotPresented();case Detail_NeedsPrivilege():
return needsPrivilege(_that.account,_that.privilege,_that.path,_that.command);case Detail_Refused():
return refused(_that.issue);case Detail_CreateRefused():
return createRefused(_that.issue);case Detail_HardwareRefused():
return hardwareRefused(_that.issue);case Detail_BackupRefused():
return backupRefused(_that.issue);case Detail_ApplyTouchesManagement():
return applyTouchesManagement(_that.ifaces);case Detail_ApplyUnreadable():
return applyUnreadable();}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function()?  noUser,TResult? Function()?  passwordRequired,TResult? Function()?  tokenIncomplete,TResult? Function()?  otpRequired,TResult? Function()?  otpEmpty,TResult? Function()?  otpRejected,TResult? Function()?  invalidBody,TResult? Function()?  invalidData,TResult? Function()?  missingTicket,TResult? Function( bool token,  String account,  String command)?  noPrivileges,TResult? Function()?  notOffered,TResult? Function( String node,  String upid,  BigInt minutes)?  taskStillRunning,TResult? Function()?  certNotPresented,TResult? Function( String account,  String privilege,  String path,  String command)?  needsPrivilege,TResult? Function( ResourceIssue issue)?  refused,TResult? Function( CreateIssue issue)?  createRefused,TResult? Function( HwIssue issue)?  hardwareRefused,TResult? Function( BackupIssue issue)?  backupRefused,TResult? Function( List<String> ifaces)?  applyTouchesManagement,TResult? Function()?  applyUnreadable,}) {final _that = this;
switch (_that) {
case Detail_NoUser() when noUser != null:
return noUser();case Detail_PasswordRequired() when passwordRequired != null:
return passwordRequired();case Detail_TokenIncomplete() when tokenIncomplete != null:
return tokenIncomplete();case Detail_OtpRequired() when otpRequired != null:
return otpRequired();case Detail_OtpEmpty() when otpEmpty != null:
return otpEmpty();case Detail_OtpRejected() when otpRejected != null:
return otpRejected();case Detail_InvalidBody() when invalidBody != null:
return invalidBody();case Detail_InvalidData() when invalidData != null:
return invalidData();case Detail_MissingTicket() when missingTicket != null:
return missingTicket();case Detail_NoPrivileges() when noPrivileges != null:
return noPrivileges(_that.token,_that.account,_that.command);case Detail_NotOffered() when notOffered != null:
return notOffered();case Detail_TaskStillRunning() when taskStillRunning != null:
return taskStillRunning(_that.node,_that.upid,_that.minutes);case Detail_CertNotPresented() when certNotPresented != null:
return certNotPresented();case Detail_NeedsPrivilege() when needsPrivilege != null:
return needsPrivilege(_that.account,_that.privilege,_that.path,_that.command);case Detail_Refused() when refused != null:
return refused(_that.issue);case Detail_CreateRefused() when createRefused != null:
return createRefused(_that.issue);case Detail_HardwareRefused() when hardwareRefused != null:
return hardwareRefused(_that.issue);case Detail_BackupRefused() when backupRefused != null:
return backupRefused(_that.issue);case Detail_ApplyTouchesManagement() when applyTouchesManagement != null:
return applyTouchesManagement(_that.ifaces);case Detail_ApplyUnreadable() when applyUnreadable != null:
return applyUnreadable();case _:
  return null;

}
}

}

/// @nodoc


class Detail_NoUser extends Detail {
  const Detail_NoUser(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is Detail_NoUser);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'Detail.noUser()';
}


}




/// @nodoc


class Detail_PasswordRequired extends Detail {
  const Detail_PasswordRequired(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is Detail_PasswordRequired);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'Detail.passwordRequired()';
}


}




/// @nodoc


class Detail_TokenIncomplete extends Detail {
  const Detail_TokenIncomplete(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is Detail_TokenIncomplete);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'Detail.tokenIncomplete()';
}


}




/// @nodoc


class Detail_OtpRequired extends Detail {
  const Detail_OtpRequired(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is Detail_OtpRequired);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'Detail.otpRequired()';
}


}




/// @nodoc


class Detail_OtpEmpty extends Detail {
  const Detail_OtpEmpty(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is Detail_OtpEmpty);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'Detail.otpEmpty()';
}


}




/// @nodoc


class Detail_OtpRejected extends Detail {
  const Detail_OtpRejected(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is Detail_OtpRejected);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'Detail.otpRejected()';
}


}




/// @nodoc


class Detail_InvalidBody extends Detail {
  const Detail_InvalidBody(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is Detail_InvalidBody);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'Detail.invalidBody()';
}


}




/// @nodoc


class Detail_InvalidData extends Detail {
  const Detail_InvalidData(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is Detail_InvalidData);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'Detail.invalidData()';
}


}




/// @nodoc


class Detail_MissingTicket extends Detail {
  const Detail_MissingTicket(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is Detail_MissingTicket);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'Detail.missingTicket()';
}


}




/// @nodoc


class Detail_NoPrivileges extends Detail {
  const Detail_NoPrivileges({required this.token, required this.account, required this.command}): super._();
  

 final  bool token;
 final  String account;
 final  String command;

/// Create a copy of Detail
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$Detail_NoPrivilegesCopyWith<Detail_NoPrivileges> get copyWith => _$Detail_NoPrivilegesCopyWithImpl<Detail_NoPrivileges>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is Detail_NoPrivileges&&(identical(other.token, token) || other.token == token)&&(identical(other.account, account) || other.account == account)&&(identical(other.command, command) || other.command == command));
}


@override
int get hashCode {
    return Object.hash(runtimeType,token,account,command);
}

@override
String toString() {
    return 'Detail.noPrivileges(token: $token, account: $account, command: $command)';
}


}

/// @nodoc
abstract mixin class $Detail_NoPrivilegesCopyWith<$Res> implements $DetailCopyWith<$Res> {
  factory $Detail_NoPrivilegesCopyWith(Detail_NoPrivileges value, $Res Function(Detail_NoPrivileges) _then) = _$Detail_NoPrivilegesCopyWithImpl;
@useResult
$Res call({
 bool token, String account, String command
});




}
/// @nodoc
class _$Detail_NoPrivilegesCopyWithImpl<$Res>
    implements $Detail_NoPrivilegesCopyWith<$Res> {
  _$Detail_NoPrivilegesCopyWithImpl(this._self, this._then);

  final Detail_NoPrivileges _self;
  final $Res Function(Detail_NoPrivileges) _then;

/// Create a copy of Detail
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? token = null,Object? account = null,Object? command = null,}) {
  return _then(Detail_NoPrivileges(
token: null == token ? _self.token : token // ignore: cast_nullable_to_non_nullable
as bool,account: null == account ? _self.account : account // ignore: cast_nullable_to_non_nullable
as String,command: null == command ? _self.command : command // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class Detail_NotOffered extends Detail {
  const Detail_NotOffered(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is Detail_NotOffered);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'Detail.notOffered()';
}


}




/// @nodoc


class Detail_TaskStillRunning extends Detail {
  const Detail_TaskStillRunning({required this.node, required this.upid, required this.minutes}): super._();
  

 final  String node;
 final  String upid;
 final  BigInt minutes;

/// Create a copy of Detail
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$Detail_TaskStillRunningCopyWith<Detail_TaskStillRunning> get copyWith => _$Detail_TaskStillRunningCopyWithImpl<Detail_TaskStillRunning>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is Detail_TaskStillRunning&&(identical(other.node, node) || other.node == node)&&(identical(other.upid, upid) || other.upid == upid)&&(identical(other.minutes, minutes) || other.minutes == minutes));
}


@override
int get hashCode {
    return Object.hash(runtimeType,node,upid,minutes);
}

@override
String toString() {
    return 'Detail.taskStillRunning(node: $node, upid: $upid, minutes: $minutes)';
}


}

/// @nodoc
abstract mixin class $Detail_TaskStillRunningCopyWith<$Res> implements $DetailCopyWith<$Res> {
  factory $Detail_TaskStillRunningCopyWith(Detail_TaskStillRunning value, $Res Function(Detail_TaskStillRunning) _then) = _$Detail_TaskStillRunningCopyWithImpl;
@useResult
$Res call({
 String node, String upid, BigInt minutes
});




}
/// @nodoc
class _$Detail_TaskStillRunningCopyWithImpl<$Res>
    implements $Detail_TaskStillRunningCopyWith<$Res> {
  _$Detail_TaskStillRunningCopyWithImpl(this._self, this._then);

  final Detail_TaskStillRunning _self;
  final $Res Function(Detail_TaskStillRunning) _then;

/// Create a copy of Detail
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? node = null,Object? upid = null,Object? minutes = null,}) {
  return _then(Detail_TaskStillRunning(
node: null == node ? _self.node : node // ignore: cast_nullable_to_non_nullable
as String,upid: null == upid ? _self.upid : upid // ignore: cast_nullable_to_non_nullable
as String,minutes: null == minutes ? _self.minutes : minutes // ignore: cast_nullable_to_non_nullable
as BigInt,
  ));
}


}

/// @nodoc


class Detail_CertNotPresented extends Detail {
  const Detail_CertNotPresented(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is Detail_CertNotPresented);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'Detail.certNotPresented()';
}


}




/// @nodoc


class Detail_NeedsPrivilege extends Detail {
  const Detail_NeedsPrivilege({required this.account, required this.privilege, required this.path, required this.command}): super._();
  

 final  String account;
 final  String privilege;
 final  String path;
 final  String command;

/// Create a copy of Detail
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$Detail_NeedsPrivilegeCopyWith<Detail_NeedsPrivilege> get copyWith => _$Detail_NeedsPrivilegeCopyWithImpl<Detail_NeedsPrivilege>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is Detail_NeedsPrivilege&&(identical(other.account, account) || other.account == account)&&(identical(other.privilege, privilege) || other.privilege == privilege)&&(identical(other.path, path) || other.path == path)&&(identical(other.command, command) || other.command == command));
}


@override
int get hashCode {
    return Object.hash(runtimeType,account,privilege,path,command);
}

@override
String toString() {
    return 'Detail.needsPrivilege(account: $account, privilege: $privilege, path: $path, command: $command)';
}


}

/// @nodoc
abstract mixin class $Detail_NeedsPrivilegeCopyWith<$Res> implements $DetailCopyWith<$Res> {
  factory $Detail_NeedsPrivilegeCopyWith(Detail_NeedsPrivilege value, $Res Function(Detail_NeedsPrivilege) _then) = _$Detail_NeedsPrivilegeCopyWithImpl;
@useResult
$Res call({
 String account, String privilege, String path, String command
});




}
/// @nodoc
class _$Detail_NeedsPrivilegeCopyWithImpl<$Res>
    implements $Detail_NeedsPrivilegeCopyWith<$Res> {
  _$Detail_NeedsPrivilegeCopyWithImpl(this._self, this._then);

  final Detail_NeedsPrivilege _self;
  final $Res Function(Detail_NeedsPrivilege) _then;

/// Create a copy of Detail
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? account = null,Object? privilege = null,Object? path = null,Object? command = null,}) {
  return _then(Detail_NeedsPrivilege(
account: null == account ? _self.account : account // ignore: cast_nullable_to_non_nullable
as String,privilege: null == privilege ? _self.privilege : privilege // ignore: cast_nullable_to_non_nullable
as String,path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,command: null == command ? _self.command : command // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class Detail_Refused extends Detail {
  const Detail_Refused({required this.issue}): super._();
  

 final  ResourceIssue issue;

/// Create a copy of Detail
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$Detail_RefusedCopyWith<Detail_Refused> get copyWith => _$Detail_RefusedCopyWithImpl<Detail_Refused>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is Detail_Refused&&(identical(other.issue, issue) || other.issue == issue));
}


@override
int get hashCode {
    return Object.hash(runtimeType,issue);
}

@override
String toString() {
    return 'Detail.refused(issue: $issue)';
}


}

/// @nodoc
abstract mixin class $Detail_RefusedCopyWith<$Res> implements $DetailCopyWith<$Res> {
  factory $Detail_RefusedCopyWith(Detail_Refused value, $Res Function(Detail_Refused) _then) = _$Detail_RefusedCopyWithImpl;
@useResult
$Res call({
 ResourceIssue issue
});




}
/// @nodoc
class _$Detail_RefusedCopyWithImpl<$Res>
    implements $Detail_RefusedCopyWith<$Res> {
  _$Detail_RefusedCopyWithImpl(this._self, this._then);

  final Detail_Refused _self;
  final $Res Function(Detail_Refused) _then;

/// Create a copy of Detail
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? issue = null,}) {
  return _then(Detail_Refused(
issue: null == issue ? _self.issue : issue // ignore: cast_nullable_to_non_nullable
as ResourceIssue,
  ));
}


}

/// @nodoc


class Detail_CreateRefused extends Detail {
  const Detail_CreateRefused({required this.issue}): super._();
  

 final  CreateIssue issue;

/// Create a copy of Detail
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$Detail_CreateRefusedCopyWith<Detail_CreateRefused> get copyWith => _$Detail_CreateRefusedCopyWithImpl<Detail_CreateRefused>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is Detail_CreateRefused&&(identical(other.issue, issue) || other.issue == issue));
}


@override
int get hashCode {
    return Object.hash(runtimeType,issue);
}

@override
String toString() {
    return 'Detail.createRefused(issue: $issue)';
}


}

/// @nodoc
abstract mixin class $Detail_CreateRefusedCopyWith<$Res> implements $DetailCopyWith<$Res> {
  factory $Detail_CreateRefusedCopyWith(Detail_CreateRefused value, $Res Function(Detail_CreateRefused) _then) = _$Detail_CreateRefusedCopyWithImpl;
@useResult
$Res call({
 CreateIssue issue
});




}
/// @nodoc
class _$Detail_CreateRefusedCopyWithImpl<$Res>
    implements $Detail_CreateRefusedCopyWith<$Res> {
  _$Detail_CreateRefusedCopyWithImpl(this._self, this._then);

  final Detail_CreateRefused _self;
  final $Res Function(Detail_CreateRefused) _then;

/// Create a copy of Detail
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? issue = null,}) {
  return _then(Detail_CreateRefused(
issue: null == issue ? _self.issue : issue // ignore: cast_nullable_to_non_nullable
as CreateIssue,
  ));
}


}

/// @nodoc


class Detail_HardwareRefused extends Detail {
  const Detail_HardwareRefused({required this.issue}): super._();
  

 final  HwIssue issue;

/// Create a copy of Detail
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$Detail_HardwareRefusedCopyWith<Detail_HardwareRefused> get copyWith => _$Detail_HardwareRefusedCopyWithImpl<Detail_HardwareRefused>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is Detail_HardwareRefused&&(identical(other.issue, issue) || other.issue == issue));
}


@override
int get hashCode {
    return Object.hash(runtimeType,issue);
}

@override
String toString() {
    return 'Detail.hardwareRefused(issue: $issue)';
}


}

/// @nodoc
abstract mixin class $Detail_HardwareRefusedCopyWith<$Res> implements $DetailCopyWith<$Res> {
  factory $Detail_HardwareRefusedCopyWith(Detail_HardwareRefused value, $Res Function(Detail_HardwareRefused) _then) = _$Detail_HardwareRefusedCopyWithImpl;
@useResult
$Res call({
 HwIssue issue
});




}
/// @nodoc
class _$Detail_HardwareRefusedCopyWithImpl<$Res>
    implements $Detail_HardwareRefusedCopyWith<$Res> {
  _$Detail_HardwareRefusedCopyWithImpl(this._self, this._then);

  final Detail_HardwareRefused _self;
  final $Res Function(Detail_HardwareRefused) _then;

/// Create a copy of Detail
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? issue = null,}) {
  return _then(Detail_HardwareRefused(
issue: null == issue ? _self.issue : issue // ignore: cast_nullable_to_non_nullable
as HwIssue,
  ));
}


}

/// @nodoc


class Detail_BackupRefused extends Detail {
  const Detail_BackupRefused({required this.issue}): super._();
  

 final  BackupIssue issue;

/// Create a copy of Detail
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$Detail_BackupRefusedCopyWith<Detail_BackupRefused> get copyWith => _$Detail_BackupRefusedCopyWithImpl<Detail_BackupRefused>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is Detail_BackupRefused&&(identical(other.issue, issue) || other.issue == issue));
}


@override
int get hashCode {
    return Object.hash(runtimeType,issue);
}

@override
String toString() {
    return 'Detail.backupRefused(issue: $issue)';
}


}

/// @nodoc
abstract mixin class $Detail_BackupRefusedCopyWith<$Res> implements $DetailCopyWith<$Res> {
  factory $Detail_BackupRefusedCopyWith(Detail_BackupRefused value, $Res Function(Detail_BackupRefused) _then) = _$Detail_BackupRefusedCopyWithImpl;
@useResult
$Res call({
 BackupIssue issue
});




}
/// @nodoc
class _$Detail_BackupRefusedCopyWithImpl<$Res>
    implements $Detail_BackupRefusedCopyWith<$Res> {
  _$Detail_BackupRefusedCopyWithImpl(this._self, this._then);

  final Detail_BackupRefused _self;
  final $Res Function(Detail_BackupRefused) _then;

/// Create a copy of Detail
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? issue = null,}) {
  return _then(Detail_BackupRefused(
issue: null == issue ? _self.issue : issue // ignore: cast_nullable_to_non_nullable
as BackupIssue,
  ));
}


}

/// @nodoc


class Detail_ApplyTouchesManagement extends Detail {
  const Detail_ApplyTouchesManagement({required  List<String> ifaces}): _ifaces = ifaces,super._();
  

 final  List<String> _ifaces;
 List<String> get ifaces {
  if (_ifaces is EqualUnmodifiableListView) return _ifaces;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_ifaces);
}


/// Create a copy of Detail
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$Detail_ApplyTouchesManagementCopyWith<Detail_ApplyTouchesManagement> get copyWith => _$Detail_ApplyTouchesManagementCopyWithImpl<Detail_ApplyTouchesManagement>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is Detail_ApplyTouchesManagement&&const DeepCollectionEquality().equals(other.ifaces, _ifaces));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_ifaces));
}

@override
String toString() {
    return 'Detail.applyTouchesManagement(ifaces: $ifaces)';
}


}

/// @nodoc
abstract mixin class $Detail_ApplyTouchesManagementCopyWith<$Res> implements $DetailCopyWith<$Res> {
  factory $Detail_ApplyTouchesManagementCopyWith(Detail_ApplyTouchesManagement value, $Res Function(Detail_ApplyTouchesManagement) _then) = _$Detail_ApplyTouchesManagementCopyWithImpl;
@useResult
$Res call({
 List<String> ifaces
});




}
/// @nodoc
class _$Detail_ApplyTouchesManagementCopyWithImpl<$Res>
    implements $Detail_ApplyTouchesManagementCopyWith<$Res> {
  _$Detail_ApplyTouchesManagementCopyWithImpl(this._self, this._then);

  final Detail_ApplyTouchesManagement _self;
  final $Res Function(Detail_ApplyTouchesManagement) _then;

/// Create a copy of Detail
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? ifaces = null,}) {
  return _then(Detail_ApplyTouchesManagement(
ifaces: null == ifaces ? _self._ifaces : ifaces // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}

/// @nodoc


class Detail_ApplyUnreadable extends Detail {
  const Detail_ApplyUnreadable(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is Detail_ApplyUnreadable);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'Detail.applyUnreadable()';
}


}




/// @nodoc
mixin _$HwChange {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is HwChange);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'HwChange()';
}


}

/// @nodoc
class $HwChangeCopyWith<$Res>  {
$HwChangeCopyWith(HwChange _, $Res Function(HwChange) __);
}


/// Adds pattern-matching-related methods to [HwChange].
extension HwChangePatterns on HwChange {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( HwChange_SetCpu value)?  setCpu,TResult Function( HwChange_SetMemory value)?  setMemory,TResult Function( HwChange_GrowDisk value)?  growDisk,TResult Function( HwChange_AddDisk value)?  addDisk,TResult Function( HwChange_AttachVolume value)?  attachVolume,TResult Function( HwChange_RemoveDisk value)?  removeDisk,TResult Function( HwChange_AddCdrom value)?  addCdrom,TResult Function( HwChange_SetMedia value)?  setMedia,TResult Function( HwChange_AddNic value)?  addNic,TResult Function( HwChange_RemoveNic value)?  removeNic,TResult Function( HwChange_UpdateNic value)?  updateNic,TResult Function( HwChange_SetBoot value)?  setBoot,TResult Function( HwChange_SetAutostart value)?  setAutostart,TResult Function( HwChange_SetName value)?  setName,TResult Function( HwChange_SetDescription value)?  setDescription,TResult Function( HwChange_SetProtection value)?  setProtection,TResult Function( HwChange_UpdateDisk value)?  updateDisk,TResult Function( HwChange_SetNicHardware value)?  setNicHardware,TResult Function( HwChange_SetFirmware value)?  setFirmware,TResult Function( HwChange_SetDisplay value)?  setDisplay,TResult Function( HwChange_AddDevice value)?  addDevice,TResult Function( HwChange_RemoveDevice value)?  removeDevice,TResult Function( HwChange_Revert value)?  revert,required TResult orElse(),}){
final _that = this;
switch (_that) {
case HwChange_SetCpu() when setCpu != null:
return setCpu(_that);case HwChange_SetMemory() when setMemory != null:
return setMemory(_that);case HwChange_GrowDisk() when growDisk != null:
return growDisk(_that);case HwChange_AddDisk() when addDisk != null:
return addDisk(_that);case HwChange_AttachVolume() when attachVolume != null:
return attachVolume(_that);case HwChange_RemoveDisk() when removeDisk != null:
return removeDisk(_that);case HwChange_AddCdrom() when addCdrom != null:
return addCdrom(_that);case HwChange_SetMedia() when setMedia != null:
return setMedia(_that);case HwChange_AddNic() when addNic != null:
return addNic(_that);case HwChange_RemoveNic() when removeNic != null:
return removeNic(_that);case HwChange_UpdateNic() when updateNic != null:
return updateNic(_that);case HwChange_SetBoot() when setBoot != null:
return setBoot(_that);case HwChange_SetAutostart() when setAutostart != null:
return setAutostart(_that);case HwChange_SetName() when setName != null:
return setName(_that);case HwChange_SetDescription() when setDescription != null:
return setDescription(_that);case HwChange_SetProtection() when setProtection != null:
return setProtection(_that);case HwChange_UpdateDisk() when updateDisk != null:
return updateDisk(_that);case HwChange_SetNicHardware() when setNicHardware != null:
return setNicHardware(_that);case HwChange_SetFirmware() when setFirmware != null:
return setFirmware(_that);case HwChange_SetDisplay() when setDisplay != null:
return setDisplay(_that);case HwChange_AddDevice() when addDevice != null:
return addDevice(_that);case HwChange_RemoveDevice() when removeDevice != null:
return removeDevice(_that);case HwChange_Revert() when revert != null:
return revert(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( HwChange_SetCpu value)  setCpu,required TResult Function( HwChange_SetMemory value)  setMemory,required TResult Function( HwChange_GrowDisk value)  growDisk,required TResult Function( HwChange_AddDisk value)  addDisk,required TResult Function( HwChange_AttachVolume value)  attachVolume,required TResult Function( HwChange_RemoveDisk value)  removeDisk,required TResult Function( HwChange_AddCdrom value)  addCdrom,required TResult Function( HwChange_SetMedia value)  setMedia,required TResult Function( HwChange_AddNic value)  addNic,required TResult Function( HwChange_RemoveNic value)  removeNic,required TResult Function( HwChange_UpdateNic value)  updateNic,required TResult Function( HwChange_SetBoot value)  setBoot,required TResult Function( HwChange_SetAutostart value)  setAutostart,required TResult Function( HwChange_SetName value)  setName,required TResult Function( HwChange_SetDescription value)  setDescription,required TResult Function( HwChange_SetProtection value)  setProtection,required TResult Function( HwChange_UpdateDisk value)  updateDisk,required TResult Function( HwChange_SetNicHardware value)  setNicHardware,required TResult Function( HwChange_SetFirmware value)  setFirmware,required TResult Function( HwChange_SetDisplay value)  setDisplay,required TResult Function( HwChange_AddDevice value)  addDevice,required TResult Function( HwChange_RemoveDevice value)  removeDevice,required TResult Function( HwChange_Revert value)  revert,}){
final _that = this;
switch (_that) {
case HwChange_SetCpu():
return setCpu(_that);case HwChange_SetMemory():
return setMemory(_that);case HwChange_GrowDisk():
return growDisk(_that);case HwChange_AddDisk():
return addDisk(_that);case HwChange_AttachVolume():
return attachVolume(_that);case HwChange_RemoveDisk():
return removeDisk(_that);case HwChange_AddCdrom():
return addCdrom(_that);case HwChange_SetMedia():
return setMedia(_that);case HwChange_AddNic():
return addNic(_that);case HwChange_RemoveNic():
return removeNic(_that);case HwChange_UpdateNic():
return updateNic(_that);case HwChange_SetBoot():
return setBoot(_that);case HwChange_SetAutostart():
return setAutostart(_that);case HwChange_SetName():
return setName(_that);case HwChange_SetDescription():
return setDescription(_that);case HwChange_SetProtection():
return setProtection(_that);case HwChange_UpdateDisk():
return updateDisk(_that);case HwChange_SetNicHardware():
return setNicHardware(_that);case HwChange_SetFirmware():
return setFirmware(_that);case HwChange_SetDisplay():
return setDisplay(_that);case HwChange_AddDevice():
return addDevice(_that);case HwChange_RemoveDevice():
return removeDevice(_that);case HwChange_Revert():
return revert(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( HwChange_SetCpu value)?  setCpu,TResult? Function( HwChange_SetMemory value)?  setMemory,TResult? Function( HwChange_GrowDisk value)?  growDisk,TResult? Function( HwChange_AddDisk value)?  addDisk,TResult? Function( HwChange_AttachVolume value)?  attachVolume,TResult? Function( HwChange_RemoveDisk value)?  removeDisk,TResult? Function( HwChange_AddCdrom value)?  addCdrom,TResult? Function( HwChange_SetMedia value)?  setMedia,TResult? Function( HwChange_AddNic value)?  addNic,TResult? Function( HwChange_RemoveNic value)?  removeNic,TResult? Function( HwChange_UpdateNic value)?  updateNic,TResult? Function( HwChange_SetBoot value)?  setBoot,TResult? Function( HwChange_SetAutostart value)?  setAutostart,TResult? Function( HwChange_SetName value)?  setName,TResult? Function( HwChange_SetDescription value)?  setDescription,TResult? Function( HwChange_SetProtection value)?  setProtection,TResult? Function( HwChange_UpdateDisk value)?  updateDisk,TResult? Function( HwChange_SetNicHardware value)?  setNicHardware,TResult? Function( HwChange_SetFirmware value)?  setFirmware,TResult? Function( HwChange_SetDisplay value)?  setDisplay,TResult? Function( HwChange_AddDevice value)?  addDevice,TResult? Function( HwChange_RemoveDevice value)?  removeDevice,TResult? Function( HwChange_Revert value)?  revert,}){
final _that = this;
switch (_that) {
case HwChange_SetCpu() when setCpu != null:
return setCpu(_that);case HwChange_SetMemory() when setMemory != null:
return setMemory(_that);case HwChange_GrowDisk() when growDisk != null:
return growDisk(_that);case HwChange_AddDisk() when addDisk != null:
return addDisk(_that);case HwChange_AttachVolume() when attachVolume != null:
return attachVolume(_that);case HwChange_RemoveDisk() when removeDisk != null:
return removeDisk(_that);case HwChange_AddCdrom() when addCdrom != null:
return addCdrom(_that);case HwChange_SetMedia() when setMedia != null:
return setMedia(_that);case HwChange_AddNic() when addNic != null:
return addNic(_that);case HwChange_RemoveNic() when removeNic != null:
return removeNic(_that);case HwChange_UpdateNic() when updateNic != null:
return updateNic(_that);case HwChange_SetBoot() when setBoot != null:
return setBoot(_that);case HwChange_SetAutostart() when setAutostart != null:
return setAutostart(_that);case HwChange_SetName() when setName != null:
return setName(_that);case HwChange_SetDescription() when setDescription != null:
return setDescription(_that);case HwChange_SetProtection() when setProtection != null:
return setProtection(_that);case HwChange_UpdateDisk() when updateDisk != null:
return updateDisk(_that);case HwChange_SetNicHardware() when setNicHardware != null:
return setNicHardware(_that);case HwChange_SetFirmware() when setFirmware != null:
return setFirmware(_that);case HwChange_SetDisplay() when setDisplay != null:
return setDisplay(_that);case HwChange_AddDevice() when addDevice != null:
return addDevice(_that);case HwChange_RemoveDevice() when removeDevice != null:
return removeDevice(_that);case HwChange_Revert() when revert != null:
return revert(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( int sockets,  int cores,  int? online,  String? cpuType)?  setCpu,TResult Function( BigInt mib,  BigInt? minMib,  BigInt? swapMib)?  setMemory,TResult Function( String key,  BigInt bytes)?  growDisk,TResult Function( String pool,  BigInt gib,  String? mountPoint)?  addDisk,TResult Function( VolumeRef volume,  String? mountPoint)?  attachVolume,TResult Function( String key,  bool deleteVolume)?  removeDisk,TResult Function( VolumeRef? media)?  addCdrom,TResult Function( String key,  VolumeRef? media)?  setMedia,TResult Function( String network,  String? model)?  addNic,TResult Function( String key)?  removeNic,TResult Function( String key,  String? network,  bool linkUp,  bool? firewall)?  updateNic,TResult Function( List<String> order)?  setBoot,TResult Function( bool on_)?  setAutostart,TResult Function( String name)?  setName,TResult Function( String text)?  setDescription,TResult Function( bool on_)?  setProtection,TResult Function( String key,  String? bus,  String? cache)?  updateDisk,TResult Function( String key,  String? model,  String? mac)?  setNicHardware,TResult Function( bool uefi,  bool secureBoot,  String? storage)?  setFirmware,TResult Function( String? protocol,  String? listen,  String? gpu)?  setDisplay,TResult Function( DeviceKind kind,  HostDevice? host,  String? storage,  UsbNaming usbNaming)?  addDevice,TResult Function( String key)?  removeDevice,TResult Function( List<String> keys)?  revert,required TResult orElse(),}) {final _that = this;
switch (_that) {
case HwChange_SetCpu() when setCpu != null:
return setCpu(_that.sockets,_that.cores,_that.online,_that.cpuType);case HwChange_SetMemory() when setMemory != null:
return setMemory(_that.mib,_that.minMib,_that.swapMib);case HwChange_GrowDisk() when growDisk != null:
return growDisk(_that.key,_that.bytes);case HwChange_AddDisk() when addDisk != null:
return addDisk(_that.pool,_that.gib,_that.mountPoint);case HwChange_AttachVolume() when attachVolume != null:
return attachVolume(_that.volume,_that.mountPoint);case HwChange_RemoveDisk() when removeDisk != null:
return removeDisk(_that.key,_that.deleteVolume);case HwChange_AddCdrom() when addCdrom != null:
return addCdrom(_that.media);case HwChange_SetMedia() when setMedia != null:
return setMedia(_that.key,_that.media);case HwChange_AddNic() when addNic != null:
return addNic(_that.network,_that.model);case HwChange_RemoveNic() when removeNic != null:
return removeNic(_that.key);case HwChange_UpdateNic() when updateNic != null:
return updateNic(_that.key,_that.network,_that.linkUp,_that.firewall);case HwChange_SetBoot() when setBoot != null:
return setBoot(_that.order);case HwChange_SetAutostart() when setAutostart != null:
return setAutostart(_that.on_);case HwChange_SetName() when setName != null:
return setName(_that.name);case HwChange_SetDescription() when setDescription != null:
return setDescription(_that.text);case HwChange_SetProtection() when setProtection != null:
return setProtection(_that.on_);case HwChange_UpdateDisk() when updateDisk != null:
return updateDisk(_that.key,_that.bus,_that.cache);case HwChange_SetNicHardware() when setNicHardware != null:
return setNicHardware(_that.key,_that.model,_that.mac);case HwChange_SetFirmware() when setFirmware != null:
return setFirmware(_that.uefi,_that.secureBoot,_that.storage);case HwChange_SetDisplay() when setDisplay != null:
return setDisplay(_that.protocol,_that.listen,_that.gpu);case HwChange_AddDevice() when addDevice != null:
return addDevice(_that.kind,_that.host,_that.storage,_that.usbNaming);case HwChange_RemoveDevice() when removeDevice != null:
return removeDevice(_that.key);case HwChange_Revert() when revert != null:
return revert(_that.keys);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( int sockets,  int cores,  int? online,  String? cpuType)  setCpu,required TResult Function( BigInt mib,  BigInt? minMib,  BigInt? swapMib)  setMemory,required TResult Function( String key,  BigInt bytes)  growDisk,required TResult Function( String pool,  BigInt gib,  String? mountPoint)  addDisk,required TResult Function( VolumeRef volume,  String? mountPoint)  attachVolume,required TResult Function( String key,  bool deleteVolume)  removeDisk,required TResult Function( VolumeRef? media)  addCdrom,required TResult Function( String key,  VolumeRef? media)  setMedia,required TResult Function( String network,  String? model)  addNic,required TResult Function( String key)  removeNic,required TResult Function( String key,  String? network,  bool linkUp,  bool? firewall)  updateNic,required TResult Function( List<String> order)  setBoot,required TResult Function( bool on_)  setAutostart,required TResult Function( String name)  setName,required TResult Function( String text)  setDescription,required TResult Function( bool on_)  setProtection,required TResult Function( String key,  String? bus,  String? cache)  updateDisk,required TResult Function( String key,  String? model,  String? mac)  setNicHardware,required TResult Function( bool uefi,  bool secureBoot,  String? storage)  setFirmware,required TResult Function( String? protocol,  String? listen,  String? gpu)  setDisplay,required TResult Function( DeviceKind kind,  HostDevice? host,  String? storage,  UsbNaming usbNaming)  addDevice,required TResult Function( String key)  removeDevice,required TResult Function( List<String> keys)  revert,}) {final _that = this;
switch (_that) {
case HwChange_SetCpu():
return setCpu(_that.sockets,_that.cores,_that.online,_that.cpuType);case HwChange_SetMemory():
return setMemory(_that.mib,_that.minMib,_that.swapMib);case HwChange_GrowDisk():
return growDisk(_that.key,_that.bytes);case HwChange_AddDisk():
return addDisk(_that.pool,_that.gib,_that.mountPoint);case HwChange_AttachVolume():
return attachVolume(_that.volume,_that.mountPoint);case HwChange_RemoveDisk():
return removeDisk(_that.key,_that.deleteVolume);case HwChange_AddCdrom():
return addCdrom(_that.media);case HwChange_SetMedia():
return setMedia(_that.key,_that.media);case HwChange_AddNic():
return addNic(_that.network,_that.model);case HwChange_RemoveNic():
return removeNic(_that.key);case HwChange_UpdateNic():
return updateNic(_that.key,_that.network,_that.linkUp,_that.firewall);case HwChange_SetBoot():
return setBoot(_that.order);case HwChange_SetAutostart():
return setAutostart(_that.on_);case HwChange_SetName():
return setName(_that.name);case HwChange_SetDescription():
return setDescription(_that.text);case HwChange_SetProtection():
return setProtection(_that.on_);case HwChange_UpdateDisk():
return updateDisk(_that.key,_that.bus,_that.cache);case HwChange_SetNicHardware():
return setNicHardware(_that.key,_that.model,_that.mac);case HwChange_SetFirmware():
return setFirmware(_that.uefi,_that.secureBoot,_that.storage);case HwChange_SetDisplay():
return setDisplay(_that.protocol,_that.listen,_that.gpu);case HwChange_AddDevice():
return addDevice(_that.kind,_that.host,_that.storage,_that.usbNaming);case HwChange_RemoveDevice():
return removeDevice(_that.key);case HwChange_Revert():
return revert(_that.keys);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( int sockets,  int cores,  int? online,  String? cpuType)?  setCpu,TResult? Function( BigInt mib,  BigInt? minMib,  BigInt? swapMib)?  setMemory,TResult? Function( String key,  BigInt bytes)?  growDisk,TResult? Function( String pool,  BigInt gib,  String? mountPoint)?  addDisk,TResult? Function( VolumeRef volume,  String? mountPoint)?  attachVolume,TResult? Function( String key,  bool deleteVolume)?  removeDisk,TResult? Function( VolumeRef? media)?  addCdrom,TResult? Function( String key,  VolumeRef? media)?  setMedia,TResult? Function( String network,  String? model)?  addNic,TResult? Function( String key)?  removeNic,TResult? Function( String key,  String? network,  bool linkUp,  bool? firewall)?  updateNic,TResult? Function( List<String> order)?  setBoot,TResult? Function( bool on_)?  setAutostart,TResult? Function( String name)?  setName,TResult? Function( String text)?  setDescription,TResult? Function( bool on_)?  setProtection,TResult? Function( String key,  String? bus,  String? cache)?  updateDisk,TResult? Function( String key,  String? model,  String? mac)?  setNicHardware,TResult? Function( bool uefi,  bool secureBoot,  String? storage)?  setFirmware,TResult? Function( String? protocol,  String? listen,  String? gpu)?  setDisplay,TResult? Function( DeviceKind kind,  HostDevice? host,  String? storage,  UsbNaming usbNaming)?  addDevice,TResult? Function( String key)?  removeDevice,TResult? Function( List<String> keys)?  revert,}) {final _that = this;
switch (_that) {
case HwChange_SetCpu() when setCpu != null:
return setCpu(_that.sockets,_that.cores,_that.online,_that.cpuType);case HwChange_SetMemory() when setMemory != null:
return setMemory(_that.mib,_that.minMib,_that.swapMib);case HwChange_GrowDisk() when growDisk != null:
return growDisk(_that.key,_that.bytes);case HwChange_AddDisk() when addDisk != null:
return addDisk(_that.pool,_that.gib,_that.mountPoint);case HwChange_AttachVolume() when attachVolume != null:
return attachVolume(_that.volume,_that.mountPoint);case HwChange_RemoveDisk() when removeDisk != null:
return removeDisk(_that.key,_that.deleteVolume);case HwChange_AddCdrom() when addCdrom != null:
return addCdrom(_that.media);case HwChange_SetMedia() when setMedia != null:
return setMedia(_that.key,_that.media);case HwChange_AddNic() when addNic != null:
return addNic(_that.network,_that.model);case HwChange_RemoveNic() when removeNic != null:
return removeNic(_that.key);case HwChange_UpdateNic() when updateNic != null:
return updateNic(_that.key,_that.network,_that.linkUp,_that.firewall);case HwChange_SetBoot() when setBoot != null:
return setBoot(_that.order);case HwChange_SetAutostart() when setAutostart != null:
return setAutostart(_that.on_);case HwChange_SetName() when setName != null:
return setName(_that.name);case HwChange_SetDescription() when setDescription != null:
return setDescription(_that.text);case HwChange_SetProtection() when setProtection != null:
return setProtection(_that.on_);case HwChange_UpdateDisk() when updateDisk != null:
return updateDisk(_that.key,_that.bus,_that.cache);case HwChange_SetNicHardware() when setNicHardware != null:
return setNicHardware(_that.key,_that.model,_that.mac);case HwChange_SetFirmware() when setFirmware != null:
return setFirmware(_that.uefi,_that.secureBoot,_that.storage);case HwChange_SetDisplay() when setDisplay != null:
return setDisplay(_that.protocol,_that.listen,_that.gpu);case HwChange_AddDevice() when addDevice != null:
return addDevice(_that.kind,_that.host,_that.storage,_that.usbNaming);case HwChange_RemoveDevice() when removeDevice != null:
return removeDevice(_that.key);case HwChange_Revert() when revert != null:
return revert(_that.keys);case _:
  return null;

}
}

}

/// @nodoc


class HwChange_SetCpu extends HwChange {
  const HwChange_SetCpu({required this.sockets, required this.cores, this.online, this.cpuType}): super._();
  

 final  int sockets;
 final  int cores;
 final  int? online;
 final  String? cpuType;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HwChange_SetCpuCopyWith<HwChange_SetCpu> get copyWith => _$HwChange_SetCpuCopyWithImpl<HwChange_SetCpu>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is HwChange_SetCpu&&(identical(other.sockets, sockets) || other.sockets == sockets)&&(identical(other.cores, cores) || other.cores == cores)&&(identical(other.online, online) || other.online == online)&&(identical(other.cpuType, cpuType) || other.cpuType == cpuType));
}


@override
int get hashCode {
    return Object.hash(runtimeType,sockets,cores,online,cpuType);
}

@override
String toString() {
    return 'HwChange.setCpu(sockets: $sockets, cores: $cores, online: $online, cpuType: $cpuType)';
}


}

/// @nodoc
abstract mixin class $HwChange_SetCpuCopyWith<$Res> implements $HwChangeCopyWith<$Res> {
  factory $HwChange_SetCpuCopyWith(HwChange_SetCpu value, $Res Function(HwChange_SetCpu) _then) = _$HwChange_SetCpuCopyWithImpl;
@useResult
$Res call({
 int sockets, int cores, int? online, String? cpuType
});




}
/// @nodoc
class _$HwChange_SetCpuCopyWithImpl<$Res>
    implements $HwChange_SetCpuCopyWith<$Res> {
  _$HwChange_SetCpuCopyWithImpl(this._self, this._then);

  final HwChange_SetCpu _self;
  final $Res Function(HwChange_SetCpu) _then;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? sockets = null,Object? cores = null,Object? online = freezed,Object? cpuType = freezed,}) {
  return _then(HwChange_SetCpu(
sockets: null == sockets ? _self.sockets : sockets // ignore: cast_nullable_to_non_nullable
as int,cores: null == cores ? _self.cores : cores // ignore: cast_nullable_to_non_nullable
as int,online: freezed == online ? _self.online : online // ignore: cast_nullable_to_non_nullable
as int?,cpuType: freezed == cpuType ? _self.cpuType : cpuType // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc


class HwChange_SetMemory extends HwChange {
  const HwChange_SetMemory({required this.mib, this.minMib, this.swapMib}): super._();
  

 final  BigInt mib;
 final  BigInt? minMib;
 final  BigInt? swapMib;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HwChange_SetMemoryCopyWith<HwChange_SetMemory> get copyWith => _$HwChange_SetMemoryCopyWithImpl<HwChange_SetMemory>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is HwChange_SetMemory&&(identical(other.mib, mib) || other.mib == mib)&&(identical(other.minMib, minMib) || other.minMib == minMib)&&(identical(other.swapMib, swapMib) || other.swapMib == swapMib));
}


@override
int get hashCode {
    return Object.hash(runtimeType,mib,minMib,swapMib);
}

@override
String toString() {
    return 'HwChange.setMemory(mib: $mib, minMib: $minMib, swapMib: $swapMib)';
}


}

/// @nodoc
abstract mixin class $HwChange_SetMemoryCopyWith<$Res> implements $HwChangeCopyWith<$Res> {
  factory $HwChange_SetMemoryCopyWith(HwChange_SetMemory value, $Res Function(HwChange_SetMemory) _then) = _$HwChange_SetMemoryCopyWithImpl;
@useResult
$Res call({
 BigInt mib, BigInt? minMib, BigInt? swapMib
});




}
/// @nodoc
class _$HwChange_SetMemoryCopyWithImpl<$Res>
    implements $HwChange_SetMemoryCopyWith<$Res> {
  _$HwChange_SetMemoryCopyWithImpl(this._self, this._then);

  final HwChange_SetMemory _self;
  final $Res Function(HwChange_SetMemory) _then;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? mib = null,Object? minMib = freezed,Object? swapMib = freezed,}) {
  return _then(HwChange_SetMemory(
mib: null == mib ? _self.mib : mib // ignore: cast_nullable_to_non_nullable
as BigInt,minMib: freezed == minMib ? _self.minMib : minMib // ignore: cast_nullable_to_non_nullable
as BigInt?,swapMib: freezed == swapMib ? _self.swapMib : swapMib // ignore: cast_nullable_to_non_nullable
as BigInt?,
  ));
}


}

/// @nodoc


class HwChange_GrowDisk extends HwChange {
  const HwChange_GrowDisk({required this.key, required this.bytes}): super._();
  

 final  String key;
 final  BigInt bytes;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HwChange_GrowDiskCopyWith<HwChange_GrowDisk> get copyWith => _$HwChange_GrowDiskCopyWithImpl<HwChange_GrowDisk>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is HwChange_GrowDisk&&(identical(other.key, key) || other.key == key)&&(identical(other.bytes, bytes) || other.bytes == bytes));
}


@override
int get hashCode {
    return Object.hash(runtimeType,key,bytes);
}

@override
String toString() {
    return 'HwChange.growDisk(key: $key, bytes: $bytes)';
}


}

/// @nodoc
abstract mixin class $HwChange_GrowDiskCopyWith<$Res> implements $HwChangeCopyWith<$Res> {
  factory $HwChange_GrowDiskCopyWith(HwChange_GrowDisk value, $Res Function(HwChange_GrowDisk) _then) = _$HwChange_GrowDiskCopyWithImpl;
@useResult
$Res call({
 String key, BigInt bytes
});




}
/// @nodoc
class _$HwChange_GrowDiskCopyWithImpl<$Res>
    implements $HwChange_GrowDiskCopyWith<$Res> {
  _$HwChange_GrowDiskCopyWithImpl(this._self, this._then);

  final HwChange_GrowDisk _self;
  final $Res Function(HwChange_GrowDisk) _then;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? key = null,Object? bytes = null,}) {
  return _then(HwChange_GrowDisk(
key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,bytes: null == bytes ? _self.bytes : bytes // ignore: cast_nullable_to_non_nullable
as BigInt,
  ));
}


}

/// @nodoc


class HwChange_AddDisk extends HwChange {
  const HwChange_AddDisk({required this.pool, required this.gib, this.mountPoint}): super._();
  

 final  String pool;
 final  BigInt gib;
 final  String? mountPoint;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HwChange_AddDiskCopyWith<HwChange_AddDisk> get copyWith => _$HwChange_AddDiskCopyWithImpl<HwChange_AddDisk>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is HwChange_AddDisk&&(identical(other.pool, pool) || other.pool == pool)&&(identical(other.gib, gib) || other.gib == gib)&&(identical(other.mountPoint, mountPoint) || other.mountPoint == mountPoint));
}


@override
int get hashCode {
    return Object.hash(runtimeType,pool,gib,mountPoint);
}

@override
String toString() {
    return 'HwChange.addDisk(pool: $pool, gib: $gib, mountPoint: $mountPoint)';
}


}

/// @nodoc
abstract mixin class $HwChange_AddDiskCopyWith<$Res> implements $HwChangeCopyWith<$Res> {
  factory $HwChange_AddDiskCopyWith(HwChange_AddDisk value, $Res Function(HwChange_AddDisk) _then) = _$HwChange_AddDiskCopyWithImpl;
@useResult
$Res call({
 String pool, BigInt gib, String? mountPoint
});




}
/// @nodoc
class _$HwChange_AddDiskCopyWithImpl<$Res>
    implements $HwChange_AddDiskCopyWith<$Res> {
  _$HwChange_AddDiskCopyWithImpl(this._self, this._then);

  final HwChange_AddDisk _self;
  final $Res Function(HwChange_AddDisk) _then;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? pool = null,Object? gib = null,Object? mountPoint = freezed,}) {
  return _then(HwChange_AddDisk(
pool: null == pool ? _self.pool : pool // ignore: cast_nullable_to_non_nullable
as String,gib: null == gib ? _self.gib : gib // ignore: cast_nullable_to_non_nullable
as BigInt,mountPoint: freezed == mountPoint ? _self.mountPoint : mountPoint // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc


class HwChange_AttachVolume extends HwChange {
  const HwChange_AttachVolume({required this.volume, this.mountPoint}): super._();
  

 final  VolumeRef volume;
 final  String? mountPoint;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HwChange_AttachVolumeCopyWith<HwChange_AttachVolume> get copyWith => _$HwChange_AttachVolumeCopyWithImpl<HwChange_AttachVolume>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is HwChange_AttachVolume&&(identical(other.volume, volume) || other.volume == volume)&&(identical(other.mountPoint, mountPoint) || other.mountPoint == mountPoint));
}


@override
int get hashCode {
    return Object.hash(runtimeType,volume,mountPoint);
}

@override
String toString() {
    return 'HwChange.attachVolume(volume: $volume, mountPoint: $mountPoint)';
}


}

/// @nodoc
abstract mixin class $HwChange_AttachVolumeCopyWith<$Res> implements $HwChangeCopyWith<$Res> {
  factory $HwChange_AttachVolumeCopyWith(HwChange_AttachVolume value, $Res Function(HwChange_AttachVolume) _then) = _$HwChange_AttachVolumeCopyWithImpl;
@useResult
$Res call({
 VolumeRef volume, String? mountPoint
});




}
/// @nodoc
class _$HwChange_AttachVolumeCopyWithImpl<$Res>
    implements $HwChange_AttachVolumeCopyWith<$Res> {
  _$HwChange_AttachVolumeCopyWithImpl(this._self, this._then);

  final HwChange_AttachVolume _self;
  final $Res Function(HwChange_AttachVolume) _then;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? volume = null,Object? mountPoint = freezed,}) {
  return _then(HwChange_AttachVolume(
volume: null == volume ? _self.volume : volume // ignore: cast_nullable_to_non_nullable
as VolumeRef,mountPoint: freezed == mountPoint ? _self.mountPoint : mountPoint // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc


class HwChange_RemoveDisk extends HwChange {
  const HwChange_RemoveDisk({required this.key, required this.deleteVolume}): super._();
  

 final  String key;
 final  bool deleteVolume;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HwChange_RemoveDiskCopyWith<HwChange_RemoveDisk> get copyWith => _$HwChange_RemoveDiskCopyWithImpl<HwChange_RemoveDisk>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is HwChange_RemoveDisk&&(identical(other.key, key) || other.key == key)&&(identical(other.deleteVolume, deleteVolume) || other.deleteVolume == deleteVolume));
}


@override
int get hashCode {
    return Object.hash(runtimeType,key,deleteVolume);
}

@override
String toString() {
    return 'HwChange.removeDisk(key: $key, deleteVolume: $deleteVolume)';
}


}

/// @nodoc
abstract mixin class $HwChange_RemoveDiskCopyWith<$Res> implements $HwChangeCopyWith<$Res> {
  factory $HwChange_RemoveDiskCopyWith(HwChange_RemoveDisk value, $Res Function(HwChange_RemoveDisk) _then) = _$HwChange_RemoveDiskCopyWithImpl;
@useResult
$Res call({
 String key, bool deleteVolume
});




}
/// @nodoc
class _$HwChange_RemoveDiskCopyWithImpl<$Res>
    implements $HwChange_RemoveDiskCopyWith<$Res> {
  _$HwChange_RemoveDiskCopyWithImpl(this._self, this._then);

  final HwChange_RemoveDisk _self;
  final $Res Function(HwChange_RemoveDisk) _then;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? key = null,Object? deleteVolume = null,}) {
  return _then(HwChange_RemoveDisk(
key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,deleteVolume: null == deleteVolume ? _self.deleteVolume : deleteVolume // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class HwChange_AddCdrom extends HwChange {
  const HwChange_AddCdrom({this.media}): super._();
  

 final  VolumeRef? media;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HwChange_AddCdromCopyWith<HwChange_AddCdrom> get copyWith => _$HwChange_AddCdromCopyWithImpl<HwChange_AddCdrom>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is HwChange_AddCdrom&&(identical(other.media, media) || other.media == media));
}


@override
int get hashCode {
    return Object.hash(runtimeType,media);
}

@override
String toString() {
    return 'HwChange.addCdrom(media: $media)';
}


}

/// @nodoc
abstract mixin class $HwChange_AddCdromCopyWith<$Res> implements $HwChangeCopyWith<$Res> {
  factory $HwChange_AddCdromCopyWith(HwChange_AddCdrom value, $Res Function(HwChange_AddCdrom) _then) = _$HwChange_AddCdromCopyWithImpl;
@useResult
$Res call({
 VolumeRef? media
});




}
/// @nodoc
class _$HwChange_AddCdromCopyWithImpl<$Res>
    implements $HwChange_AddCdromCopyWith<$Res> {
  _$HwChange_AddCdromCopyWithImpl(this._self, this._then);

  final HwChange_AddCdrom _self;
  final $Res Function(HwChange_AddCdrom) _then;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? media = freezed,}) {
  return _then(HwChange_AddCdrom(
media: freezed == media ? _self.media : media // ignore: cast_nullable_to_non_nullable
as VolumeRef?,
  ));
}


}

/// @nodoc


class HwChange_SetMedia extends HwChange {
  const HwChange_SetMedia({required this.key, this.media}): super._();
  

 final  String key;
 final  VolumeRef? media;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HwChange_SetMediaCopyWith<HwChange_SetMedia> get copyWith => _$HwChange_SetMediaCopyWithImpl<HwChange_SetMedia>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is HwChange_SetMedia&&(identical(other.key, key) || other.key == key)&&(identical(other.media, media) || other.media == media));
}


@override
int get hashCode {
    return Object.hash(runtimeType,key,media);
}

@override
String toString() {
    return 'HwChange.setMedia(key: $key, media: $media)';
}


}

/// @nodoc
abstract mixin class $HwChange_SetMediaCopyWith<$Res> implements $HwChangeCopyWith<$Res> {
  factory $HwChange_SetMediaCopyWith(HwChange_SetMedia value, $Res Function(HwChange_SetMedia) _then) = _$HwChange_SetMediaCopyWithImpl;
@useResult
$Res call({
 String key, VolumeRef? media
});




}
/// @nodoc
class _$HwChange_SetMediaCopyWithImpl<$Res>
    implements $HwChange_SetMediaCopyWith<$Res> {
  _$HwChange_SetMediaCopyWithImpl(this._self, this._then);

  final HwChange_SetMedia _self;
  final $Res Function(HwChange_SetMedia) _then;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? key = null,Object? media = freezed,}) {
  return _then(HwChange_SetMedia(
key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,media: freezed == media ? _self.media : media // ignore: cast_nullable_to_non_nullable
as VolumeRef?,
  ));
}


}

/// @nodoc


class HwChange_AddNic extends HwChange {
  const HwChange_AddNic({required this.network, this.model}): super._();
  

 final  String network;
 final  String? model;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HwChange_AddNicCopyWith<HwChange_AddNic> get copyWith => _$HwChange_AddNicCopyWithImpl<HwChange_AddNic>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is HwChange_AddNic&&(identical(other.network, network) || other.network == network)&&(identical(other.model, model) || other.model == model));
}


@override
int get hashCode {
    return Object.hash(runtimeType,network,model);
}

@override
String toString() {
    return 'HwChange.addNic(network: $network, model: $model)';
}


}

/// @nodoc
abstract mixin class $HwChange_AddNicCopyWith<$Res> implements $HwChangeCopyWith<$Res> {
  factory $HwChange_AddNicCopyWith(HwChange_AddNic value, $Res Function(HwChange_AddNic) _then) = _$HwChange_AddNicCopyWithImpl;
@useResult
$Res call({
 String network, String? model
});




}
/// @nodoc
class _$HwChange_AddNicCopyWithImpl<$Res>
    implements $HwChange_AddNicCopyWith<$Res> {
  _$HwChange_AddNicCopyWithImpl(this._self, this._then);

  final HwChange_AddNic _self;
  final $Res Function(HwChange_AddNic) _then;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? network = null,Object? model = freezed,}) {
  return _then(HwChange_AddNic(
network: null == network ? _self.network : network // ignore: cast_nullable_to_non_nullable
as String,model: freezed == model ? _self.model : model // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc


class HwChange_RemoveNic extends HwChange {
  const HwChange_RemoveNic({required this.key}): super._();
  

 final  String key;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HwChange_RemoveNicCopyWith<HwChange_RemoveNic> get copyWith => _$HwChange_RemoveNicCopyWithImpl<HwChange_RemoveNic>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is HwChange_RemoveNic&&(identical(other.key, key) || other.key == key));
}


@override
int get hashCode {
    return Object.hash(runtimeType,key);
}

@override
String toString() {
    return 'HwChange.removeNic(key: $key)';
}


}

/// @nodoc
abstract mixin class $HwChange_RemoveNicCopyWith<$Res> implements $HwChangeCopyWith<$Res> {
  factory $HwChange_RemoveNicCopyWith(HwChange_RemoveNic value, $Res Function(HwChange_RemoveNic) _then) = _$HwChange_RemoveNicCopyWithImpl;
@useResult
$Res call({
 String key
});




}
/// @nodoc
class _$HwChange_RemoveNicCopyWithImpl<$Res>
    implements $HwChange_RemoveNicCopyWith<$Res> {
  _$HwChange_RemoveNicCopyWithImpl(this._self, this._then);

  final HwChange_RemoveNic _self;
  final $Res Function(HwChange_RemoveNic) _then;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? key = null,}) {
  return _then(HwChange_RemoveNic(
key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class HwChange_UpdateNic extends HwChange {
  const HwChange_UpdateNic({required this.key, this.network, required this.linkUp, this.firewall}): super._();
  

 final  String key;
 final  String? network;
 final  bool linkUp;
 final  bool? firewall;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HwChange_UpdateNicCopyWith<HwChange_UpdateNic> get copyWith => _$HwChange_UpdateNicCopyWithImpl<HwChange_UpdateNic>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is HwChange_UpdateNic&&(identical(other.key, key) || other.key == key)&&(identical(other.network, network) || other.network == network)&&(identical(other.linkUp, linkUp) || other.linkUp == linkUp)&&(identical(other.firewall, firewall) || other.firewall == firewall));
}


@override
int get hashCode {
    return Object.hash(runtimeType,key,network,linkUp,firewall);
}

@override
String toString() {
    return 'HwChange.updateNic(key: $key, network: $network, linkUp: $linkUp, firewall: $firewall)';
}


}

/// @nodoc
abstract mixin class $HwChange_UpdateNicCopyWith<$Res> implements $HwChangeCopyWith<$Res> {
  factory $HwChange_UpdateNicCopyWith(HwChange_UpdateNic value, $Res Function(HwChange_UpdateNic) _then) = _$HwChange_UpdateNicCopyWithImpl;
@useResult
$Res call({
 String key, String? network, bool linkUp, bool? firewall
});




}
/// @nodoc
class _$HwChange_UpdateNicCopyWithImpl<$Res>
    implements $HwChange_UpdateNicCopyWith<$Res> {
  _$HwChange_UpdateNicCopyWithImpl(this._self, this._then);

  final HwChange_UpdateNic _self;
  final $Res Function(HwChange_UpdateNic) _then;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? key = null,Object? network = freezed,Object? linkUp = null,Object? firewall = freezed,}) {
  return _then(HwChange_UpdateNic(
key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,network: freezed == network ? _self.network : network // ignore: cast_nullable_to_non_nullable
as String?,linkUp: null == linkUp ? _self.linkUp : linkUp // ignore: cast_nullable_to_non_nullable
as bool,firewall: freezed == firewall ? _self.firewall : firewall // ignore: cast_nullable_to_non_nullable
as bool?,
  ));
}


}

/// @nodoc


class HwChange_SetBoot extends HwChange {
  const HwChange_SetBoot({required  List<String> order}): _order = order,super._();
  

 final  List<String> _order;
 List<String> get order {
  if (_order is EqualUnmodifiableListView) return _order;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_order);
}


/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HwChange_SetBootCopyWith<HwChange_SetBoot> get copyWith => _$HwChange_SetBootCopyWithImpl<HwChange_SetBoot>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is HwChange_SetBoot&&const DeepCollectionEquality().equals(other.order, _order));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_order));
}

@override
String toString() {
    return 'HwChange.setBoot(order: $order)';
}


}

/// @nodoc
abstract mixin class $HwChange_SetBootCopyWith<$Res> implements $HwChangeCopyWith<$Res> {
  factory $HwChange_SetBootCopyWith(HwChange_SetBoot value, $Res Function(HwChange_SetBoot) _then) = _$HwChange_SetBootCopyWithImpl;
@useResult
$Res call({
 List<String> order
});




}
/// @nodoc
class _$HwChange_SetBootCopyWithImpl<$Res>
    implements $HwChange_SetBootCopyWith<$Res> {
  _$HwChange_SetBootCopyWithImpl(this._self, this._then);

  final HwChange_SetBoot _self;
  final $Res Function(HwChange_SetBoot) _then;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? order = null,}) {
  return _then(HwChange_SetBoot(
order: null == order ? _self._order : order // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}

/// @nodoc


class HwChange_SetAutostart extends HwChange {
  const HwChange_SetAutostart({required this.on_}): super._();
  

 final  bool on_;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HwChange_SetAutostartCopyWith<HwChange_SetAutostart> get copyWith => _$HwChange_SetAutostartCopyWithImpl<HwChange_SetAutostart>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is HwChange_SetAutostart&&(identical(other.on_, on_) || other.on_ == on_));
}


@override
int get hashCode {
    return Object.hash(runtimeType,on_);
}

@override
String toString() {
    return 'HwChange.setAutostart(on_: $on_)';
}


}

/// @nodoc
abstract mixin class $HwChange_SetAutostartCopyWith<$Res> implements $HwChangeCopyWith<$Res> {
  factory $HwChange_SetAutostartCopyWith(HwChange_SetAutostart value, $Res Function(HwChange_SetAutostart) _then) = _$HwChange_SetAutostartCopyWithImpl;
@useResult
$Res call({
 bool on_
});




}
/// @nodoc
class _$HwChange_SetAutostartCopyWithImpl<$Res>
    implements $HwChange_SetAutostartCopyWith<$Res> {
  _$HwChange_SetAutostartCopyWithImpl(this._self, this._then);

  final HwChange_SetAutostart _self;
  final $Res Function(HwChange_SetAutostart) _then;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? on_ = null,}) {
  return _then(HwChange_SetAutostart(
on_: null == on_ ? _self.on_ : on_ // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class HwChange_SetName extends HwChange {
  const HwChange_SetName({required this.name}): super._();
  

 final  String name;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HwChange_SetNameCopyWith<HwChange_SetName> get copyWith => _$HwChange_SetNameCopyWithImpl<HwChange_SetName>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is HwChange_SetName&&(identical(other.name, name) || other.name == name));
}


@override
int get hashCode {
    return Object.hash(runtimeType,name);
}

@override
String toString() {
    return 'HwChange.setName(name: $name)';
}


}

/// @nodoc
abstract mixin class $HwChange_SetNameCopyWith<$Res> implements $HwChangeCopyWith<$Res> {
  factory $HwChange_SetNameCopyWith(HwChange_SetName value, $Res Function(HwChange_SetName) _then) = _$HwChange_SetNameCopyWithImpl;
@useResult
$Res call({
 String name
});




}
/// @nodoc
class _$HwChange_SetNameCopyWithImpl<$Res>
    implements $HwChange_SetNameCopyWith<$Res> {
  _$HwChange_SetNameCopyWithImpl(this._self, this._then);

  final HwChange_SetName _self;
  final $Res Function(HwChange_SetName) _then;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? name = null,}) {
  return _then(HwChange_SetName(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class HwChange_SetDescription extends HwChange {
  const HwChange_SetDescription({required this.text}): super._();
  

 final  String text;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HwChange_SetDescriptionCopyWith<HwChange_SetDescription> get copyWith => _$HwChange_SetDescriptionCopyWithImpl<HwChange_SetDescription>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is HwChange_SetDescription&&(identical(other.text, text) || other.text == text));
}


@override
int get hashCode {
    return Object.hash(runtimeType,text);
}

@override
String toString() {
    return 'HwChange.setDescription(text: $text)';
}


}

/// @nodoc
abstract mixin class $HwChange_SetDescriptionCopyWith<$Res> implements $HwChangeCopyWith<$Res> {
  factory $HwChange_SetDescriptionCopyWith(HwChange_SetDescription value, $Res Function(HwChange_SetDescription) _then) = _$HwChange_SetDescriptionCopyWithImpl;
@useResult
$Res call({
 String text
});




}
/// @nodoc
class _$HwChange_SetDescriptionCopyWithImpl<$Res>
    implements $HwChange_SetDescriptionCopyWith<$Res> {
  _$HwChange_SetDescriptionCopyWithImpl(this._self, this._then);

  final HwChange_SetDescription _self;
  final $Res Function(HwChange_SetDescription) _then;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? text = null,}) {
  return _then(HwChange_SetDescription(
text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class HwChange_SetProtection extends HwChange {
  const HwChange_SetProtection({required this.on_}): super._();
  

 final  bool on_;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HwChange_SetProtectionCopyWith<HwChange_SetProtection> get copyWith => _$HwChange_SetProtectionCopyWithImpl<HwChange_SetProtection>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is HwChange_SetProtection&&(identical(other.on_, on_) || other.on_ == on_));
}


@override
int get hashCode {
    return Object.hash(runtimeType,on_);
}

@override
String toString() {
    return 'HwChange.setProtection(on_: $on_)';
}


}

/// @nodoc
abstract mixin class $HwChange_SetProtectionCopyWith<$Res> implements $HwChangeCopyWith<$Res> {
  factory $HwChange_SetProtectionCopyWith(HwChange_SetProtection value, $Res Function(HwChange_SetProtection) _then) = _$HwChange_SetProtectionCopyWithImpl;
@useResult
$Res call({
 bool on_
});




}
/// @nodoc
class _$HwChange_SetProtectionCopyWithImpl<$Res>
    implements $HwChange_SetProtectionCopyWith<$Res> {
  _$HwChange_SetProtectionCopyWithImpl(this._self, this._then);

  final HwChange_SetProtection _self;
  final $Res Function(HwChange_SetProtection) _then;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? on_ = null,}) {
  return _then(HwChange_SetProtection(
on_: null == on_ ? _self.on_ : on_ // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class HwChange_UpdateDisk extends HwChange {
  const HwChange_UpdateDisk({required this.key, this.bus, this.cache}): super._();
  

 final  String key;
 final  String? bus;
 final  String? cache;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HwChange_UpdateDiskCopyWith<HwChange_UpdateDisk> get copyWith => _$HwChange_UpdateDiskCopyWithImpl<HwChange_UpdateDisk>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is HwChange_UpdateDisk&&(identical(other.key, key) || other.key == key)&&(identical(other.bus, bus) || other.bus == bus)&&(identical(other.cache, cache) || other.cache == cache));
}


@override
int get hashCode {
    return Object.hash(runtimeType,key,bus,cache);
}

@override
String toString() {
    return 'HwChange.updateDisk(key: $key, bus: $bus, cache: $cache)';
}


}

/// @nodoc
abstract mixin class $HwChange_UpdateDiskCopyWith<$Res> implements $HwChangeCopyWith<$Res> {
  factory $HwChange_UpdateDiskCopyWith(HwChange_UpdateDisk value, $Res Function(HwChange_UpdateDisk) _then) = _$HwChange_UpdateDiskCopyWithImpl;
@useResult
$Res call({
 String key, String? bus, String? cache
});




}
/// @nodoc
class _$HwChange_UpdateDiskCopyWithImpl<$Res>
    implements $HwChange_UpdateDiskCopyWith<$Res> {
  _$HwChange_UpdateDiskCopyWithImpl(this._self, this._then);

  final HwChange_UpdateDisk _self;
  final $Res Function(HwChange_UpdateDisk) _then;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? key = null,Object? bus = freezed,Object? cache = freezed,}) {
  return _then(HwChange_UpdateDisk(
key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,bus: freezed == bus ? _self.bus : bus // ignore: cast_nullable_to_non_nullable
as String?,cache: freezed == cache ? _self.cache : cache // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc


class HwChange_SetNicHardware extends HwChange {
  const HwChange_SetNicHardware({required this.key, this.model, this.mac}): super._();
  

 final  String key;
 final  String? model;
 final  String? mac;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HwChange_SetNicHardwareCopyWith<HwChange_SetNicHardware> get copyWith => _$HwChange_SetNicHardwareCopyWithImpl<HwChange_SetNicHardware>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is HwChange_SetNicHardware&&(identical(other.key, key) || other.key == key)&&(identical(other.model, model) || other.model == model)&&(identical(other.mac, mac) || other.mac == mac));
}


@override
int get hashCode {
    return Object.hash(runtimeType,key,model,mac);
}

@override
String toString() {
    return 'HwChange.setNicHardware(key: $key, model: $model, mac: $mac)';
}


}

/// @nodoc
abstract mixin class $HwChange_SetNicHardwareCopyWith<$Res> implements $HwChangeCopyWith<$Res> {
  factory $HwChange_SetNicHardwareCopyWith(HwChange_SetNicHardware value, $Res Function(HwChange_SetNicHardware) _then) = _$HwChange_SetNicHardwareCopyWithImpl;
@useResult
$Res call({
 String key, String? model, String? mac
});




}
/// @nodoc
class _$HwChange_SetNicHardwareCopyWithImpl<$Res>
    implements $HwChange_SetNicHardwareCopyWith<$Res> {
  _$HwChange_SetNicHardwareCopyWithImpl(this._self, this._then);

  final HwChange_SetNicHardware _self;
  final $Res Function(HwChange_SetNicHardware) _then;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? key = null,Object? model = freezed,Object? mac = freezed,}) {
  return _then(HwChange_SetNicHardware(
key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,model: freezed == model ? _self.model : model // ignore: cast_nullable_to_non_nullable
as String?,mac: freezed == mac ? _self.mac : mac // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc


class HwChange_SetFirmware extends HwChange {
  const HwChange_SetFirmware({required this.uefi, required this.secureBoot, this.storage}): super._();
  

 final  bool uefi;
 final  bool secureBoot;
 final  String? storage;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HwChange_SetFirmwareCopyWith<HwChange_SetFirmware> get copyWith => _$HwChange_SetFirmwareCopyWithImpl<HwChange_SetFirmware>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is HwChange_SetFirmware&&(identical(other.uefi, uefi) || other.uefi == uefi)&&(identical(other.secureBoot, secureBoot) || other.secureBoot == secureBoot)&&(identical(other.storage, storage) || other.storage == storage));
}


@override
int get hashCode {
    return Object.hash(runtimeType,uefi,secureBoot,storage);
}

@override
String toString() {
    return 'HwChange.setFirmware(uefi: $uefi, secureBoot: $secureBoot, storage: $storage)';
}


}

/// @nodoc
abstract mixin class $HwChange_SetFirmwareCopyWith<$Res> implements $HwChangeCopyWith<$Res> {
  factory $HwChange_SetFirmwareCopyWith(HwChange_SetFirmware value, $Res Function(HwChange_SetFirmware) _then) = _$HwChange_SetFirmwareCopyWithImpl;
@useResult
$Res call({
 bool uefi, bool secureBoot, String? storage
});




}
/// @nodoc
class _$HwChange_SetFirmwareCopyWithImpl<$Res>
    implements $HwChange_SetFirmwareCopyWith<$Res> {
  _$HwChange_SetFirmwareCopyWithImpl(this._self, this._then);

  final HwChange_SetFirmware _self;
  final $Res Function(HwChange_SetFirmware) _then;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? uefi = null,Object? secureBoot = null,Object? storage = freezed,}) {
  return _then(HwChange_SetFirmware(
uefi: null == uefi ? _self.uefi : uefi // ignore: cast_nullable_to_non_nullable
as bool,secureBoot: null == secureBoot ? _self.secureBoot : secureBoot // ignore: cast_nullable_to_non_nullable
as bool,storage: freezed == storage ? _self.storage : storage // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc


class HwChange_SetDisplay extends HwChange {
  const HwChange_SetDisplay({this.protocol, this.listen, this.gpu}): super._();
  

 final  String? protocol;
 final  String? listen;
 final  String? gpu;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HwChange_SetDisplayCopyWith<HwChange_SetDisplay> get copyWith => _$HwChange_SetDisplayCopyWithImpl<HwChange_SetDisplay>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is HwChange_SetDisplay&&(identical(other.protocol, protocol) || other.protocol == protocol)&&(identical(other.listen, listen) || other.listen == listen)&&(identical(other.gpu, gpu) || other.gpu == gpu));
}


@override
int get hashCode {
    return Object.hash(runtimeType,protocol,listen,gpu);
}

@override
String toString() {
    return 'HwChange.setDisplay(protocol: $protocol, listen: $listen, gpu: $gpu)';
}


}

/// @nodoc
abstract mixin class $HwChange_SetDisplayCopyWith<$Res> implements $HwChangeCopyWith<$Res> {
  factory $HwChange_SetDisplayCopyWith(HwChange_SetDisplay value, $Res Function(HwChange_SetDisplay) _then) = _$HwChange_SetDisplayCopyWithImpl;
@useResult
$Res call({
 String? protocol, String? listen, String? gpu
});




}
/// @nodoc
class _$HwChange_SetDisplayCopyWithImpl<$Res>
    implements $HwChange_SetDisplayCopyWith<$Res> {
  _$HwChange_SetDisplayCopyWithImpl(this._self, this._then);

  final HwChange_SetDisplay _self;
  final $Res Function(HwChange_SetDisplay) _then;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? protocol = freezed,Object? listen = freezed,Object? gpu = freezed,}) {
  return _then(HwChange_SetDisplay(
protocol: freezed == protocol ? _self.protocol : protocol // ignore: cast_nullable_to_non_nullable
as String?,listen: freezed == listen ? _self.listen : listen // ignore: cast_nullable_to_non_nullable
as String?,gpu: freezed == gpu ? _self.gpu : gpu // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc


class HwChange_AddDevice extends HwChange {
  const HwChange_AddDevice({required this.kind, this.host, this.storage, required this.usbNaming}): super._();
  

 final  DeviceKind kind;
 final  HostDevice? host;
 final  String? storage;
 final  UsbNaming usbNaming;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HwChange_AddDeviceCopyWith<HwChange_AddDevice> get copyWith => _$HwChange_AddDeviceCopyWithImpl<HwChange_AddDevice>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is HwChange_AddDevice&&(identical(other.kind, kind) || other.kind == kind)&&(identical(other.host, host) || other.host == host)&&(identical(other.storage, storage) || other.storage == storage)&&(identical(other.usbNaming, usbNaming) || other.usbNaming == usbNaming));
}


@override
int get hashCode {
    return Object.hash(runtimeType,kind,host,storage,usbNaming);
}

@override
String toString() {
    return 'HwChange.addDevice(kind: $kind, host: $host, storage: $storage, usbNaming: $usbNaming)';
}


}

/// @nodoc
abstract mixin class $HwChange_AddDeviceCopyWith<$Res> implements $HwChangeCopyWith<$Res> {
  factory $HwChange_AddDeviceCopyWith(HwChange_AddDevice value, $Res Function(HwChange_AddDevice) _then) = _$HwChange_AddDeviceCopyWithImpl;
@useResult
$Res call({
 DeviceKind kind, HostDevice? host, String? storage, UsbNaming usbNaming
});




}
/// @nodoc
class _$HwChange_AddDeviceCopyWithImpl<$Res>
    implements $HwChange_AddDeviceCopyWith<$Res> {
  _$HwChange_AddDeviceCopyWithImpl(this._self, this._then);

  final HwChange_AddDevice _self;
  final $Res Function(HwChange_AddDevice) _then;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? kind = null,Object? host = freezed,Object? storage = freezed,Object? usbNaming = null,}) {
  return _then(HwChange_AddDevice(
kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as DeviceKind,host: freezed == host ? _self.host : host // ignore: cast_nullable_to_non_nullable
as HostDevice?,storage: freezed == storage ? _self.storage : storage // ignore: cast_nullable_to_non_nullable
as String?,usbNaming: null == usbNaming ? _self.usbNaming : usbNaming // ignore: cast_nullable_to_non_nullable
as UsbNaming,
  ));
}


}

/// @nodoc


class HwChange_RemoveDevice extends HwChange {
  const HwChange_RemoveDevice({required this.key}): super._();
  

 final  String key;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HwChange_RemoveDeviceCopyWith<HwChange_RemoveDevice> get copyWith => _$HwChange_RemoveDeviceCopyWithImpl<HwChange_RemoveDevice>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is HwChange_RemoveDevice&&(identical(other.key, key) || other.key == key));
}


@override
int get hashCode {
    return Object.hash(runtimeType,key);
}

@override
String toString() {
    return 'HwChange.removeDevice(key: $key)';
}


}

/// @nodoc
abstract mixin class $HwChange_RemoveDeviceCopyWith<$Res> implements $HwChangeCopyWith<$Res> {
  factory $HwChange_RemoveDeviceCopyWith(HwChange_RemoveDevice value, $Res Function(HwChange_RemoveDevice) _then) = _$HwChange_RemoveDeviceCopyWithImpl;
@useResult
$Res call({
 String key
});




}
/// @nodoc
class _$HwChange_RemoveDeviceCopyWithImpl<$Res>
    implements $HwChange_RemoveDeviceCopyWith<$Res> {
  _$HwChange_RemoveDeviceCopyWithImpl(this._self, this._then);

  final HwChange_RemoveDevice _self;
  final $Res Function(HwChange_RemoveDevice) _then;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? key = null,}) {
  return _then(HwChange_RemoveDevice(
key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class HwChange_Revert extends HwChange {
  const HwChange_Revert({required  List<String> keys}): _keys = keys,super._();
  

 final  List<String> _keys;
 List<String> get keys {
  if (_keys is EqualUnmodifiableListView) return _keys;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_keys);
}


/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HwChange_RevertCopyWith<HwChange_Revert> get copyWith => _$HwChange_RevertCopyWithImpl<HwChange_Revert>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is HwChange_Revert&&const DeepCollectionEquality().equals(other.keys, _keys));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_keys));
}

@override
String toString() {
    return 'HwChange.revert(keys: $keys)';
}


}

/// @nodoc
abstract mixin class $HwChange_RevertCopyWith<$Res> implements $HwChangeCopyWith<$Res> {
  factory $HwChange_RevertCopyWith(HwChange_Revert value, $Res Function(HwChange_Revert) _then) = _$HwChange_RevertCopyWithImpl;
@useResult
$Res call({
 List<String> keys
});




}
/// @nodoc
class _$HwChange_RevertCopyWithImpl<$Res>
    implements $HwChange_RevertCopyWith<$Res> {
  _$HwChange_RevertCopyWithImpl(this._self, this._then);

  final HwChange_Revert _self;
  final $Res Function(HwChange_Revert) _then;

/// Create a copy of HwChange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? keys = null,}) {
  return _then(HwChange_Revert(
keys: null == keys ? _self._keys : keys // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}

/// @nodoc
mixin _$ResourceChange {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ResourceChange);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'ResourceChange()';
}


}

/// @nodoc
class $ResourceChangeCopyWith<$Res>  {
$ResourceChangeCopyWith(ResourceChange _, $Res Function(ResourceChange) __);
}


/// Adds pattern-matching-related methods to [ResourceChange].
extension ResourceChangePatterns on ResourceChange {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( ResourceChange_PoolCreate value)?  poolCreate,TResult Function( ResourceChange_PoolSetActive value)?  poolSetActive,TResult Function( ResourceChange_PoolSetAutostart value)?  poolSetAutostart,TResult Function( ResourceChange_PoolRefresh value)?  poolRefresh,TResult Function( ResourceChange_PoolDelete value)?  poolDelete,TResult Function( ResourceChange_VolumeCreate value)?  volumeCreate,TResult Function( ResourceChange_VolumeDelete value)?  volumeDelete,TResult Function( ResourceChange_VolumeResize value)?  volumeResize,TResult Function( ResourceChange_VolumeClone value)?  volumeClone,TResult Function( ResourceChange_NetworkCreate value)?  networkCreate,TResult Function( ResourceChange_NetworkEdit value)?  networkEdit,TResult Function( ResourceChange_NetworkEditBridge value)?  networkEditBridge,TResult Function( ResourceChange_NetworkRestart value)?  networkRestart,TResult Function( ResourceChange_NetworkSetActive value)?  networkSetActive,TResult Function( ResourceChange_NetworkSetAutostart value)?  networkSetAutostart,TResult Function( ResourceChange_NetworkDelete value)?  networkDelete,TResult Function( ResourceChange_NetworkApply value)?  networkApply,TResult Function( ResourceChange_NetworkRevert value)?  networkRevert,required TResult orElse(),}){
final _that = this;
switch (_that) {
case ResourceChange_PoolCreate() when poolCreate != null:
return poolCreate(_that);case ResourceChange_PoolSetActive() when poolSetActive != null:
return poolSetActive(_that);case ResourceChange_PoolSetAutostart() when poolSetAutostart != null:
return poolSetAutostart(_that);case ResourceChange_PoolRefresh() when poolRefresh != null:
return poolRefresh(_that);case ResourceChange_PoolDelete() when poolDelete != null:
return poolDelete(_that);case ResourceChange_VolumeCreate() when volumeCreate != null:
return volumeCreate(_that);case ResourceChange_VolumeDelete() when volumeDelete != null:
return volumeDelete(_that);case ResourceChange_VolumeResize() when volumeResize != null:
return volumeResize(_that);case ResourceChange_VolumeClone() when volumeClone != null:
return volumeClone(_that);case ResourceChange_NetworkCreate() when networkCreate != null:
return networkCreate(_that);case ResourceChange_NetworkEdit() when networkEdit != null:
return networkEdit(_that);case ResourceChange_NetworkEditBridge() when networkEditBridge != null:
return networkEditBridge(_that);case ResourceChange_NetworkRestart() when networkRestart != null:
return networkRestart(_that);case ResourceChange_NetworkSetActive() when networkSetActive != null:
return networkSetActive(_that);case ResourceChange_NetworkSetAutostart() when networkSetAutostart != null:
return networkSetAutostart(_that);case ResourceChange_NetworkDelete() when networkDelete != null:
return networkDelete(_that);case ResourceChange_NetworkApply() when networkApply != null:
return networkApply(_that);case ResourceChange_NetworkRevert() when networkRevert != null:
return networkRevert(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( ResourceChange_PoolCreate value)  poolCreate,required TResult Function( ResourceChange_PoolSetActive value)  poolSetActive,required TResult Function( ResourceChange_PoolSetAutostart value)  poolSetAutostart,required TResult Function( ResourceChange_PoolRefresh value)  poolRefresh,required TResult Function( ResourceChange_PoolDelete value)  poolDelete,required TResult Function( ResourceChange_VolumeCreate value)  volumeCreate,required TResult Function( ResourceChange_VolumeDelete value)  volumeDelete,required TResult Function( ResourceChange_VolumeResize value)  volumeResize,required TResult Function( ResourceChange_VolumeClone value)  volumeClone,required TResult Function( ResourceChange_NetworkCreate value)  networkCreate,required TResult Function( ResourceChange_NetworkEdit value)  networkEdit,required TResult Function( ResourceChange_NetworkEditBridge value)  networkEditBridge,required TResult Function( ResourceChange_NetworkRestart value)  networkRestart,required TResult Function( ResourceChange_NetworkSetActive value)  networkSetActive,required TResult Function( ResourceChange_NetworkSetAutostart value)  networkSetAutostart,required TResult Function( ResourceChange_NetworkDelete value)  networkDelete,required TResult Function( ResourceChange_NetworkApply value)  networkApply,required TResult Function( ResourceChange_NetworkRevert value)  networkRevert,}){
final _that = this;
switch (_that) {
case ResourceChange_PoolCreate():
return poolCreate(_that);case ResourceChange_PoolSetActive():
return poolSetActive(_that);case ResourceChange_PoolSetAutostart():
return poolSetAutostart(_that);case ResourceChange_PoolRefresh():
return poolRefresh(_that);case ResourceChange_PoolDelete():
return poolDelete(_that);case ResourceChange_VolumeCreate():
return volumeCreate(_that);case ResourceChange_VolumeDelete():
return volumeDelete(_that);case ResourceChange_VolumeResize():
return volumeResize(_that);case ResourceChange_VolumeClone():
return volumeClone(_that);case ResourceChange_NetworkCreate():
return networkCreate(_that);case ResourceChange_NetworkEdit():
return networkEdit(_that);case ResourceChange_NetworkEditBridge():
return networkEditBridge(_that);case ResourceChange_NetworkRestart():
return networkRestart(_that);case ResourceChange_NetworkSetActive():
return networkSetActive(_that);case ResourceChange_NetworkSetAutostart():
return networkSetAutostart(_that);case ResourceChange_NetworkDelete():
return networkDelete(_that);case ResourceChange_NetworkApply():
return networkApply(_that);case ResourceChange_NetworkRevert():
return networkRevert(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( ResourceChange_PoolCreate value)?  poolCreate,TResult? Function( ResourceChange_PoolSetActive value)?  poolSetActive,TResult? Function( ResourceChange_PoolSetAutostart value)?  poolSetAutostart,TResult? Function( ResourceChange_PoolRefresh value)?  poolRefresh,TResult? Function( ResourceChange_PoolDelete value)?  poolDelete,TResult? Function( ResourceChange_VolumeCreate value)?  volumeCreate,TResult? Function( ResourceChange_VolumeDelete value)?  volumeDelete,TResult? Function( ResourceChange_VolumeResize value)?  volumeResize,TResult? Function( ResourceChange_VolumeClone value)?  volumeClone,TResult? Function( ResourceChange_NetworkCreate value)?  networkCreate,TResult? Function( ResourceChange_NetworkEdit value)?  networkEdit,TResult? Function( ResourceChange_NetworkEditBridge value)?  networkEditBridge,TResult? Function( ResourceChange_NetworkRestart value)?  networkRestart,TResult? Function( ResourceChange_NetworkSetActive value)?  networkSetActive,TResult? Function( ResourceChange_NetworkSetAutostart value)?  networkSetAutostart,TResult? Function( ResourceChange_NetworkDelete value)?  networkDelete,TResult? Function( ResourceChange_NetworkApply value)?  networkApply,TResult? Function( ResourceChange_NetworkRevert value)?  networkRevert,}){
final _that = this;
switch (_that) {
case ResourceChange_PoolCreate() when poolCreate != null:
return poolCreate(_that);case ResourceChange_PoolSetActive() when poolSetActive != null:
return poolSetActive(_that);case ResourceChange_PoolSetAutostart() when poolSetAutostart != null:
return poolSetAutostart(_that);case ResourceChange_PoolRefresh() when poolRefresh != null:
return poolRefresh(_that);case ResourceChange_PoolDelete() when poolDelete != null:
return poolDelete(_that);case ResourceChange_VolumeCreate() when volumeCreate != null:
return volumeCreate(_that);case ResourceChange_VolumeDelete() when volumeDelete != null:
return volumeDelete(_that);case ResourceChange_VolumeResize() when volumeResize != null:
return volumeResize(_that);case ResourceChange_VolumeClone() when volumeClone != null:
return volumeClone(_that);case ResourceChange_NetworkCreate() when networkCreate != null:
return networkCreate(_that);case ResourceChange_NetworkEdit() when networkEdit != null:
return networkEdit(_that);case ResourceChange_NetworkEditBridge() when networkEditBridge != null:
return networkEditBridge(_that);case ResourceChange_NetworkRestart() when networkRestart != null:
return networkRestart(_that);case ResourceChange_NetworkSetActive() when networkSetActive != null:
return networkSetActive(_that);case ResourceChange_NetworkSetAutostart() when networkSetAutostart != null:
return networkSetAutostart(_that);case ResourceChange_NetworkDelete() when networkDelete != null:
return networkDelete(_that);case ResourceChange_NetworkApply() when networkApply != null:
return networkApply(_that);case ResourceChange_NetworkRevert() when networkRevert != null:
return networkRevert(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( String name,  String poolType,  String source,  String? target,  String? node,  List<String> content,  bool autostart)?  poolCreate,TResult Function( String pool,  bool active)?  poolSetActive,TResult Function( String pool,  bool on_)?  poolSetAutostart,TResult Function( String pool)?  poolRefresh,TResult Function( String pool,  bool deleteStorage)?  poolDelete,TResult Function( String pool,  String name,  BigInt gib,  String format)?  volumeCreate,TResult Function( String pool,  String volume)?  volumeDelete,TResult Function( String pool,  String volume,  BigInt bytes)?  volumeResize,TResult Function( String pool,  String volume,  String name)?  volumeClone,TResult Function( String name,  String mode,  String? node,  String? bridge,  String? cidr,  String? dhcpStart,  String? dhcpEnd,  bool vlanAware,  bool autostart)?  networkCreate,TResult Function( String network,  String mode,  String? bridge,  String? address,  int? prefix,  String? dhcpStart,  String? dhcpEnd,  List<NetHost> hosts,  bool restart,  String? baseXml)?  networkEdit,TResult Function( String network,  String? ports,  String? cidr,  String? gateway,  bool? vlanAware,  bool? autostart)?  networkEditBridge,TResult Function( String network,  String? baseXml)?  networkRestart,TResult Function( String network,  bool active)?  networkSetActive,TResult Function( String network,  bool on_)?  networkSetAutostart,TResult Function( String network)?  networkDelete,TResult Function( String node)?  networkApply,TResult Function( String node)?  networkRevert,required TResult orElse(),}) {final _that = this;
switch (_that) {
case ResourceChange_PoolCreate() when poolCreate != null:
return poolCreate(_that.name,_that.poolType,_that.source,_that.target,_that.node,_that.content,_that.autostart);case ResourceChange_PoolSetActive() when poolSetActive != null:
return poolSetActive(_that.pool,_that.active);case ResourceChange_PoolSetAutostart() when poolSetAutostart != null:
return poolSetAutostart(_that.pool,_that.on_);case ResourceChange_PoolRefresh() when poolRefresh != null:
return poolRefresh(_that.pool);case ResourceChange_PoolDelete() when poolDelete != null:
return poolDelete(_that.pool,_that.deleteStorage);case ResourceChange_VolumeCreate() when volumeCreate != null:
return volumeCreate(_that.pool,_that.name,_that.gib,_that.format);case ResourceChange_VolumeDelete() when volumeDelete != null:
return volumeDelete(_that.pool,_that.volume);case ResourceChange_VolumeResize() when volumeResize != null:
return volumeResize(_that.pool,_that.volume,_that.bytes);case ResourceChange_VolumeClone() when volumeClone != null:
return volumeClone(_that.pool,_that.volume,_that.name);case ResourceChange_NetworkCreate() when networkCreate != null:
return networkCreate(_that.name,_that.mode,_that.node,_that.bridge,_that.cidr,_that.dhcpStart,_that.dhcpEnd,_that.vlanAware,_that.autostart);case ResourceChange_NetworkEdit() when networkEdit != null:
return networkEdit(_that.network,_that.mode,_that.bridge,_that.address,_that.prefix,_that.dhcpStart,_that.dhcpEnd,_that.hosts,_that.restart,_that.baseXml);case ResourceChange_NetworkEditBridge() when networkEditBridge != null:
return networkEditBridge(_that.network,_that.ports,_that.cidr,_that.gateway,_that.vlanAware,_that.autostart);case ResourceChange_NetworkRestart() when networkRestart != null:
return networkRestart(_that.network,_that.baseXml);case ResourceChange_NetworkSetActive() when networkSetActive != null:
return networkSetActive(_that.network,_that.active);case ResourceChange_NetworkSetAutostart() when networkSetAutostart != null:
return networkSetAutostart(_that.network,_that.on_);case ResourceChange_NetworkDelete() when networkDelete != null:
return networkDelete(_that.network);case ResourceChange_NetworkApply() when networkApply != null:
return networkApply(_that.node);case ResourceChange_NetworkRevert() when networkRevert != null:
return networkRevert(_that.node);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( String name,  String poolType,  String source,  String? target,  String? node,  List<String> content,  bool autostart)  poolCreate,required TResult Function( String pool,  bool active)  poolSetActive,required TResult Function( String pool,  bool on_)  poolSetAutostart,required TResult Function( String pool)  poolRefresh,required TResult Function( String pool,  bool deleteStorage)  poolDelete,required TResult Function( String pool,  String name,  BigInt gib,  String format)  volumeCreate,required TResult Function( String pool,  String volume)  volumeDelete,required TResult Function( String pool,  String volume,  BigInt bytes)  volumeResize,required TResult Function( String pool,  String volume,  String name)  volumeClone,required TResult Function( String name,  String mode,  String? node,  String? bridge,  String? cidr,  String? dhcpStart,  String? dhcpEnd,  bool vlanAware,  bool autostart)  networkCreate,required TResult Function( String network,  String mode,  String? bridge,  String? address,  int? prefix,  String? dhcpStart,  String? dhcpEnd,  List<NetHost> hosts,  bool restart,  String? baseXml)  networkEdit,required TResult Function( String network,  String? ports,  String? cidr,  String? gateway,  bool? vlanAware,  bool? autostart)  networkEditBridge,required TResult Function( String network,  String? baseXml)  networkRestart,required TResult Function( String network,  bool active)  networkSetActive,required TResult Function( String network,  bool on_)  networkSetAutostart,required TResult Function( String network)  networkDelete,required TResult Function( String node)  networkApply,required TResult Function( String node)  networkRevert,}) {final _that = this;
switch (_that) {
case ResourceChange_PoolCreate():
return poolCreate(_that.name,_that.poolType,_that.source,_that.target,_that.node,_that.content,_that.autostart);case ResourceChange_PoolSetActive():
return poolSetActive(_that.pool,_that.active);case ResourceChange_PoolSetAutostart():
return poolSetAutostart(_that.pool,_that.on_);case ResourceChange_PoolRefresh():
return poolRefresh(_that.pool);case ResourceChange_PoolDelete():
return poolDelete(_that.pool,_that.deleteStorage);case ResourceChange_VolumeCreate():
return volumeCreate(_that.pool,_that.name,_that.gib,_that.format);case ResourceChange_VolumeDelete():
return volumeDelete(_that.pool,_that.volume);case ResourceChange_VolumeResize():
return volumeResize(_that.pool,_that.volume,_that.bytes);case ResourceChange_VolumeClone():
return volumeClone(_that.pool,_that.volume,_that.name);case ResourceChange_NetworkCreate():
return networkCreate(_that.name,_that.mode,_that.node,_that.bridge,_that.cidr,_that.dhcpStart,_that.dhcpEnd,_that.vlanAware,_that.autostart);case ResourceChange_NetworkEdit():
return networkEdit(_that.network,_that.mode,_that.bridge,_that.address,_that.prefix,_that.dhcpStart,_that.dhcpEnd,_that.hosts,_that.restart,_that.baseXml);case ResourceChange_NetworkEditBridge():
return networkEditBridge(_that.network,_that.ports,_that.cidr,_that.gateway,_that.vlanAware,_that.autostart);case ResourceChange_NetworkRestart():
return networkRestart(_that.network,_that.baseXml);case ResourceChange_NetworkSetActive():
return networkSetActive(_that.network,_that.active);case ResourceChange_NetworkSetAutostart():
return networkSetAutostart(_that.network,_that.on_);case ResourceChange_NetworkDelete():
return networkDelete(_that.network);case ResourceChange_NetworkApply():
return networkApply(_that.node);case ResourceChange_NetworkRevert():
return networkRevert(_that.node);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( String name,  String poolType,  String source,  String? target,  String? node,  List<String> content,  bool autostart)?  poolCreate,TResult? Function( String pool,  bool active)?  poolSetActive,TResult? Function( String pool,  bool on_)?  poolSetAutostart,TResult? Function( String pool)?  poolRefresh,TResult? Function( String pool,  bool deleteStorage)?  poolDelete,TResult? Function( String pool,  String name,  BigInt gib,  String format)?  volumeCreate,TResult? Function( String pool,  String volume)?  volumeDelete,TResult? Function( String pool,  String volume,  BigInt bytes)?  volumeResize,TResult? Function( String pool,  String volume,  String name)?  volumeClone,TResult? Function( String name,  String mode,  String? node,  String? bridge,  String? cidr,  String? dhcpStart,  String? dhcpEnd,  bool vlanAware,  bool autostart)?  networkCreate,TResult? Function( String network,  String mode,  String? bridge,  String? address,  int? prefix,  String? dhcpStart,  String? dhcpEnd,  List<NetHost> hosts,  bool restart,  String? baseXml)?  networkEdit,TResult? Function( String network,  String? ports,  String? cidr,  String? gateway,  bool? vlanAware,  bool? autostart)?  networkEditBridge,TResult? Function( String network,  String? baseXml)?  networkRestart,TResult? Function( String network,  bool active)?  networkSetActive,TResult? Function( String network,  bool on_)?  networkSetAutostart,TResult? Function( String network)?  networkDelete,TResult? Function( String node)?  networkApply,TResult? Function( String node)?  networkRevert,}) {final _that = this;
switch (_that) {
case ResourceChange_PoolCreate() when poolCreate != null:
return poolCreate(_that.name,_that.poolType,_that.source,_that.target,_that.node,_that.content,_that.autostart);case ResourceChange_PoolSetActive() when poolSetActive != null:
return poolSetActive(_that.pool,_that.active);case ResourceChange_PoolSetAutostart() when poolSetAutostart != null:
return poolSetAutostart(_that.pool,_that.on_);case ResourceChange_PoolRefresh() when poolRefresh != null:
return poolRefresh(_that.pool);case ResourceChange_PoolDelete() when poolDelete != null:
return poolDelete(_that.pool,_that.deleteStorage);case ResourceChange_VolumeCreate() when volumeCreate != null:
return volumeCreate(_that.pool,_that.name,_that.gib,_that.format);case ResourceChange_VolumeDelete() when volumeDelete != null:
return volumeDelete(_that.pool,_that.volume);case ResourceChange_VolumeResize() when volumeResize != null:
return volumeResize(_that.pool,_that.volume,_that.bytes);case ResourceChange_VolumeClone() when volumeClone != null:
return volumeClone(_that.pool,_that.volume,_that.name);case ResourceChange_NetworkCreate() when networkCreate != null:
return networkCreate(_that.name,_that.mode,_that.node,_that.bridge,_that.cidr,_that.dhcpStart,_that.dhcpEnd,_that.vlanAware,_that.autostart);case ResourceChange_NetworkEdit() when networkEdit != null:
return networkEdit(_that.network,_that.mode,_that.bridge,_that.address,_that.prefix,_that.dhcpStart,_that.dhcpEnd,_that.hosts,_that.restart,_that.baseXml);case ResourceChange_NetworkEditBridge() when networkEditBridge != null:
return networkEditBridge(_that.network,_that.ports,_that.cidr,_that.gateway,_that.vlanAware,_that.autostart);case ResourceChange_NetworkRestart() when networkRestart != null:
return networkRestart(_that.network,_that.baseXml);case ResourceChange_NetworkSetActive() when networkSetActive != null:
return networkSetActive(_that.network,_that.active);case ResourceChange_NetworkSetAutostart() when networkSetAutostart != null:
return networkSetAutostart(_that.network,_that.on_);case ResourceChange_NetworkDelete() when networkDelete != null:
return networkDelete(_that.network);case ResourceChange_NetworkApply() when networkApply != null:
return networkApply(_that.node);case ResourceChange_NetworkRevert() when networkRevert != null:
return networkRevert(_that.node);case _:
  return null;

}
}

}

/// @nodoc


class ResourceChange_PoolCreate extends ResourceChange {
  const ResourceChange_PoolCreate({required this.name, required this.poolType, required this.source, this.target, this.node, required  List<String> content, required this.autostart}): _content = content,super._();
  

 final  String name;
 final  String poolType;
 final  String source;
 final  String? target;
 final  String? node;
 final  List<String> _content;
 List<String> get content {
  if (_content is EqualUnmodifiableListView) return _content;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_content);
}

 final  bool autostart;

/// Create a copy of ResourceChange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ResourceChange_PoolCreateCopyWith<ResourceChange_PoolCreate> get copyWith => _$ResourceChange_PoolCreateCopyWithImpl<ResourceChange_PoolCreate>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ResourceChange_PoolCreate&&(identical(other.name, name) || other.name == name)&&(identical(other.poolType, poolType) || other.poolType == poolType)&&(identical(other.source, source) || other.source == source)&&(identical(other.target, target) || other.target == target)&&(identical(other.node, node) || other.node == node)&&const DeepCollectionEquality().equals(other.content, _content)&&(identical(other.autostart, autostart) || other.autostart == autostart));
}


@override
int get hashCode {
    return Object.hash(runtimeType,name,poolType,source,target,node,const DeepCollectionEquality().hash(_content),autostart);
}

@override
String toString() {
    return 'ResourceChange.poolCreate(name: $name, poolType: $poolType, source: $source, target: $target, node: $node, content: $content, autostart: $autostart)';
}


}

/// @nodoc
abstract mixin class $ResourceChange_PoolCreateCopyWith<$Res> implements $ResourceChangeCopyWith<$Res> {
  factory $ResourceChange_PoolCreateCopyWith(ResourceChange_PoolCreate value, $Res Function(ResourceChange_PoolCreate) _then) = _$ResourceChange_PoolCreateCopyWithImpl;
@useResult
$Res call({
 String name, String poolType, String source, String? target, String? node, List<String> content, bool autostart
});




}
/// @nodoc
class _$ResourceChange_PoolCreateCopyWithImpl<$Res>
    implements $ResourceChange_PoolCreateCopyWith<$Res> {
  _$ResourceChange_PoolCreateCopyWithImpl(this._self, this._then);

  final ResourceChange_PoolCreate _self;
  final $Res Function(ResourceChange_PoolCreate) _then;

/// Create a copy of ResourceChange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? name = null,Object? poolType = null,Object? source = null,Object? target = freezed,Object? node = freezed,Object? content = null,Object? autostart = null,}) {
  return _then(ResourceChange_PoolCreate(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,poolType: null == poolType ? _self.poolType : poolType // ignore: cast_nullable_to_non_nullable
as String,source: null == source ? _self.source : source // ignore: cast_nullable_to_non_nullable
as String,target: freezed == target ? _self.target : target // ignore: cast_nullable_to_non_nullable
as String?,node: freezed == node ? _self.node : node // ignore: cast_nullable_to_non_nullable
as String?,content: null == content ? _self._content : content // ignore: cast_nullable_to_non_nullable
as List<String>,autostart: null == autostart ? _self.autostart : autostart // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class ResourceChange_PoolSetActive extends ResourceChange {
  const ResourceChange_PoolSetActive({required this.pool, required this.active}): super._();
  

 final  String pool;
 final  bool active;

/// Create a copy of ResourceChange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ResourceChange_PoolSetActiveCopyWith<ResourceChange_PoolSetActive> get copyWith => _$ResourceChange_PoolSetActiveCopyWithImpl<ResourceChange_PoolSetActive>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ResourceChange_PoolSetActive&&(identical(other.pool, pool) || other.pool == pool)&&(identical(other.active, active) || other.active == active));
}


@override
int get hashCode {
    return Object.hash(runtimeType,pool,active);
}

@override
String toString() {
    return 'ResourceChange.poolSetActive(pool: $pool, active: $active)';
}


}

/// @nodoc
abstract mixin class $ResourceChange_PoolSetActiveCopyWith<$Res> implements $ResourceChangeCopyWith<$Res> {
  factory $ResourceChange_PoolSetActiveCopyWith(ResourceChange_PoolSetActive value, $Res Function(ResourceChange_PoolSetActive) _then) = _$ResourceChange_PoolSetActiveCopyWithImpl;
@useResult
$Res call({
 String pool, bool active
});




}
/// @nodoc
class _$ResourceChange_PoolSetActiveCopyWithImpl<$Res>
    implements $ResourceChange_PoolSetActiveCopyWith<$Res> {
  _$ResourceChange_PoolSetActiveCopyWithImpl(this._self, this._then);

  final ResourceChange_PoolSetActive _self;
  final $Res Function(ResourceChange_PoolSetActive) _then;

/// Create a copy of ResourceChange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? pool = null,Object? active = null,}) {
  return _then(ResourceChange_PoolSetActive(
pool: null == pool ? _self.pool : pool // ignore: cast_nullable_to_non_nullable
as String,active: null == active ? _self.active : active // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class ResourceChange_PoolSetAutostart extends ResourceChange {
  const ResourceChange_PoolSetAutostart({required this.pool, required this.on_}): super._();
  

 final  String pool;
 final  bool on_;

/// Create a copy of ResourceChange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ResourceChange_PoolSetAutostartCopyWith<ResourceChange_PoolSetAutostart> get copyWith => _$ResourceChange_PoolSetAutostartCopyWithImpl<ResourceChange_PoolSetAutostart>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ResourceChange_PoolSetAutostart&&(identical(other.pool, pool) || other.pool == pool)&&(identical(other.on_, on_) || other.on_ == on_));
}


@override
int get hashCode {
    return Object.hash(runtimeType,pool,on_);
}

@override
String toString() {
    return 'ResourceChange.poolSetAutostart(pool: $pool, on_: $on_)';
}


}

/// @nodoc
abstract mixin class $ResourceChange_PoolSetAutostartCopyWith<$Res> implements $ResourceChangeCopyWith<$Res> {
  factory $ResourceChange_PoolSetAutostartCopyWith(ResourceChange_PoolSetAutostart value, $Res Function(ResourceChange_PoolSetAutostart) _then) = _$ResourceChange_PoolSetAutostartCopyWithImpl;
@useResult
$Res call({
 String pool, bool on_
});




}
/// @nodoc
class _$ResourceChange_PoolSetAutostartCopyWithImpl<$Res>
    implements $ResourceChange_PoolSetAutostartCopyWith<$Res> {
  _$ResourceChange_PoolSetAutostartCopyWithImpl(this._self, this._then);

  final ResourceChange_PoolSetAutostart _self;
  final $Res Function(ResourceChange_PoolSetAutostart) _then;

/// Create a copy of ResourceChange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? pool = null,Object? on_ = null,}) {
  return _then(ResourceChange_PoolSetAutostart(
pool: null == pool ? _self.pool : pool // ignore: cast_nullable_to_non_nullable
as String,on_: null == on_ ? _self.on_ : on_ // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class ResourceChange_PoolRefresh extends ResourceChange {
  const ResourceChange_PoolRefresh({required this.pool}): super._();
  

 final  String pool;

/// Create a copy of ResourceChange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ResourceChange_PoolRefreshCopyWith<ResourceChange_PoolRefresh> get copyWith => _$ResourceChange_PoolRefreshCopyWithImpl<ResourceChange_PoolRefresh>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ResourceChange_PoolRefresh&&(identical(other.pool, pool) || other.pool == pool));
}


@override
int get hashCode {
    return Object.hash(runtimeType,pool);
}

@override
String toString() {
    return 'ResourceChange.poolRefresh(pool: $pool)';
}


}

/// @nodoc
abstract mixin class $ResourceChange_PoolRefreshCopyWith<$Res> implements $ResourceChangeCopyWith<$Res> {
  factory $ResourceChange_PoolRefreshCopyWith(ResourceChange_PoolRefresh value, $Res Function(ResourceChange_PoolRefresh) _then) = _$ResourceChange_PoolRefreshCopyWithImpl;
@useResult
$Res call({
 String pool
});




}
/// @nodoc
class _$ResourceChange_PoolRefreshCopyWithImpl<$Res>
    implements $ResourceChange_PoolRefreshCopyWith<$Res> {
  _$ResourceChange_PoolRefreshCopyWithImpl(this._self, this._then);

  final ResourceChange_PoolRefresh _self;
  final $Res Function(ResourceChange_PoolRefresh) _then;

/// Create a copy of ResourceChange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? pool = null,}) {
  return _then(ResourceChange_PoolRefresh(
pool: null == pool ? _self.pool : pool // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class ResourceChange_PoolDelete extends ResourceChange {
  const ResourceChange_PoolDelete({required this.pool, required this.deleteStorage}): super._();
  

 final  String pool;
 final  bool deleteStorage;

/// Create a copy of ResourceChange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ResourceChange_PoolDeleteCopyWith<ResourceChange_PoolDelete> get copyWith => _$ResourceChange_PoolDeleteCopyWithImpl<ResourceChange_PoolDelete>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ResourceChange_PoolDelete&&(identical(other.pool, pool) || other.pool == pool)&&(identical(other.deleteStorage, deleteStorage) || other.deleteStorage == deleteStorage));
}


@override
int get hashCode {
    return Object.hash(runtimeType,pool,deleteStorage);
}

@override
String toString() {
    return 'ResourceChange.poolDelete(pool: $pool, deleteStorage: $deleteStorage)';
}


}

/// @nodoc
abstract mixin class $ResourceChange_PoolDeleteCopyWith<$Res> implements $ResourceChangeCopyWith<$Res> {
  factory $ResourceChange_PoolDeleteCopyWith(ResourceChange_PoolDelete value, $Res Function(ResourceChange_PoolDelete) _then) = _$ResourceChange_PoolDeleteCopyWithImpl;
@useResult
$Res call({
 String pool, bool deleteStorage
});




}
/// @nodoc
class _$ResourceChange_PoolDeleteCopyWithImpl<$Res>
    implements $ResourceChange_PoolDeleteCopyWith<$Res> {
  _$ResourceChange_PoolDeleteCopyWithImpl(this._self, this._then);

  final ResourceChange_PoolDelete _self;
  final $Res Function(ResourceChange_PoolDelete) _then;

/// Create a copy of ResourceChange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? pool = null,Object? deleteStorage = null,}) {
  return _then(ResourceChange_PoolDelete(
pool: null == pool ? _self.pool : pool // ignore: cast_nullable_to_non_nullable
as String,deleteStorage: null == deleteStorage ? _self.deleteStorage : deleteStorage // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class ResourceChange_VolumeCreate extends ResourceChange {
  const ResourceChange_VolumeCreate({required this.pool, required this.name, required this.gib, required this.format}): super._();
  

 final  String pool;
 final  String name;
 final  BigInt gib;
 final  String format;

/// Create a copy of ResourceChange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ResourceChange_VolumeCreateCopyWith<ResourceChange_VolumeCreate> get copyWith => _$ResourceChange_VolumeCreateCopyWithImpl<ResourceChange_VolumeCreate>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ResourceChange_VolumeCreate&&(identical(other.pool, pool) || other.pool == pool)&&(identical(other.name, name) || other.name == name)&&(identical(other.gib, gib) || other.gib == gib)&&(identical(other.format, format) || other.format == format));
}


@override
int get hashCode {
    return Object.hash(runtimeType,pool,name,gib,format);
}

@override
String toString() {
    return 'ResourceChange.volumeCreate(pool: $pool, name: $name, gib: $gib, format: $format)';
}


}

/// @nodoc
abstract mixin class $ResourceChange_VolumeCreateCopyWith<$Res> implements $ResourceChangeCopyWith<$Res> {
  factory $ResourceChange_VolumeCreateCopyWith(ResourceChange_VolumeCreate value, $Res Function(ResourceChange_VolumeCreate) _then) = _$ResourceChange_VolumeCreateCopyWithImpl;
@useResult
$Res call({
 String pool, String name, BigInt gib, String format
});




}
/// @nodoc
class _$ResourceChange_VolumeCreateCopyWithImpl<$Res>
    implements $ResourceChange_VolumeCreateCopyWith<$Res> {
  _$ResourceChange_VolumeCreateCopyWithImpl(this._self, this._then);

  final ResourceChange_VolumeCreate _self;
  final $Res Function(ResourceChange_VolumeCreate) _then;

/// Create a copy of ResourceChange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? pool = null,Object? name = null,Object? gib = null,Object? format = null,}) {
  return _then(ResourceChange_VolumeCreate(
pool: null == pool ? _self.pool : pool // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,gib: null == gib ? _self.gib : gib // ignore: cast_nullable_to_non_nullable
as BigInt,format: null == format ? _self.format : format // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class ResourceChange_VolumeDelete extends ResourceChange {
  const ResourceChange_VolumeDelete({required this.pool, required this.volume}): super._();
  

 final  String pool;
 final  String volume;

/// Create a copy of ResourceChange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ResourceChange_VolumeDeleteCopyWith<ResourceChange_VolumeDelete> get copyWith => _$ResourceChange_VolumeDeleteCopyWithImpl<ResourceChange_VolumeDelete>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ResourceChange_VolumeDelete&&(identical(other.pool, pool) || other.pool == pool)&&(identical(other.volume, volume) || other.volume == volume));
}


@override
int get hashCode {
    return Object.hash(runtimeType,pool,volume);
}

@override
String toString() {
    return 'ResourceChange.volumeDelete(pool: $pool, volume: $volume)';
}


}

/// @nodoc
abstract mixin class $ResourceChange_VolumeDeleteCopyWith<$Res> implements $ResourceChangeCopyWith<$Res> {
  factory $ResourceChange_VolumeDeleteCopyWith(ResourceChange_VolumeDelete value, $Res Function(ResourceChange_VolumeDelete) _then) = _$ResourceChange_VolumeDeleteCopyWithImpl;
@useResult
$Res call({
 String pool, String volume
});




}
/// @nodoc
class _$ResourceChange_VolumeDeleteCopyWithImpl<$Res>
    implements $ResourceChange_VolumeDeleteCopyWith<$Res> {
  _$ResourceChange_VolumeDeleteCopyWithImpl(this._self, this._then);

  final ResourceChange_VolumeDelete _self;
  final $Res Function(ResourceChange_VolumeDelete) _then;

/// Create a copy of ResourceChange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? pool = null,Object? volume = null,}) {
  return _then(ResourceChange_VolumeDelete(
pool: null == pool ? _self.pool : pool // ignore: cast_nullable_to_non_nullable
as String,volume: null == volume ? _self.volume : volume // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class ResourceChange_VolumeResize extends ResourceChange {
  const ResourceChange_VolumeResize({required this.pool, required this.volume, required this.bytes}): super._();
  

 final  String pool;
 final  String volume;
 final  BigInt bytes;

/// Create a copy of ResourceChange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ResourceChange_VolumeResizeCopyWith<ResourceChange_VolumeResize> get copyWith => _$ResourceChange_VolumeResizeCopyWithImpl<ResourceChange_VolumeResize>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ResourceChange_VolumeResize&&(identical(other.pool, pool) || other.pool == pool)&&(identical(other.volume, volume) || other.volume == volume)&&(identical(other.bytes, bytes) || other.bytes == bytes));
}


@override
int get hashCode {
    return Object.hash(runtimeType,pool,volume,bytes);
}

@override
String toString() {
    return 'ResourceChange.volumeResize(pool: $pool, volume: $volume, bytes: $bytes)';
}


}

/// @nodoc
abstract mixin class $ResourceChange_VolumeResizeCopyWith<$Res> implements $ResourceChangeCopyWith<$Res> {
  factory $ResourceChange_VolumeResizeCopyWith(ResourceChange_VolumeResize value, $Res Function(ResourceChange_VolumeResize) _then) = _$ResourceChange_VolumeResizeCopyWithImpl;
@useResult
$Res call({
 String pool, String volume, BigInt bytes
});




}
/// @nodoc
class _$ResourceChange_VolumeResizeCopyWithImpl<$Res>
    implements $ResourceChange_VolumeResizeCopyWith<$Res> {
  _$ResourceChange_VolumeResizeCopyWithImpl(this._self, this._then);

  final ResourceChange_VolumeResize _self;
  final $Res Function(ResourceChange_VolumeResize) _then;

/// Create a copy of ResourceChange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? pool = null,Object? volume = null,Object? bytes = null,}) {
  return _then(ResourceChange_VolumeResize(
pool: null == pool ? _self.pool : pool // ignore: cast_nullable_to_non_nullable
as String,volume: null == volume ? _self.volume : volume // ignore: cast_nullable_to_non_nullable
as String,bytes: null == bytes ? _self.bytes : bytes // ignore: cast_nullable_to_non_nullable
as BigInt,
  ));
}


}

/// @nodoc


class ResourceChange_VolumeClone extends ResourceChange {
  const ResourceChange_VolumeClone({required this.pool, required this.volume, required this.name}): super._();
  

 final  String pool;
 final  String volume;
 final  String name;

/// Create a copy of ResourceChange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ResourceChange_VolumeCloneCopyWith<ResourceChange_VolumeClone> get copyWith => _$ResourceChange_VolumeCloneCopyWithImpl<ResourceChange_VolumeClone>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ResourceChange_VolumeClone&&(identical(other.pool, pool) || other.pool == pool)&&(identical(other.volume, volume) || other.volume == volume)&&(identical(other.name, name) || other.name == name));
}


@override
int get hashCode {
    return Object.hash(runtimeType,pool,volume,name);
}

@override
String toString() {
    return 'ResourceChange.volumeClone(pool: $pool, volume: $volume, name: $name)';
}


}

/// @nodoc
abstract mixin class $ResourceChange_VolumeCloneCopyWith<$Res> implements $ResourceChangeCopyWith<$Res> {
  factory $ResourceChange_VolumeCloneCopyWith(ResourceChange_VolumeClone value, $Res Function(ResourceChange_VolumeClone) _then) = _$ResourceChange_VolumeCloneCopyWithImpl;
@useResult
$Res call({
 String pool, String volume, String name
});




}
/// @nodoc
class _$ResourceChange_VolumeCloneCopyWithImpl<$Res>
    implements $ResourceChange_VolumeCloneCopyWith<$Res> {
  _$ResourceChange_VolumeCloneCopyWithImpl(this._self, this._then);

  final ResourceChange_VolumeClone _self;
  final $Res Function(ResourceChange_VolumeClone) _then;

/// Create a copy of ResourceChange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? pool = null,Object? volume = null,Object? name = null,}) {
  return _then(ResourceChange_VolumeClone(
pool: null == pool ? _self.pool : pool // ignore: cast_nullable_to_non_nullable
as String,volume: null == volume ? _self.volume : volume // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class ResourceChange_NetworkCreate extends ResourceChange {
  const ResourceChange_NetworkCreate({required this.name, required this.mode, this.node, this.bridge, this.cidr, this.dhcpStart, this.dhcpEnd, required this.vlanAware, required this.autostart}): super._();
  

 final  String name;
 final  String mode;
 final  String? node;
 final  String? bridge;
 final  String? cidr;
 final  String? dhcpStart;
 final  String? dhcpEnd;
 final  bool vlanAware;
 final  bool autostart;

/// Create a copy of ResourceChange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ResourceChange_NetworkCreateCopyWith<ResourceChange_NetworkCreate> get copyWith => _$ResourceChange_NetworkCreateCopyWithImpl<ResourceChange_NetworkCreate>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ResourceChange_NetworkCreate&&(identical(other.name, name) || other.name == name)&&(identical(other.mode, mode) || other.mode == mode)&&(identical(other.node, node) || other.node == node)&&(identical(other.bridge, bridge) || other.bridge == bridge)&&(identical(other.cidr, cidr) || other.cidr == cidr)&&(identical(other.dhcpStart, dhcpStart) || other.dhcpStart == dhcpStart)&&(identical(other.dhcpEnd, dhcpEnd) || other.dhcpEnd == dhcpEnd)&&(identical(other.vlanAware, vlanAware) || other.vlanAware == vlanAware)&&(identical(other.autostart, autostart) || other.autostart == autostart));
}


@override
int get hashCode {
    return Object.hash(runtimeType,name,mode,node,bridge,cidr,dhcpStart,dhcpEnd,vlanAware,autostart);
}

@override
String toString() {
    return 'ResourceChange.networkCreate(name: $name, mode: $mode, node: $node, bridge: $bridge, cidr: $cidr, dhcpStart: $dhcpStart, dhcpEnd: $dhcpEnd, vlanAware: $vlanAware, autostart: $autostart)';
}


}

/// @nodoc
abstract mixin class $ResourceChange_NetworkCreateCopyWith<$Res> implements $ResourceChangeCopyWith<$Res> {
  factory $ResourceChange_NetworkCreateCopyWith(ResourceChange_NetworkCreate value, $Res Function(ResourceChange_NetworkCreate) _then) = _$ResourceChange_NetworkCreateCopyWithImpl;
@useResult
$Res call({
 String name, String mode, String? node, String? bridge, String? cidr, String? dhcpStart, String? dhcpEnd, bool vlanAware, bool autostart
});




}
/// @nodoc
class _$ResourceChange_NetworkCreateCopyWithImpl<$Res>
    implements $ResourceChange_NetworkCreateCopyWith<$Res> {
  _$ResourceChange_NetworkCreateCopyWithImpl(this._self, this._then);

  final ResourceChange_NetworkCreate _self;
  final $Res Function(ResourceChange_NetworkCreate) _then;

/// Create a copy of ResourceChange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? name = null,Object? mode = null,Object? node = freezed,Object? bridge = freezed,Object? cidr = freezed,Object? dhcpStart = freezed,Object? dhcpEnd = freezed,Object? vlanAware = null,Object? autostart = null,}) {
  return _then(ResourceChange_NetworkCreate(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,mode: null == mode ? _self.mode : mode // ignore: cast_nullable_to_non_nullable
as String,node: freezed == node ? _self.node : node // ignore: cast_nullable_to_non_nullable
as String?,bridge: freezed == bridge ? _self.bridge : bridge // ignore: cast_nullable_to_non_nullable
as String?,cidr: freezed == cidr ? _self.cidr : cidr // ignore: cast_nullable_to_non_nullable
as String?,dhcpStart: freezed == dhcpStart ? _self.dhcpStart : dhcpStart // ignore: cast_nullable_to_non_nullable
as String?,dhcpEnd: freezed == dhcpEnd ? _self.dhcpEnd : dhcpEnd // ignore: cast_nullable_to_non_nullable
as String?,vlanAware: null == vlanAware ? _self.vlanAware : vlanAware // ignore: cast_nullable_to_non_nullable
as bool,autostart: null == autostart ? _self.autostart : autostart // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class ResourceChange_NetworkEdit extends ResourceChange {
  const ResourceChange_NetworkEdit({required this.network, required this.mode, this.bridge, this.address, this.prefix, this.dhcpStart, this.dhcpEnd, required  List<NetHost> hosts, required this.restart, this.baseXml}): _hosts = hosts,super._();
  

 final  String network;
 final  String mode;
 final  String? bridge;
 final  String? address;
 final  int? prefix;
 final  String? dhcpStart;
 final  String? dhcpEnd;
 final  List<NetHost> _hosts;
 List<NetHost> get hosts {
  if (_hosts is EqualUnmodifiableListView) return _hosts;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_hosts);
}

 final  bool restart;
 final  String? baseXml;

/// Create a copy of ResourceChange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ResourceChange_NetworkEditCopyWith<ResourceChange_NetworkEdit> get copyWith => _$ResourceChange_NetworkEditCopyWithImpl<ResourceChange_NetworkEdit>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ResourceChange_NetworkEdit&&(identical(other.network, network) || other.network == network)&&(identical(other.mode, mode) || other.mode == mode)&&(identical(other.bridge, bridge) || other.bridge == bridge)&&(identical(other.address, address) || other.address == address)&&(identical(other.prefix, prefix) || other.prefix == prefix)&&(identical(other.dhcpStart, dhcpStart) || other.dhcpStart == dhcpStart)&&(identical(other.dhcpEnd, dhcpEnd) || other.dhcpEnd == dhcpEnd)&&const DeepCollectionEquality().equals(other.hosts, _hosts)&&(identical(other.restart, restart) || other.restart == restart)&&(identical(other.baseXml, baseXml) || other.baseXml == baseXml));
}


@override
int get hashCode {
    return Object.hash(runtimeType,network,mode,bridge,address,prefix,dhcpStart,dhcpEnd,const DeepCollectionEquality().hash(_hosts),restart,baseXml);
}

@override
String toString() {
    return 'ResourceChange.networkEdit(network: $network, mode: $mode, bridge: $bridge, address: $address, prefix: $prefix, dhcpStart: $dhcpStart, dhcpEnd: $dhcpEnd, hosts: $hosts, restart: $restart, baseXml: $baseXml)';
}


}

/// @nodoc
abstract mixin class $ResourceChange_NetworkEditCopyWith<$Res> implements $ResourceChangeCopyWith<$Res> {
  factory $ResourceChange_NetworkEditCopyWith(ResourceChange_NetworkEdit value, $Res Function(ResourceChange_NetworkEdit) _then) = _$ResourceChange_NetworkEditCopyWithImpl;
@useResult
$Res call({
 String network, String mode, String? bridge, String? address, int? prefix, String? dhcpStart, String? dhcpEnd, List<NetHost> hosts, bool restart, String? baseXml
});




}
/// @nodoc
class _$ResourceChange_NetworkEditCopyWithImpl<$Res>
    implements $ResourceChange_NetworkEditCopyWith<$Res> {
  _$ResourceChange_NetworkEditCopyWithImpl(this._self, this._then);

  final ResourceChange_NetworkEdit _self;
  final $Res Function(ResourceChange_NetworkEdit) _then;

/// Create a copy of ResourceChange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? network = null,Object? mode = null,Object? bridge = freezed,Object? address = freezed,Object? prefix = freezed,Object? dhcpStart = freezed,Object? dhcpEnd = freezed,Object? hosts = null,Object? restart = null,Object? baseXml = freezed,}) {
  return _then(ResourceChange_NetworkEdit(
network: null == network ? _self.network : network // ignore: cast_nullable_to_non_nullable
as String,mode: null == mode ? _self.mode : mode // ignore: cast_nullable_to_non_nullable
as String,bridge: freezed == bridge ? _self.bridge : bridge // ignore: cast_nullable_to_non_nullable
as String?,address: freezed == address ? _self.address : address // ignore: cast_nullable_to_non_nullable
as String?,prefix: freezed == prefix ? _self.prefix : prefix // ignore: cast_nullable_to_non_nullable
as int?,dhcpStart: freezed == dhcpStart ? _self.dhcpStart : dhcpStart // ignore: cast_nullable_to_non_nullable
as String?,dhcpEnd: freezed == dhcpEnd ? _self.dhcpEnd : dhcpEnd // ignore: cast_nullable_to_non_nullable
as String?,hosts: null == hosts ? _self._hosts : hosts // ignore: cast_nullable_to_non_nullable
as List<NetHost>,restart: null == restart ? _self.restart : restart // ignore: cast_nullable_to_non_nullable
as bool,baseXml: freezed == baseXml ? _self.baseXml : baseXml // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc


class ResourceChange_NetworkEditBridge extends ResourceChange {
  const ResourceChange_NetworkEditBridge({required this.network, this.ports, this.cidr, this.gateway, this.vlanAware, this.autostart}): super._();
  

 final  String network;
 final  String? ports;
 final  String? cidr;
 final  String? gateway;
 final  bool? vlanAware;
 final  bool? autostart;

/// Create a copy of ResourceChange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ResourceChange_NetworkEditBridgeCopyWith<ResourceChange_NetworkEditBridge> get copyWith => _$ResourceChange_NetworkEditBridgeCopyWithImpl<ResourceChange_NetworkEditBridge>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ResourceChange_NetworkEditBridge&&(identical(other.network, network) || other.network == network)&&(identical(other.ports, ports) || other.ports == ports)&&(identical(other.cidr, cidr) || other.cidr == cidr)&&(identical(other.gateway, gateway) || other.gateway == gateway)&&(identical(other.vlanAware, vlanAware) || other.vlanAware == vlanAware)&&(identical(other.autostart, autostart) || other.autostart == autostart));
}


@override
int get hashCode {
    return Object.hash(runtimeType,network,ports,cidr,gateway,vlanAware,autostart);
}

@override
String toString() {
    return 'ResourceChange.networkEditBridge(network: $network, ports: $ports, cidr: $cidr, gateway: $gateway, vlanAware: $vlanAware, autostart: $autostart)';
}


}

/// @nodoc
abstract mixin class $ResourceChange_NetworkEditBridgeCopyWith<$Res> implements $ResourceChangeCopyWith<$Res> {
  factory $ResourceChange_NetworkEditBridgeCopyWith(ResourceChange_NetworkEditBridge value, $Res Function(ResourceChange_NetworkEditBridge) _then) = _$ResourceChange_NetworkEditBridgeCopyWithImpl;
@useResult
$Res call({
 String network, String? ports, String? cidr, String? gateway, bool? vlanAware, bool? autostart
});




}
/// @nodoc
class _$ResourceChange_NetworkEditBridgeCopyWithImpl<$Res>
    implements $ResourceChange_NetworkEditBridgeCopyWith<$Res> {
  _$ResourceChange_NetworkEditBridgeCopyWithImpl(this._self, this._then);

  final ResourceChange_NetworkEditBridge _self;
  final $Res Function(ResourceChange_NetworkEditBridge) _then;

/// Create a copy of ResourceChange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? network = null,Object? ports = freezed,Object? cidr = freezed,Object? gateway = freezed,Object? vlanAware = freezed,Object? autostart = freezed,}) {
  return _then(ResourceChange_NetworkEditBridge(
network: null == network ? _self.network : network // ignore: cast_nullable_to_non_nullable
as String,ports: freezed == ports ? _self.ports : ports // ignore: cast_nullable_to_non_nullable
as String?,cidr: freezed == cidr ? _self.cidr : cidr // ignore: cast_nullable_to_non_nullable
as String?,gateway: freezed == gateway ? _self.gateway : gateway // ignore: cast_nullable_to_non_nullable
as String?,vlanAware: freezed == vlanAware ? _self.vlanAware : vlanAware // ignore: cast_nullable_to_non_nullable
as bool?,autostart: freezed == autostart ? _self.autostart : autostart // ignore: cast_nullable_to_non_nullable
as bool?,
  ));
}


}

/// @nodoc


class ResourceChange_NetworkRestart extends ResourceChange {
  const ResourceChange_NetworkRestart({required this.network, this.baseXml}): super._();
  

 final  String network;
 final  String? baseXml;

/// Create a copy of ResourceChange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ResourceChange_NetworkRestartCopyWith<ResourceChange_NetworkRestart> get copyWith => _$ResourceChange_NetworkRestartCopyWithImpl<ResourceChange_NetworkRestart>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ResourceChange_NetworkRestart&&(identical(other.network, network) || other.network == network)&&(identical(other.baseXml, baseXml) || other.baseXml == baseXml));
}


@override
int get hashCode {
    return Object.hash(runtimeType,network,baseXml);
}

@override
String toString() {
    return 'ResourceChange.networkRestart(network: $network, baseXml: $baseXml)';
}


}

/// @nodoc
abstract mixin class $ResourceChange_NetworkRestartCopyWith<$Res> implements $ResourceChangeCopyWith<$Res> {
  factory $ResourceChange_NetworkRestartCopyWith(ResourceChange_NetworkRestart value, $Res Function(ResourceChange_NetworkRestart) _then) = _$ResourceChange_NetworkRestartCopyWithImpl;
@useResult
$Res call({
 String network, String? baseXml
});




}
/// @nodoc
class _$ResourceChange_NetworkRestartCopyWithImpl<$Res>
    implements $ResourceChange_NetworkRestartCopyWith<$Res> {
  _$ResourceChange_NetworkRestartCopyWithImpl(this._self, this._then);

  final ResourceChange_NetworkRestart _self;
  final $Res Function(ResourceChange_NetworkRestart) _then;

/// Create a copy of ResourceChange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? network = null,Object? baseXml = freezed,}) {
  return _then(ResourceChange_NetworkRestart(
network: null == network ? _self.network : network // ignore: cast_nullable_to_non_nullable
as String,baseXml: freezed == baseXml ? _self.baseXml : baseXml // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc


class ResourceChange_NetworkSetActive extends ResourceChange {
  const ResourceChange_NetworkSetActive({required this.network, required this.active}): super._();
  

 final  String network;
 final  bool active;

/// Create a copy of ResourceChange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ResourceChange_NetworkSetActiveCopyWith<ResourceChange_NetworkSetActive> get copyWith => _$ResourceChange_NetworkSetActiveCopyWithImpl<ResourceChange_NetworkSetActive>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ResourceChange_NetworkSetActive&&(identical(other.network, network) || other.network == network)&&(identical(other.active, active) || other.active == active));
}


@override
int get hashCode {
    return Object.hash(runtimeType,network,active);
}

@override
String toString() {
    return 'ResourceChange.networkSetActive(network: $network, active: $active)';
}


}

/// @nodoc
abstract mixin class $ResourceChange_NetworkSetActiveCopyWith<$Res> implements $ResourceChangeCopyWith<$Res> {
  factory $ResourceChange_NetworkSetActiveCopyWith(ResourceChange_NetworkSetActive value, $Res Function(ResourceChange_NetworkSetActive) _then) = _$ResourceChange_NetworkSetActiveCopyWithImpl;
@useResult
$Res call({
 String network, bool active
});




}
/// @nodoc
class _$ResourceChange_NetworkSetActiveCopyWithImpl<$Res>
    implements $ResourceChange_NetworkSetActiveCopyWith<$Res> {
  _$ResourceChange_NetworkSetActiveCopyWithImpl(this._self, this._then);

  final ResourceChange_NetworkSetActive _self;
  final $Res Function(ResourceChange_NetworkSetActive) _then;

/// Create a copy of ResourceChange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? network = null,Object? active = null,}) {
  return _then(ResourceChange_NetworkSetActive(
network: null == network ? _self.network : network // ignore: cast_nullable_to_non_nullable
as String,active: null == active ? _self.active : active // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class ResourceChange_NetworkSetAutostart extends ResourceChange {
  const ResourceChange_NetworkSetAutostart({required this.network, required this.on_}): super._();
  

 final  String network;
 final  bool on_;

/// Create a copy of ResourceChange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ResourceChange_NetworkSetAutostartCopyWith<ResourceChange_NetworkSetAutostart> get copyWith => _$ResourceChange_NetworkSetAutostartCopyWithImpl<ResourceChange_NetworkSetAutostart>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ResourceChange_NetworkSetAutostart&&(identical(other.network, network) || other.network == network)&&(identical(other.on_, on_) || other.on_ == on_));
}


@override
int get hashCode {
    return Object.hash(runtimeType,network,on_);
}

@override
String toString() {
    return 'ResourceChange.networkSetAutostart(network: $network, on_: $on_)';
}


}

/// @nodoc
abstract mixin class $ResourceChange_NetworkSetAutostartCopyWith<$Res> implements $ResourceChangeCopyWith<$Res> {
  factory $ResourceChange_NetworkSetAutostartCopyWith(ResourceChange_NetworkSetAutostart value, $Res Function(ResourceChange_NetworkSetAutostart) _then) = _$ResourceChange_NetworkSetAutostartCopyWithImpl;
@useResult
$Res call({
 String network, bool on_
});




}
/// @nodoc
class _$ResourceChange_NetworkSetAutostartCopyWithImpl<$Res>
    implements $ResourceChange_NetworkSetAutostartCopyWith<$Res> {
  _$ResourceChange_NetworkSetAutostartCopyWithImpl(this._self, this._then);

  final ResourceChange_NetworkSetAutostart _self;
  final $Res Function(ResourceChange_NetworkSetAutostart) _then;

/// Create a copy of ResourceChange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? network = null,Object? on_ = null,}) {
  return _then(ResourceChange_NetworkSetAutostart(
network: null == network ? _self.network : network // ignore: cast_nullable_to_non_nullable
as String,on_: null == on_ ? _self.on_ : on_ // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class ResourceChange_NetworkDelete extends ResourceChange {
  const ResourceChange_NetworkDelete({required this.network}): super._();
  

 final  String network;

/// Create a copy of ResourceChange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ResourceChange_NetworkDeleteCopyWith<ResourceChange_NetworkDelete> get copyWith => _$ResourceChange_NetworkDeleteCopyWithImpl<ResourceChange_NetworkDelete>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ResourceChange_NetworkDelete&&(identical(other.network, network) || other.network == network));
}


@override
int get hashCode {
    return Object.hash(runtimeType,network);
}

@override
String toString() {
    return 'ResourceChange.networkDelete(network: $network)';
}


}

/// @nodoc
abstract mixin class $ResourceChange_NetworkDeleteCopyWith<$Res> implements $ResourceChangeCopyWith<$Res> {
  factory $ResourceChange_NetworkDeleteCopyWith(ResourceChange_NetworkDelete value, $Res Function(ResourceChange_NetworkDelete) _then) = _$ResourceChange_NetworkDeleteCopyWithImpl;
@useResult
$Res call({
 String network
});




}
/// @nodoc
class _$ResourceChange_NetworkDeleteCopyWithImpl<$Res>
    implements $ResourceChange_NetworkDeleteCopyWith<$Res> {
  _$ResourceChange_NetworkDeleteCopyWithImpl(this._self, this._then);

  final ResourceChange_NetworkDelete _self;
  final $Res Function(ResourceChange_NetworkDelete) _then;

/// Create a copy of ResourceChange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? network = null,}) {
  return _then(ResourceChange_NetworkDelete(
network: null == network ? _self.network : network // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class ResourceChange_NetworkApply extends ResourceChange {
  const ResourceChange_NetworkApply({required this.node}): super._();
  

 final  String node;

/// Create a copy of ResourceChange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ResourceChange_NetworkApplyCopyWith<ResourceChange_NetworkApply> get copyWith => _$ResourceChange_NetworkApplyCopyWithImpl<ResourceChange_NetworkApply>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ResourceChange_NetworkApply&&(identical(other.node, node) || other.node == node));
}


@override
int get hashCode {
    return Object.hash(runtimeType,node);
}

@override
String toString() {
    return 'ResourceChange.networkApply(node: $node)';
}


}

/// @nodoc
abstract mixin class $ResourceChange_NetworkApplyCopyWith<$Res> implements $ResourceChangeCopyWith<$Res> {
  factory $ResourceChange_NetworkApplyCopyWith(ResourceChange_NetworkApply value, $Res Function(ResourceChange_NetworkApply) _then) = _$ResourceChange_NetworkApplyCopyWithImpl;
@useResult
$Res call({
 String node
});




}
/// @nodoc
class _$ResourceChange_NetworkApplyCopyWithImpl<$Res>
    implements $ResourceChange_NetworkApplyCopyWith<$Res> {
  _$ResourceChange_NetworkApplyCopyWithImpl(this._self, this._then);

  final ResourceChange_NetworkApply _self;
  final $Res Function(ResourceChange_NetworkApply) _then;

/// Create a copy of ResourceChange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? node = null,}) {
  return _then(ResourceChange_NetworkApply(
node: null == node ? _self.node : node // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class ResourceChange_NetworkRevert extends ResourceChange {
  const ResourceChange_NetworkRevert({required this.node}): super._();
  

 final  String node;

/// Create a copy of ResourceChange
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ResourceChange_NetworkRevertCopyWith<ResourceChange_NetworkRevert> get copyWith => _$ResourceChange_NetworkRevertCopyWithImpl<ResourceChange_NetworkRevert>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is ResourceChange_NetworkRevert&&(identical(other.node, node) || other.node == node));
}


@override
int get hashCode {
    return Object.hash(runtimeType,node);
}

@override
String toString() {
    return 'ResourceChange.networkRevert(node: $node)';
}


}

/// @nodoc
abstract mixin class $ResourceChange_NetworkRevertCopyWith<$Res> implements $ResourceChangeCopyWith<$Res> {
  factory $ResourceChange_NetworkRevertCopyWith(ResourceChange_NetworkRevert value, $Res Function(ResourceChange_NetworkRevert) _then) = _$ResourceChange_NetworkRevertCopyWithImpl;
@useResult
$Res call({
 String node
});




}
/// @nodoc
class _$ResourceChange_NetworkRevertCopyWithImpl<$Res>
    implements $ResourceChange_NetworkRevertCopyWith<$Res> {
  _$ResourceChange_NetworkRevertCopyWithImpl(this._self, this._then);

  final ResourceChange_NetworkRevert _self;
  final $Res Function(ResourceChange_NetworkRevert) _then;

/// Create a copy of ResourceChange
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? node = null,}) {
  return _then(ResourceChange_NetworkRevert(
node: null == node ? _self.node : node // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

// dart format on
