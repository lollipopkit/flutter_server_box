// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'plugin.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$PluginBridgeError {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginBridgeError);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'PluginBridgeError()';
}


}

/// @nodoc
class $PluginBridgeErrorCopyWith<$Res>  {
$PluginBridgeErrorCopyWith(PluginBridgeError _, $Res Function(PluginBridgeError) __);
}


/// Adds pattern-matching-related methods to [PluginBridgeError].
extension PluginBridgeErrorPatterns on PluginBridgeError {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( PluginBridgeError_NotInitialized value)?  notInitialized,TResult Function( PluginBridgeError_PackageTooLarge value)?  packageTooLarge,TResult Function( PluginBridgeError_InvalidArchive value)?  invalidArchive,TResult Function( PluginBridgeError_UnsafePath value)?  unsafePath,TResult Function( PluginBridgeError_DuplicateEntry value)?  duplicateEntry,TResult Function( PluginBridgeError_MissingFile value)?  missingFile,TResult Function( PluginBridgeError_InvalidManifest value)?  invalidManifest,TResult Function( PluginBridgeError_UnsupportedKind value)?  unsupportedKind,TResult Function( PluginBridgeError_UnsupportedApi value)?  unsupportedApi,TResult Function( PluginBridgeError_BadSignature value)?  badSignature,TResult Function( PluginBridgeError_ReservedPublisher value)?  reservedPublisher,TResult Function( PluginBridgeError_PublisherChanged value)?  publisherChanged,TResult Function( PluginBridgeError_IdMismatch value)?  idMismatch,TResult Function( PluginBridgeError_CompileFailed value)?  compileFailed,TResult Function( PluginBridgeError_NotFound value)?  notFound,TResult Function( PluginBridgeError_Disabled value)?  disabled,TResult Function( PluginBridgeError_UnknownMethod value)?  unknownMethod,TResult Function( PluginBridgeError_InvalidArguments value)?  invalidArguments,TResult Function( PluginBridgeError_PermissionDenied value)?  permissionDenied,TResult Function( PluginBridgeError_AppError value)?  appError,TResult Function( PluginBridgeError_Trap value)?  trap,TResult Function( PluginBridgeError_DeadlineExceeded value)?  deadlineExceeded,TResult Function( PluginBridgeError_Cancelled value)?  cancelled,TResult Function( PluginBridgeError_InvalidUiTree value)?  invalidUiTree,TResult Function( PluginBridgeError_PermissionsChanged value)?  permissionsChanged,TResult Function( PluginBridgeError_Superseded value)?  superseded,TResult Function( PluginBridgeError_Io value)?  io,required TResult orElse(),}){
final _that = this;
switch (_that) {
case PluginBridgeError_NotInitialized() when notInitialized != null:
return notInitialized(_that);case PluginBridgeError_PackageTooLarge() when packageTooLarge != null:
return packageTooLarge(_that);case PluginBridgeError_InvalidArchive() when invalidArchive != null:
return invalidArchive(_that);case PluginBridgeError_UnsafePath() when unsafePath != null:
return unsafePath(_that);case PluginBridgeError_DuplicateEntry() when duplicateEntry != null:
return duplicateEntry(_that);case PluginBridgeError_MissingFile() when missingFile != null:
return missingFile(_that);case PluginBridgeError_InvalidManifest() when invalidManifest != null:
return invalidManifest(_that);case PluginBridgeError_UnsupportedKind() when unsupportedKind != null:
return unsupportedKind(_that);case PluginBridgeError_UnsupportedApi() when unsupportedApi != null:
return unsupportedApi(_that);case PluginBridgeError_BadSignature() when badSignature != null:
return badSignature(_that);case PluginBridgeError_ReservedPublisher() when reservedPublisher != null:
return reservedPublisher(_that);case PluginBridgeError_PublisherChanged() when publisherChanged != null:
return publisherChanged(_that);case PluginBridgeError_IdMismatch() when idMismatch != null:
return idMismatch(_that);case PluginBridgeError_CompileFailed() when compileFailed != null:
return compileFailed(_that);case PluginBridgeError_NotFound() when notFound != null:
return notFound(_that);case PluginBridgeError_Disabled() when disabled != null:
return disabled(_that);case PluginBridgeError_UnknownMethod() when unknownMethod != null:
return unknownMethod(_that);case PluginBridgeError_InvalidArguments() when invalidArguments != null:
return invalidArguments(_that);case PluginBridgeError_PermissionDenied() when permissionDenied != null:
return permissionDenied(_that);case PluginBridgeError_AppError() when appError != null:
return appError(_that);case PluginBridgeError_Trap() when trap != null:
return trap(_that);case PluginBridgeError_DeadlineExceeded() when deadlineExceeded != null:
return deadlineExceeded(_that);case PluginBridgeError_Cancelled() when cancelled != null:
return cancelled(_that);case PluginBridgeError_InvalidUiTree() when invalidUiTree != null:
return invalidUiTree(_that);case PluginBridgeError_PermissionsChanged() when permissionsChanged != null:
return permissionsChanged(_that);case PluginBridgeError_Superseded() when superseded != null:
return superseded(_that);case PluginBridgeError_Io() when io != null:
return io(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( PluginBridgeError_NotInitialized value)  notInitialized,required TResult Function( PluginBridgeError_PackageTooLarge value)  packageTooLarge,required TResult Function( PluginBridgeError_InvalidArchive value)  invalidArchive,required TResult Function( PluginBridgeError_UnsafePath value)  unsafePath,required TResult Function( PluginBridgeError_DuplicateEntry value)  duplicateEntry,required TResult Function( PluginBridgeError_MissingFile value)  missingFile,required TResult Function( PluginBridgeError_InvalidManifest value)  invalidManifest,required TResult Function( PluginBridgeError_UnsupportedKind value)  unsupportedKind,required TResult Function( PluginBridgeError_UnsupportedApi value)  unsupportedApi,required TResult Function( PluginBridgeError_BadSignature value)  badSignature,required TResult Function( PluginBridgeError_ReservedPublisher value)  reservedPublisher,required TResult Function( PluginBridgeError_PublisherChanged value)  publisherChanged,required TResult Function( PluginBridgeError_IdMismatch value)  idMismatch,required TResult Function( PluginBridgeError_CompileFailed value)  compileFailed,required TResult Function( PluginBridgeError_NotFound value)  notFound,required TResult Function( PluginBridgeError_Disabled value)  disabled,required TResult Function( PluginBridgeError_UnknownMethod value)  unknownMethod,required TResult Function( PluginBridgeError_InvalidArguments value)  invalidArguments,required TResult Function( PluginBridgeError_PermissionDenied value)  permissionDenied,required TResult Function( PluginBridgeError_AppError value)  appError,required TResult Function( PluginBridgeError_Trap value)  trap,required TResult Function( PluginBridgeError_DeadlineExceeded value)  deadlineExceeded,required TResult Function( PluginBridgeError_Cancelled value)  cancelled,required TResult Function( PluginBridgeError_InvalidUiTree value)  invalidUiTree,required TResult Function( PluginBridgeError_PermissionsChanged value)  permissionsChanged,required TResult Function( PluginBridgeError_Superseded value)  superseded,required TResult Function( PluginBridgeError_Io value)  io,}){
final _that = this;
switch (_that) {
case PluginBridgeError_NotInitialized():
return notInitialized(_that);case PluginBridgeError_PackageTooLarge():
return packageTooLarge(_that);case PluginBridgeError_InvalidArchive():
return invalidArchive(_that);case PluginBridgeError_UnsafePath():
return unsafePath(_that);case PluginBridgeError_DuplicateEntry():
return duplicateEntry(_that);case PluginBridgeError_MissingFile():
return missingFile(_that);case PluginBridgeError_InvalidManifest():
return invalidManifest(_that);case PluginBridgeError_UnsupportedKind():
return unsupportedKind(_that);case PluginBridgeError_UnsupportedApi():
return unsupportedApi(_that);case PluginBridgeError_BadSignature():
return badSignature(_that);case PluginBridgeError_ReservedPublisher():
return reservedPublisher(_that);case PluginBridgeError_PublisherChanged():
return publisherChanged(_that);case PluginBridgeError_IdMismatch():
return idMismatch(_that);case PluginBridgeError_CompileFailed():
return compileFailed(_that);case PluginBridgeError_NotFound():
return notFound(_that);case PluginBridgeError_Disabled():
return disabled(_that);case PluginBridgeError_UnknownMethod():
return unknownMethod(_that);case PluginBridgeError_InvalidArguments():
return invalidArguments(_that);case PluginBridgeError_PermissionDenied():
return permissionDenied(_that);case PluginBridgeError_AppError():
return appError(_that);case PluginBridgeError_Trap():
return trap(_that);case PluginBridgeError_DeadlineExceeded():
return deadlineExceeded(_that);case PluginBridgeError_Cancelled():
return cancelled(_that);case PluginBridgeError_InvalidUiTree():
return invalidUiTree(_that);case PluginBridgeError_PermissionsChanged():
return permissionsChanged(_that);case PluginBridgeError_Superseded():
return superseded(_that);case PluginBridgeError_Io():
return io(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( PluginBridgeError_NotInitialized value)?  notInitialized,TResult? Function( PluginBridgeError_PackageTooLarge value)?  packageTooLarge,TResult? Function( PluginBridgeError_InvalidArchive value)?  invalidArchive,TResult? Function( PluginBridgeError_UnsafePath value)?  unsafePath,TResult? Function( PluginBridgeError_DuplicateEntry value)?  duplicateEntry,TResult? Function( PluginBridgeError_MissingFile value)?  missingFile,TResult? Function( PluginBridgeError_InvalidManifest value)?  invalidManifest,TResult? Function( PluginBridgeError_UnsupportedKind value)?  unsupportedKind,TResult? Function( PluginBridgeError_UnsupportedApi value)?  unsupportedApi,TResult? Function( PluginBridgeError_BadSignature value)?  badSignature,TResult? Function( PluginBridgeError_ReservedPublisher value)?  reservedPublisher,TResult? Function( PluginBridgeError_PublisherChanged value)?  publisherChanged,TResult? Function( PluginBridgeError_IdMismatch value)?  idMismatch,TResult? Function( PluginBridgeError_CompileFailed value)?  compileFailed,TResult? Function( PluginBridgeError_NotFound value)?  notFound,TResult? Function( PluginBridgeError_Disabled value)?  disabled,TResult? Function( PluginBridgeError_UnknownMethod value)?  unknownMethod,TResult? Function( PluginBridgeError_InvalidArguments value)?  invalidArguments,TResult? Function( PluginBridgeError_PermissionDenied value)?  permissionDenied,TResult? Function( PluginBridgeError_AppError value)?  appError,TResult? Function( PluginBridgeError_Trap value)?  trap,TResult? Function( PluginBridgeError_DeadlineExceeded value)?  deadlineExceeded,TResult? Function( PluginBridgeError_Cancelled value)?  cancelled,TResult? Function( PluginBridgeError_InvalidUiTree value)?  invalidUiTree,TResult? Function( PluginBridgeError_PermissionsChanged value)?  permissionsChanged,TResult? Function( PluginBridgeError_Superseded value)?  superseded,TResult? Function( PluginBridgeError_Io value)?  io,}){
final _that = this;
switch (_that) {
case PluginBridgeError_NotInitialized() when notInitialized != null:
return notInitialized(_that);case PluginBridgeError_PackageTooLarge() when packageTooLarge != null:
return packageTooLarge(_that);case PluginBridgeError_InvalidArchive() when invalidArchive != null:
return invalidArchive(_that);case PluginBridgeError_UnsafePath() when unsafePath != null:
return unsafePath(_that);case PluginBridgeError_DuplicateEntry() when duplicateEntry != null:
return duplicateEntry(_that);case PluginBridgeError_MissingFile() when missingFile != null:
return missingFile(_that);case PluginBridgeError_InvalidManifest() when invalidManifest != null:
return invalidManifest(_that);case PluginBridgeError_UnsupportedKind() when unsupportedKind != null:
return unsupportedKind(_that);case PluginBridgeError_UnsupportedApi() when unsupportedApi != null:
return unsupportedApi(_that);case PluginBridgeError_BadSignature() when badSignature != null:
return badSignature(_that);case PluginBridgeError_ReservedPublisher() when reservedPublisher != null:
return reservedPublisher(_that);case PluginBridgeError_PublisherChanged() when publisherChanged != null:
return publisherChanged(_that);case PluginBridgeError_IdMismatch() when idMismatch != null:
return idMismatch(_that);case PluginBridgeError_CompileFailed() when compileFailed != null:
return compileFailed(_that);case PluginBridgeError_NotFound() when notFound != null:
return notFound(_that);case PluginBridgeError_Disabled() when disabled != null:
return disabled(_that);case PluginBridgeError_UnknownMethod() when unknownMethod != null:
return unknownMethod(_that);case PluginBridgeError_InvalidArguments() when invalidArguments != null:
return invalidArguments(_that);case PluginBridgeError_PermissionDenied() when permissionDenied != null:
return permissionDenied(_that);case PluginBridgeError_AppError() when appError != null:
return appError(_that);case PluginBridgeError_Trap() when trap != null:
return trap(_that);case PluginBridgeError_DeadlineExceeded() when deadlineExceeded != null:
return deadlineExceeded(_that);case PluginBridgeError_Cancelled() when cancelled != null:
return cancelled(_that);case PluginBridgeError_InvalidUiTree() when invalidUiTree != null:
return invalidUiTree(_that);case PluginBridgeError_PermissionsChanged() when permissionsChanged != null:
return permissionsChanged(_that);case PluginBridgeError_Superseded() when superseded != null:
return superseded(_that);case PluginBridgeError_Io() when io != null:
return io(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function()?  notInitialized,TResult Function()?  packageTooLarge,TResult Function( String detail)?  invalidArchive,TResult Function( String path)?  unsafePath,TResult Function( String path)?  duplicateEntry,TResult Function( String name)?  missingFile,TResult Function( String detail)?  invalidManifest,TResult Function( String kind)?  unsupportedKind,TResult Function( int version)?  unsupportedApi,TResult Function()?  badSignature,TResult Function()?  reservedPublisher,TResult Function()?  publisherChanged,TResult Function( String expected,  String actual)?  idMismatch,TResult Function( String detail)?  compileFailed,TResult Function( String id)?  notFound,TResult Function( String id)?  disabled,TResult Function( String method)?  unknownMethod,TResult Function( String detail)?  invalidArguments,TResult Function( String permission)?  permissionDenied,TResult Function( String code,  String message)?  appError,TResult Function( String detail)?  trap,TResult Function()?  deadlineExceeded,TResult Function()?  cancelled,TResult Function( String detail)?  invalidUiTree,TResult Function()?  permissionsChanged,TResult Function( String id)?  superseded,TResult Function( String detail)?  io,required TResult orElse(),}) {final _that = this;
switch (_that) {
case PluginBridgeError_NotInitialized() when notInitialized != null:
return notInitialized();case PluginBridgeError_PackageTooLarge() when packageTooLarge != null:
return packageTooLarge();case PluginBridgeError_InvalidArchive() when invalidArchive != null:
return invalidArchive(_that.detail);case PluginBridgeError_UnsafePath() when unsafePath != null:
return unsafePath(_that.path);case PluginBridgeError_DuplicateEntry() when duplicateEntry != null:
return duplicateEntry(_that.path);case PluginBridgeError_MissingFile() when missingFile != null:
return missingFile(_that.name);case PluginBridgeError_InvalidManifest() when invalidManifest != null:
return invalidManifest(_that.detail);case PluginBridgeError_UnsupportedKind() when unsupportedKind != null:
return unsupportedKind(_that.kind);case PluginBridgeError_UnsupportedApi() when unsupportedApi != null:
return unsupportedApi(_that.version);case PluginBridgeError_BadSignature() when badSignature != null:
return badSignature();case PluginBridgeError_ReservedPublisher() when reservedPublisher != null:
return reservedPublisher();case PluginBridgeError_PublisherChanged() when publisherChanged != null:
return publisherChanged();case PluginBridgeError_IdMismatch() when idMismatch != null:
return idMismatch(_that.expected,_that.actual);case PluginBridgeError_CompileFailed() when compileFailed != null:
return compileFailed(_that.detail);case PluginBridgeError_NotFound() when notFound != null:
return notFound(_that.id);case PluginBridgeError_Disabled() when disabled != null:
return disabled(_that.id);case PluginBridgeError_UnknownMethod() when unknownMethod != null:
return unknownMethod(_that.method);case PluginBridgeError_InvalidArguments() when invalidArguments != null:
return invalidArguments(_that.detail);case PluginBridgeError_PermissionDenied() when permissionDenied != null:
return permissionDenied(_that.permission);case PluginBridgeError_AppError() when appError != null:
return appError(_that.code,_that.message);case PluginBridgeError_Trap() when trap != null:
return trap(_that.detail);case PluginBridgeError_DeadlineExceeded() when deadlineExceeded != null:
return deadlineExceeded();case PluginBridgeError_Cancelled() when cancelled != null:
return cancelled();case PluginBridgeError_InvalidUiTree() when invalidUiTree != null:
return invalidUiTree(_that.detail);case PluginBridgeError_PermissionsChanged() when permissionsChanged != null:
return permissionsChanged();case PluginBridgeError_Superseded() when superseded != null:
return superseded(_that.id);case PluginBridgeError_Io() when io != null:
return io(_that.detail);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function()  notInitialized,required TResult Function()  packageTooLarge,required TResult Function( String detail)  invalidArchive,required TResult Function( String path)  unsafePath,required TResult Function( String path)  duplicateEntry,required TResult Function( String name)  missingFile,required TResult Function( String detail)  invalidManifest,required TResult Function( String kind)  unsupportedKind,required TResult Function( int version)  unsupportedApi,required TResult Function()  badSignature,required TResult Function()  reservedPublisher,required TResult Function()  publisherChanged,required TResult Function( String expected,  String actual)  idMismatch,required TResult Function( String detail)  compileFailed,required TResult Function( String id)  notFound,required TResult Function( String id)  disabled,required TResult Function( String method)  unknownMethod,required TResult Function( String detail)  invalidArguments,required TResult Function( String permission)  permissionDenied,required TResult Function( String code,  String message)  appError,required TResult Function( String detail)  trap,required TResult Function()  deadlineExceeded,required TResult Function()  cancelled,required TResult Function( String detail)  invalidUiTree,required TResult Function()  permissionsChanged,required TResult Function( String id)  superseded,required TResult Function( String detail)  io,}) {final _that = this;
switch (_that) {
case PluginBridgeError_NotInitialized():
return notInitialized();case PluginBridgeError_PackageTooLarge():
return packageTooLarge();case PluginBridgeError_InvalidArchive():
return invalidArchive(_that.detail);case PluginBridgeError_UnsafePath():
return unsafePath(_that.path);case PluginBridgeError_DuplicateEntry():
return duplicateEntry(_that.path);case PluginBridgeError_MissingFile():
return missingFile(_that.name);case PluginBridgeError_InvalidManifest():
return invalidManifest(_that.detail);case PluginBridgeError_UnsupportedKind():
return unsupportedKind(_that.kind);case PluginBridgeError_UnsupportedApi():
return unsupportedApi(_that.version);case PluginBridgeError_BadSignature():
return badSignature();case PluginBridgeError_ReservedPublisher():
return reservedPublisher();case PluginBridgeError_PublisherChanged():
return publisherChanged();case PluginBridgeError_IdMismatch():
return idMismatch(_that.expected,_that.actual);case PluginBridgeError_CompileFailed():
return compileFailed(_that.detail);case PluginBridgeError_NotFound():
return notFound(_that.id);case PluginBridgeError_Disabled():
return disabled(_that.id);case PluginBridgeError_UnknownMethod():
return unknownMethod(_that.method);case PluginBridgeError_InvalidArguments():
return invalidArguments(_that.detail);case PluginBridgeError_PermissionDenied():
return permissionDenied(_that.permission);case PluginBridgeError_AppError():
return appError(_that.code,_that.message);case PluginBridgeError_Trap():
return trap(_that.detail);case PluginBridgeError_DeadlineExceeded():
return deadlineExceeded();case PluginBridgeError_Cancelled():
return cancelled();case PluginBridgeError_InvalidUiTree():
return invalidUiTree(_that.detail);case PluginBridgeError_PermissionsChanged():
return permissionsChanged();case PluginBridgeError_Superseded():
return superseded(_that.id);case PluginBridgeError_Io():
return io(_that.detail);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function()?  notInitialized,TResult? Function()?  packageTooLarge,TResult? Function( String detail)?  invalidArchive,TResult? Function( String path)?  unsafePath,TResult? Function( String path)?  duplicateEntry,TResult? Function( String name)?  missingFile,TResult? Function( String detail)?  invalidManifest,TResult? Function( String kind)?  unsupportedKind,TResult? Function( int version)?  unsupportedApi,TResult? Function()?  badSignature,TResult? Function()?  reservedPublisher,TResult? Function()?  publisherChanged,TResult? Function( String expected,  String actual)?  idMismatch,TResult? Function( String detail)?  compileFailed,TResult? Function( String id)?  notFound,TResult? Function( String id)?  disabled,TResult? Function( String method)?  unknownMethod,TResult? Function( String detail)?  invalidArguments,TResult? Function( String permission)?  permissionDenied,TResult? Function( String code,  String message)?  appError,TResult? Function( String detail)?  trap,TResult? Function()?  deadlineExceeded,TResult? Function()?  cancelled,TResult? Function( String detail)?  invalidUiTree,TResult? Function()?  permissionsChanged,TResult? Function( String id)?  superseded,TResult? Function( String detail)?  io,}) {final _that = this;
switch (_that) {
case PluginBridgeError_NotInitialized() when notInitialized != null:
return notInitialized();case PluginBridgeError_PackageTooLarge() when packageTooLarge != null:
return packageTooLarge();case PluginBridgeError_InvalidArchive() when invalidArchive != null:
return invalidArchive(_that.detail);case PluginBridgeError_UnsafePath() when unsafePath != null:
return unsafePath(_that.path);case PluginBridgeError_DuplicateEntry() when duplicateEntry != null:
return duplicateEntry(_that.path);case PluginBridgeError_MissingFile() when missingFile != null:
return missingFile(_that.name);case PluginBridgeError_InvalidManifest() when invalidManifest != null:
return invalidManifest(_that.detail);case PluginBridgeError_UnsupportedKind() when unsupportedKind != null:
return unsupportedKind(_that.kind);case PluginBridgeError_UnsupportedApi() when unsupportedApi != null:
return unsupportedApi(_that.version);case PluginBridgeError_BadSignature() when badSignature != null:
return badSignature();case PluginBridgeError_ReservedPublisher() when reservedPublisher != null:
return reservedPublisher();case PluginBridgeError_PublisherChanged() when publisherChanged != null:
return publisherChanged();case PluginBridgeError_IdMismatch() when idMismatch != null:
return idMismatch(_that.expected,_that.actual);case PluginBridgeError_CompileFailed() when compileFailed != null:
return compileFailed(_that.detail);case PluginBridgeError_NotFound() when notFound != null:
return notFound(_that.id);case PluginBridgeError_Disabled() when disabled != null:
return disabled(_that.id);case PluginBridgeError_UnknownMethod() when unknownMethod != null:
return unknownMethod(_that.method);case PluginBridgeError_InvalidArguments() when invalidArguments != null:
return invalidArguments(_that.detail);case PluginBridgeError_PermissionDenied() when permissionDenied != null:
return permissionDenied(_that.permission);case PluginBridgeError_AppError() when appError != null:
return appError(_that.code,_that.message);case PluginBridgeError_Trap() when trap != null:
return trap(_that.detail);case PluginBridgeError_DeadlineExceeded() when deadlineExceeded != null:
return deadlineExceeded();case PluginBridgeError_Cancelled() when cancelled != null:
return cancelled();case PluginBridgeError_InvalidUiTree() when invalidUiTree != null:
return invalidUiTree(_that.detail);case PluginBridgeError_PermissionsChanged() when permissionsChanged != null:
return permissionsChanged();case PluginBridgeError_Superseded() when superseded != null:
return superseded(_that.id);case PluginBridgeError_Io() when io != null:
return io(_that.detail);case _:
  return null;

}
}

}

/// @nodoc


class PluginBridgeError_NotInitialized extends PluginBridgeError {
  const PluginBridgeError_NotInitialized(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginBridgeError_NotInitialized);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'PluginBridgeError.notInitialized()';
}


}




/// @nodoc


class PluginBridgeError_PackageTooLarge extends PluginBridgeError {
  const PluginBridgeError_PackageTooLarge(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginBridgeError_PackageTooLarge);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'PluginBridgeError.packageTooLarge()';
}


}




/// @nodoc


class PluginBridgeError_InvalidArchive extends PluginBridgeError {
  const PluginBridgeError_InvalidArchive({required this.detail}): super._();
  

 final  String detail;

/// Create a copy of PluginBridgeError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginBridgeError_InvalidArchiveCopyWith<PluginBridgeError_InvalidArchive> get copyWith => _$PluginBridgeError_InvalidArchiveCopyWithImpl<PluginBridgeError_InvalidArchive>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginBridgeError_InvalidArchive&&(identical(other.detail, detail) || other.detail == detail));
}


@override
int get hashCode {
    return Object.hash(runtimeType,detail);
}

@override
String toString() {
    return 'PluginBridgeError.invalidArchive(detail: $detail)';
}


}

/// @nodoc
abstract mixin class $PluginBridgeError_InvalidArchiveCopyWith<$Res> implements $PluginBridgeErrorCopyWith<$Res> {
  factory $PluginBridgeError_InvalidArchiveCopyWith(PluginBridgeError_InvalidArchive value, $Res Function(PluginBridgeError_InvalidArchive) _then) = _$PluginBridgeError_InvalidArchiveCopyWithImpl;
@useResult
$Res call({
 String detail
});




}
/// @nodoc
class _$PluginBridgeError_InvalidArchiveCopyWithImpl<$Res>
    implements $PluginBridgeError_InvalidArchiveCopyWith<$Res> {
  _$PluginBridgeError_InvalidArchiveCopyWithImpl(this._self, this._then);

  final PluginBridgeError_InvalidArchive _self;
  final $Res Function(PluginBridgeError_InvalidArchive) _then;

/// Create a copy of PluginBridgeError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? detail = null,}) {
  return _then(PluginBridgeError_InvalidArchive(
detail: null == detail ? _self.detail : detail // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class PluginBridgeError_UnsafePath extends PluginBridgeError {
  const PluginBridgeError_UnsafePath({required this.path}): super._();
  

 final  String path;

/// Create a copy of PluginBridgeError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginBridgeError_UnsafePathCopyWith<PluginBridgeError_UnsafePath> get copyWith => _$PluginBridgeError_UnsafePathCopyWithImpl<PluginBridgeError_UnsafePath>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginBridgeError_UnsafePath&&(identical(other.path, path) || other.path == path));
}


@override
int get hashCode {
    return Object.hash(runtimeType,path);
}

@override
String toString() {
    return 'PluginBridgeError.unsafePath(path: $path)';
}


}

/// @nodoc
abstract mixin class $PluginBridgeError_UnsafePathCopyWith<$Res> implements $PluginBridgeErrorCopyWith<$Res> {
  factory $PluginBridgeError_UnsafePathCopyWith(PluginBridgeError_UnsafePath value, $Res Function(PluginBridgeError_UnsafePath) _then) = _$PluginBridgeError_UnsafePathCopyWithImpl;
@useResult
$Res call({
 String path
});




}
/// @nodoc
class _$PluginBridgeError_UnsafePathCopyWithImpl<$Res>
    implements $PluginBridgeError_UnsafePathCopyWith<$Res> {
  _$PluginBridgeError_UnsafePathCopyWithImpl(this._self, this._then);

  final PluginBridgeError_UnsafePath _self;
  final $Res Function(PluginBridgeError_UnsafePath) _then;

/// Create a copy of PluginBridgeError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? path = null,}) {
  return _then(PluginBridgeError_UnsafePath(
path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class PluginBridgeError_DuplicateEntry extends PluginBridgeError {
  const PluginBridgeError_DuplicateEntry({required this.path}): super._();
  

 final  String path;

/// Create a copy of PluginBridgeError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginBridgeError_DuplicateEntryCopyWith<PluginBridgeError_DuplicateEntry> get copyWith => _$PluginBridgeError_DuplicateEntryCopyWithImpl<PluginBridgeError_DuplicateEntry>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginBridgeError_DuplicateEntry&&(identical(other.path, path) || other.path == path));
}


@override
int get hashCode {
    return Object.hash(runtimeType,path);
}

@override
String toString() {
    return 'PluginBridgeError.duplicateEntry(path: $path)';
}


}

/// @nodoc
abstract mixin class $PluginBridgeError_DuplicateEntryCopyWith<$Res> implements $PluginBridgeErrorCopyWith<$Res> {
  factory $PluginBridgeError_DuplicateEntryCopyWith(PluginBridgeError_DuplicateEntry value, $Res Function(PluginBridgeError_DuplicateEntry) _then) = _$PluginBridgeError_DuplicateEntryCopyWithImpl;
@useResult
$Res call({
 String path
});




}
/// @nodoc
class _$PluginBridgeError_DuplicateEntryCopyWithImpl<$Res>
    implements $PluginBridgeError_DuplicateEntryCopyWith<$Res> {
  _$PluginBridgeError_DuplicateEntryCopyWithImpl(this._self, this._then);

  final PluginBridgeError_DuplicateEntry _self;
  final $Res Function(PluginBridgeError_DuplicateEntry) _then;

/// Create a copy of PluginBridgeError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? path = null,}) {
  return _then(PluginBridgeError_DuplicateEntry(
path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class PluginBridgeError_MissingFile extends PluginBridgeError {
  const PluginBridgeError_MissingFile({required this.name}): super._();
  

 final  String name;

/// Create a copy of PluginBridgeError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginBridgeError_MissingFileCopyWith<PluginBridgeError_MissingFile> get copyWith => _$PluginBridgeError_MissingFileCopyWithImpl<PluginBridgeError_MissingFile>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginBridgeError_MissingFile&&(identical(other.name, name) || other.name == name));
}


@override
int get hashCode {
    return Object.hash(runtimeType,name);
}

@override
String toString() {
    return 'PluginBridgeError.missingFile(name: $name)';
}


}

/// @nodoc
abstract mixin class $PluginBridgeError_MissingFileCopyWith<$Res> implements $PluginBridgeErrorCopyWith<$Res> {
  factory $PluginBridgeError_MissingFileCopyWith(PluginBridgeError_MissingFile value, $Res Function(PluginBridgeError_MissingFile) _then) = _$PluginBridgeError_MissingFileCopyWithImpl;
@useResult
$Res call({
 String name
});




}
/// @nodoc
class _$PluginBridgeError_MissingFileCopyWithImpl<$Res>
    implements $PluginBridgeError_MissingFileCopyWith<$Res> {
  _$PluginBridgeError_MissingFileCopyWithImpl(this._self, this._then);

  final PluginBridgeError_MissingFile _self;
  final $Res Function(PluginBridgeError_MissingFile) _then;

/// Create a copy of PluginBridgeError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? name = null,}) {
  return _then(PluginBridgeError_MissingFile(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class PluginBridgeError_InvalidManifest extends PluginBridgeError {
  const PluginBridgeError_InvalidManifest({required this.detail}): super._();
  

 final  String detail;

/// Create a copy of PluginBridgeError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginBridgeError_InvalidManifestCopyWith<PluginBridgeError_InvalidManifest> get copyWith => _$PluginBridgeError_InvalidManifestCopyWithImpl<PluginBridgeError_InvalidManifest>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginBridgeError_InvalidManifest&&(identical(other.detail, detail) || other.detail == detail));
}


@override
int get hashCode {
    return Object.hash(runtimeType,detail);
}

@override
String toString() {
    return 'PluginBridgeError.invalidManifest(detail: $detail)';
}


}

/// @nodoc
abstract mixin class $PluginBridgeError_InvalidManifestCopyWith<$Res> implements $PluginBridgeErrorCopyWith<$Res> {
  factory $PluginBridgeError_InvalidManifestCopyWith(PluginBridgeError_InvalidManifest value, $Res Function(PluginBridgeError_InvalidManifest) _then) = _$PluginBridgeError_InvalidManifestCopyWithImpl;
@useResult
$Res call({
 String detail
});




}
/// @nodoc
class _$PluginBridgeError_InvalidManifestCopyWithImpl<$Res>
    implements $PluginBridgeError_InvalidManifestCopyWith<$Res> {
  _$PluginBridgeError_InvalidManifestCopyWithImpl(this._self, this._then);

  final PluginBridgeError_InvalidManifest _self;
  final $Res Function(PluginBridgeError_InvalidManifest) _then;

/// Create a copy of PluginBridgeError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? detail = null,}) {
  return _then(PluginBridgeError_InvalidManifest(
detail: null == detail ? _self.detail : detail // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class PluginBridgeError_UnsupportedKind extends PluginBridgeError {
  const PluginBridgeError_UnsupportedKind({required this.kind}): super._();
  

 final  String kind;

/// Create a copy of PluginBridgeError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginBridgeError_UnsupportedKindCopyWith<PluginBridgeError_UnsupportedKind> get copyWith => _$PluginBridgeError_UnsupportedKindCopyWithImpl<PluginBridgeError_UnsupportedKind>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginBridgeError_UnsupportedKind&&(identical(other.kind, kind) || other.kind == kind));
}


@override
int get hashCode {
    return Object.hash(runtimeType,kind);
}

@override
String toString() {
    return 'PluginBridgeError.unsupportedKind(kind: $kind)';
}


}

/// @nodoc
abstract mixin class $PluginBridgeError_UnsupportedKindCopyWith<$Res> implements $PluginBridgeErrorCopyWith<$Res> {
  factory $PluginBridgeError_UnsupportedKindCopyWith(PluginBridgeError_UnsupportedKind value, $Res Function(PluginBridgeError_UnsupportedKind) _then) = _$PluginBridgeError_UnsupportedKindCopyWithImpl;
@useResult
$Res call({
 String kind
});




}
/// @nodoc
class _$PluginBridgeError_UnsupportedKindCopyWithImpl<$Res>
    implements $PluginBridgeError_UnsupportedKindCopyWith<$Res> {
  _$PluginBridgeError_UnsupportedKindCopyWithImpl(this._self, this._then);

  final PluginBridgeError_UnsupportedKind _self;
  final $Res Function(PluginBridgeError_UnsupportedKind) _then;

/// Create a copy of PluginBridgeError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? kind = null,}) {
  return _then(PluginBridgeError_UnsupportedKind(
kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class PluginBridgeError_UnsupportedApi extends PluginBridgeError {
  const PluginBridgeError_UnsupportedApi({required this.version}): super._();
  

 final  int version;

/// Create a copy of PluginBridgeError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginBridgeError_UnsupportedApiCopyWith<PluginBridgeError_UnsupportedApi> get copyWith => _$PluginBridgeError_UnsupportedApiCopyWithImpl<PluginBridgeError_UnsupportedApi>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginBridgeError_UnsupportedApi&&(identical(other.version, version) || other.version == version));
}


@override
int get hashCode {
    return Object.hash(runtimeType,version);
}

@override
String toString() {
    return 'PluginBridgeError.unsupportedApi(version: $version)';
}


}

/// @nodoc
abstract mixin class $PluginBridgeError_UnsupportedApiCopyWith<$Res> implements $PluginBridgeErrorCopyWith<$Res> {
  factory $PluginBridgeError_UnsupportedApiCopyWith(PluginBridgeError_UnsupportedApi value, $Res Function(PluginBridgeError_UnsupportedApi) _then) = _$PluginBridgeError_UnsupportedApiCopyWithImpl;
@useResult
$Res call({
 int version
});




}
/// @nodoc
class _$PluginBridgeError_UnsupportedApiCopyWithImpl<$Res>
    implements $PluginBridgeError_UnsupportedApiCopyWith<$Res> {
  _$PluginBridgeError_UnsupportedApiCopyWithImpl(this._self, this._then);

  final PluginBridgeError_UnsupportedApi _self;
  final $Res Function(PluginBridgeError_UnsupportedApi) _then;

/// Create a copy of PluginBridgeError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? version = null,}) {
  return _then(PluginBridgeError_UnsupportedApi(
version: null == version ? _self.version : version // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc


class PluginBridgeError_BadSignature extends PluginBridgeError {
  const PluginBridgeError_BadSignature(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginBridgeError_BadSignature);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'PluginBridgeError.badSignature()';
}


}




/// @nodoc


class PluginBridgeError_ReservedPublisher extends PluginBridgeError {
  const PluginBridgeError_ReservedPublisher(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginBridgeError_ReservedPublisher);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'PluginBridgeError.reservedPublisher()';
}


}




/// @nodoc


class PluginBridgeError_PublisherChanged extends PluginBridgeError {
  const PluginBridgeError_PublisherChanged(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginBridgeError_PublisherChanged);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'PluginBridgeError.publisherChanged()';
}


}




/// @nodoc


class PluginBridgeError_IdMismatch extends PluginBridgeError {
  const PluginBridgeError_IdMismatch({required this.expected, required this.actual}): super._();
  

 final  String expected;
 final  String actual;

/// Create a copy of PluginBridgeError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginBridgeError_IdMismatchCopyWith<PluginBridgeError_IdMismatch> get copyWith => _$PluginBridgeError_IdMismatchCopyWithImpl<PluginBridgeError_IdMismatch>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginBridgeError_IdMismatch&&(identical(other.expected, expected) || other.expected == expected)&&(identical(other.actual, actual) || other.actual == actual));
}


@override
int get hashCode {
    return Object.hash(runtimeType,expected,actual);
}

@override
String toString() {
    return 'PluginBridgeError.idMismatch(expected: $expected, actual: $actual)';
}


}

/// @nodoc
abstract mixin class $PluginBridgeError_IdMismatchCopyWith<$Res> implements $PluginBridgeErrorCopyWith<$Res> {
  factory $PluginBridgeError_IdMismatchCopyWith(PluginBridgeError_IdMismatch value, $Res Function(PluginBridgeError_IdMismatch) _then) = _$PluginBridgeError_IdMismatchCopyWithImpl;
@useResult
$Res call({
 String expected, String actual
});




}
/// @nodoc
class _$PluginBridgeError_IdMismatchCopyWithImpl<$Res>
    implements $PluginBridgeError_IdMismatchCopyWith<$Res> {
  _$PluginBridgeError_IdMismatchCopyWithImpl(this._self, this._then);

  final PluginBridgeError_IdMismatch _self;
  final $Res Function(PluginBridgeError_IdMismatch) _then;

/// Create a copy of PluginBridgeError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? expected = null,Object? actual = null,}) {
  return _then(PluginBridgeError_IdMismatch(
expected: null == expected ? _self.expected : expected // ignore: cast_nullable_to_non_nullable
as String,actual: null == actual ? _self.actual : actual // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class PluginBridgeError_CompileFailed extends PluginBridgeError {
  const PluginBridgeError_CompileFailed({required this.detail}): super._();
  

 final  String detail;

/// Create a copy of PluginBridgeError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginBridgeError_CompileFailedCopyWith<PluginBridgeError_CompileFailed> get copyWith => _$PluginBridgeError_CompileFailedCopyWithImpl<PluginBridgeError_CompileFailed>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginBridgeError_CompileFailed&&(identical(other.detail, detail) || other.detail == detail));
}


@override
int get hashCode {
    return Object.hash(runtimeType,detail);
}

@override
String toString() {
    return 'PluginBridgeError.compileFailed(detail: $detail)';
}


}

/// @nodoc
abstract mixin class $PluginBridgeError_CompileFailedCopyWith<$Res> implements $PluginBridgeErrorCopyWith<$Res> {
  factory $PluginBridgeError_CompileFailedCopyWith(PluginBridgeError_CompileFailed value, $Res Function(PluginBridgeError_CompileFailed) _then) = _$PluginBridgeError_CompileFailedCopyWithImpl;
@useResult
$Res call({
 String detail
});




}
/// @nodoc
class _$PluginBridgeError_CompileFailedCopyWithImpl<$Res>
    implements $PluginBridgeError_CompileFailedCopyWith<$Res> {
  _$PluginBridgeError_CompileFailedCopyWithImpl(this._self, this._then);

  final PluginBridgeError_CompileFailed _self;
  final $Res Function(PluginBridgeError_CompileFailed) _then;

/// Create a copy of PluginBridgeError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? detail = null,}) {
  return _then(PluginBridgeError_CompileFailed(
detail: null == detail ? _self.detail : detail // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class PluginBridgeError_NotFound extends PluginBridgeError {
  const PluginBridgeError_NotFound({required this.id}): super._();
  

 final  String id;

/// Create a copy of PluginBridgeError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginBridgeError_NotFoundCopyWith<PluginBridgeError_NotFound> get copyWith => _$PluginBridgeError_NotFoundCopyWithImpl<PluginBridgeError_NotFound>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginBridgeError_NotFound&&(identical(other.id, id) || other.id == id));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id);
}

@override
String toString() {
    return 'PluginBridgeError.notFound(id: $id)';
}


}

/// @nodoc
abstract mixin class $PluginBridgeError_NotFoundCopyWith<$Res> implements $PluginBridgeErrorCopyWith<$Res> {
  factory $PluginBridgeError_NotFoundCopyWith(PluginBridgeError_NotFound value, $Res Function(PluginBridgeError_NotFound) _then) = _$PluginBridgeError_NotFoundCopyWithImpl;
@useResult
$Res call({
 String id
});




}
/// @nodoc
class _$PluginBridgeError_NotFoundCopyWithImpl<$Res>
    implements $PluginBridgeError_NotFoundCopyWith<$Res> {
  _$PluginBridgeError_NotFoundCopyWithImpl(this._self, this._then);

  final PluginBridgeError_NotFound _self;
  final $Res Function(PluginBridgeError_NotFound) _then;

/// Create a copy of PluginBridgeError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? id = null,}) {
  return _then(PluginBridgeError_NotFound(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class PluginBridgeError_Disabled extends PluginBridgeError {
  const PluginBridgeError_Disabled({required this.id}): super._();
  

 final  String id;

/// Create a copy of PluginBridgeError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginBridgeError_DisabledCopyWith<PluginBridgeError_Disabled> get copyWith => _$PluginBridgeError_DisabledCopyWithImpl<PluginBridgeError_Disabled>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginBridgeError_Disabled&&(identical(other.id, id) || other.id == id));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id);
}

@override
String toString() {
    return 'PluginBridgeError.disabled(id: $id)';
}


}

/// @nodoc
abstract mixin class $PluginBridgeError_DisabledCopyWith<$Res> implements $PluginBridgeErrorCopyWith<$Res> {
  factory $PluginBridgeError_DisabledCopyWith(PluginBridgeError_Disabled value, $Res Function(PluginBridgeError_Disabled) _then) = _$PluginBridgeError_DisabledCopyWithImpl;
@useResult
$Res call({
 String id
});




}
/// @nodoc
class _$PluginBridgeError_DisabledCopyWithImpl<$Res>
    implements $PluginBridgeError_DisabledCopyWith<$Res> {
  _$PluginBridgeError_DisabledCopyWithImpl(this._self, this._then);

  final PluginBridgeError_Disabled _self;
  final $Res Function(PluginBridgeError_Disabled) _then;

/// Create a copy of PluginBridgeError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? id = null,}) {
  return _then(PluginBridgeError_Disabled(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class PluginBridgeError_UnknownMethod extends PluginBridgeError {
  const PluginBridgeError_UnknownMethod({required this.method}): super._();
  

 final  String method;

/// Create a copy of PluginBridgeError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginBridgeError_UnknownMethodCopyWith<PluginBridgeError_UnknownMethod> get copyWith => _$PluginBridgeError_UnknownMethodCopyWithImpl<PluginBridgeError_UnknownMethod>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginBridgeError_UnknownMethod&&(identical(other.method, method) || other.method == method));
}


@override
int get hashCode {
    return Object.hash(runtimeType,method);
}

@override
String toString() {
    return 'PluginBridgeError.unknownMethod(method: $method)';
}


}

/// @nodoc
abstract mixin class $PluginBridgeError_UnknownMethodCopyWith<$Res> implements $PluginBridgeErrorCopyWith<$Res> {
  factory $PluginBridgeError_UnknownMethodCopyWith(PluginBridgeError_UnknownMethod value, $Res Function(PluginBridgeError_UnknownMethod) _then) = _$PluginBridgeError_UnknownMethodCopyWithImpl;
@useResult
$Res call({
 String method
});




}
/// @nodoc
class _$PluginBridgeError_UnknownMethodCopyWithImpl<$Res>
    implements $PluginBridgeError_UnknownMethodCopyWith<$Res> {
  _$PluginBridgeError_UnknownMethodCopyWithImpl(this._self, this._then);

  final PluginBridgeError_UnknownMethod _self;
  final $Res Function(PluginBridgeError_UnknownMethod) _then;

/// Create a copy of PluginBridgeError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? method = null,}) {
  return _then(PluginBridgeError_UnknownMethod(
method: null == method ? _self.method : method // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class PluginBridgeError_InvalidArguments extends PluginBridgeError {
  const PluginBridgeError_InvalidArguments({required this.detail}): super._();
  

 final  String detail;

/// Create a copy of PluginBridgeError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginBridgeError_InvalidArgumentsCopyWith<PluginBridgeError_InvalidArguments> get copyWith => _$PluginBridgeError_InvalidArgumentsCopyWithImpl<PluginBridgeError_InvalidArguments>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginBridgeError_InvalidArguments&&(identical(other.detail, detail) || other.detail == detail));
}


@override
int get hashCode {
    return Object.hash(runtimeType,detail);
}

@override
String toString() {
    return 'PluginBridgeError.invalidArguments(detail: $detail)';
}


}

/// @nodoc
abstract mixin class $PluginBridgeError_InvalidArgumentsCopyWith<$Res> implements $PluginBridgeErrorCopyWith<$Res> {
  factory $PluginBridgeError_InvalidArgumentsCopyWith(PluginBridgeError_InvalidArguments value, $Res Function(PluginBridgeError_InvalidArguments) _then) = _$PluginBridgeError_InvalidArgumentsCopyWithImpl;
@useResult
$Res call({
 String detail
});




}
/// @nodoc
class _$PluginBridgeError_InvalidArgumentsCopyWithImpl<$Res>
    implements $PluginBridgeError_InvalidArgumentsCopyWith<$Res> {
  _$PluginBridgeError_InvalidArgumentsCopyWithImpl(this._self, this._then);

  final PluginBridgeError_InvalidArguments _self;
  final $Res Function(PluginBridgeError_InvalidArguments) _then;

/// Create a copy of PluginBridgeError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? detail = null,}) {
  return _then(PluginBridgeError_InvalidArguments(
detail: null == detail ? _self.detail : detail // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class PluginBridgeError_PermissionDenied extends PluginBridgeError {
  const PluginBridgeError_PermissionDenied({required this.permission}): super._();
  

 final  String permission;

/// Create a copy of PluginBridgeError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginBridgeError_PermissionDeniedCopyWith<PluginBridgeError_PermissionDenied> get copyWith => _$PluginBridgeError_PermissionDeniedCopyWithImpl<PluginBridgeError_PermissionDenied>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginBridgeError_PermissionDenied&&(identical(other.permission, permission) || other.permission == permission));
}


@override
int get hashCode {
    return Object.hash(runtimeType,permission);
}

@override
String toString() {
    return 'PluginBridgeError.permissionDenied(permission: $permission)';
}


}

/// @nodoc
abstract mixin class $PluginBridgeError_PermissionDeniedCopyWith<$Res> implements $PluginBridgeErrorCopyWith<$Res> {
  factory $PluginBridgeError_PermissionDeniedCopyWith(PluginBridgeError_PermissionDenied value, $Res Function(PluginBridgeError_PermissionDenied) _then) = _$PluginBridgeError_PermissionDeniedCopyWithImpl;
@useResult
$Res call({
 String permission
});




}
/// @nodoc
class _$PluginBridgeError_PermissionDeniedCopyWithImpl<$Res>
    implements $PluginBridgeError_PermissionDeniedCopyWith<$Res> {
  _$PluginBridgeError_PermissionDeniedCopyWithImpl(this._self, this._then);

  final PluginBridgeError_PermissionDenied _self;
  final $Res Function(PluginBridgeError_PermissionDenied) _then;

/// Create a copy of PluginBridgeError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? permission = null,}) {
  return _then(PluginBridgeError_PermissionDenied(
permission: null == permission ? _self.permission : permission // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class PluginBridgeError_AppError extends PluginBridgeError {
  const PluginBridgeError_AppError({required this.code, required this.message}): super._();
  

 final  String code;
 final  String message;

/// Create a copy of PluginBridgeError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginBridgeError_AppErrorCopyWith<PluginBridgeError_AppError> get copyWith => _$PluginBridgeError_AppErrorCopyWithImpl<PluginBridgeError_AppError>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginBridgeError_AppError&&(identical(other.code, code) || other.code == code)&&(identical(other.message, message) || other.message == message));
}


@override
int get hashCode {
    return Object.hash(runtimeType,code,message);
}

@override
String toString() {
    return 'PluginBridgeError.appError(code: $code, message: $message)';
}


}

/// @nodoc
abstract mixin class $PluginBridgeError_AppErrorCopyWith<$Res> implements $PluginBridgeErrorCopyWith<$Res> {
  factory $PluginBridgeError_AppErrorCopyWith(PluginBridgeError_AppError value, $Res Function(PluginBridgeError_AppError) _then) = _$PluginBridgeError_AppErrorCopyWithImpl;
@useResult
$Res call({
 String code, String message
});




}
/// @nodoc
class _$PluginBridgeError_AppErrorCopyWithImpl<$Res>
    implements $PluginBridgeError_AppErrorCopyWith<$Res> {
  _$PluginBridgeError_AppErrorCopyWithImpl(this._self, this._then);

  final PluginBridgeError_AppError _self;
  final $Res Function(PluginBridgeError_AppError) _then;

/// Create a copy of PluginBridgeError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? code = null,Object? message = null,}) {
  return _then(PluginBridgeError_AppError(
code: null == code ? _self.code : code // ignore: cast_nullable_to_non_nullable
as String,message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class PluginBridgeError_Trap extends PluginBridgeError {
  const PluginBridgeError_Trap({required this.detail}): super._();
  

 final  String detail;

/// Create a copy of PluginBridgeError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginBridgeError_TrapCopyWith<PluginBridgeError_Trap> get copyWith => _$PluginBridgeError_TrapCopyWithImpl<PluginBridgeError_Trap>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginBridgeError_Trap&&(identical(other.detail, detail) || other.detail == detail));
}


@override
int get hashCode {
    return Object.hash(runtimeType,detail);
}

@override
String toString() {
    return 'PluginBridgeError.trap(detail: $detail)';
}


}

/// @nodoc
abstract mixin class $PluginBridgeError_TrapCopyWith<$Res> implements $PluginBridgeErrorCopyWith<$Res> {
  factory $PluginBridgeError_TrapCopyWith(PluginBridgeError_Trap value, $Res Function(PluginBridgeError_Trap) _then) = _$PluginBridgeError_TrapCopyWithImpl;
@useResult
$Res call({
 String detail
});




}
/// @nodoc
class _$PluginBridgeError_TrapCopyWithImpl<$Res>
    implements $PluginBridgeError_TrapCopyWith<$Res> {
  _$PluginBridgeError_TrapCopyWithImpl(this._self, this._then);

  final PluginBridgeError_Trap _self;
  final $Res Function(PluginBridgeError_Trap) _then;

/// Create a copy of PluginBridgeError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? detail = null,}) {
  return _then(PluginBridgeError_Trap(
detail: null == detail ? _self.detail : detail // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class PluginBridgeError_DeadlineExceeded extends PluginBridgeError {
  const PluginBridgeError_DeadlineExceeded(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginBridgeError_DeadlineExceeded);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'PluginBridgeError.deadlineExceeded()';
}


}




/// @nodoc


class PluginBridgeError_Cancelled extends PluginBridgeError {
  const PluginBridgeError_Cancelled(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginBridgeError_Cancelled);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'PluginBridgeError.cancelled()';
}


}




/// @nodoc


class PluginBridgeError_InvalidUiTree extends PluginBridgeError {
  const PluginBridgeError_InvalidUiTree({required this.detail}): super._();
  

 final  String detail;

/// Create a copy of PluginBridgeError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginBridgeError_InvalidUiTreeCopyWith<PluginBridgeError_InvalidUiTree> get copyWith => _$PluginBridgeError_InvalidUiTreeCopyWithImpl<PluginBridgeError_InvalidUiTree>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginBridgeError_InvalidUiTree&&(identical(other.detail, detail) || other.detail == detail));
}


@override
int get hashCode {
    return Object.hash(runtimeType,detail);
}

@override
String toString() {
    return 'PluginBridgeError.invalidUiTree(detail: $detail)';
}


}

/// @nodoc
abstract mixin class $PluginBridgeError_InvalidUiTreeCopyWith<$Res> implements $PluginBridgeErrorCopyWith<$Res> {
  factory $PluginBridgeError_InvalidUiTreeCopyWith(PluginBridgeError_InvalidUiTree value, $Res Function(PluginBridgeError_InvalidUiTree) _then) = _$PluginBridgeError_InvalidUiTreeCopyWithImpl;
@useResult
$Res call({
 String detail
});




}
/// @nodoc
class _$PluginBridgeError_InvalidUiTreeCopyWithImpl<$Res>
    implements $PluginBridgeError_InvalidUiTreeCopyWith<$Res> {
  _$PluginBridgeError_InvalidUiTreeCopyWithImpl(this._self, this._then);

  final PluginBridgeError_InvalidUiTree _self;
  final $Res Function(PluginBridgeError_InvalidUiTree) _then;

/// Create a copy of PluginBridgeError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? detail = null,}) {
  return _then(PluginBridgeError_InvalidUiTree(
detail: null == detail ? _self.detail : detail // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class PluginBridgeError_PermissionsChanged extends PluginBridgeError {
  const PluginBridgeError_PermissionsChanged(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginBridgeError_PermissionsChanged);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'PluginBridgeError.permissionsChanged()';
}


}




/// @nodoc


class PluginBridgeError_Superseded extends PluginBridgeError {
  const PluginBridgeError_Superseded({required this.id}): super._();
  

 final  String id;

/// Create a copy of PluginBridgeError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginBridgeError_SupersededCopyWith<PluginBridgeError_Superseded> get copyWith => _$PluginBridgeError_SupersededCopyWithImpl<PluginBridgeError_Superseded>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginBridgeError_Superseded&&(identical(other.id, id) || other.id == id));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id);
}

@override
String toString() {
    return 'PluginBridgeError.superseded(id: $id)';
}


}

/// @nodoc
abstract mixin class $PluginBridgeError_SupersededCopyWith<$Res> implements $PluginBridgeErrorCopyWith<$Res> {
  factory $PluginBridgeError_SupersededCopyWith(PluginBridgeError_Superseded value, $Res Function(PluginBridgeError_Superseded) _then) = _$PluginBridgeError_SupersededCopyWithImpl;
@useResult
$Res call({
 String id
});




}
/// @nodoc
class _$PluginBridgeError_SupersededCopyWithImpl<$Res>
    implements $PluginBridgeError_SupersededCopyWith<$Res> {
  _$PluginBridgeError_SupersededCopyWithImpl(this._self, this._then);

  final PluginBridgeError_Superseded _self;
  final $Res Function(PluginBridgeError_Superseded) _then;

/// Create a copy of PluginBridgeError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? id = null,}) {
  return _then(PluginBridgeError_Superseded(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class PluginBridgeError_Io extends PluginBridgeError {
  const PluginBridgeError_Io({required this.detail}): super._();
  

 final  String detail;

/// Create a copy of PluginBridgeError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginBridgeError_IoCopyWith<PluginBridgeError_Io> get copyWith => _$PluginBridgeError_IoCopyWithImpl<PluginBridgeError_Io>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginBridgeError_Io&&(identical(other.detail, detail) || other.detail == detail));
}


@override
int get hashCode {
    return Object.hash(runtimeType,detail);
}

@override
String toString() {
    return 'PluginBridgeError.io(detail: $detail)';
}


}

/// @nodoc
abstract mixin class $PluginBridgeError_IoCopyWith<$Res> implements $PluginBridgeErrorCopyWith<$Res> {
  factory $PluginBridgeError_IoCopyWith(PluginBridgeError_Io value, $Res Function(PluginBridgeError_Io) _then) = _$PluginBridgeError_IoCopyWithImpl;
@useResult
$Res call({
 String detail
});




}
/// @nodoc
class _$PluginBridgeError_IoCopyWithImpl<$Res>
    implements $PluginBridgeError_IoCopyWith<$Res> {
  _$PluginBridgeError_IoCopyWithImpl(this._self, this._then);

  final PluginBridgeError_Io _self;
  final $Res Function(PluginBridgeError_Io) _then;

/// Create a copy of PluginBridgeError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? detail = null,}) {
  return _then(PluginBridgeError_Io(
detail: null == detail ? _self.detail : detail // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc
mixin _$PluginHookEvent {

 String get serverId; String get transport;
/// Create a copy of PluginHookEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginHookEventCopyWith<PluginHookEvent> get copyWith => _$PluginHookEventCopyWithImpl<PluginHookEvent>(this as PluginHookEvent, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as PluginHookEvent;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginHookEvent&&(identical(other.serverId, _this.serverId) || other.serverId == _this.serverId)&&(identical(other.transport, _this.transport) || other.transport == _this.transport));
}


@override
int get hashCode {
  final _this = this as PluginHookEvent;
  return Object.hash(runtimeType,_this.serverId,_this.transport);
}

@override
String toString() {
  final _this = this as PluginHookEvent;
  return 'PluginHookEvent(serverId: ${_this.serverId}, transport: ${_this.transport})';
}


}

/// @nodoc
abstract mixin class $PluginHookEventCopyWith<$Res>  {
  factory $PluginHookEventCopyWith(PluginHookEvent value, $Res Function(PluginHookEvent) _then) = _$PluginHookEventCopyWithImpl;
@useResult
$Res call({
 String serverId, String transport
});




}
/// @nodoc
class _$PluginHookEventCopyWithImpl<$Res>
    implements $PluginHookEventCopyWith<$Res> {
  _$PluginHookEventCopyWithImpl(this._self, this._then);

  final PluginHookEvent _self;
  final $Res Function(PluginHookEvent) _then;

/// Create a copy of PluginHookEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? serverId = null,Object? transport = null,}) {
  return _then(_self.copyWith(
serverId: null == serverId ? _self.serverId : serverId // ignore: cast_nullable_to_non_nullable
as String,transport: null == transport ? _self.transport : transport // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [PluginHookEvent].
extension PluginHookEventPatterns on PluginHookEvent {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( PluginHookEvent_ServerConnected value)?  serverConnected,TResult Function( PluginHookEvent_ServerStatus value)?  serverStatus,required TResult orElse(),}){
final _that = this;
switch (_that) {
case PluginHookEvent_ServerConnected() when serverConnected != null:
return serverConnected(_that);case PluginHookEvent_ServerStatus() when serverStatus != null:
return serverStatus(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( PluginHookEvent_ServerConnected value)  serverConnected,required TResult Function( PluginHookEvent_ServerStatus value)  serverStatus,}){
final _that = this;
switch (_that) {
case PluginHookEvent_ServerConnected():
return serverConnected(_that);case PluginHookEvent_ServerStatus():
return serverStatus(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( PluginHookEvent_ServerConnected value)?  serverConnected,TResult? Function( PluginHookEvent_ServerStatus value)?  serverStatus,}){
final _that = this;
switch (_that) {
case PluginHookEvent_ServerConnected() when serverConnected != null:
return serverConnected(_that);case PluginHookEvent_ServerStatus() when serverStatus != null:
return serverStatus(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( String serverId,  String transport)?  serverConnected,TResult Function( String serverId,  String transport)?  serverStatus,required TResult orElse(),}) {final _that = this;
switch (_that) {
case PluginHookEvent_ServerConnected() when serverConnected != null:
return serverConnected(_that.serverId,_that.transport);case PluginHookEvent_ServerStatus() when serverStatus != null:
return serverStatus(_that.serverId,_that.transport);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( String serverId,  String transport)  serverConnected,required TResult Function( String serverId,  String transport)  serverStatus,}) {final _that = this;
switch (_that) {
case PluginHookEvent_ServerConnected():
return serverConnected(_that.serverId,_that.transport);case PluginHookEvent_ServerStatus():
return serverStatus(_that.serverId,_that.transport);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( String serverId,  String transport)?  serverConnected,TResult? Function( String serverId,  String transport)?  serverStatus,}) {final _that = this;
switch (_that) {
case PluginHookEvent_ServerConnected() when serverConnected != null:
return serverConnected(_that.serverId,_that.transport);case PluginHookEvent_ServerStatus() when serverStatus != null:
return serverStatus(_that.serverId,_that.transport);case _:
  return null;

}
}

}

/// @nodoc


class PluginHookEvent_ServerConnected extends PluginHookEvent {
  const PluginHookEvent_ServerConnected({required this.serverId, required this.transport}): super._();
  

@override final  String serverId;
@override final  String transport;

/// Create a copy of PluginHookEvent
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginHookEvent_ServerConnectedCopyWith<PluginHookEvent_ServerConnected> get copyWith => _$PluginHookEvent_ServerConnectedCopyWithImpl<PluginHookEvent_ServerConnected>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginHookEvent_ServerConnected&&(identical(other.serverId, serverId) || other.serverId == serverId)&&(identical(other.transport, transport) || other.transport == transport));
}


@override
int get hashCode {
    return Object.hash(runtimeType,serverId,transport);
}

@override
String toString() {
    return 'PluginHookEvent.serverConnected(serverId: $serverId, transport: $transport)';
}


}

/// @nodoc
abstract mixin class $PluginHookEvent_ServerConnectedCopyWith<$Res> implements $PluginHookEventCopyWith<$Res> {
  factory $PluginHookEvent_ServerConnectedCopyWith(PluginHookEvent_ServerConnected value, $Res Function(PluginHookEvent_ServerConnected) _then) = _$PluginHookEvent_ServerConnectedCopyWithImpl;
@override @useResult
$Res call({
 String serverId, String transport
});




}
/// @nodoc
class _$PluginHookEvent_ServerConnectedCopyWithImpl<$Res>
    implements $PluginHookEvent_ServerConnectedCopyWith<$Res> {
  _$PluginHookEvent_ServerConnectedCopyWithImpl(this._self, this._then);

  final PluginHookEvent_ServerConnected _self;
  final $Res Function(PluginHookEvent_ServerConnected) _then;

/// Create a copy of PluginHookEvent
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? serverId = null,Object? transport = null,}) {
  return _then(PluginHookEvent_ServerConnected(
serverId: null == serverId ? _self.serverId : serverId // ignore: cast_nullable_to_non_nullable
as String,transport: null == transport ? _self.transport : transport // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class PluginHookEvent_ServerStatus extends PluginHookEvent {
  const PluginHookEvent_ServerStatus({required this.serverId, required this.transport}): super._();
  

@override final  String serverId;
@override final  String transport;

/// Create a copy of PluginHookEvent
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginHookEvent_ServerStatusCopyWith<PluginHookEvent_ServerStatus> get copyWith => _$PluginHookEvent_ServerStatusCopyWithImpl<PluginHookEvent_ServerStatus>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginHookEvent_ServerStatus&&(identical(other.serverId, serverId) || other.serverId == serverId)&&(identical(other.transport, transport) || other.transport == transport));
}


@override
int get hashCode {
    return Object.hash(runtimeType,serverId,transport);
}

@override
String toString() {
    return 'PluginHookEvent.serverStatus(serverId: $serverId, transport: $transport)';
}


}

/// @nodoc
abstract mixin class $PluginHookEvent_ServerStatusCopyWith<$Res> implements $PluginHookEventCopyWith<$Res> {
  factory $PluginHookEvent_ServerStatusCopyWith(PluginHookEvent_ServerStatus value, $Res Function(PluginHookEvent_ServerStatus) _then) = _$PluginHookEvent_ServerStatusCopyWithImpl;
@override @useResult
$Res call({
 String serverId, String transport
});




}
/// @nodoc
class _$PluginHookEvent_ServerStatusCopyWithImpl<$Res>
    implements $PluginHookEvent_ServerStatusCopyWith<$Res> {
  _$PluginHookEvent_ServerStatusCopyWithImpl(this._self, this._then);

  final PluginHookEvent_ServerStatus _self;
  final $Res Function(PluginHookEvent_ServerStatus) _then;

/// Create a copy of PluginHookEvent
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? serverId = null,Object? transport = null,}) {
  return _then(PluginHookEvent_ServerStatus(
serverId: null == serverId ? _self.serverId : serverId // ignore: cast_nullable_to_non_nullable
as String,transport: null == transport ? _self.transport : transport // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc
mixin _$PluginHostCall {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginHostCall);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'PluginHostCall()';
}


}

/// @nodoc
class $PluginHostCallCopyWith<$Res>  {
$PluginHostCallCopyWith(PluginHostCall _, $Res Function(PluginHostCall) __);
}


/// Adds pattern-matching-related methods to [PluginHostCall].
extension PluginHostCallPatterns on PluginHostCall {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( PluginHostCall_Log value)?  log,TResult Function( PluginHostCall_Exec value)?  exec,TResult Function( PluginHostCall_ExecRoot value)?  execRoot,TResult Function( PluginHostCall_JobLine value)?  jobLine,TResult Function( PluginHostCall_JobRun value)?  jobRun,TResult Function( PluginHostCall_JobRunRoot value)?  jobRunRoot,TResult Function( PluginHostCall_StoreGet value)?  storeGet,TResult Function( PluginHostCall_StoreSet value)?  storeSet,TResult Function( PluginHostCall_StoreDelete value)?  storeDelete,TResult Function( PluginHostCall_StoreClearBucket value)?  storeClearBucket,TResult Function( PluginHostCall_StoreList value)?  storeList,TResult Function( PluginHostCall_StoreUsage value)?  storeUsage,TResult Function( PluginHostCall_HttpFetch value)?  httpFetch,TResult Function( PluginHostCall_ScheduleList value)?  scheduleList,TResult Function( PluginHostCall_ScheduleSet value)?  scheduleSet,TResult Function( PluginHostCall_ScheduleRunNow value)?  scheduleRunNow,required TResult orElse(),}){
final _that = this;
switch (_that) {
case PluginHostCall_Log() when log != null:
return log(_that);case PluginHostCall_Exec() when exec != null:
return exec(_that);case PluginHostCall_ExecRoot() when execRoot != null:
return execRoot(_that);case PluginHostCall_JobLine() when jobLine != null:
return jobLine(_that);case PluginHostCall_JobRun() when jobRun != null:
return jobRun(_that);case PluginHostCall_JobRunRoot() when jobRunRoot != null:
return jobRunRoot(_that);case PluginHostCall_StoreGet() when storeGet != null:
return storeGet(_that);case PluginHostCall_StoreSet() when storeSet != null:
return storeSet(_that);case PluginHostCall_StoreDelete() when storeDelete != null:
return storeDelete(_that);case PluginHostCall_StoreClearBucket() when storeClearBucket != null:
return storeClearBucket(_that);case PluginHostCall_StoreList() when storeList != null:
return storeList(_that);case PluginHostCall_StoreUsage() when storeUsage != null:
return storeUsage(_that);case PluginHostCall_HttpFetch() when httpFetch != null:
return httpFetch(_that);case PluginHostCall_ScheduleList() when scheduleList != null:
return scheduleList(_that);case PluginHostCall_ScheduleSet() when scheduleSet != null:
return scheduleSet(_that);case PluginHostCall_ScheduleRunNow() when scheduleRunNow != null:
return scheduleRunNow(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( PluginHostCall_Log value)  log,required TResult Function( PluginHostCall_Exec value)  exec,required TResult Function( PluginHostCall_ExecRoot value)  execRoot,required TResult Function( PluginHostCall_JobLine value)  jobLine,required TResult Function( PluginHostCall_JobRun value)  jobRun,required TResult Function( PluginHostCall_JobRunRoot value)  jobRunRoot,required TResult Function( PluginHostCall_StoreGet value)  storeGet,required TResult Function( PluginHostCall_StoreSet value)  storeSet,required TResult Function( PluginHostCall_StoreDelete value)  storeDelete,required TResult Function( PluginHostCall_StoreClearBucket value)  storeClearBucket,required TResult Function( PluginHostCall_StoreList value)  storeList,required TResult Function( PluginHostCall_StoreUsage value)  storeUsage,required TResult Function( PluginHostCall_HttpFetch value)  httpFetch,required TResult Function( PluginHostCall_ScheduleList value)  scheduleList,required TResult Function( PluginHostCall_ScheduleSet value)  scheduleSet,required TResult Function( PluginHostCall_ScheduleRunNow value)  scheduleRunNow,}){
final _that = this;
switch (_that) {
case PluginHostCall_Log():
return log(_that);case PluginHostCall_Exec():
return exec(_that);case PluginHostCall_ExecRoot():
return execRoot(_that);case PluginHostCall_JobLine():
return jobLine(_that);case PluginHostCall_JobRun():
return jobRun(_that);case PluginHostCall_JobRunRoot():
return jobRunRoot(_that);case PluginHostCall_StoreGet():
return storeGet(_that);case PluginHostCall_StoreSet():
return storeSet(_that);case PluginHostCall_StoreDelete():
return storeDelete(_that);case PluginHostCall_StoreClearBucket():
return storeClearBucket(_that);case PluginHostCall_StoreList():
return storeList(_that);case PluginHostCall_StoreUsage():
return storeUsage(_that);case PluginHostCall_HttpFetch():
return httpFetch(_that);case PluginHostCall_ScheduleList():
return scheduleList(_that);case PluginHostCall_ScheduleSet():
return scheduleSet(_that);case PluginHostCall_ScheduleRunNow():
return scheduleRunNow(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( PluginHostCall_Log value)?  log,TResult? Function( PluginHostCall_Exec value)?  exec,TResult? Function( PluginHostCall_ExecRoot value)?  execRoot,TResult? Function( PluginHostCall_JobLine value)?  jobLine,TResult? Function( PluginHostCall_JobRun value)?  jobRun,TResult? Function( PluginHostCall_JobRunRoot value)?  jobRunRoot,TResult? Function( PluginHostCall_StoreGet value)?  storeGet,TResult? Function( PluginHostCall_StoreSet value)?  storeSet,TResult? Function( PluginHostCall_StoreDelete value)?  storeDelete,TResult? Function( PluginHostCall_StoreClearBucket value)?  storeClearBucket,TResult? Function( PluginHostCall_StoreList value)?  storeList,TResult? Function( PluginHostCall_StoreUsage value)?  storeUsage,TResult? Function( PluginHostCall_HttpFetch value)?  httpFetch,TResult? Function( PluginHostCall_ScheduleList value)?  scheduleList,TResult? Function( PluginHostCall_ScheduleSet value)?  scheduleSet,TResult? Function( PluginHostCall_ScheduleRunNow value)?  scheduleRunNow,}){
final _that = this;
switch (_that) {
case PluginHostCall_Log() when log != null:
return log(_that);case PluginHostCall_Exec() when exec != null:
return exec(_that);case PluginHostCall_ExecRoot() when execRoot != null:
return execRoot(_that);case PluginHostCall_JobLine() when jobLine != null:
return jobLine(_that);case PluginHostCall_JobRun() when jobRun != null:
return jobRun(_that);case PluginHostCall_JobRunRoot() when jobRunRoot != null:
return jobRunRoot(_that);case PluginHostCall_StoreGet() when storeGet != null:
return storeGet(_that);case PluginHostCall_StoreSet() when storeSet != null:
return storeSet(_that);case PluginHostCall_StoreDelete() when storeDelete != null:
return storeDelete(_that);case PluginHostCall_StoreClearBucket() when storeClearBucket != null:
return storeClearBucket(_that);case PluginHostCall_StoreList() when storeList != null:
return storeList(_that);case PluginHostCall_StoreUsage() when storeUsage != null:
return storeUsage(_that);case PluginHostCall_HttpFetch() when httpFetch != null:
return httpFetch(_that);case PluginHostCall_ScheduleList() when scheduleList != null:
return scheduleList(_that);case PluginHostCall_ScheduleSet() when scheduleSet != null:
return scheduleSet(_that);case PluginHostCall_ScheduleRunNow() when scheduleRunNow != null:
return scheduleRunNow(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( PluginLogLevel level,  String message)?  log,TResult Function( String script,  Uint8List? stdin)?  exec,TResult Function( String script)?  execRoot,TResult Function( String text)?  jobLine,TResult Function( String script)?  jobRun,TResult Function( String script)?  jobRunRoot,TResult Function( String bucket,  String key)?  storeGet,TResult Function( String bucket,  String key,  Uint8List value,  int? ttlSecs)?  storeSet,TResult Function( String bucket,  String key)?  storeDelete,TResult Function( String bucket)?  storeClearBucket,TResult Function( String bucket,  String? prefix,  int limit)?  storeList,TResult Function()?  storeUsage,TResult Function( String method,  String url,  List<(String, String,)> headers,  Uint8List? body,  int timeoutSecs)?  httpFetch,TResult Function()?  scheduleList,TResult Function( String taskId,  PluginScheduleCadence? cadence)?  scheduleSet,TResult Function( String taskId)?  scheduleRunNow,required TResult orElse(),}) {final _that = this;
switch (_that) {
case PluginHostCall_Log() when log != null:
return log(_that.level,_that.message);case PluginHostCall_Exec() when exec != null:
return exec(_that.script,_that.stdin);case PluginHostCall_ExecRoot() when execRoot != null:
return execRoot(_that.script);case PluginHostCall_JobLine() when jobLine != null:
return jobLine(_that.text);case PluginHostCall_JobRun() when jobRun != null:
return jobRun(_that.script);case PluginHostCall_JobRunRoot() when jobRunRoot != null:
return jobRunRoot(_that.script);case PluginHostCall_StoreGet() when storeGet != null:
return storeGet(_that.bucket,_that.key);case PluginHostCall_StoreSet() when storeSet != null:
return storeSet(_that.bucket,_that.key,_that.value,_that.ttlSecs);case PluginHostCall_StoreDelete() when storeDelete != null:
return storeDelete(_that.bucket,_that.key);case PluginHostCall_StoreClearBucket() when storeClearBucket != null:
return storeClearBucket(_that.bucket);case PluginHostCall_StoreList() when storeList != null:
return storeList(_that.bucket,_that.prefix,_that.limit);case PluginHostCall_StoreUsage() when storeUsage != null:
return storeUsage();case PluginHostCall_HttpFetch() when httpFetch != null:
return httpFetch(_that.method,_that.url,_that.headers,_that.body,_that.timeoutSecs);case PluginHostCall_ScheduleList() when scheduleList != null:
return scheduleList();case PluginHostCall_ScheduleSet() when scheduleSet != null:
return scheduleSet(_that.taskId,_that.cadence);case PluginHostCall_ScheduleRunNow() when scheduleRunNow != null:
return scheduleRunNow(_that.taskId);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( PluginLogLevel level,  String message)  log,required TResult Function( String script,  Uint8List? stdin)  exec,required TResult Function( String script)  execRoot,required TResult Function( String text)  jobLine,required TResult Function( String script)  jobRun,required TResult Function( String script)  jobRunRoot,required TResult Function( String bucket,  String key)  storeGet,required TResult Function( String bucket,  String key,  Uint8List value,  int? ttlSecs)  storeSet,required TResult Function( String bucket,  String key)  storeDelete,required TResult Function( String bucket)  storeClearBucket,required TResult Function( String bucket,  String? prefix,  int limit)  storeList,required TResult Function()  storeUsage,required TResult Function( String method,  String url,  List<(String, String,)> headers,  Uint8List? body,  int timeoutSecs)  httpFetch,required TResult Function()  scheduleList,required TResult Function( String taskId,  PluginScheduleCadence? cadence)  scheduleSet,required TResult Function( String taskId)  scheduleRunNow,}) {final _that = this;
switch (_that) {
case PluginHostCall_Log():
return log(_that.level,_that.message);case PluginHostCall_Exec():
return exec(_that.script,_that.stdin);case PluginHostCall_ExecRoot():
return execRoot(_that.script);case PluginHostCall_JobLine():
return jobLine(_that.text);case PluginHostCall_JobRun():
return jobRun(_that.script);case PluginHostCall_JobRunRoot():
return jobRunRoot(_that.script);case PluginHostCall_StoreGet():
return storeGet(_that.bucket,_that.key);case PluginHostCall_StoreSet():
return storeSet(_that.bucket,_that.key,_that.value,_that.ttlSecs);case PluginHostCall_StoreDelete():
return storeDelete(_that.bucket,_that.key);case PluginHostCall_StoreClearBucket():
return storeClearBucket(_that.bucket);case PluginHostCall_StoreList():
return storeList(_that.bucket,_that.prefix,_that.limit);case PluginHostCall_StoreUsage():
return storeUsage();case PluginHostCall_HttpFetch():
return httpFetch(_that.method,_that.url,_that.headers,_that.body,_that.timeoutSecs);case PluginHostCall_ScheduleList():
return scheduleList();case PluginHostCall_ScheduleSet():
return scheduleSet(_that.taskId,_that.cadence);case PluginHostCall_ScheduleRunNow():
return scheduleRunNow(_that.taskId);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( PluginLogLevel level,  String message)?  log,TResult? Function( String script,  Uint8List? stdin)?  exec,TResult? Function( String script)?  execRoot,TResult? Function( String text)?  jobLine,TResult? Function( String script)?  jobRun,TResult? Function( String script)?  jobRunRoot,TResult? Function( String bucket,  String key)?  storeGet,TResult? Function( String bucket,  String key,  Uint8List value,  int? ttlSecs)?  storeSet,TResult? Function( String bucket,  String key)?  storeDelete,TResult? Function( String bucket)?  storeClearBucket,TResult? Function( String bucket,  String? prefix,  int limit)?  storeList,TResult? Function()?  storeUsage,TResult? Function( String method,  String url,  List<(String, String,)> headers,  Uint8List? body,  int timeoutSecs)?  httpFetch,TResult? Function()?  scheduleList,TResult? Function( String taskId,  PluginScheduleCadence? cadence)?  scheduleSet,TResult? Function( String taskId)?  scheduleRunNow,}) {final _that = this;
switch (_that) {
case PluginHostCall_Log() when log != null:
return log(_that.level,_that.message);case PluginHostCall_Exec() when exec != null:
return exec(_that.script,_that.stdin);case PluginHostCall_ExecRoot() when execRoot != null:
return execRoot(_that.script);case PluginHostCall_JobLine() when jobLine != null:
return jobLine(_that.text);case PluginHostCall_JobRun() when jobRun != null:
return jobRun(_that.script);case PluginHostCall_JobRunRoot() when jobRunRoot != null:
return jobRunRoot(_that.script);case PluginHostCall_StoreGet() when storeGet != null:
return storeGet(_that.bucket,_that.key);case PluginHostCall_StoreSet() when storeSet != null:
return storeSet(_that.bucket,_that.key,_that.value,_that.ttlSecs);case PluginHostCall_StoreDelete() when storeDelete != null:
return storeDelete(_that.bucket,_that.key);case PluginHostCall_StoreClearBucket() when storeClearBucket != null:
return storeClearBucket(_that.bucket);case PluginHostCall_StoreList() when storeList != null:
return storeList(_that.bucket,_that.prefix,_that.limit);case PluginHostCall_StoreUsage() when storeUsage != null:
return storeUsage();case PluginHostCall_HttpFetch() when httpFetch != null:
return httpFetch(_that.method,_that.url,_that.headers,_that.body,_that.timeoutSecs);case PluginHostCall_ScheduleList() when scheduleList != null:
return scheduleList();case PluginHostCall_ScheduleSet() when scheduleSet != null:
return scheduleSet(_that.taskId,_that.cadence);case PluginHostCall_ScheduleRunNow() when scheduleRunNow != null:
return scheduleRunNow(_that.taskId);case _:
  return null;

}
}

}

/// @nodoc


class PluginHostCall_Log extends PluginHostCall {
  const PluginHostCall_Log({required this.level, required this.message}): super._();
  

 final  PluginLogLevel level;
 final  String message;

/// Create a copy of PluginHostCall
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginHostCall_LogCopyWith<PluginHostCall_Log> get copyWith => _$PluginHostCall_LogCopyWithImpl<PluginHostCall_Log>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginHostCall_Log&&(identical(other.level, level) || other.level == level)&&(identical(other.message, message) || other.message == message));
}


@override
int get hashCode {
    return Object.hash(runtimeType,level,message);
}

@override
String toString() {
    return 'PluginHostCall.log(level: $level, message: $message)';
}


}

/// @nodoc
abstract mixin class $PluginHostCall_LogCopyWith<$Res> implements $PluginHostCallCopyWith<$Res> {
  factory $PluginHostCall_LogCopyWith(PluginHostCall_Log value, $Res Function(PluginHostCall_Log) _then) = _$PluginHostCall_LogCopyWithImpl;
@useResult
$Res call({
 PluginLogLevel level, String message
});




}
/// @nodoc
class _$PluginHostCall_LogCopyWithImpl<$Res>
    implements $PluginHostCall_LogCopyWith<$Res> {
  _$PluginHostCall_LogCopyWithImpl(this._self, this._then);

  final PluginHostCall_Log _self;
  final $Res Function(PluginHostCall_Log) _then;

/// Create a copy of PluginHostCall
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? level = null,Object? message = null,}) {
  return _then(PluginHostCall_Log(
level: null == level ? _self.level : level // ignore: cast_nullable_to_non_nullable
as PluginLogLevel,message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class PluginHostCall_Exec extends PluginHostCall {
  const PluginHostCall_Exec({required this.script, this.stdin}): super._();
  

 final  String script;
 final  Uint8List? stdin;

/// Create a copy of PluginHostCall
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginHostCall_ExecCopyWith<PluginHostCall_Exec> get copyWith => _$PluginHostCall_ExecCopyWithImpl<PluginHostCall_Exec>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginHostCall_Exec&&(identical(other.script, script) || other.script == script)&&const DeepCollectionEquality().equals(other.stdin, stdin));
}


@override
int get hashCode {
    return Object.hash(runtimeType,script,const DeepCollectionEquality().hash(stdin));
}

@override
String toString() {
    return 'PluginHostCall.exec(script: $script, stdin: $stdin)';
}


}

/// @nodoc
abstract mixin class $PluginHostCall_ExecCopyWith<$Res> implements $PluginHostCallCopyWith<$Res> {
  factory $PluginHostCall_ExecCopyWith(PluginHostCall_Exec value, $Res Function(PluginHostCall_Exec) _then) = _$PluginHostCall_ExecCopyWithImpl;
@useResult
$Res call({
 String script, Uint8List? stdin
});




}
/// @nodoc
class _$PluginHostCall_ExecCopyWithImpl<$Res>
    implements $PluginHostCall_ExecCopyWith<$Res> {
  _$PluginHostCall_ExecCopyWithImpl(this._self, this._then);

  final PluginHostCall_Exec _self;
  final $Res Function(PluginHostCall_Exec) _then;

/// Create a copy of PluginHostCall
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? script = null,Object? stdin = freezed,}) {
  return _then(PluginHostCall_Exec(
script: null == script ? _self.script : script // ignore: cast_nullable_to_non_nullable
as String,stdin: freezed == stdin ? _self.stdin : stdin // ignore: cast_nullable_to_non_nullable
as Uint8List?,
  ));
}


}

/// @nodoc


class PluginHostCall_ExecRoot extends PluginHostCall {
  const PluginHostCall_ExecRoot({required this.script}): super._();
  

 final  String script;

/// Create a copy of PluginHostCall
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginHostCall_ExecRootCopyWith<PluginHostCall_ExecRoot> get copyWith => _$PluginHostCall_ExecRootCopyWithImpl<PluginHostCall_ExecRoot>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginHostCall_ExecRoot&&(identical(other.script, script) || other.script == script));
}


@override
int get hashCode {
    return Object.hash(runtimeType,script);
}

@override
String toString() {
    return 'PluginHostCall.execRoot(script: $script)';
}


}

/// @nodoc
abstract mixin class $PluginHostCall_ExecRootCopyWith<$Res> implements $PluginHostCallCopyWith<$Res> {
  factory $PluginHostCall_ExecRootCopyWith(PluginHostCall_ExecRoot value, $Res Function(PluginHostCall_ExecRoot) _then) = _$PluginHostCall_ExecRootCopyWithImpl;
@useResult
$Res call({
 String script
});




}
/// @nodoc
class _$PluginHostCall_ExecRootCopyWithImpl<$Res>
    implements $PluginHostCall_ExecRootCopyWith<$Res> {
  _$PluginHostCall_ExecRootCopyWithImpl(this._self, this._then);

  final PluginHostCall_ExecRoot _self;
  final $Res Function(PluginHostCall_ExecRoot) _then;

/// Create a copy of PluginHostCall
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? script = null,}) {
  return _then(PluginHostCall_ExecRoot(
script: null == script ? _self.script : script // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class PluginHostCall_JobLine extends PluginHostCall {
  const PluginHostCall_JobLine({required this.text}): super._();
  

 final  String text;

/// Create a copy of PluginHostCall
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginHostCall_JobLineCopyWith<PluginHostCall_JobLine> get copyWith => _$PluginHostCall_JobLineCopyWithImpl<PluginHostCall_JobLine>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginHostCall_JobLine&&(identical(other.text, text) || other.text == text));
}


@override
int get hashCode {
    return Object.hash(runtimeType,text);
}

@override
String toString() {
    return 'PluginHostCall.jobLine(text: $text)';
}


}

/// @nodoc
abstract mixin class $PluginHostCall_JobLineCopyWith<$Res> implements $PluginHostCallCopyWith<$Res> {
  factory $PluginHostCall_JobLineCopyWith(PluginHostCall_JobLine value, $Res Function(PluginHostCall_JobLine) _then) = _$PluginHostCall_JobLineCopyWithImpl;
@useResult
$Res call({
 String text
});




}
/// @nodoc
class _$PluginHostCall_JobLineCopyWithImpl<$Res>
    implements $PluginHostCall_JobLineCopyWith<$Res> {
  _$PluginHostCall_JobLineCopyWithImpl(this._self, this._then);

  final PluginHostCall_JobLine _self;
  final $Res Function(PluginHostCall_JobLine) _then;

/// Create a copy of PluginHostCall
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? text = null,}) {
  return _then(PluginHostCall_JobLine(
text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class PluginHostCall_JobRun extends PluginHostCall {
  const PluginHostCall_JobRun({required this.script}): super._();
  

 final  String script;

/// Create a copy of PluginHostCall
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginHostCall_JobRunCopyWith<PluginHostCall_JobRun> get copyWith => _$PluginHostCall_JobRunCopyWithImpl<PluginHostCall_JobRun>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginHostCall_JobRun&&(identical(other.script, script) || other.script == script));
}


@override
int get hashCode {
    return Object.hash(runtimeType,script);
}

@override
String toString() {
    return 'PluginHostCall.jobRun(script: $script)';
}


}

/// @nodoc
abstract mixin class $PluginHostCall_JobRunCopyWith<$Res> implements $PluginHostCallCopyWith<$Res> {
  factory $PluginHostCall_JobRunCopyWith(PluginHostCall_JobRun value, $Res Function(PluginHostCall_JobRun) _then) = _$PluginHostCall_JobRunCopyWithImpl;
@useResult
$Res call({
 String script
});




}
/// @nodoc
class _$PluginHostCall_JobRunCopyWithImpl<$Res>
    implements $PluginHostCall_JobRunCopyWith<$Res> {
  _$PluginHostCall_JobRunCopyWithImpl(this._self, this._then);

  final PluginHostCall_JobRun _self;
  final $Res Function(PluginHostCall_JobRun) _then;

/// Create a copy of PluginHostCall
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? script = null,}) {
  return _then(PluginHostCall_JobRun(
script: null == script ? _self.script : script // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class PluginHostCall_JobRunRoot extends PluginHostCall {
  const PluginHostCall_JobRunRoot({required this.script}): super._();
  

 final  String script;

/// Create a copy of PluginHostCall
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginHostCall_JobRunRootCopyWith<PluginHostCall_JobRunRoot> get copyWith => _$PluginHostCall_JobRunRootCopyWithImpl<PluginHostCall_JobRunRoot>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginHostCall_JobRunRoot&&(identical(other.script, script) || other.script == script));
}


@override
int get hashCode {
    return Object.hash(runtimeType,script);
}

@override
String toString() {
    return 'PluginHostCall.jobRunRoot(script: $script)';
}


}

/// @nodoc
abstract mixin class $PluginHostCall_JobRunRootCopyWith<$Res> implements $PluginHostCallCopyWith<$Res> {
  factory $PluginHostCall_JobRunRootCopyWith(PluginHostCall_JobRunRoot value, $Res Function(PluginHostCall_JobRunRoot) _then) = _$PluginHostCall_JobRunRootCopyWithImpl;
@useResult
$Res call({
 String script
});




}
/// @nodoc
class _$PluginHostCall_JobRunRootCopyWithImpl<$Res>
    implements $PluginHostCall_JobRunRootCopyWith<$Res> {
  _$PluginHostCall_JobRunRootCopyWithImpl(this._self, this._then);

  final PluginHostCall_JobRunRoot _self;
  final $Res Function(PluginHostCall_JobRunRoot) _then;

/// Create a copy of PluginHostCall
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? script = null,}) {
  return _then(PluginHostCall_JobRunRoot(
script: null == script ? _self.script : script // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class PluginHostCall_StoreGet extends PluginHostCall {
  const PluginHostCall_StoreGet({required this.bucket, required this.key}): super._();
  

 final  String bucket;
 final  String key;

/// Create a copy of PluginHostCall
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginHostCall_StoreGetCopyWith<PluginHostCall_StoreGet> get copyWith => _$PluginHostCall_StoreGetCopyWithImpl<PluginHostCall_StoreGet>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginHostCall_StoreGet&&(identical(other.bucket, bucket) || other.bucket == bucket)&&(identical(other.key, key) || other.key == key));
}


@override
int get hashCode {
    return Object.hash(runtimeType,bucket,key);
}

@override
String toString() {
    return 'PluginHostCall.storeGet(bucket: $bucket, key: $key)';
}


}

/// @nodoc
abstract mixin class $PluginHostCall_StoreGetCopyWith<$Res> implements $PluginHostCallCopyWith<$Res> {
  factory $PluginHostCall_StoreGetCopyWith(PluginHostCall_StoreGet value, $Res Function(PluginHostCall_StoreGet) _then) = _$PluginHostCall_StoreGetCopyWithImpl;
@useResult
$Res call({
 String bucket, String key
});




}
/// @nodoc
class _$PluginHostCall_StoreGetCopyWithImpl<$Res>
    implements $PluginHostCall_StoreGetCopyWith<$Res> {
  _$PluginHostCall_StoreGetCopyWithImpl(this._self, this._then);

  final PluginHostCall_StoreGet _self;
  final $Res Function(PluginHostCall_StoreGet) _then;

/// Create a copy of PluginHostCall
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? bucket = null,Object? key = null,}) {
  return _then(PluginHostCall_StoreGet(
bucket: null == bucket ? _self.bucket : bucket // ignore: cast_nullable_to_non_nullable
as String,key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class PluginHostCall_StoreSet extends PluginHostCall {
  const PluginHostCall_StoreSet({required this.bucket, required this.key, required this.value, this.ttlSecs}): super._();
  

 final  String bucket;
 final  String key;
 final  Uint8List value;
 final  int? ttlSecs;

/// Create a copy of PluginHostCall
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginHostCall_StoreSetCopyWith<PluginHostCall_StoreSet> get copyWith => _$PluginHostCall_StoreSetCopyWithImpl<PluginHostCall_StoreSet>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginHostCall_StoreSet&&(identical(other.bucket, bucket) || other.bucket == bucket)&&(identical(other.key, key) || other.key == key)&&const DeepCollectionEquality().equals(other.value, value)&&(identical(other.ttlSecs, ttlSecs) || other.ttlSecs == ttlSecs));
}


@override
int get hashCode {
    return Object.hash(runtimeType,bucket,key,const DeepCollectionEquality().hash(value),ttlSecs);
}

@override
String toString() {
    return 'PluginHostCall.storeSet(bucket: $bucket, key: $key, value: $value, ttlSecs: $ttlSecs)';
}


}

/// @nodoc
abstract mixin class $PluginHostCall_StoreSetCopyWith<$Res> implements $PluginHostCallCopyWith<$Res> {
  factory $PluginHostCall_StoreSetCopyWith(PluginHostCall_StoreSet value, $Res Function(PluginHostCall_StoreSet) _then) = _$PluginHostCall_StoreSetCopyWithImpl;
@useResult
$Res call({
 String bucket, String key, Uint8List value, int? ttlSecs
});




}
/// @nodoc
class _$PluginHostCall_StoreSetCopyWithImpl<$Res>
    implements $PluginHostCall_StoreSetCopyWith<$Res> {
  _$PluginHostCall_StoreSetCopyWithImpl(this._self, this._then);

  final PluginHostCall_StoreSet _self;
  final $Res Function(PluginHostCall_StoreSet) _then;

/// Create a copy of PluginHostCall
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? bucket = null,Object? key = null,Object? value = null,Object? ttlSecs = freezed,}) {
  return _then(PluginHostCall_StoreSet(
bucket: null == bucket ? _self.bucket : bucket // ignore: cast_nullable_to_non_nullable
as String,key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,value: null == value ? _self.value : value // ignore: cast_nullable_to_non_nullable
as Uint8List,ttlSecs: freezed == ttlSecs ? _self.ttlSecs : ttlSecs // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}


}

/// @nodoc


class PluginHostCall_StoreDelete extends PluginHostCall {
  const PluginHostCall_StoreDelete({required this.bucket, required this.key}): super._();
  

 final  String bucket;
 final  String key;

/// Create a copy of PluginHostCall
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginHostCall_StoreDeleteCopyWith<PluginHostCall_StoreDelete> get copyWith => _$PluginHostCall_StoreDeleteCopyWithImpl<PluginHostCall_StoreDelete>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginHostCall_StoreDelete&&(identical(other.bucket, bucket) || other.bucket == bucket)&&(identical(other.key, key) || other.key == key));
}


@override
int get hashCode {
    return Object.hash(runtimeType,bucket,key);
}

@override
String toString() {
    return 'PluginHostCall.storeDelete(bucket: $bucket, key: $key)';
}


}

/// @nodoc
abstract mixin class $PluginHostCall_StoreDeleteCopyWith<$Res> implements $PluginHostCallCopyWith<$Res> {
  factory $PluginHostCall_StoreDeleteCopyWith(PluginHostCall_StoreDelete value, $Res Function(PluginHostCall_StoreDelete) _then) = _$PluginHostCall_StoreDeleteCopyWithImpl;
@useResult
$Res call({
 String bucket, String key
});




}
/// @nodoc
class _$PluginHostCall_StoreDeleteCopyWithImpl<$Res>
    implements $PluginHostCall_StoreDeleteCopyWith<$Res> {
  _$PluginHostCall_StoreDeleteCopyWithImpl(this._self, this._then);

  final PluginHostCall_StoreDelete _self;
  final $Res Function(PluginHostCall_StoreDelete) _then;

/// Create a copy of PluginHostCall
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? bucket = null,Object? key = null,}) {
  return _then(PluginHostCall_StoreDelete(
bucket: null == bucket ? _self.bucket : bucket // ignore: cast_nullable_to_non_nullable
as String,key: null == key ? _self.key : key // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class PluginHostCall_StoreClearBucket extends PluginHostCall {
  const PluginHostCall_StoreClearBucket({required this.bucket}): super._();
  

 final  String bucket;

/// Create a copy of PluginHostCall
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginHostCall_StoreClearBucketCopyWith<PluginHostCall_StoreClearBucket> get copyWith => _$PluginHostCall_StoreClearBucketCopyWithImpl<PluginHostCall_StoreClearBucket>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginHostCall_StoreClearBucket&&(identical(other.bucket, bucket) || other.bucket == bucket));
}


@override
int get hashCode {
    return Object.hash(runtimeType,bucket);
}

@override
String toString() {
    return 'PluginHostCall.storeClearBucket(bucket: $bucket)';
}


}

/// @nodoc
abstract mixin class $PluginHostCall_StoreClearBucketCopyWith<$Res> implements $PluginHostCallCopyWith<$Res> {
  factory $PluginHostCall_StoreClearBucketCopyWith(PluginHostCall_StoreClearBucket value, $Res Function(PluginHostCall_StoreClearBucket) _then) = _$PluginHostCall_StoreClearBucketCopyWithImpl;
@useResult
$Res call({
 String bucket
});




}
/// @nodoc
class _$PluginHostCall_StoreClearBucketCopyWithImpl<$Res>
    implements $PluginHostCall_StoreClearBucketCopyWith<$Res> {
  _$PluginHostCall_StoreClearBucketCopyWithImpl(this._self, this._then);

  final PluginHostCall_StoreClearBucket _self;
  final $Res Function(PluginHostCall_StoreClearBucket) _then;

/// Create a copy of PluginHostCall
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? bucket = null,}) {
  return _then(PluginHostCall_StoreClearBucket(
bucket: null == bucket ? _self.bucket : bucket // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class PluginHostCall_StoreList extends PluginHostCall {
  const PluginHostCall_StoreList({required this.bucket, this.prefix, required this.limit}): super._();
  

 final  String bucket;
 final  String? prefix;
 final  int limit;

/// Create a copy of PluginHostCall
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginHostCall_StoreListCopyWith<PluginHostCall_StoreList> get copyWith => _$PluginHostCall_StoreListCopyWithImpl<PluginHostCall_StoreList>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginHostCall_StoreList&&(identical(other.bucket, bucket) || other.bucket == bucket)&&(identical(other.prefix, prefix) || other.prefix == prefix)&&(identical(other.limit, limit) || other.limit == limit));
}


@override
int get hashCode {
    return Object.hash(runtimeType,bucket,prefix,limit);
}

@override
String toString() {
    return 'PluginHostCall.storeList(bucket: $bucket, prefix: $prefix, limit: $limit)';
}


}

/// @nodoc
abstract mixin class $PluginHostCall_StoreListCopyWith<$Res> implements $PluginHostCallCopyWith<$Res> {
  factory $PluginHostCall_StoreListCopyWith(PluginHostCall_StoreList value, $Res Function(PluginHostCall_StoreList) _then) = _$PluginHostCall_StoreListCopyWithImpl;
@useResult
$Res call({
 String bucket, String? prefix, int limit
});




}
/// @nodoc
class _$PluginHostCall_StoreListCopyWithImpl<$Res>
    implements $PluginHostCall_StoreListCopyWith<$Res> {
  _$PluginHostCall_StoreListCopyWithImpl(this._self, this._then);

  final PluginHostCall_StoreList _self;
  final $Res Function(PluginHostCall_StoreList) _then;

/// Create a copy of PluginHostCall
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? bucket = null,Object? prefix = freezed,Object? limit = null,}) {
  return _then(PluginHostCall_StoreList(
bucket: null == bucket ? _self.bucket : bucket // ignore: cast_nullable_to_non_nullable
as String,prefix: freezed == prefix ? _self.prefix : prefix // ignore: cast_nullable_to_non_nullable
as String?,limit: null == limit ? _self.limit : limit // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc


class PluginHostCall_StoreUsage extends PluginHostCall {
  const PluginHostCall_StoreUsage(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginHostCall_StoreUsage);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'PluginHostCall.storeUsage()';
}


}




/// @nodoc


class PluginHostCall_HttpFetch extends PluginHostCall {
  const PluginHostCall_HttpFetch({required this.method, required this.url, required  List<(String, String,)> headers, this.body, required this.timeoutSecs}): _headers = headers,super._();
  

 final  String method;
 final  String url;
 final  List<(String, String,)> _headers;
 List<(String, String,)> get headers {
  if (_headers is EqualUnmodifiableListView) return _headers;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_headers);
}

 final  Uint8List? body;
 final  int timeoutSecs;

/// Create a copy of PluginHostCall
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginHostCall_HttpFetchCopyWith<PluginHostCall_HttpFetch> get copyWith => _$PluginHostCall_HttpFetchCopyWithImpl<PluginHostCall_HttpFetch>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginHostCall_HttpFetch&&(identical(other.method, method) || other.method == method)&&(identical(other.url, url) || other.url == url)&&const DeepCollectionEquality().equals(other.headers, _headers)&&const DeepCollectionEquality().equals(other.body, body)&&(identical(other.timeoutSecs, timeoutSecs) || other.timeoutSecs == timeoutSecs));
}


@override
int get hashCode {
    return Object.hash(runtimeType,method,url,const DeepCollectionEquality().hash(_headers),const DeepCollectionEquality().hash(body),timeoutSecs);
}

@override
String toString() {
    return 'PluginHostCall.httpFetch(method: $method, url: $url, headers: $headers, body: $body, timeoutSecs: $timeoutSecs)';
}


}

/// @nodoc
abstract mixin class $PluginHostCall_HttpFetchCopyWith<$Res> implements $PluginHostCallCopyWith<$Res> {
  factory $PluginHostCall_HttpFetchCopyWith(PluginHostCall_HttpFetch value, $Res Function(PluginHostCall_HttpFetch) _then) = _$PluginHostCall_HttpFetchCopyWithImpl;
@useResult
$Res call({
 String method, String url, List<(String, String,)> headers, Uint8List? body, int timeoutSecs
});




}
/// @nodoc
class _$PluginHostCall_HttpFetchCopyWithImpl<$Res>
    implements $PluginHostCall_HttpFetchCopyWith<$Res> {
  _$PluginHostCall_HttpFetchCopyWithImpl(this._self, this._then);

  final PluginHostCall_HttpFetch _self;
  final $Res Function(PluginHostCall_HttpFetch) _then;

/// Create a copy of PluginHostCall
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? method = null,Object? url = null,Object? headers = null,Object? body = freezed,Object? timeoutSecs = null,}) {
  return _then(PluginHostCall_HttpFetch(
method: null == method ? _self.method : method // ignore: cast_nullable_to_non_nullable
as String,url: null == url ? _self.url : url // ignore: cast_nullable_to_non_nullable
as String,headers: null == headers ? _self._headers : headers // ignore: cast_nullable_to_non_nullable
as List<(String, String,)>,body: freezed == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as Uint8List?,timeoutSecs: null == timeoutSecs ? _self.timeoutSecs : timeoutSecs // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc


class PluginHostCall_ScheduleList extends PluginHostCall {
  const PluginHostCall_ScheduleList(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginHostCall_ScheduleList);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'PluginHostCall.scheduleList()';
}


}




/// @nodoc


class PluginHostCall_ScheduleSet extends PluginHostCall {
  const PluginHostCall_ScheduleSet({required this.taskId, this.cadence}): super._();
  

 final  String taskId;
 final  PluginScheduleCadence? cadence;

/// Create a copy of PluginHostCall
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginHostCall_ScheduleSetCopyWith<PluginHostCall_ScheduleSet> get copyWith => _$PluginHostCall_ScheduleSetCopyWithImpl<PluginHostCall_ScheduleSet>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginHostCall_ScheduleSet&&(identical(other.taskId, taskId) || other.taskId == taskId)&&(identical(other.cadence, cadence) || other.cadence == cadence));
}


@override
int get hashCode {
    return Object.hash(runtimeType,taskId,cadence);
}

@override
String toString() {
    return 'PluginHostCall.scheduleSet(taskId: $taskId, cadence: $cadence)';
}


}

/// @nodoc
abstract mixin class $PluginHostCall_ScheduleSetCopyWith<$Res> implements $PluginHostCallCopyWith<$Res> {
  factory $PluginHostCall_ScheduleSetCopyWith(PluginHostCall_ScheduleSet value, $Res Function(PluginHostCall_ScheduleSet) _then) = _$PluginHostCall_ScheduleSetCopyWithImpl;
@useResult
$Res call({
 String taskId, PluginScheduleCadence? cadence
});


$PluginScheduleCadenceCopyWith<$Res>? get cadence;

}
/// @nodoc
class _$PluginHostCall_ScheduleSetCopyWithImpl<$Res>
    implements $PluginHostCall_ScheduleSetCopyWith<$Res> {
  _$PluginHostCall_ScheduleSetCopyWithImpl(this._self, this._then);

  final PluginHostCall_ScheduleSet _self;
  final $Res Function(PluginHostCall_ScheduleSet) _then;

/// Create a copy of PluginHostCall
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? taskId = null,Object? cadence = freezed,}) {
  return _then(PluginHostCall_ScheduleSet(
taskId: null == taskId ? _self.taskId : taskId // ignore: cast_nullable_to_non_nullable
as String,cadence: freezed == cadence ? _self.cadence : cadence // ignore: cast_nullable_to_non_nullable
as PluginScheduleCadence?,
  ));
}

/// Create a copy of PluginHostCall
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$PluginScheduleCadenceCopyWith<$Res>? get cadence {
    if (_self.cadence == null) {
    return null;
  }

  return $PluginScheduleCadenceCopyWith<$Res>(_self.cadence!, (value) {
    return _then(_self.copyWith(cadence: value));
  });
}
}

/// @nodoc


class PluginHostCall_ScheduleRunNow extends PluginHostCall {
  const PluginHostCall_ScheduleRunNow({required this.taskId}): super._();
  

 final  String taskId;

/// Create a copy of PluginHostCall
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginHostCall_ScheduleRunNowCopyWith<PluginHostCall_ScheduleRunNow> get copyWith => _$PluginHostCall_ScheduleRunNowCopyWithImpl<PluginHostCall_ScheduleRunNow>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginHostCall_ScheduleRunNow&&(identical(other.taskId, taskId) || other.taskId == taskId));
}


@override
int get hashCode {
    return Object.hash(runtimeType,taskId);
}

@override
String toString() {
    return 'PluginHostCall.scheduleRunNow(taskId: $taskId)';
}


}

/// @nodoc
abstract mixin class $PluginHostCall_ScheduleRunNowCopyWith<$Res> implements $PluginHostCallCopyWith<$Res> {
  factory $PluginHostCall_ScheduleRunNowCopyWith(PluginHostCall_ScheduleRunNow value, $Res Function(PluginHostCall_ScheduleRunNow) _then) = _$PluginHostCall_ScheduleRunNowCopyWithImpl;
@useResult
$Res call({
 String taskId
});




}
/// @nodoc
class _$PluginHostCall_ScheduleRunNowCopyWithImpl<$Res>
    implements $PluginHostCall_ScheduleRunNowCopyWith<$Res> {
  _$PluginHostCall_ScheduleRunNowCopyWithImpl(this._self, this._then);

  final PluginHostCall_ScheduleRunNow _self;
  final $Res Function(PluginHostCall_ScheduleRunNow) _then;

/// Create a copy of PluginHostCall
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? taskId = null,}) {
  return _then(PluginHostCall_ScheduleRunNow(
taskId: null == taskId ? _self.taskId : taskId // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc
mixin _$PluginHostReply {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginHostReply);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'PluginHostReply()';
}


}

/// @nodoc
class $PluginHostReplyCopyWith<$Res>  {
$PluginHostReplyCopyWith(PluginHostReply _, $Res Function(PluginHostReply) __);
}


/// Adds pattern-matching-related methods to [PluginHostReply].
extension PluginHostReplyPatterns on PluginHostReply {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( PluginHostReply_Unit value)?  unit,TResult Function( PluginHostReply_Exec value)?  exec,TResult Function( PluginHostReply_ExitCode value)?  exitCode,TResult Function( PluginHostReply_Text value)?  text,TResult Function( PluginHostReply_OptionalBytes value)?  optionalBytes,TResult Function( PluginHostReply_Count value)?  count,TResult Function( PluginHostReply_StoreEntries value)?  storeEntries,TResult Function( PluginHostReply_StoreUsage value)?  storeUsage,TResult Function( PluginHostReply_HttpResponse value)?  httpResponse,TResult Function( PluginHostReply_DeadlineExceeded value)?  deadlineExceeded,TResult Function( PluginHostReply_Cancelled value)?  cancelled,TResult Function( PluginHostReply_PermissionDenied value)?  permissionDenied,TResult Function( PluginHostReply_FailedPrecondition value)?  failedPrecondition,TResult Function( PluginHostReply_ResourceExhausted value)?  resourceExhausted,TResult Function( PluginHostReply_Unimplemented value)?  unimplemented,TResult Function( PluginHostReply_Unavailable value)?  unavailable,TResult Function( PluginHostReply_InvalidArgument value)?  invalidArgument,TResult Function( PluginHostReply_Internal value)?  internal,required TResult orElse(),}){
final _that = this;
switch (_that) {
case PluginHostReply_Unit() when unit != null:
return unit(_that);case PluginHostReply_Exec() when exec != null:
return exec(_that);case PluginHostReply_ExitCode() when exitCode != null:
return exitCode(_that);case PluginHostReply_Text() when text != null:
return text(_that);case PluginHostReply_OptionalBytes() when optionalBytes != null:
return optionalBytes(_that);case PluginHostReply_Count() when count != null:
return count(_that);case PluginHostReply_StoreEntries() when storeEntries != null:
return storeEntries(_that);case PluginHostReply_StoreUsage() when storeUsage != null:
return storeUsage(_that);case PluginHostReply_HttpResponse() when httpResponse != null:
return httpResponse(_that);case PluginHostReply_DeadlineExceeded() when deadlineExceeded != null:
return deadlineExceeded(_that);case PluginHostReply_Cancelled() when cancelled != null:
return cancelled(_that);case PluginHostReply_PermissionDenied() when permissionDenied != null:
return permissionDenied(_that);case PluginHostReply_FailedPrecondition() when failedPrecondition != null:
return failedPrecondition(_that);case PluginHostReply_ResourceExhausted() when resourceExhausted != null:
return resourceExhausted(_that);case PluginHostReply_Unimplemented() when unimplemented != null:
return unimplemented(_that);case PluginHostReply_Unavailable() when unavailable != null:
return unavailable(_that);case PluginHostReply_InvalidArgument() when invalidArgument != null:
return invalidArgument(_that);case PluginHostReply_Internal() when internal != null:
return internal(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( PluginHostReply_Unit value)  unit,required TResult Function( PluginHostReply_Exec value)  exec,required TResult Function( PluginHostReply_ExitCode value)  exitCode,required TResult Function( PluginHostReply_Text value)  text,required TResult Function( PluginHostReply_OptionalBytes value)  optionalBytes,required TResult Function( PluginHostReply_Count value)  count,required TResult Function( PluginHostReply_StoreEntries value)  storeEntries,required TResult Function( PluginHostReply_StoreUsage value)  storeUsage,required TResult Function( PluginHostReply_HttpResponse value)  httpResponse,required TResult Function( PluginHostReply_DeadlineExceeded value)  deadlineExceeded,required TResult Function( PluginHostReply_Cancelled value)  cancelled,required TResult Function( PluginHostReply_PermissionDenied value)  permissionDenied,required TResult Function( PluginHostReply_FailedPrecondition value)  failedPrecondition,required TResult Function( PluginHostReply_ResourceExhausted value)  resourceExhausted,required TResult Function( PluginHostReply_Unimplemented value)  unimplemented,required TResult Function( PluginHostReply_Unavailable value)  unavailable,required TResult Function( PluginHostReply_InvalidArgument value)  invalidArgument,required TResult Function( PluginHostReply_Internal value)  internal,}){
final _that = this;
switch (_that) {
case PluginHostReply_Unit():
return unit(_that);case PluginHostReply_Exec():
return exec(_that);case PluginHostReply_ExitCode():
return exitCode(_that);case PluginHostReply_Text():
return text(_that);case PluginHostReply_OptionalBytes():
return optionalBytes(_that);case PluginHostReply_Count():
return count(_that);case PluginHostReply_StoreEntries():
return storeEntries(_that);case PluginHostReply_StoreUsage():
return storeUsage(_that);case PluginHostReply_HttpResponse():
return httpResponse(_that);case PluginHostReply_DeadlineExceeded():
return deadlineExceeded(_that);case PluginHostReply_Cancelled():
return cancelled(_that);case PluginHostReply_PermissionDenied():
return permissionDenied(_that);case PluginHostReply_FailedPrecondition():
return failedPrecondition(_that);case PluginHostReply_ResourceExhausted():
return resourceExhausted(_that);case PluginHostReply_Unimplemented():
return unimplemented(_that);case PluginHostReply_Unavailable():
return unavailable(_that);case PluginHostReply_InvalidArgument():
return invalidArgument(_that);case PluginHostReply_Internal():
return internal(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( PluginHostReply_Unit value)?  unit,TResult? Function( PluginHostReply_Exec value)?  exec,TResult? Function( PluginHostReply_ExitCode value)?  exitCode,TResult? Function( PluginHostReply_Text value)?  text,TResult? Function( PluginHostReply_OptionalBytes value)?  optionalBytes,TResult? Function( PluginHostReply_Count value)?  count,TResult? Function( PluginHostReply_StoreEntries value)?  storeEntries,TResult? Function( PluginHostReply_StoreUsage value)?  storeUsage,TResult? Function( PluginHostReply_HttpResponse value)?  httpResponse,TResult? Function( PluginHostReply_DeadlineExceeded value)?  deadlineExceeded,TResult? Function( PluginHostReply_Cancelled value)?  cancelled,TResult? Function( PluginHostReply_PermissionDenied value)?  permissionDenied,TResult? Function( PluginHostReply_FailedPrecondition value)?  failedPrecondition,TResult? Function( PluginHostReply_ResourceExhausted value)?  resourceExhausted,TResult? Function( PluginHostReply_Unimplemented value)?  unimplemented,TResult? Function( PluginHostReply_Unavailable value)?  unavailable,TResult? Function( PluginHostReply_InvalidArgument value)?  invalidArgument,TResult? Function( PluginHostReply_Internal value)?  internal,}){
final _that = this;
switch (_that) {
case PluginHostReply_Unit() when unit != null:
return unit(_that);case PluginHostReply_Exec() when exec != null:
return exec(_that);case PluginHostReply_ExitCode() when exitCode != null:
return exitCode(_that);case PluginHostReply_Text() when text != null:
return text(_that);case PluginHostReply_OptionalBytes() when optionalBytes != null:
return optionalBytes(_that);case PluginHostReply_Count() when count != null:
return count(_that);case PluginHostReply_StoreEntries() when storeEntries != null:
return storeEntries(_that);case PluginHostReply_StoreUsage() when storeUsage != null:
return storeUsage(_that);case PluginHostReply_HttpResponse() when httpResponse != null:
return httpResponse(_that);case PluginHostReply_DeadlineExceeded() when deadlineExceeded != null:
return deadlineExceeded(_that);case PluginHostReply_Cancelled() when cancelled != null:
return cancelled(_that);case PluginHostReply_PermissionDenied() when permissionDenied != null:
return permissionDenied(_that);case PluginHostReply_FailedPrecondition() when failedPrecondition != null:
return failedPrecondition(_that);case PluginHostReply_ResourceExhausted() when resourceExhausted != null:
return resourceExhausted(_that);case PluginHostReply_Unimplemented() when unimplemented != null:
return unimplemented(_that);case PluginHostReply_Unavailable() when unavailable != null:
return unavailable(_that);case PluginHostReply_InvalidArgument() when invalidArgument != null:
return invalidArgument(_that);case PluginHostReply_Internal() when internal != null:
return internal(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function()?  unit,TResult Function( int status,  Uint8List stdout,  Uint8List stderr)?  exec,TResult Function( int status)?  exitCode,TResult Function( String value)?  text,TResult Function( Uint8List? value)?  optionalBytes,TResult Function( BigInt value)?  count,TResult Function( List<PluginStoreEntry> entries)?  storeEntries,TResult Function( BigInt usedBytes,  BigInt maxBytes)?  storeUsage,TResult Function( int status,  Uint8List body)?  httpResponse,TResult Function()?  deadlineExceeded,TResult Function()?  cancelled,TResult Function( String detail)?  permissionDenied,TResult Function( String detail)?  failedPrecondition,TResult Function( String detail)?  resourceExhausted,TResult Function( String detail)?  unimplemented,TResult Function( String detail)?  unavailable,TResult Function( String detail)?  invalidArgument,TResult Function( String detail)?  internal,required TResult orElse(),}) {final _that = this;
switch (_that) {
case PluginHostReply_Unit() when unit != null:
return unit();case PluginHostReply_Exec() when exec != null:
return exec(_that.status,_that.stdout,_that.stderr);case PluginHostReply_ExitCode() when exitCode != null:
return exitCode(_that.status);case PluginHostReply_Text() when text != null:
return text(_that.value);case PluginHostReply_OptionalBytes() when optionalBytes != null:
return optionalBytes(_that.value);case PluginHostReply_Count() when count != null:
return count(_that.value);case PluginHostReply_StoreEntries() when storeEntries != null:
return storeEntries(_that.entries);case PluginHostReply_StoreUsage() when storeUsage != null:
return storeUsage(_that.usedBytes,_that.maxBytes);case PluginHostReply_HttpResponse() when httpResponse != null:
return httpResponse(_that.status,_that.body);case PluginHostReply_DeadlineExceeded() when deadlineExceeded != null:
return deadlineExceeded();case PluginHostReply_Cancelled() when cancelled != null:
return cancelled();case PluginHostReply_PermissionDenied() when permissionDenied != null:
return permissionDenied(_that.detail);case PluginHostReply_FailedPrecondition() when failedPrecondition != null:
return failedPrecondition(_that.detail);case PluginHostReply_ResourceExhausted() when resourceExhausted != null:
return resourceExhausted(_that.detail);case PluginHostReply_Unimplemented() when unimplemented != null:
return unimplemented(_that.detail);case PluginHostReply_Unavailable() when unavailable != null:
return unavailable(_that.detail);case PluginHostReply_InvalidArgument() when invalidArgument != null:
return invalidArgument(_that.detail);case PluginHostReply_Internal() when internal != null:
return internal(_that.detail);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function()  unit,required TResult Function( int status,  Uint8List stdout,  Uint8List stderr)  exec,required TResult Function( int status)  exitCode,required TResult Function( String value)  text,required TResult Function( Uint8List? value)  optionalBytes,required TResult Function( BigInt value)  count,required TResult Function( List<PluginStoreEntry> entries)  storeEntries,required TResult Function( BigInt usedBytes,  BigInt maxBytes)  storeUsage,required TResult Function( int status,  Uint8List body)  httpResponse,required TResult Function()  deadlineExceeded,required TResult Function()  cancelled,required TResult Function( String detail)  permissionDenied,required TResult Function( String detail)  failedPrecondition,required TResult Function( String detail)  resourceExhausted,required TResult Function( String detail)  unimplemented,required TResult Function( String detail)  unavailable,required TResult Function( String detail)  invalidArgument,required TResult Function( String detail)  internal,}) {final _that = this;
switch (_that) {
case PluginHostReply_Unit():
return unit();case PluginHostReply_Exec():
return exec(_that.status,_that.stdout,_that.stderr);case PluginHostReply_ExitCode():
return exitCode(_that.status);case PluginHostReply_Text():
return text(_that.value);case PluginHostReply_OptionalBytes():
return optionalBytes(_that.value);case PluginHostReply_Count():
return count(_that.value);case PluginHostReply_StoreEntries():
return storeEntries(_that.entries);case PluginHostReply_StoreUsage():
return storeUsage(_that.usedBytes,_that.maxBytes);case PluginHostReply_HttpResponse():
return httpResponse(_that.status,_that.body);case PluginHostReply_DeadlineExceeded():
return deadlineExceeded();case PluginHostReply_Cancelled():
return cancelled();case PluginHostReply_PermissionDenied():
return permissionDenied(_that.detail);case PluginHostReply_FailedPrecondition():
return failedPrecondition(_that.detail);case PluginHostReply_ResourceExhausted():
return resourceExhausted(_that.detail);case PluginHostReply_Unimplemented():
return unimplemented(_that.detail);case PluginHostReply_Unavailable():
return unavailable(_that.detail);case PluginHostReply_InvalidArgument():
return invalidArgument(_that.detail);case PluginHostReply_Internal():
return internal(_that.detail);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function()?  unit,TResult? Function( int status,  Uint8List stdout,  Uint8List stderr)?  exec,TResult? Function( int status)?  exitCode,TResult? Function( String value)?  text,TResult? Function( Uint8List? value)?  optionalBytes,TResult? Function( BigInt value)?  count,TResult? Function( List<PluginStoreEntry> entries)?  storeEntries,TResult? Function( BigInt usedBytes,  BigInt maxBytes)?  storeUsage,TResult? Function( int status,  Uint8List body)?  httpResponse,TResult? Function()?  deadlineExceeded,TResult? Function()?  cancelled,TResult? Function( String detail)?  permissionDenied,TResult? Function( String detail)?  failedPrecondition,TResult? Function( String detail)?  resourceExhausted,TResult? Function( String detail)?  unimplemented,TResult? Function( String detail)?  unavailable,TResult? Function( String detail)?  invalidArgument,TResult? Function( String detail)?  internal,}) {final _that = this;
switch (_that) {
case PluginHostReply_Unit() when unit != null:
return unit();case PluginHostReply_Exec() when exec != null:
return exec(_that.status,_that.stdout,_that.stderr);case PluginHostReply_ExitCode() when exitCode != null:
return exitCode(_that.status);case PluginHostReply_Text() when text != null:
return text(_that.value);case PluginHostReply_OptionalBytes() when optionalBytes != null:
return optionalBytes(_that.value);case PluginHostReply_Count() when count != null:
return count(_that.value);case PluginHostReply_StoreEntries() when storeEntries != null:
return storeEntries(_that.entries);case PluginHostReply_StoreUsage() when storeUsage != null:
return storeUsage(_that.usedBytes,_that.maxBytes);case PluginHostReply_HttpResponse() when httpResponse != null:
return httpResponse(_that.status,_that.body);case PluginHostReply_DeadlineExceeded() when deadlineExceeded != null:
return deadlineExceeded();case PluginHostReply_Cancelled() when cancelled != null:
return cancelled();case PluginHostReply_PermissionDenied() when permissionDenied != null:
return permissionDenied(_that.detail);case PluginHostReply_FailedPrecondition() when failedPrecondition != null:
return failedPrecondition(_that.detail);case PluginHostReply_ResourceExhausted() when resourceExhausted != null:
return resourceExhausted(_that.detail);case PluginHostReply_Unimplemented() when unimplemented != null:
return unimplemented(_that.detail);case PluginHostReply_Unavailable() when unavailable != null:
return unavailable(_that.detail);case PluginHostReply_InvalidArgument() when invalidArgument != null:
return invalidArgument(_that.detail);case PluginHostReply_Internal() when internal != null:
return internal(_that.detail);case _:
  return null;

}
}

}

/// @nodoc


class PluginHostReply_Unit extends PluginHostReply {
  const PluginHostReply_Unit(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginHostReply_Unit);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'PluginHostReply.unit()';
}


}




/// @nodoc


class PluginHostReply_Exec extends PluginHostReply {
  const PluginHostReply_Exec({required this.status, required this.stdout, required this.stderr}): super._();
  

 final  int status;
 final  Uint8List stdout;
 final  Uint8List stderr;

/// Create a copy of PluginHostReply
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginHostReply_ExecCopyWith<PluginHostReply_Exec> get copyWith => _$PluginHostReply_ExecCopyWithImpl<PluginHostReply_Exec>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginHostReply_Exec&&(identical(other.status, status) || other.status == status)&&const DeepCollectionEquality().equals(other.stdout, stdout)&&const DeepCollectionEquality().equals(other.stderr, stderr));
}


@override
int get hashCode {
    return Object.hash(runtimeType,status,const DeepCollectionEquality().hash(stdout),const DeepCollectionEquality().hash(stderr));
}

@override
String toString() {
    return 'PluginHostReply.exec(status: $status, stdout: $stdout, stderr: $stderr)';
}


}

/// @nodoc
abstract mixin class $PluginHostReply_ExecCopyWith<$Res> implements $PluginHostReplyCopyWith<$Res> {
  factory $PluginHostReply_ExecCopyWith(PluginHostReply_Exec value, $Res Function(PluginHostReply_Exec) _then) = _$PluginHostReply_ExecCopyWithImpl;
@useResult
$Res call({
 int status, Uint8List stdout, Uint8List stderr
});




}
/// @nodoc
class _$PluginHostReply_ExecCopyWithImpl<$Res>
    implements $PluginHostReply_ExecCopyWith<$Res> {
  _$PluginHostReply_ExecCopyWithImpl(this._self, this._then);

  final PluginHostReply_Exec _self;
  final $Res Function(PluginHostReply_Exec) _then;

/// Create a copy of PluginHostReply
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? status = null,Object? stdout = null,Object? stderr = null,}) {
  return _then(PluginHostReply_Exec(
status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as int,stdout: null == stdout ? _self.stdout : stdout // ignore: cast_nullable_to_non_nullable
as Uint8List,stderr: null == stderr ? _self.stderr : stderr // ignore: cast_nullable_to_non_nullable
as Uint8List,
  ));
}


}

/// @nodoc


class PluginHostReply_ExitCode extends PluginHostReply {
  const PluginHostReply_ExitCode({required this.status}): super._();
  

 final  int status;

/// Create a copy of PluginHostReply
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginHostReply_ExitCodeCopyWith<PluginHostReply_ExitCode> get copyWith => _$PluginHostReply_ExitCodeCopyWithImpl<PluginHostReply_ExitCode>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginHostReply_ExitCode&&(identical(other.status, status) || other.status == status));
}


@override
int get hashCode {
    return Object.hash(runtimeType,status);
}

@override
String toString() {
    return 'PluginHostReply.exitCode(status: $status)';
}


}

/// @nodoc
abstract mixin class $PluginHostReply_ExitCodeCopyWith<$Res> implements $PluginHostReplyCopyWith<$Res> {
  factory $PluginHostReply_ExitCodeCopyWith(PluginHostReply_ExitCode value, $Res Function(PluginHostReply_ExitCode) _then) = _$PluginHostReply_ExitCodeCopyWithImpl;
@useResult
$Res call({
 int status
});




}
/// @nodoc
class _$PluginHostReply_ExitCodeCopyWithImpl<$Res>
    implements $PluginHostReply_ExitCodeCopyWith<$Res> {
  _$PluginHostReply_ExitCodeCopyWithImpl(this._self, this._then);

  final PluginHostReply_ExitCode _self;
  final $Res Function(PluginHostReply_ExitCode) _then;

/// Create a copy of PluginHostReply
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? status = null,}) {
  return _then(PluginHostReply_ExitCode(
status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc


class PluginHostReply_Text extends PluginHostReply {
  const PluginHostReply_Text({required this.value}): super._();
  

 final  String value;

/// Create a copy of PluginHostReply
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginHostReply_TextCopyWith<PluginHostReply_Text> get copyWith => _$PluginHostReply_TextCopyWithImpl<PluginHostReply_Text>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginHostReply_Text&&(identical(other.value, value) || other.value == value));
}


@override
int get hashCode {
    return Object.hash(runtimeType,value);
}

@override
String toString() {
    return 'PluginHostReply.text(value: $value)';
}


}

/// @nodoc
abstract mixin class $PluginHostReply_TextCopyWith<$Res> implements $PluginHostReplyCopyWith<$Res> {
  factory $PluginHostReply_TextCopyWith(PluginHostReply_Text value, $Res Function(PluginHostReply_Text) _then) = _$PluginHostReply_TextCopyWithImpl;
@useResult
$Res call({
 String value
});




}
/// @nodoc
class _$PluginHostReply_TextCopyWithImpl<$Res>
    implements $PluginHostReply_TextCopyWith<$Res> {
  _$PluginHostReply_TextCopyWithImpl(this._self, this._then);

  final PluginHostReply_Text _self;
  final $Res Function(PluginHostReply_Text) _then;

/// Create a copy of PluginHostReply
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? value = null,}) {
  return _then(PluginHostReply_Text(
value: null == value ? _self.value : value // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class PluginHostReply_OptionalBytes extends PluginHostReply {
  const PluginHostReply_OptionalBytes({this.value}): super._();
  

 final  Uint8List? value;

/// Create a copy of PluginHostReply
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginHostReply_OptionalBytesCopyWith<PluginHostReply_OptionalBytes> get copyWith => _$PluginHostReply_OptionalBytesCopyWithImpl<PluginHostReply_OptionalBytes>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginHostReply_OptionalBytes&&const DeepCollectionEquality().equals(other.value, value));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(value));
}

@override
String toString() {
    return 'PluginHostReply.optionalBytes(value: $value)';
}


}

/// @nodoc
abstract mixin class $PluginHostReply_OptionalBytesCopyWith<$Res> implements $PluginHostReplyCopyWith<$Res> {
  factory $PluginHostReply_OptionalBytesCopyWith(PluginHostReply_OptionalBytes value, $Res Function(PluginHostReply_OptionalBytes) _then) = _$PluginHostReply_OptionalBytesCopyWithImpl;
@useResult
$Res call({
 Uint8List? value
});




}
/// @nodoc
class _$PluginHostReply_OptionalBytesCopyWithImpl<$Res>
    implements $PluginHostReply_OptionalBytesCopyWith<$Res> {
  _$PluginHostReply_OptionalBytesCopyWithImpl(this._self, this._then);

  final PluginHostReply_OptionalBytes _self;
  final $Res Function(PluginHostReply_OptionalBytes) _then;

/// Create a copy of PluginHostReply
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? value = freezed,}) {
  return _then(PluginHostReply_OptionalBytes(
value: freezed == value ? _self.value : value // ignore: cast_nullable_to_non_nullable
as Uint8List?,
  ));
}


}

/// @nodoc


class PluginHostReply_Count extends PluginHostReply {
  const PluginHostReply_Count({required this.value}): super._();
  

 final  BigInt value;

/// Create a copy of PluginHostReply
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginHostReply_CountCopyWith<PluginHostReply_Count> get copyWith => _$PluginHostReply_CountCopyWithImpl<PluginHostReply_Count>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginHostReply_Count&&(identical(other.value, value) || other.value == value));
}


@override
int get hashCode {
    return Object.hash(runtimeType,value);
}

@override
String toString() {
    return 'PluginHostReply.count(value: $value)';
}


}

/// @nodoc
abstract mixin class $PluginHostReply_CountCopyWith<$Res> implements $PluginHostReplyCopyWith<$Res> {
  factory $PluginHostReply_CountCopyWith(PluginHostReply_Count value, $Res Function(PluginHostReply_Count) _then) = _$PluginHostReply_CountCopyWithImpl;
@useResult
$Res call({
 BigInt value
});




}
/// @nodoc
class _$PluginHostReply_CountCopyWithImpl<$Res>
    implements $PluginHostReply_CountCopyWith<$Res> {
  _$PluginHostReply_CountCopyWithImpl(this._self, this._then);

  final PluginHostReply_Count _self;
  final $Res Function(PluginHostReply_Count) _then;

/// Create a copy of PluginHostReply
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? value = null,}) {
  return _then(PluginHostReply_Count(
value: null == value ? _self.value : value // ignore: cast_nullable_to_non_nullable
as BigInt,
  ));
}


}

/// @nodoc


class PluginHostReply_StoreEntries extends PluginHostReply {
  const PluginHostReply_StoreEntries({required  List<PluginStoreEntry> entries}): _entries = entries,super._();
  

 final  List<PluginStoreEntry> _entries;
 List<PluginStoreEntry> get entries {
  if (_entries is EqualUnmodifiableListView) return _entries;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_entries);
}


/// Create a copy of PluginHostReply
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginHostReply_StoreEntriesCopyWith<PluginHostReply_StoreEntries> get copyWith => _$PluginHostReply_StoreEntriesCopyWithImpl<PluginHostReply_StoreEntries>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginHostReply_StoreEntries&&const DeepCollectionEquality().equals(other.entries, _entries));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_entries));
}

@override
String toString() {
    return 'PluginHostReply.storeEntries(entries: $entries)';
}


}

/// @nodoc
abstract mixin class $PluginHostReply_StoreEntriesCopyWith<$Res> implements $PluginHostReplyCopyWith<$Res> {
  factory $PluginHostReply_StoreEntriesCopyWith(PluginHostReply_StoreEntries value, $Res Function(PluginHostReply_StoreEntries) _then) = _$PluginHostReply_StoreEntriesCopyWithImpl;
@useResult
$Res call({
 List<PluginStoreEntry> entries
});




}
/// @nodoc
class _$PluginHostReply_StoreEntriesCopyWithImpl<$Res>
    implements $PluginHostReply_StoreEntriesCopyWith<$Res> {
  _$PluginHostReply_StoreEntriesCopyWithImpl(this._self, this._then);

  final PluginHostReply_StoreEntries _self;
  final $Res Function(PluginHostReply_StoreEntries) _then;

/// Create a copy of PluginHostReply
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? entries = null,}) {
  return _then(PluginHostReply_StoreEntries(
entries: null == entries ? _self._entries : entries // ignore: cast_nullable_to_non_nullable
as List<PluginStoreEntry>,
  ));
}


}

/// @nodoc


class PluginHostReply_StoreUsage extends PluginHostReply {
  const PluginHostReply_StoreUsage({required this.usedBytes, required this.maxBytes}): super._();
  

 final  BigInt usedBytes;
 final  BigInt maxBytes;

/// Create a copy of PluginHostReply
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginHostReply_StoreUsageCopyWith<PluginHostReply_StoreUsage> get copyWith => _$PluginHostReply_StoreUsageCopyWithImpl<PluginHostReply_StoreUsage>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginHostReply_StoreUsage&&(identical(other.usedBytes, usedBytes) || other.usedBytes == usedBytes)&&(identical(other.maxBytes, maxBytes) || other.maxBytes == maxBytes));
}


@override
int get hashCode {
    return Object.hash(runtimeType,usedBytes,maxBytes);
}

@override
String toString() {
    return 'PluginHostReply.storeUsage(usedBytes: $usedBytes, maxBytes: $maxBytes)';
}


}

/// @nodoc
abstract mixin class $PluginHostReply_StoreUsageCopyWith<$Res> implements $PluginHostReplyCopyWith<$Res> {
  factory $PluginHostReply_StoreUsageCopyWith(PluginHostReply_StoreUsage value, $Res Function(PluginHostReply_StoreUsage) _then) = _$PluginHostReply_StoreUsageCopyWithImpl;
@useResult
$Res call({
 BigInt usedBytes, BigInt maxBytes
});




}
/// @nodoc
class _$PluginHostReply_StoreUsageCopyWithImpl<$Res>
    implements $PluginHostReply_StoreUsageCopyWith<$Res> {
  _$PluginHostReply_StoreUsageCopyWithImpl(this._self, this._then);

  final PluginHostReply_StoreUsage _self;
  final $Res Function(PluginHostReply_StoreUsage) _then;

/// Create a copy of PluginHostReply
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? usedBytes = null,Object? maxBytes = null,}) {
  return _then(PluginHostReply_StoreUsage(
usedBytes: null == usedBytes ? _self.usedBytes : usedBytes // ignore: cast_nullable_to_non_nullable
as BigInt,maxBytes: null == maxBytes ? _self.maxBytes : maxBytes // ignore: cast_nullable_to_non_nullable
as BigInt,
  ));
}


}

/// @nodoc


class PluginHostReply_HttpResponse extends PluginHostReply {
  const PluginHostReply_HttpResponse({required this.status, required this.body}): super._();
  

 final  int status;
 final  Uint8List body;

/// Create a copy of PluginHostReply
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginHostReply_HttpResponseCopyWith<PluginHostReply_HttpResponse> get copyWith => _$PluginHostReply_HttpResponseCopyWithImpl<PluginHostReply_HttpResponse>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginHostReply_HttpResponse&&(identical(other.status, status) || other.status == status)&&const DeepCollectionEquality().equals(other.body, body));
}


@override
int get hashCode {
    return Object.hash(runtimeType,status,const DeepCollectionEquality().hash(body));
}

@override
String toString() {
    return 'PluginHostReply.httpResponse(status: $status, body: $body)';
}


}

/// @nodoc
abstract mixin class $PluginHostReply_HttpResponseCopyWith<$Res> implements $PluginHostReplyCopyWith<$Res> {
  factory $PluginHostReply_HttpResponseCopyWith(PluginHostReply_HttpResponse value, $Res Function(PluginHostReply_HttpResponse) _then) = _$PluginHostReply_HttpResponseCopyWithImpl;
@useResult
$Res call({
 int status, Uint8List body
});




}
/// @nodoc
class _$PluginHostReply_HttpResponseCopyWithImpl<$Res>
    implements $PluginHostReply_HttpResponseCopyWith<$Res> {
  _$PluginHostReply_HttpResponseCopyWithImpl(this._self, this._then);

  final PluginHostReply_HttpResponse _self;
  final $Res Function(PluginHostReply_HttpResponse) _then;

/// Create a copy of PluginHostReply
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? status = null,Object? body = null,}) {
  return _then(PluginHostReply_HttpResponse(
status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as int,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as Uint8List,
  ));
}


}

/// @nodoc


class PluginHostReply_DeadlineExceeded extends PluginHostReply {
  const PluginHostReply_DeadlineExceeded(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginHostReply_DeadlineExceeded);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'PluginHostReply.deadlineExceeded()';
}


}




/// @nodoc


class PluginHostReply_Cancelled extends PluginHostReply {
  const PluginHostReply_Cancelled(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginHostReply_Cancelled);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'PluginHostReply.cancelled()';
}


}




/// @nodoc


class PluginHostReply_PermissionDenied extends PluginHostReply {
  const PluginHostReply_PermissionDenied({required this.detail}): super._();
  

 final  String detail;

/// Create a copy of PluginHostReply
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginHostReply_PermissionDeniedCopyWith<PluginHostReply_PermissionDenied> get copyWith => _$PluginHostReply_PermissionDeniedCopyWithImpl<PluginHostReply_PermissionDenied>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginHostReply_PermissionDenied&&(identical(other.detail, detail) || other.detail == detail));
}


@override
int get hashCode {
    return Object.hash(runtimeType,detail);
}

@override
String toString() {
    return 'PluginHostReply.permissionDenied(detail: $detail)';
}


}

/// @nodoc
abstract mixin class $PluginHostReply_PermissionDeniedCopyWith<$Res> implements $PluginHostReplyCopyWith<$Res> {
  factory $PluginHostReply_PermissionDeniedCopyWith(PluginHostReply_PermissionDenied value, $Res Function(PluginHostReply_PermissionDenied) _then) = _$PluginHostReply_PermissionDeniedCopyWithImpl;
@useResult
$Res call({
 String detail
});




}
/// @nodoc
class _$PluginHostReply_PermissionDeniedCopyWithImpl<$Res>
    implements $PluginHostReply_PermissionDeniedCopyWith<$Res> {
  _$PluginHostReply_PermissionDeniedCopyWithImpl(this._self, this._then);

  final PluginHostReply_PermissionDenied _self;
  final $Res Function(PluginHostReply_PermissionDenied) _then;

/// Create a copy of PluginHostReply
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? detail = null,}) {
  return _then(PluginHostReply_PermissionDenied(
detail: null == detail ? _self.detail : detail // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class PluginHostReply_FailedPrecondition extends PluginHostReply {
  const PluginHostReply_FailedPrecondition({required this.detail}): super._();
  

 final  String detail;

/// Create a copy of PluginHostReply
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginHostReply_FailedPreconditionCopyWith<PluginHostReply_FailedPrecondition> get copyWith => _$PluginHostReply_FailedPreconditionCopyWithImpl<PluginHostReply_FailedPrecondition>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginHostReply_FailedPrecondition&&(identical(other.detail, detail) || other.detail == detail));
}


@override
int get hashCode {
    return Object.hash(runtimeType,detail);
}

@override
String toString() {
    return 'PluginHostReply.failedPrecondition(detail: $detail)';
}


}

/// @nodoc
abstract mixin class $PluginHostReply_FailedPreconditionCopyWith<$Res> implements $PluginHostReplyCopyWith<$Res> {
  factory $PluginHostReply_FailedPreconditionCopyWith(PluginHostReply_FailedPrecondition value, $Res Function(PluginHostReply_FailedPrecondition) _then) = _$PluginHostReply_FailedPreconditionCopyWithImpl;
@useResult
$Res call({
 String detail
});




}
/// @nodoc
class _$PluginHostReply_FailedPreconditionCopyWithImpl<$Res>
    implements $PluginHostReply_FailedPreconditionCopyWith<$Res> {
  _$PluginHostReply_FailedPreconditionCopyWithImpl(this._self, this._then);

  final PluginHostReply_FailedPrecondition _self;
  final $Res Function(PluginHostReply_FailedPrecondition) _then;

/// Create a copy of PluginHostReply
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? detail = null,}) {
  return _then(PluginHostReply_FailedPrecondition(
detail: null == detail ? _self.detail : detail // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class PluginHostReply_ResourceExhausted extends PluginHostReply {
  const PluginHostReply_ResourceExhausted({required this.detail}): super._();
  

 final  String detail;

/// Create a copy of PluginHostReply
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginHostReply_ResourceExhaustedCopyWith<PluginHostReply_ResourceExhausted> get copyWith => _$PluginHostReply_ResourceExhaustedCopyWithImpl<PluginHostReply_ResourceExhausted>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginHostReply_ResourceExhausted&&(identical(other.detail, detail) || other.detail == detail));
}


@override
int get hashCode {
    return Object.hash(runtimeType,detail);
}

@override
String toString() {
    return 'PluginHostReply.resourceExhausted(detail: $detail)';
}


}

/// @nodoc
abstract mixin class $PluginHostReply_ResourceExhaustedCopyWith<$Res> implements $PluginHostReplyCopyWith<$Res> {
  factory $PluginHostReply_ResourceExhaustedCopyWith(PluginHostReply_ResourceExhausted value, $Res Function(PluginHostReply_ResourceExhausted) _then) = _$PluginHostReply_ResourceExhaustedCopyWithImpl;
@useResult
$Res call({
 String detail
});




}
/// @nodoc
class _$PluginHostReply_ResourceExhaustedCopyWithImpl<$Res>
    implements $PluginHostReply_ResourceExhaustedCopyWith<$Res> {
  _$PluginHostReply_ResourceExhaustedCopyWithImpl(this._self, this._then);

  final PluginHostReply_ResourceExhausted _self;
  final $Res Function(PluginHostReply_ResourceExhausted) _then;

/// Create a copy of PluginHostReply
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? detail = null,}) {
  return _then(PluginHostReply_ResourceExhausted(
detail: null == detail ? _self.detail : detail // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class PluginHostReply_Unimplemented extends PluginHostReply {
  const PluginHostReply_Unimplemented({required this.detail}): super._();
  

 final  String detail;

/// Create a copy of PluginHostReply
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginHostReply_UnimplementedCopyWith<PluginHostReply_Unimplemented> get copyWith => _$PluginHostReply_UnimplementedCopyWithImpl<PluginHostReply_Unimplemented>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginHostReply_Unimplemented&&(identical(other.detail, detail) || other.detail == detail));
}


@override
int get hashCode {
    return Object.hash(runtimeType,detail);
}

@override
String toString() {
    return 'PluginHostReply.unimplemented(detail: $detail)';
}


}

/// @nodoc
abstract mixin class $PluginHostReply_UnimplementedCopyWith<$Res> implements $PluginHostReplyCopyWith<$Res> {
  factory $PluginHostReply_UnimplementedCopyWith(PluginHostReply_Unimplemented value, $Res Function(PluginHostReply_Unimplemented) _then) = _$PluginHostReply_UnimplementedCopyWithImpl;
@useResult
$Res call({
 String detail
});




}
/// @nodoc
class _$PluginHostReply_UnimplementedCopyWithImpl<$Res>
    implements $PluginHostReply_UnimplementedCopyWith<$Res> {
  _$PluginHostReply_UnimplementedCopyWithImpl(this._self, this._then);

  final PluginHostReply_Unimplemented _self;
  final $Res Function(PluginHostReply_Unimplemented) _then;

/// Create a copy of PluginHostReply
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? detail = null,}) {
  return _then(PluginHostReply_Unimplemented(
detail: null == detail ? _self.detail : detail // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class PluginHostReply_Unavailable extends PluginHostReply {
  const PluginHostReply_Unavailable({required this.detail}): super._();
  

 final  String detail;

/// Create a copy of PluginHostReply
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginHostReply_UnavailableCopyWith<PluginHostReply_Unavailable> get copyWith => _$PluginHostReply_UnavailableCopyWithImpl<PluginHostReply_Unavailable>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginHostReply_Unavailable&&(identical(other.detail, detail) || other.detail == detail));
}


@override
int get hashCode {
    return Object.hash(runtimeType,detail);
}

@override
String toString() {
    return 'PluginHostReply.unavailable(detail: $detail)';
}


}

/// @nodoc
abstract mixin class $PluginHostReply_UnavailableCopyWith<$Res> implements $PluginHostReplyCopyWith<$Res> {
  factory $PluginHostReply_UnavailableCopyWith(PluginHostReply_Unavailable value, $Res Function(PluginHostReply_Unavailable) _then) = _$PluginHostReply_UnavailableCopyWithImpl;
@useResult
$Res call({
 String detail
});




}
/// @nodoc
class _$PluginHostReply_UnavailableCopyWithImpl<$Res>
    implements $PluginHostReply_UnavailableCopyWith<$Res> {
  _$PluginHostReply_UnavailableCopyWithImpl(this._self, this._then);

  final PluginHostReply_Unavailable _self;
  final $Res Function(PluginHostReply_Unavailable) _then;

/// Create a copy of PluginHostReply
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? detail = null,}) {
  return _then(PluginHostReply_Unavailable(
detail: null == detail ? _self.detail : detail // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class PluginHostReply_InvalidArgument extends PluginHostReply {
  const PluginHostReply_InvalidArgument({required this.detail}): super._();
  

 final  String detail;

/// Create a copy of PluginHostReply
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginHostReply_InvalidArgumentCopyWith<PluginHostReply_InvalidArgument> get copyWith => _$PluginHostReply_InvalidArgumentCopyWithImpl<PluginHostReply_InvalidArgument>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginHostReply_InvalidArgument&&(identical(other.detail, detail) || other.detail == detail));
}


@override
int get hashCode {
    return Object.hash(runtimeType,detail);
}

@override
String toString() {
    return 'PluginHostReply.invalidArgument(detail: $detail)';
}


}

/// @nodoc
abstract mixin class $PluginHostReply_InvalidArgumentCopyWith<$Res> implements $PluginHostReplyCopyWith<$Res> {
  factory $PluginHostReply_InvalidArgumentCopyWith(PluginHostReply_InvalidArgument value, $Res Function(PluginHostReply_InvalidArgument) _then) = _$PluginHostReply_InvalidArgumentCopyWithImpl;
@useResult
$Res call({
 String detail
});




}
/// @nodoc
class _$PluginHostReply_InvalidArgumentCopyWithImpl<$Res>
    implements $PluginHostReply_InvalidArgumentCopyWith<$Res> {
  _$PluginHostReply_InvalidArgumentCopyWithImpl(this._self, this._then);

  final PluginHostReply_InvalidArgument _self;
  final $Res Function(PluginHostReply_InvalidArgument) _then;

/// Create a copy of PluginHostReply
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? detail = null,}) {
  return _then(PluginHostReply_InvalidArgument(
detail: null == detail ? _self.detail : detail // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class PluginHostReply_Internal extends PluginHostReply {
  const PluginHostReply_Internal({required this.detail}): super._();
  

 final  String detail;

/// Create a copy of PluginHostReply
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginHostReply_InternalCopyWith<PluginHostReply_Internal> get copyWith => _$PluginHostReply_InternalCopyWithImpl<PluginHostReply_Internal>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginHostReply_Internal&&(identical(other.detail, detail) || other.detail == detail));
}


@override
int get hashCode {
    return Object.hash(runtimeType,detail);
}

@override
String toString() {
    return 'PluginHostReply.internal(detail: $detail)';
}


}

/// @nodoc
abstract mixin class $PluginHostReply_InternalCopyWith<$Res> implements $PluginHostReplyCopyWith<$Res> {
  factory $PluginHostReply_InternalCopyWith(PluginHostReply_Internal value, $Res Function(PluginHostReply_Internal) _then) = _$PluginHostReply_InternalCopyWithImpl;
@useResult
$Res call({
 String detail
});




}
/// @nodoc
class _$PluginHostReply_InternalCopyWithImpl<$Res>
    implements $PluginHostReply_InternalCopyWith<$Res> {
  _$PluginHostReply_InternalCopyWithImpl(this._self, this._then);

  final PluginHostReply_Internal _self;
  final $Res Function(PluginHostReply_Internal) _then;

/// Create a copy of PluginHostReply
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? detail = null,}) {
  return _then(PluginHostReply_Internal(
detail: null == detail ? _self.detail : detail // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc
mixin _$PluginMetricValue {

 Object get value;



@override
bool operator ==(Object other) {
  final _this = this as PluginMetricValue;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginMetricValue&&const DeepCollectionEquality().equals(other.value, _this.value));
}


@override
int get hashCode {
  final _this = this as PluginMetricValue;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.value));
}

@override
String toString() {
  final _this = this as PluginMetricValue;
  return 'PluginMetricValue(value: ${_this.value})';
}


}

/// @nodoc
class $PluginMetricValueCopyWith<$Res>  {
$PluginMetricValueCopyWith(PluginMetricValue _, $Res Function(PluginMetricValue) __);
}


/// Adds pattern-matching-related methods to [PluginMetricValue].
extension PluginMetricValuePatterns on PluginMetricValue {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( PluginMetricValue_Gauge value)?  gauge,TResult Function( PluginMetricValue_Counter value)?  counter,TResult Function( PluginMetricValue_Ratio value)?  ratio,TResult Function( PluginMetricValue_Text value)?  text,TResult Function( PluginMetricValue_State value)?  state,required TResult orElse(),}){
final _that = this;
switch (_that) {
case PluginMetricValue_Gauge() when gauge != null:
return gauge(_that);case PluginMetricValue_Counter() when counter != null:
return counter(_that);case PluginMetricValue_Ratio() when ratio != null:
return ratio(_that);case PluginMetricValue_Text() when text != null:
return text(_that);case PluginMetricValue_State() when state != null:
return state(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( PluginMetricValue_Gauge value)  gauge,required TResult Function( PluginMetricValue_Counter value)  counter,required TResult Function( PluginMetricValue_Ratio value)  ratio,required TResult Function( PluginMetricValue_Text value)  text,required TResult Function( PluginMetricValue_State value)  state,}){
final _that = this;
switch (_that) {
case PluginMetricValue_Gauge():
return gauge(_that);case PluginMetricValue_Counter():
return counter(_that);case PluginMetricValue_Ratio():
return ratio(_that);case PluginMetricValue_Text():
return text(_that);case PluginMetricValue_State():
return state(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( PluginMetricValue_Gauge value)?  gauge,TResult? Function( PluginMetricValue_Counter value)?  counter,TResult? Function( PluginMetricValue_Ratio value)?  ratio,TResult? Function( PluginMetricValue_Text value)?  text,TResult? Function( PluginMetricValue_State value)?  state,}){
final _that = this;
switch (_that) {
case PluginMetricValue_Gauge() when gauge != null:
return gauge(_that);case PluginMetricValue_Counter() when counter != null:
return counter(_that);case PluginMetricValue_Ratio() when ratio != null:
return ratio(_that);case PluginMetricValue_Text() when text != null:
return text(_that);case PluginMetricValue_State() when state != null:
return state(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( double value)?  gauge,TResult Function( BigInt value)?  counter,TResult Function( double value)?  ratio,TResult Function( String value)?  text,TResult Function( String value)?  state,required TResult orElse(),}) {final _that = this;
switch (_that) {
case PluginMetricValue_Gauge() when gauge != null:
return gauge(_that.value);case PluginMetricValue_Counter() when counter != null:
return counter(_that.value);case PluginMetricValue_Ratio() when ratio != null:
return ratio(_that.value);case PluginMetricValue_Text() when text != null:
return text(_that.value);case PluginMetricValue_State() when state != null:
return state(_that.value);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( double value)  gauge,required TResult Function( BigInt value)  counter,required TResult Function( double value)  ratio,required TResult Function( String value)  text,required TResult Function( String value)  state,}) {final _that = this;
switch (_that) {
case PluginMetricValue_Gauge():
return gauge(_that.value);case PluginMetricValue_Counter():
return counter(_that.value);case PluginMetricValue_Ratio():
return ratio(_that.value);case PluginMetricValue_Text():
return text(_that.value);case PluginMetricValue_State():
return state(_that.value);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( double value)?  gauge,TResult? Function( BigInt value)?  counter,TResult? Function( double value)?  ratio,TResult? Function( String value)?  text,TResult? Function( String value)?  state,}) {final _that = this;
switch (_that) {
case PluginMetricValue_Gauge() when gauge != null:
return gauge(_that.value);case PluginMetricValue_Counter() when counter != null:
return counter(_that.value);case PluginMetricValue_Ratio() when ratio != null:
return ratio(_that.value);case PluginMetricValue_Text() when text != null:
return text(_that.value);case PluginMetricValue_State() when state != null:
return state(_that.value);case _:
  return null;

}
}

}

/// @nodoc


class PluginMetricValue_Gauge extends PluginMetricValue {
  const PluginMetricValue_Gauge({required this.value}): super._();
  

@override final  double value;

/// Create a copy of PluginMetricValue
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginMetricValue_GaugeCopyWith<PluginMetricValue_Gauge> get copyWith => _$PluginMetricValue_GaugeCopyWithImpl<PluginMetricValue_Gauge>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginMetricValue_Gauge&&(identical(other.value, value) || other.value == value));
}


@override
int get hashCode {
    return Object.hash(runtimeType,value);
}

@override
String toString() {
    return 'PluginMetricValue.gauge(value: $value)';
}


}

/// @nodoc
abstract mixin class $PluginMetricValue_GaugeCopyWith<$Res> implements $PluginMetricValueCopyWith<$Res> {
  factory $PluginMetricValue_GaugeCopyWith(PluginMetricValue_Gauge value, $Res Function(PluginMetricValue_Gauge) _then) = _$PluginMetricValue_GaugeCopyWithImpl;
@useResult
$Res call({
 double value
});




}
/// @nodoc
class _$PluginMetricValue_GaugeCopyWithImpl<$Res>
    implements $PluginMetricValue_GaugeCopyWith<$Res> {
  _$PluginMetricValue_GaugeCopyWithImpl(this._self, this._then);

  final PluginMetricValue_Gauge _self;
  final $Res Function(PluginMetricValue_Gauge) _then;

/// Create a copy of PluginMetricValue
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? value = null,}) {
  return _then(PluginMetricValue_Gauge(
value: null == value ? _self.value : value // ignore: cast_nullable_to_non_nullable
as double,
  ));
}


}

/// @nodoc


class PluginMetricValue_Counter extends PluginMetricValue {
  const PluginMetricValue_Counter({required this.value}): super._();
  

@override final  BigInt value;

/// Create a copy of PluginMetricValue
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginMetricValue_CounterCopyWith<PluginMetricValue_Counter> get copyWith => _$PluginMetricValue_CounterCopyWithImpl<PluginMetricValue_Counter>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginMetricValue_Counter&&(identical(other.value, value) || other.value == value));
}


@override
int get hashCode {
    return Object.hash(runtimeType,value);
}

@override
String toString() {
    return 'PluginMetricValue.counter(value: $value)';
}


}

/// @nodoc
abstract mixin class $PluginMetricValue_CounterCopyWith<$Res> implements $PluginMetricValueCopyWith<$Res> {
  factory $PluginMetricValue_CounterCopyWith(PluginMetricValue_Counter value, $Res Function(PluginMetricValue_Counter) _then) = _$PluginMetricValue_CounterCopyWithImpl;
@useResult
$Res call({
 BigInt value
});




}
/// @nodoc
class _$PluginMetricValue_CounterCopyWithImpl<$Res>
    implements $PluginMetricValue_CounterCopyWith<$Res> {
  _$PluginMetricValue_CounterCopyWithImpl(this._self, this._then);

  final PluginMetricValue_Counter _self;
  final $Res Function(PluginMetricValue_Counter) _then;

/// Create a copy of PluginMetricValue
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? value = null,}) {
  return _then(PluginMetricValue_Counter(
value: null == value ? _self.value : value // ignore: cast_nullable_to_non_nullable
as BigInt,
  ));
}


}

/// @nodoc


class PluginMetricValue_Ratio extends PluginMetricValue {
  const PluginMetricValue_Ratio({required this.value}): super._();
  

@override final  double value;

/// Create a copy of PluginMetricValue
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginMetricValue_RatioCopyWith<PluginMetricValue_Ratio> get copyWith => _$PluginMetricValue_RatioCopyWithImpl<PluginMetricValue_Ratio>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginMetricValue_Ratio&&(identical(other.value, value) || other.value == value));
}


@override
int get hashCode {
    return Object.hash(runtimeType,value);
}

@override
String toString() {
    return 'PluginMetricValue.ratio(value: $value)';
}


}

/// @nodoc
abstract mixin class $PluginMetricValue_RatioCopyWith<$Res> implements $PluginMetricValueCopyWith<$Res> {
  factory $PluginMetricValue_RatioCopyWith(PluginMetricValue_Ratio value, $Res Function(PluginMetricValue_Ratio) _then) = _$PluginMetricValue_RatioCopyWithImpl;
@useResult
$Res call({
 double value
});




}
/// @nodoc
class _$PluginMetricValue_RatioCopyWithImpl<$Res>
    implements $PluginMetricValue_RatioCopyWith<$Res> {
  _$PluginMetricValue_RatioCopyWithImpl(this._self, this._then);

  final PluginMetricValue_Ratio _self;
  final $Res Function(PluginMetricValue_Ratio) _then;

/// Create a copy of PluginMetricValue
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? value = null,}) {
  return _then(PluginMetricValue_Ratio(
value: null == value ? _self.value : value // ignore: cast_nullable_to_non_nullable
as double,
  ));
}


}

/// @nodoc


class PluginMetricValue_Text extends PluginMetricValue {
  const PluginMetricValue_Text({required this.value}): super._();
  

@override final  String value;

/// Create a copy of PluginMetricValue
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginMetricValue_TextCopyWith<PluginMetricValue_Text> get copyWith => _$PluginMetricValue_TextCopyWithImpl<PluginMetricValue_Text>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginMetricValue_Text&&(identical(other.value, value) || other.value == value));
}


@override
int get hashCode {
    return Object.hash(runtimeType,value);
}

@override
String toString() {
    return 'PluginMetricValue.text(value: $value)';
}


}

/// @nodoc
abstract mixin class $PluginMetricValue_TextCopyWith<$Res> implements $PluginMetricValueCopyWith<$Res> {
  factory $PluginMetricValue_TextCopyWith(PluginMetricValue_Text value, $Res Function(PluginMetricValue_Text) _then) = _$PluginMetricValue_TextCopyWithImpl;
@useResult
$Res call({
 String value
});




}
/// @nodoc
class _$PluginMetricValue_TextCopyWithImpl<$Res>
    implements $PluginMetricValue_TextCopyWith<$Res> {
  _$PluginMetricValue_TextCopyWithImpl(this._self, this._then);

  final PluginMetricValue_Text _self;
  final $Res Function(PluginMetricValue_Text) _then;

/// Create a copy of PluginMetricValue
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? value = null,}) {
  return _then(PluginMetricValue_Text(
value: null == value ? _self.value : value // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class PluginMetricValue_State extends PluginMetricValue {
  const PluginMetricValue_State({required this.value}): super._();
  

@override final  String value;

/// Create a copy of PluginMetricValue
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginMetricValue_StateCopyWith<PluginMetricValue_State> get copyWith => _$PluginMetricValue_StateCopyWithImpl<PluginMetricValue_State>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginMetricValue_State&&(identical(other.value, value) || other.value == value));
}


@override
int get hashCode {
    return Object.hash(runtimeType,value);
}

@override
String toString() {
    return 'PluginMetricValue.state(value: $value)';
}


}

/// @nodoc
abstract mixin class $PluginMetricValue_StateCopyWith<$Res> implements $PluginMetricValueCopyWith<$Res> {
  factory $PluginMetricValue_StateCopyWith(PluginMetricValue_State value, $Res Function(PluginMetricValue_State) _then) = _$PluginMetricValue_StateCopyWithImpl;
@useResult
$Res call({
 String value
});




}
/// @nodoc
class _$PluginMetricValue_StateCopyWithImpl<$Res>
    implements $PluginMetricValue_StateCopyWith<$Res> {
  _$PluginMetricValue_StateCopyWithImpl(this._self, this._then);

  final PluginMetricValue_State _self;
  final $Res Function(PluginMetricValue_State) _then;

/// Create a copy of PluginMetricValue
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? value = null,}) {
  return _then(PluginMetricValue_State(
value: null == value ? _self.value : value // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc
mixin _$PluginScheduleCadence {

 int get hour; int get minute;
/// Create a copy of PluginScheduleCadence
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginScheduleCadenceCopyWith<PluginScheduleCadence> get copyWith => _$PluginScheduleCadenceCopyWithImpl<PluginScheduleCadence>(this as PluginScheduleCadence, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as PluginScheduleCadence;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginScheduleCadence&&(identical(other.hour, _this.hour) || other.hour == _this.hour)&&(identical(other.minute, _this.minute) || other.minute == _this.minute));
}


@override
int get hashCode {
  final _this = this as PluginScheduleCadence;
  return Object.hash(runtimeType,_this.hour,_this.minute);
}

@override
String toString() {
  final _this = this as PluginScheduleCadence;
  return 'PluginScheduleCadence(hour: ${_this.hour}, minute: ${_this.minute})';
}


}

/// @nodoc
abstract mixin class $PluginScheduleCadenceCopyWith<$Res>  {
  factory $PluginScheduleCadenceCopyWith(PluginScheduleCadence value, $Res Function(PluginScheduleCadence) _then) = _$PluginScheduleCadenceCopyWithImpl;
@useResult
$Res call({
 int hour, int minute
});




}
/// @nodoc
class _$PluginScheduleCadenceCopyWithImpl<$Res>
    implements $PluginScheduleCadenceCopyWith<$Res> {
  _$PluginScheduleCadenceCopyWithImpl(this._self, this._then);

  final PluginScheduleCadence _self;
  final $Res Function(PluginScheduleCadence) _then;

/// Create a copy of PluginScheduleCadence
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? hour = null,Object? minute = null,}) {
  return _then(_self.copyWith(
hour: null == hour ? _self.hour : hour // ignore: cast_nullable_to_non_nullable
as int,minute: null == minute ? _self.minute : minute // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [PluginScheduleCadence].
extension PluginScheduleCadencePatterns on PluginScheduleCadence {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( PluginScheduleCadence_Weekly value)?  weekly,TResult Function( PluginScheduleCadence_Monthly value)?  monthly,required TResult orElse(),}){
final _that = this;
switch (_that) {
case PluginScheduleCadence_Weekly() when weekly != null:
return weekly(_that);case PluginScheduleCadence_Monthly() when monthly != null:
return monthly(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( PluginScheduleCadence_Weekly value)  weekly,required TResult Function( PluginScheduleCadence_Monthly value)  monthly,}){
final _that = this;
switch (_that) {
case PluginScheduleCadence_Weekly():
return weekly(_that);case PluginScheduleCadence_Monthly():
return monthly(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( PluginScheduleCadence_Weekly value)?  weekly,TResult? Function( PluginScheduleCadence_Monthly value)?  monthly,}){
final _that = this;
switch (_that) {
case PluginScheduleCadence_Weekly() when weekly != null:
return weekly(_that);case PluginScheduleCadence_Monthly() when monthly != null:
return monthly(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( int weekday,  int hour,  int minute)?  weekly,TResult Function( int day,  int hour,  int minute)?  monthly,required TResult orElse(),}) {final _that = this;
switch (_that) {
case PluginScheduleCadence_Weekly() when weekly != null:
return weekly(_that.weekday,_that.hour,_that.minute);case PluginScheduleCadence_Monthly() when monthly != null:
return monthly(_that.day,_that.hour,_that.minute);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( int weekday,  int hour,  int minute)  weekly,required TResult Function( int day,  int hour,  int minute)  monthly,}) {final _that = this;
switch (_that) {
case PluginScheduleCadence_Weekly():
return weekly(_that.weekday,_that.hour,_that.minute);case PluginScheduleCadence_Monthly():
return monthly(_that.day,_that.hour,_that.minute);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( int weekday,  int hour,  int minute)?  weekly,TResult? Function( int day,  int hour,  int minute)?  monthly,}) {final _that = this;
switch (_that) {
case PluginScheduleCadence_Weekly() when weekly != null:
return weekly(_that.weekday,_that.hour,_that.minute);case PluginScheduleCadence_Monthly() when monthly != null:
return monthly(_that.day,_that.hour,_that.minute);case _:
  return null;

}
}

}

/// @nodoc


class PluginScheduleCadence_Weekly extends PluginScheduleCadence {
  const PluginScheduleCadence_Weekly({required this.weekday, required this.hour, required this.minute}): super._();
  

 final  int weekday;
@override final  int hour;
@override final  int minute;

/// Create a copy of PluginScheduleCadence
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginScheduleCadence_WeeklyCopyWith<PluginScheduleCadence_Weekly> get copyWith => _$PluginScheduleCadence_WeeklyCopyWithImpl<PluginScheduleCadence_Weekly>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginScheduleCadence_Weekly&&(identical(other.weekday, weekday) || other.weekday == weekday)&&(identical(other.hour, hour) || other.hour == hour)&&(identical(other.minute, minute) || other.minute == minute));
}


@override
int get hashCode {
    return Object.hash(runtimeType,weekday,hour,minute);
}

@override
String toString() {
    return 'PluginScheduleCadence.weekly(weekday: $weekday, hour: $hour, minute: $minute)';
}


}

/// @nodoc
abstract mixin class $PluginScheduleCadence_WeeklyCopyWith<$Res> implements $PluginScheduleCadenceCopyWith<$Res> {
  factory $PluginScheduleCadence_WeeklyCopyWith(PluginScheduleCadence_Weekly value, $Res Function(PluginScheduleCadence_Weekly) _then) = _$PluginScheduleCadence_WeeklyCopyWithImpl;
@override @useResult
$Res call({
 int weekday, int hour, int minute
});




}
/// @nodoc
class _$PluginScheduleCadence_WeeklyCopyWithImpl<$Res>
    implements $PluginScheduleCadence_WeeklyCopyWith<$Res> {
  _$PluginScheduleCadence_WeeklyCopyWithImpl(this._self, this._then);

  final PluginScheduleCadence_Weekly _self;
  final $Res Function(PluginScheduleCadence_Weekly) _then;

/// Create a copy of PluginScheduleCadence
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? weekday = null,Object? hour = null,Object? minute = null,}) {
  return _then(PluginScheduleCadence_Weekly(
weekday: null == weekday ? _self.weekday : weekday // ignore: cast_nullable_to_non_nullable
as int,hour: null == hour ? _self.hour : hour // ignore: cast_nullable_to_non_nullable
as int,minute: null == minute ? _self.minute : minute // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc


class PluginScheduleCadence_Monthly extends PluginScheduleCadence {
  const PluginScheduleCadence_Monthly({required this.day, required this.hour, required this.minute}): super._();
  

 final  int day;
@override final  int hour;
@override final  int minute;

/// Create a copy of PluginScheduleCadence
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginScheduleCadence_MonthlyCopyWith<PluginScheduleCadence_Monthly> get copyWith => _$PluginScheduleCadence_MonthlyCopyWithImpl<PluginScheduleCadence_Monthly>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginScheduleCadence_Monthly&&(identical(other.day, day) || other.day == day)&&(identical(other.hour, hour) || other.hour == hour)&&(identical(other.minute, minute) || other.minute == minute));
}


@override
int get hashCode {
    return Object.hash(runtimeType,day,hour,minute);
}

@override
String toString() {
    return 'PluginScheduleCadence.monthly(day: $day, hour: $hour, minute: $minute)';
}


}

/// @nodoc
abstract mixin class $PluginScheduleCadence_MonthlyCopyWith<$Res> implements $PluginScheduleCadenceCopyWith<$Res> {
  factory $PluginScheduleCadence_MonthlyCopyWith(PluginScheduleCadence_Monthly value, $Res Function(PluginScheduleCadence_Monthly) _then) = _$PluginScheduleCadence_MonthlyCopyWithImpl;
@override @useResult
$Res call({
 int day, int hour, int minute
});




}
/// @nodoc
class _$PluginScheduleCadence_MonthlyCopyWithImpl<$Res>
    implements $PluginScheduleCadence_MonthlyCopyWith<$Res> {
  _$PluginScheduleCadence_MonthlyCopyWithImpl(this._self, this._then);

  final PluginScheduleCadence_Monthly _self;
  final $Res Function(PluginScheduleCadence_Monthly) _then;

/// Create a copy of PluginScheduleCadence
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? day = null,Object? hour = null,Object? minute = null,}) {
  return _then(PluginScheduleCadence_Monthly(
day: null == day ? _self.day : day // ignore: cast_nullable_to_non_nullable
as int,hour: null == hour ? _self.hour : hour // ignore: cast_nullable_to_non_nullable
as int,minute: null == minute ? _self.minute : minute // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc
mixin _$PluginWatchEvent {

 String get id;
/// Create a copy of PluginWatchEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginWatchEventCopyWith<PluginWatchEvent> get copyWith => _$PluginWatchEventCopyWithImpl<PluginWatchEvent>(this as PluginWatchEvent, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as PluginWatchEvent;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginWatchEvent&&(identical(other.id, _this.id) || other.id == _this.id));
}


@override
int get hashCode {
  final _this = this as PluginWatchEvent;
  return Object.hash(runtimeType,_this.id);
}

@override
String toString() {
  final _this = this as PluginWatchEvent;
  return 'PluginWatchEvent(id: ${_this.id})';
}


}

/// @nodoc
abstract mixin class $PluginWatchEventCopyWith<$Res>  {
  factory $PluginWatchEventCopyWith(PluginWatchEvent value, $Res Function(PluginWatchEvent) _then) = _$PluginWatchEventCopyWithImpl;
@useResult
$Res call({
 String id
});




}
/// @nodoc
class _$PluginWatchEventCopyWithImpl<$Res>
    implements $PluginWatchEventCopyWith<$Res> {
  _$PluginWatchEventCopyWithImpl(this._self, this._then);

  final PluginWatchEvent _self;
  final $Res Function(PluginWatchEvent) _then;

/// Create a copy of PluginWatchEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [PluginWatchEvent].
extension PluginWatchEventPatterns on PluginWatchEvent {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( PluginWatchEvent_Installed value)?  installed,TResult Function( PluginWatchEvent_Reloaded value)?  reloaded,TResult Function( PluginWatchEvent_ReloadFailed value)?  reloadFailed,TResult Function( PluginWatchEvent_PermissionsChanged value)?  permissionsChanged,TResult Function( PluginWatchEvent_Toggled value)?  toggled,TResult Function( PluginWatchEvent_Removed value)?  removed,required TResult orElse(),}){
final _that = this;
switch (_that) {
case PluginWatchEvent_Installed() when installed != null:
return installed(_that);case PluginWatchEvent_Reloaded() when reloaded != null:
return reloaded(_that);case PluginWatchEvent_ReloadFailed() when reloadFailed != null:
return reloadFailed(_that);case PluginWatchEvent_PermissionsChanged() when permissionsChanged != null:
return permissionsChanged(_that);case PluginWatchEvent_Toggled() when toggled != null:
return toggled(_that);case PluginWatchEvent_Removed() when removed != null:
return removed(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( PluginWatchEvent_Installed value)  installed,required TResult Function( PluginWatchEvent_Reloaded value)  reloaded,required TResult Function( PluginWatchEvent_ReloadFailed value)  reloadFailed,required TResult Function( PluginWatchEvent_PermissionsChanged value)  permissionsChanged,required TResult Function( PluginWatchEvent_Toggled value)  toggled,required TResult Function( PluginWatchEvent_Removed value)  removed,}){
final _that = this;
switch (_that) {
case PluginWatchEvent_Installed():
return installed(_that);case PluginWatchEvent_Reloaded():
return reloaded(_that);case PluginWatchEvent_ReloadFailed():
return reloadFailed(_that);case PluginWatchEvent_PermissionsChanged():
return permissionsChanged(_that);case PluginWatchEvent_Toggled():
return toggled(_that);case PluginWatchEvent_Removed():
return removed(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( PluginWatchEvent_Installed value)?  installed,TResult? Function( PluginWatchEvent_Reloaded value)?  reloaded,TResult? Function( PluginWatchEvent_ReloadFailed value)?  reloadFailed,TResult? Function( PluginWatchEvent_PermissionsChanged value)?  permissionsChanged,TResult? Function( PluginWatchEvent_Toggled value)?  toggled,TResult? Function( PluginWatchEvent_Removed value)?  removed,}){
final _that = this;
switch (_that) {
case PluginWatchEvent_Installed() when installed != null:
return installed(_that);case PluginWatchEvent_Reloaded() when reloaded != null:
return reloaded(_that);case PluginWatchEvent_ReloadFailed() when reloadFailed != null:
return reloadFailed(_that);case PluginWatchEvent_PermissionsChanged() when permissionsChanged != null:
return permissionsChanged(_that);case PluginWatchEvent_Toggled() when toggled != null:
return toggled(_that);case PluginWatchEvent_Removed() when removed != null:
return removed(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( String id,  BigInt generation)?  installed,TResult Function( String id,  BigInt generation)?  reloaded,TResult Function( String id,  String reason)?  reloadFailed,TResult Function( String id,  List<String> pending)?  permissionsChanged,TResult Function( String id,  bool enabled)?  toggled,TResult Function( String id)?  removed,required TResult orElse(),}) {final _that = this;
switch (_that) {
case PluginWatchEvent_Installed() when installed != null:
return installed(_that.id,_that.generation);case PluginWatchEvent_Reloaded() when reloaded != null:
return reloaded(_that.id,_that.generation);case PluginWatchEvent_ReloadFailed() when reloadFailed != null:
return reloadFailed(_that.id,_that.reason);case PluginWatchEvent_PermissionsChanged() when permissionsChanged != null:
return permissionsChanged(_that.id,_that.pending);case PluginWatchEvent_Toggled() when toggled != null:
return toggled(_that.id,_that.enabled);case PluginWatchEvent_Removed() when removed != null:
return removed(_that.id);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( String id,  BigInt generation)  installed,required TResult Function( String id,  BigInt generation)  reloaded,required TResult Function( String id,  String reason)  reloadFailed,required TResult Function( String id,  List<String> pending)  permissionsChanged,required TResult Function( String id,  bool enabled)  toggled,required TResult Function( String id)  removed,}) {final _that = this;
switch (_that) {
case PluginWatchEvent_Installed():
return installed(_that.id,_that.generation);case PluginWatchEvent_Reloaded():
return reloaded(_that.id,_that.generation);case PluginWatchEvent_ReloadFailed():
return reloadFailed(_that.id,_that.reason);case PluginWatchEvent_PermissionsChanged():
return permissionsChanged(_that.id,_that.pending);case PluginWatchEvent_Toggled():
return toggled(_that.id,_that.enabled);case PluginWatchEvent_Removed():
return removed(_that.id);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( String id,  BigInt generation)?  installed,TResult? Function( String id,  BigInt generation)?  reloaded,TResult? Function( String id,  String reason)?  reloadFailed,TResult? Function( String id,  List<String> pending)?  permissionsChanged,TResult? Function( String id,  bool enabled)?  toggled,TResult? Function( String id)?  removed,}) {final _that = this;
switch (_that) {
case PluginWatchEvent_Installed() when installed != null:
return installed(_that.id,_that.generation);case PluginWatchEvent_Reloaded() when reloaded != null:
return reloaded(_that.id,_that.generation);case PluginWatchEvent_ReloadFailed() when reloadFailed != null:
return reloadFailed(_that.id,_that.reason);case PluginWatchEvent_PermissionsChanged() when permissionsChanged != null:
return permissionsChanged(_that.id,_that.pending);case PluginWatchEvent_Toggled() when toggled != null:
return toggled(_that.id,_that.enabled);case PluginWatchEvent_Removed() when removed != null:
return removed(_that.id);case _:
  return null;

}
}

}

/// @nodoc


class PluginWatchEvent_Installed extends PluginWatchEvent {
  const PluginWatchEvent_Installed({required this.id, required this.generation}): super._();
  

@override final  String id;
 final  BigInt generation;

/// Create a copy of PluginWatchEvent
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginWatchEvent_InstalledCopyWith<PluginWatchEvent_Installed> get copyWith => _$PluginWatchEvent_InstalledCopyWithImpl<PluginWatchEvent_Installed>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginWatchEvent_Installed&&(identical(other.id, id) || other.id == id)&&(identical(other.generation, generation) || other.generation == generation));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,generation);
}

@override
String toString() {
    return 'PluginWatchEvent.installed(id: $id, generation: $generation)';
}


}

/// @nodoc
abstract mixin class $PluginWatchEvent_InstalledCopyWith<$Res> implements $PluginWatchEventCopyWith<$Res> {
  factory $PluginWatchEvent_InstalledCopyWith(PluginWatchEvent_Installed value, $Res Function(PluginWatchEvent_Installed) _then) = _$PluginWatchEvent_InstalledCopyWithImpl;
@override @useResult
$Res call({
 String id, BigInt generation
});




}
/// @nodoc
class _$PluginWatchEvent_InstalledCopyWithImpl<$Res>
    implements $PluginWatchEvent_InstalledCopyWith<$Res> {
  _$PluginWatchEvent_InstalledCopyWithImpl(this._self, this._then);

  final PluginWatchEvent_Installed _self;
  final $Res Function(PluginWatchEvent_Installed) _then;

/// Create a copy of PluginWatchEvent
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? generation = null,}) {
  return _then(PluginWatchEvent_Installed(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,generation: null == generation ? _self.generation : generation // ignore: cast_nullable_to_non_nullable
as BigInt,
  ));
}


}

/// @nodoc


class PluginWatchEvent_Reloaded extends PluginWatchEvent {
  const PluginWatchEvent_Reloaded({required this.id, required this.generation}): super._();
  

@override final  String id;
 final  BigInt generation;

/// Create a copy of PluginWatchEvent
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginWatchEvent_ReloadedCopyWith<PluginWatchEvent_Reloaded> get copyWith => _$PluginWatchEvent_ReloadedCopyWithImpl<PluginWatchEvent_Reloaded>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginWatchEvent_Reloaded&&(identical(other.id, id) || other.id == id)&&(identical(other.generation, generation) || other.generation == generation));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,generation);
}

@override
String toString() {
    return 'PluginWatchEvent.reloaded(id: $id, generation: $generation)';
}


}

/// @nodoc
abstract mixin class $PluginWatchEvent_ReloadedCopyWith<$Res> implements $PluginWatchEventCopyWith<$Res> {
  factory $PluginWatchEvent_ReloadedCopyWith(PluginWatchEvent_Reloaded value, $Res Function(PluginWatchEvent_Reloaded) _then) = _$PluginWatchEvent_ReloadedCopyWithImpl;
@override @useResult
$Res call({
 String id, BigInt generation
});




}
/// @nodoc
class _$PluginWatchEvent_ReloadedCopyWithImpl<$Res>
    implements $PluginWatchEvent_ReloadedCopyWith<$Res> {
  _$PluginWatchEvent_ReloadedCopyWithImpl(this._self, this._then);

  final PluginWatchEvent_Reloaded _self;
  final $Res Function(PluginWatchEvent_Reloaded) _then;

/// Create a copy of PluginWatchEvent
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? generation = null,}) {
  return _then(PluginWatchEvent_Reloaded(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,generation: null == generation ? _self.generation : generation // ignore: cast_nullable_to_non_nullable
as BigInt,
  ));
}


}

/// @nodoc


class PluginWatchEvent_ReloadFailed extends PluginWatchEvent {
  const PluginWatchEvent_ReloadFailed({required this.id, required this.reason}): super._();
  

@override final  String id;
 final  String reason;

/// Create a copy of PluginWatchEvent
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginWatchEvent_ReloadFailedCopyWith<PluginWatchEvent_ReloadFailed> get copyWith => _$PluginWatchEvent_ReloadFailedCopyWithImpl<PluginWatchEvent_ReloadFailed>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginWatchEvent_ReloadFailed&&(identical(other.id, id) || other.id == id)&&(identical(other.reason, reason) || other.reason == reason));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,reason);
}

@override
String toString() {
    return 'PluginWatchEvent.reloadFailed(id: $id, reason: $reason)';
}


}

/// @nodoc
abstract mixin class $PluginWatchEvent_ReloadFailedCopyWith<$Res> implements $PluginWatchEventCopyWith<$Res> {
  factory $PluginWatchEvent_ReloadFailedCopyWith(PluginWatchEvent_ReloadFailed value, $Res Function(PluginWatchEvent_ReloadFailed) _then) = _$PluginWatchEvent_ReloadFailedCopyWithImpl;
@override @useResult
$Res call({
 String id, String reason
});




}
/// @nodoc
class _$PluginWatchEvent_ReloadFailedCopyWithImpl<$Res>
    implements $PluginWatchEvent_ReloadFailedCopyWith<$Res> {
  _$PluginWatchEvent_ReloadFailedCopyWithImpl(this._self, this._then);

  final PluginWatchEvent_ReloadFailed _self;
  final $Res Function(PluginWatchEvent_ReloadFailed) _then;

/// Create a copy of PluginWatchEvent
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? reason = null,}) {
  return _then(PluginWatchEvent_ReloadFailed(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,reason: null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class PluginWatchEvent_PermissionsChanged extends PluginWatchEvent {
  const PluginWatchEvent_PermissionsChanged({required this.id, required  List<String> pending}): _pending = pending,super._();
  

@override final  String id;
 final  List<String> _pending;
 List<String> get pending {
  if (_pending is EqualUnmodifiableListView) return _pending;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_pending);
}


/// Create a copy of PluginWatchEvent
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginWatchEvent_PermissionsChangedCopyWith<PluginWatchEvent_PermissionsChanged> get copyWith => _$PluginWatchEvent_PermissionsChangedCopyWithImpl<PluginWatchEvent_PermissionsChanged>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginWatchEvent_PermissionsChanged&&(identical(other.id, id) || other.id == id)&&const DeepCollectionEquality().equals(other.pending, _pending));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,const DeepCollectionEquality().hash(_pending));
}

@override
String toString() {
    return 'PluginWatchEvent.permissionsChanged(id: $id, pending: $pending)';
}


}

/// @nodoc
abstract mixin class $PluginWatchEvent_PermissionsChangedCopyWith<$Res> implements $PluginWatchEventCopyWith<$Res> {
  factory $PluginWatchEvent_PermissionsChangedCopyWith(PluginWatchEvent_PermissionsChanged value, $Res Function(PluginWatchEvent_PermissionsChanged) _then) = _$PluginWatchEvent_PermissionsChangedCopyWithImpl;
@override @useResult
$Res call({
 String id, List<String> pending
});




}
/// @nodoc
class _$PluginWatchEvent_PermissionsChangedCopyWithImpl<$Res>
    implements $PluginWatchEvent_PermissionsChangedCopyWith<$Res> {
  _$PluginWatchEvent_PermissionsChangedCopyWithImpl(this._self, this._then);

  final PluginWatchEvent_PermissionsChanged _self;
  final $Res Function(PluginWatchEvent_PermissionsChanged) _then;

/// Create a copy of PluginWatchEvent
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? pending = null,}) {
  return _then(PluginWatchEvent_PermissionsChanged(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,pending: null == pending ? _self._pending : pending // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}

/// @nodoc


class PluginWatchEvent_Toggled extends PluginWatchEvent {
  const PluginWatchEvent_Toggled({required this.id, required this.enabled}): super._();
  

@override final  String id;
 final  bool enabled;

/// Create a copy of PluginWatchEvent
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginWatchEvent_ToggledCopyWith<PluginWatchEvent_Toggled> get copyWith => _$PluginWatchEvent_ToggledCopyWithImpl<PluginWatchEvent_Toggled>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginWatchEvent_Toggled&&(identical(other.id, id) || other.id == id)&&(identical(other.enabled, enabled) || other.enabled == enabled));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,enabled);
}

@override
String toString() {
    return 'PluginWatchEvent.toggled(id: $id, enabled: $enabled)';
}


}

/// @nodoc
abstract mixin class $PluginWatchEvent_ToggledCopyWith<$Res> implements $PluginWatchEventCopyWith<$Res> {
  factory $PluginWatchEvent_ToggledCopyWith(PluginWatchEvent_Toggled value, $Res Function(PluginWatchEvent_Toggled) _then) = _$PluginWatchEvent_ToggledCopyWithImpl;
@override @useResult
$Res call({
 String id, bool enabled
});




}
/// @nodoc
class _$PluginWatchEvent_ToggledCopyWithImpl<$Res>
    implements $PluginWatchEvent_ToggledCopyWith<$Res> {
  _$PluginWatchEvent_ToggledCopyWithImpl(this._self, this._then);

  final PluginWatchEvent_Toggled _self;
  final $Res Function(PluginWatchEvent_Toggled) _then;

/// Create a copy of PluginWatchEvent
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? enabled = null,}) {
  return _then(PluginWatchEvent_Toggled(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,enabled: null == enabled ? _self.enabled : enabled // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class PluginWatchEvent_Removed extends PluginWatchEvent {
  const PluginWatchEvent_Removed({required this.id}): super._();
  

@override final  String id;

/// Create a copy of PluginWatchEvent
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PluginWatchEvent_RemovedCopyWith<PluginWatchEvent_Removed> get copyWith => _$PluginWatchEvent_RemovedCopyWithImpl<PluginWatchEvent_Removed>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PluginWatchEvent_Removed&&(identical(other.id, id) || other.id == id));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id);
}

@override
String toString() {
    return 'PluginWatchEvent.removed(id: $id)';
}


}

/// @nodoc
abstract mixin class $PluginWatchEvent_RemovedCopyWith<$Res> implements $PluginWatchEventCopyWith<$Res> {
  factory $PluginWatchEvent_RemovedCopyWith(PluginWatchEvent_Removed value, $Res Function(PluginWatchEvent_Removed) _then) = _$PluginWatchEvent_RemovedCopyWithImpl;
@override @useResult
$Res call({
 String id
});




}
/// @nodoc
class _$PluginWatchEvent_RemovedCopyWithImpl<$Res>
    implements $PluginWatchEvent_RemovedCopyWith<$Res> {
  _$PluginWatchEvent_RemovedCopyWithImpl(this._self, this._then);

  final PluginWatchEvent_Removed _self;
  final $Res Function(PluginWatchEvent_Removed) _then;

/// Create a copy of PluginWatchEvent
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,}) {
  return _then(PluginWatchEvent_Removed(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

// dart format on
