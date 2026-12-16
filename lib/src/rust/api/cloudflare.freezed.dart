// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'cloudflare.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$CloudflareAuth {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is CloudflareAuth);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'CloudflareAuth()';
}


}

/// @nodoc
class $CloudflareAuthCopyWith<$Res>  {
$CloudflareAuthCopyWith(CloudflareAuth _, $Res Function(CloudflareAuth) __);
}


/// Adds pattern-matching-related methods to [CloudflareAuth].
extension CloudflareAuthPatterns on CloudflareAuth {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( CloudflareAuth_None value)?  none,TResult Function( CloudflareAuth_Token value)?  token,TResult Function( CloudflareAuth_Service value)?  service,required TResult orElse(),}){
final _that = this;
switch (_that) {
case CloudflareAuth_None() when none != null:
return none(_that);case CloudflareAuth_Token() when token != null:
return token(_that);case CloudflareAuth_Service() when service != null:
return service(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( CloudflareAuth_None value)  none,required TResult Function( CloudflareAuth_Token value)  token,required TResult Function( CloudflareAuth_Service value)  service,}){
final _that = this;
switch (_that) {
case CloudflareAuth_None():
return none(_that);case CloudflareAuth_Token():
return token(_that);case CloudflareAuth_Service():
return service(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( CloudflareAuth_None value)?  none,TResult? Function( CloudflareAuth_Token value)?  token,TResult? Function( CloudflareAuth_Service value)?  service,}){
final _that = this;
switch (_that) {
case CloudflareAuth_None() when none != null:
return none(_that);case CloudflareAuth_Token() when token != null:
return token(_that);case CloudflareAuth_Service() when service != null:
return service(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function()?  none,TResult Function( String token)?  token,TResult Function( String id,  String secret)?  service,required TResult orElse(),}) {final _that = this;
switch (_that) {
case CloudflareAuth_None() when none != null:
return none();case CloudflareAuth_Token() when token != null:
return token(_that.token);case CloudflareAuth_Service() when service != null:
return service(_that.id,_that.secret);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function()  none,required TResult Function( String token)  token,required TResult Function( String id,  String secret)  service,}) {final _that = this;
switch (_that) {
case CloudflareAuth_None():
return none();case CloudflareAuth_Token():
return token(_that.token);case CloudflareAuth_Service():
return service(_that.id,_that.secret);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function()?  none,TResult? Function( String token)?  token,TResult? Function( String id,  String secret)?  service,}) {final _that = this;
switch (_that) {
case CloudflareAuth_None() when none != null:
return none();case CloudflareAuth_Token() when token != null:
return token(_that.token);case CloudflareAuth_Service() when service != null:
return service(_that.id,_that.secret);case _:
  return null;

}
}

}

/// @nodoc


class CloudflareAuth_None extends CloudflareAuth {
  const CloudflareAuth_None(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is CloudflareAuth_None);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'CloudflareAuth.none()';
}


}




/// @nodoc


class CloudflareAuth_Token extends CloudflareAuth {
  const CloudflareAuth_Token({required this.token}): super._();
  

 final  String token;

/// Create a copy of CloudflareAuth
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CloudflareAuth_TokenCopyWith<CloudflareAuth_Token> get copyWith => _$CloudflareAuth_TokenCopyWithImpl<CloudflareAuth_Token>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is CloudflareAuth_Token&&(identical(other.token, token) || other.token == token));
}


@override
int get hashCode {
    return Object.hash(runtimeType,token);
}

@override
String toString() {
    return 'CloudflareAuth.token(token: $token)';
}


}

/// @nodoc
abstract mixin class $CloudflareAuth_TokenCopyWith<$Res> implements $CloudflareAuthCopyWith<$Res> {
  factory $CloudflareAuth_TokenCopyWith(CloudflareAuth_Token value, $Res Function(CloudflareAuth_Token) _then) = _$CloudflareAuth_TokenCopyWithImpl;
@useResult
$Res call({
 String token
});




}
/// @nodoc
class _$CloudflareAuth_TokenCopyWithImpl<$Res>
    implements $CloudflareAuth_TokenCopyWith<$Res> {
  _$CloudflareAuth_TokenCopyWithImpl(this._self, this._then);

  final CloudflareAuth_Token _self;
  final $Res Function(CloudflareAuth_Token) _then;

/// Create a copy of CloudflareAuth
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? token = null,}) {
  return _then(CloudflareAuth_Token(
token: null == token ? _self.token : token // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class CloudflareAuth_Service extends CloudflareAuth {
  const CloudflareAuth_Service({required this.id, required this.secret}): super._();
  

 final  String id;
 final  String secret;

/// Create a copy of CloudflareAuth
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CloudflareAuth_ServiceCopyWith<CloudflareAuth_Service> get copyWith => _$CloudflareAuth_ServiceCopyWithImpl<CloudflareAuth_Service>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is CloudflareAuth_Service&&(identical(other.id, id) || other.id == id)&&(identical(other.secret, secret) || other.secret == secret));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,secret);
}

@override
String toString() {
    return 'CloudflareAuth.service(id: $id, secret: $secret)';
}


}

/// @nodoc
abstract mixin class $CloudflareAuth_ServiceCopyWith<$Res> implements $CloudflareAuthCopyWith<$Res> {
  factory $CloudflareAuth_ServiceCopyWith(CloudflareAuth_Service value, $Res Function(CloudflareAuth_Service) _then) = _$CloudflareAuth_ServiceCopyWithImpl;
@useResult
$Res call({
 String id, String secret
});




}
/// @nodoc
class _$CloudflareAuth_ServiceCopyWithImpl<$Res>
    implements $CloudflareAuth_ServiceCopyWith<$Res> {
  _$CloudflareAuth_ServiceCopyWithImpl(this._self, this._then);

  final CloudflareAuth_Service _self;
  final $Res Function(CloudflareAuth_Service) _then;

/// Create a copy of CloudflareAuth
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? id = null,Object? secret = null,}) {
  return _then(CloudflareAuth_Service(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,secret: null == secret ? _self.secret : secret // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc
mixin _$CloudflareBridgeError {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is CloudflareBridgeError);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'CloudflareBridgeError()';
}


}

/// @nodoc
class $CloudflareBridgeErrorCopyWith<$Res>  {
$CloudflareBridgeErrorCopyWith(CloudflareBridgeError _, $Res Function(CloudflareBridgeError) __);
}


/// Adds pattern-matching-related methods to [CloudflareBridgeError].
extension CloudflareBridgeErrorPatterns on CloudflareBridgeError {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( CloudflareBridgeError_LoginRequired value)?  loginRequired,TResult Function( CloudflareBridgeError_Denied value)?  denied,TResult Function( CloudflareBridgeError_InvalidCredential value)?  invalidCredential,TResult Function( CloudflareBridgeError_Upgrade value)?  upgrade,TResult Function( CloudflareBridgeError_LoginTimeout value)?  loginTimeout,TResult Function( CloudflareBridgeError_Transfer value)?  transfer,TResult Function( CloudflareBridgeError_LoginResponse value)?  loginResponse,TResult Function( CloudflareBridgeError_Metadata value)?  metadata,TResult Function( CloudflareBridgeError_InvalidUrl value)?  invalidUrl,TResult Function( CloudflareBridgeError_Transport value)?  transport,TResult Function( CloudflareBridgeError_Cancelled value)?  cancelled,TResult Function( CloudflareBridgeError_Closed value)?  closed,required TResult orElse(),}){
final _that = this;
switch (_that) {
case CloudflareBridgeError_LoginRequired() when loginRequired != null:
return loginRequired(_that);case CloudflareBridgeError_Denied() when denied != null:
return denied(_that);case CloudflareBridgeError_InvalidCredential() when invalidCredential != null:
return invalidCredential(_that);case CloudflareBridgeError_Upgrade() when upgrade != null:
return upgrade(_that);case CloudflareBridgeError_LoginTimeout() when loginTimeout != null:
return loginTimeout(_that);case CloudflareBridgeError_Transfer() when transfer != null:
return transfer(_that);case CloudflareBridgeError_LoginResponse() when loginResponse != null:
return loginResponse(_that);case CloudflareBridgeError_Metadata() when metadata != null:
return metadata(_that);case CloudflareBridgeError_InvalidUrl() when invalidUrl != null:
return invalidUrl(_that);case CloudflareBridgeError_Transport() when transport != null:
return transport(_that);case CloudflareBridgeError_Cancelled() when cancelled != null:
return cancelled(_that);case CloudflareBridgeError_Closed() when closed != null:
return closed(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( CloudflareBridgeError_LoginRequired value)  loginRequired,required TResult Function( CloudflareBridgeError_Denied value)  denied,required TResult Function( CloudflareBridgeError_InvalidCredential value)  invalidCredential,required TResult Function( CloudflareBridgeError_Upgrade value)  upgrade,required TResult Function( CloudflareBridgeError_LoginTimeout value)  loginTimeout,required TResult Function( CloudflareBridgeError_Transfer value)  transfer,required TResult Function( CloudflareBridgeError_LoginResponse value)  loginResponse,required TResult Function( CloudflareBridgeError_Metadata value)  metadata,required TResult Function( CloudflareBridgeError_InvalidUrl value)  invalidUrl,required TResult Function( CloudflareBridgeError_Transport value)  transport,required TResult Function( CloudflareBridgeError_Cancelled value)  cancelled,required TResult Function( CloudflareBridgeError_Closed value)  closed,}){
final _that = this;
switch (_that) {
case CloudflareBridgeError_LoginRequired():
return loginRequired(_that);case CloudflareBridgeError_Denied():
return denied(_that);case CloudflareBridgeError_InvalidCredential():
return invalidCredential(_that);case CloudflareBridgeError_Upgrade():
return upgrade(_that);case CloudflareBridgeError_LoginTimeout():
return loginTimeout(_that);case CloudflareBridgeError_Transfer():
return transfer(_that);case CloudflareBridgeError_LoginResponse():
return loginResponse(_that);case CloudflareBridgeError_Metadata():
return metadata(_that);case CloudflareBridgeError_InvalidUrl():
return invalidUrl(_that);case CloudflareBridgeError_Transport():
return transport(_that);case CloudflareBridgeError_Cancelled():
return cancelled(_that);case CloudflareBridgeError_Closed():
return closed(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( CloudflareBridgeError_LoginRequired value)?  loginRequired,TResult? Function( CloudflareBridgeError_Denied value)?  denied,TResult? Function( CloudflareBridgeError_InvalidCredential value)?  invalidCredential,TResult? Function( CloudflareBridgeError_Upgrade value)?  upgrade,TResult? Function( CloudflareBridgeError_LoginTimeout value)?  loginTimeout,TResult? Function( CloudflareBridgeError_Transfer value)?  transfer,TResult? Function( CloudflareBridgeError_LoginResponse value)?  loginResponse,TResult? Function( CloudflareBridgeError_Metadata value)?  metadata,TResult? Function( CloudflareBridgeError_InvalidUrl value)?  invalidUrl,TResult? Function( CloudflareBridgeError_Transport value)?  transport,TResult? Function( CloudflareBridgeError_Cancelled value)?  cancelled,TResult? Function( CloudflareBridgeError_Closed value)?  closed,}){
final _that = this;
switch (_that) {
case CloudflareBridgeError_LoginRequired() when loginRequired != null:
return loginRequired(_that);case CloudflareBridgeError_Denied() when denied != null:
return denied(_that);case CloudflareBridgeError_InvalidCredential() when invalidCredential != null:
return invalidCredential(_that);case CloudflareBridgeError_Upgrade() when upgrade != null:
return upgrade(_that);case CloudflareBridgeError_LoginTimeout() when loginTimeout != null:
return loginTimeout(_that);case CloudflareBridgeError_Transfer() when transfer != null:
return transfer(_that);case CloudflareBridgeError_LoginResponse() when loginResponse != null:
return loginResponse(_that);case CloudflareBridgeError_Metadata() when metadata != null:
return metadata(_that);case CloudflareBridgeError_InvalidUrl() when invalidUrl != null:
return invalidUrl(_that);case CloudflareBridgeError_Transport() when transport != null:
return transport(_that);case CloudflareBridgeError_Cancelled() when cancelled != null:
return cancelled(_that);case CloudflareBridgeError_Closed() when closed != null:
return closed(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function()?  loginRequired,TResult Function( String message)?  denied,TResult Function( String message)?  invalidCredential,TResult Function( int status,  String message)?  upgrade,TResult Function()?  loginTimeout,TResult Function( int status,  String message)?  transfer,TResult Function( String message)?  loginResponse,TResult Function( String message)?  metadata,TResult Function( String message)?  invalidUrl,TResult Function( String message)?  transport,TResult Function()?  cancelled,TResult Function()?  closed,required TResult orElse(),}) {final _that = this;
switch (_that) {
case CloudflareBridgeError_LoginRequired() when loginRequired != null:
return loginRequired();case CloudflareBridgeError_Denied() when denied != null:
return denied(_that.message);case CloudflareBridgeError_InvalidCredential() when invalidCredential != null:
return invalidCredential(_that.message);case CloudflareBridgeError_Upgrade() when upgrade != null:
return upgrade(_that.status,_that.message);case CloudflareBridgeError_LoginTimeout() when loginTimeout != null:
return loginTimeout();case CloudflareBridgeError_Transfer() when transfer != null:
return transfer(_that.status,_that.message);case CloudflareBridgeError_LoginResponse() when loginResponse != null:
return loginResponse(_that.message);case CloudflareBridgeError_Metadata() when metadata != null:
return metadata(_that.message);case CloudflareBridgeError_InvalidUrl() when invalidUrl != null:
return invalidUrl(_that.message);case CloudflareBridgeError_Transport() when transport != null:
return transport(_that.message);case CloudflareBridgeError_Cancelled() when cancelled != null:
return cancelled();case CloudflareBridgeError_Closed() when closed != null:
return closed();case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function()  loginRequired,required TResult Function( String message)  denied,required TResult Function( String message)  invalidCredential,required TResult Function( int status,  String message)  upgrade,required TResult Function()  loginTimeout,required TResult Function( int status,  String message)  transfer,required TResult Function( String message)  loginResponse,required TResult Function( String message)  metadata,required TResult Function( String message)  invalidUrl,required TResult Function( String message)  transport,required TResult Function()  cancelled,required TResult Function()  closed,}) {final _that = this;
switch (_that) {
case CloudflareBridgeError_LoginRequired():
return loginRequired();case CloudflareBridgeError_Denied():
return denied(_that.message);case CloudflareBridgeError_InvalidCredential():
return invalidCredential(_that.message);case CloudflareBridgeError_Upgrade():
return upgrade(_that.status,_that.message);case CloudflareBridgeError_LoginTimeout():
return loginTimeout();case CloudflareBridgeError_Transfer():
return transfer(_that.status,_that.message);case CloudflareBridgeError_LoginResponse():
return loginResponse(_that.message);case CloudflareBridgeError_Metadata():
return metadata(_that.message);case CloudflareBridgeError_InvalidUrl():
return invalidUrl(_that.message);case CloudflareBridgeError_Transport():
return transport(_that.message);case CloudflareBridgeError_Cancelled():
return cancelled();case CloudflareBridgeError_Closed():
return closed();}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function()?  loginRequired,TResult? Function( String message)?  denied,TResult? Function( String message)?  invalidCredential,TResult? Function( int status,  String message)?  upgrade,TResult? Function()?  loginTimeout,TResult? Function( int status,  String message)?  transfer,TResult? Function( String message)?  loginResponse,TResult? Function( String message)?  metadata,TResult? Function( String message)?  invalidUrl,TResult? Function( String message)?  transport,TResult? Function()?  cancelled,TResult? Function()?  closed,}) {final _that = this;
switch (_that) {
case CloudflareBridgeError_LoginRequired() when loginRequired != null:
return loginRequired();case CloudflareBridgeError_Denied() when denied != null:
return denied(_that.message);case CloudflareBridgeError_InvalidCredential() when invalidCredential != null:
return invalidCredential(_that.message);case CloudflareBridgeError_Upgrade() when upgrade != null:
return upgrade(_that.status,_that.message);case CloudflareBridgeError_LoginTimeout() when loginTimeout != null:
return loginTimeout();case CloudflareBridgeError_Transfer() when transfer != null:
return transfer(_that.status,_that.message);case CloudflareBridgeError_LoginResponse() when loginResponse != null:
return loginResponse(_that.message);case CloudflareBridgeError_Metadata() when metadata != null:
return metadata(_that.message);case CloudflareBridgeError_InvalidUrl() when invalidUrl != null:
return invalidUrl(_that.message);case CloudflareBridgeError_Transport() when transport != null:
return transport(_that.message);case CloudflareBridgeError_Cancelled() when cancelled != null:
return cancelled();case CloudflareBridgeError_Closed() when closed != null:
return closed();case _:
  return null;

}
}

}

/// @nodoc


class CloudflareBridgeError_LoginRequired extends CloudflareBridgeError {
  const CloudflareBridgeError_LoginRequired(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is CloudflareBridgeError_LoginRequired);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'CloudflareBridgeError.loginRequired()';
}


}




/// @nodoc


class CloudflareBridgeError_Denied extends CloudflareBridgeError {
  const CloudflareBridgeError_Denied({required this.message}): super._();
  

 final  String message;

/// Create a copy of CloudflareBridgeError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CloudflareBridgeError_DeniedCopyWith<CloudflareBridgeError_Denied> get copyWith => _$CloudflareBridgeError_DeniedCopyWithImpl<CloudflareBridgeError_Denied>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is CloudflareBridgeError_Denied&&(identical(other.message, message) || other.message == message));
}


@override
int get hashCode {
    return Object.hash(runtimeType,message);
}

@override
String toString() {
    return 'CloudflareBridgeError.denied(message: $message)';
}


}

/// @nodoc
abstract mixin class $CloudflareBridgeError_DeniedCopyWith<$Res> implements $CloudflareBridgeErrorCopyWith<$Res> {
  factory $CloudflareBridgeError_DeniedCopyWith(CloudflareBridgeError_Denied value, $Res Function(CloudflareBridgeError_Denied) _then) = _$CloudflareBridgeError_DeniedCopyWithImpl;
@useResult
$Res call({
 String message
});




}
/// @nodoc
class _$CloudflareBridgeError_DeniedCopyWithImpl<$Res>
    implements $CloudflareBridgeError_DeniedCopyWith<$Res> {
  _$CloudflareBridgeError_DeniedCopyWithImpl(this._self, this._then);

  final CloudflareBridgeError_Denied _self;
  final $Res Function(CloudflareBridgeError_Denied) _then;

/// Create a copy of CloudflareBridgeError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? message = null,}) {
  return _then(CloudflareBridgeError_Denied(
message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class CloudflareBridgeError_InvalidCredential extends CloudflareBridgeError {
  const CloudflareBridgeError_InvalidCredential({required this.message}): super._();
  

 final  String message;

/// Create a copy of CloudflareBridgeError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CloudflareBridgeError_InvalidCredentialCopyWith<CloudflareBridgeError_InvalidCredential> get copyWith => _$CloudflareBridgeError_InvalidCredentialCopyWithImpl<CloudflareBridgeError_InvalidCredential>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is CloudflareBridgeError_InvalidCredential&&(identical(other.message, message) || other.message == message));
}


@override
int get hashCode {
    return Object.hash(runtimeType,message);
}

@override
String toString() {
    return 'CloudflareBridgeError.invalidCredential(message: $message)';
}


}

/// @nodoc
abstract mixin class $CloudflareBridgeError_InvalidCredentialCopyWith<$Res> implements $CloudflareBridgeErrorCopyWith<$Res> {
  factory $CloudflareBridgeError_InvalidCredentialCopyWith(CloudflareBridgeError_InvalidCredential value, $Res Function(CloudflareBridgeError_InvalidCredential) _then) = _$CloudflareBridgeError_InvalidCredentialCopyWithImpl;
@useResult
$Res call({
 String message
});




}
/// @nodoc
class _$CloudflareBridgeError_InvalidCredentialCopyWithImpl<$Res>
    implements $CloudflareBridgeError_InvalidCredentialCopyWith<$Res> {
  _$CloudflareBridgeError_InvalidCredentialCopyWithImpl(this._self, this._then);

  final CloudflareBridgeError_InvalidCredential _self;
  final $Res Function(CloudflareBridgeError_InvalidCredential) _then;

/// Create a copy of CloudflareBridgeError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? message = null,}) {
  return _then(CloudflareBridgeError_InvalidCredential(
message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class CloudflareBridgeError_Upgrade extends CloudflareBridgeError {
  const CloudflareBridgeError_Upgrade({required this.status, required this.message}): super._();
  

 final  int status;
 final  String message;

/// Create a copy of CloudflareBridgeError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CloudflareBridgeError_UpgradeCopyWith<CloudflareBridgeError_Upgrade> get copyWith => _$CloudflareBridgeError_UpgradeCopyWithImpl<CloudflareBridgeError_Upgrade>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is CloudflareBridgeError_Upgrade&&(identical(other.status, status) || other.status == status)&&(identical(other.message, message) || other.message == message));
}


@override
int get hashCode {
    return Object.hash(runtimeType,status,message);
}

@override
String toString() {
    return 'CloudflareBridgeError.upgrade(status: $status, message: $message)';
}


}

/// @nodoc
abstract mixin class $CloudflareBridgeError_UpgradeCopyWith<$Res> implements $CloudflareBridgeErrorCopyWith<$Res> {
  factory $CloudflareBridgeError_UpgradeCopyWith(CloudflareBridgeError_Upgrade value, $Res Function(CloudflareBridgeError_Upgrade) _then) = _$CloudflareBridgeError_UpgradeCopyWithImpl;
@useResult
$Res call({
 int status, String message
});




}
/// @nodoc
class _$CloudflareBridgeError_UpgradeCopyWithImpl<$Res>
    implements $CloudflareBridgeError_UpgradeCopyWith<$Res> {
  _$CloudflareBridgeError_UpgradeCopyWithImpl(this._self, this._then);

  final CloudflareBridgeError_Upgrade _self;
  final $Res Function(CloudflareBridgeError_Upgrade) _then;

/// Create a copy of CloudflareBridgeError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? status = null,Object? message = null,}) {
  return _then(CloudflareBridgeError_Upgrade(
status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as int,message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class CloudflareBridgeError_LoginTimeout extends CloudflareBridgeError {
  const CloudflareBridgeError_LoginTimeout(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is CloudflareBridgeError_LoginTimeout);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'CloudflareBridgeError.loginTimeout()';
}


}




/// @nodoc


class CloudflareBridgeError_Transfer extends CloudflareBridgeError {
  const CloudflareBridgeError_Transfer({required this.status, required this.message}): super._();
  

 final  int status;
 final  String message;

/// Create a copy of CloudflareBridgeError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CloudflareBridgeError_TransferCopyWith<CloudflareBridgeError_Transfer> get copyWith => _$CloudflareBridgeError_TransferCopyWithImpl<CloudflareBridgeError_Transfer>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is CloudflareBridgeError_Transfer&&(identical(other.status, status) || other.status == status)&&(identical(other.message, message) || other.message == message));
}


@override
int get hashCode {
    return Object.hash(runtimeType,status,message);
}

@override
String toString() {
    return 'CloudflareBridgeError.transfer(status: $status, message: $message)';
}


}

/// @nodoc
abstract mixin class $CloudflareBridgeError_TransferCopyWith<$Res> implements $CloudflareBridgeErrorCopyWith<$Res> {
  factory $CloudflareBridgeError_TransferCopyWith(CloudflareBridgeError_Transfer value, $Res Function(CloudflareBridgeError_Transfer) _then) = _$CloudflareBridgeError_TransferCopyWithImpl;
@useResult
$Res call({
 int status, String message
});




}
/// @nodoc
class _$CloudflareBridgeError_TransferCopyWithImpl<$Res>
    implements $CloudflareBridgeError_TransferCopyWith<$Res> {
  _$CloudflareBridgeError_TransferCopyWithImpl(this._self, this._then);

  final CloudflareBridgeError_Transfer _self;
  final $Res Function(CloudflareBridgeError_Transfer) _then;

/// Create a copy of CloudflareBridgeError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? status = null,Object? message = null,}) {
  return _then(CloudflareBridgeError_Transfer(
status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as int,message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class CloudflareBridgeError_LoginResponse extends CloudflareBridgeError {
  const CloudflareBridgeError_LoginResponse({required this.message}): super._();
  

 final  String message;

/// Create a copy of CloudflareBridgeError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CloudflareBridgeError_LoginResponseCopyWith<CloudflareBridgeError_LoginResponse> get copyWith => _$CloudflareBridgeError_LoginResponseCopyWithImpl<CloudflareBridgeError_LoginResponse>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is CloudflareBridgeError_LoginResponse&&(identical(other.message, message) || other.message == message));
}


@override
int get hashCode {
    return Object.hash(runtimeType,message);
}

@override
String toString() {
    return 'CloudflareBridgeError.loginResponse(message: $message)';
}


}

/// @nodoc
abstract mixin class $CloudflareBridgeError_LoginResponseCopyWith<$Res> implements $CloudflareBridgeErrorCopyWith<$Res> {
  factory $CloudflareBridgeError_LoginResponseCopyWith(CloudflareBridgeError_LoginResponse value, $Res Function(CloudflareBridgeError_LoginResponse) _then) = _$CloudflareBridgeError_LoginResponseCopyWithImpl;
@useResult
$Res call({
 String message
});




}
/// @nodoc
class _$CloudflareBridgeError_LoginResponseCopyWithImpl<$Res>
    implements $CloudflareBridgeError_LoginResponseCopyWith<$Res> {
  _$CloudflareBridgeError_LoginResponseCopyWithImpl(this._self, this._then);

  final CloudflareBridgeError_LoginResponse _self;
  final $Res Function(CloudflareBridgeError_LoginResponse) _then;

/// Create a copy of CloudflareBridgeError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? message = null,}) {
  return _then(CloudflareBridgeError_LoginResponse(
message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class CloudflareBridgeError_Metadata extends CloudflareBridgeError {
  const CloudflareBridgeError_Metadata({required this.message}): super._();
  

 final  String message;

/// Create a copy of CloudflareBridgeError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CloudflareBridgeError_MetadataCopyWith<CloudflareBridgeError_Metadata> get copyWith => _$CloudflareBridgeError_MetadataCopyWithImpl<CloudflareBridgeError_Metadata>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is CloudflareBridgeError_Metadata&&(identical(other.message, message) || other.message == message));
}


@override
int get hashCode {
    return Object.hash(runtimeType,message);
}

@override
String toString() {
    return 'CloudflareBridgeError.metadata(message: $message)';
}


}

/// @nodoc
abstract mixin class $CloudflareBridgeError_MetadataCopyWith<$Res> implements $CloudflareBridgeErrorCopyWith<$Res> {
  factory $CloudflareBridgeError_MetadataCopyWith(CloudflareBridgeError_Metadata value, $Res Function(CloudflareBridgeError_Metadata) _then) = _$CloudflareBridgeError_MetadataCopyWithImpl;
@useResult
$Res call({
 String message
});




}
/// @nodoc
class _$CloudflareBridgeError_MetadataCopyWithImpl<$Res>
    implements $CloudflareBridgeError_MetadataCopyWith<$Res> {
  _$CloudflareBridgeError_MetadataCopyWithImpl(this._self, this._then);

  final CloudflareBridgeError_Metadata _self;
  final $Res Function(CloudflareBridgeError_Metadata) _then;

/// Create a copy of CloudflareBridgeError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? message = null,}) {
  return _then(CloudflareBridgeError_Metadata(
message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class CloudflareBridgeError_InvalidUrl extends CloudflareBridgeError {
  const CloudflareBridgeError_InvalidUrl({required this.message}): super._();
  

 final  String message;

/// Create a copy of CloudflareBridgeError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CloudflareBridgeError_InvalidUrlCopyWith<CloudflareBridgeError_InvalidUrl> get copyWith => _$CloudflareBridgeError_InvalidUrlCopyWithImpl<CloudflareBridgeError_InvalidUrl>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is CloudflareBridgeError_InvalidUrl&&(identical(other.message, message) || other.message == message));
}


@override
int get hashCode {
    return Object.hash(runtimeType,message);
}

@override
String toString() {
    return 'CloudflareBridgeError.invalidUrl(message: $message)';
}


}

/// @nodoc
abstract mixin class $CloudflareBridgeError_InvalidUrlCopyWith<$Res> implements $CloudflareBridgeErrorCopyWith<$Res> {
  factory $CloudflareBridgeError_InvalidUrlCopyWith(CloudflareBridgeError_InvalidUrl value, $Res Function(CloudflareBridgeError_InvalidUrl) _then) = _$CloudflareBridgeError_InvalidUrlCopyWithImpl;
@useResult
$Res call({
 String message
});




}
/// @nodoc
class _$CloudflareBridgeError_InvalidUrlCopyWithImpl<$Res>
    implements $CloudflareBridgeError_InvalidUrlCopyWith<$Res> {
  _$CloudflareBridgeError_InvalidUrlCopyWithImpl(this._self, this._then);

  final CloudflareBridgeError_InvalidUrl _self;
  final $Res Function(CloudflareBridgeError_InvalidUrl) _then;

/// Create a copy of CloudflareBridgeError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? message = null,}) {
  return _then(CloudflareBridgeError_InvalidUrl(
message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class CloudflareBridgeError_Transport extends CloudflareBridgeError {
  const CloudflareBridgeError_Transport({required this.message}): super._();
  

 final  String message;

/// Create a copy of CloudflareBridgeError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CloudflareBridgeError_TransportCopyWith<CloudflareBridgeError_Transport> get copyWith => _$CloudflareBridgeError_TransportCopyWithImpl<CloudflareBridgeError_Transport>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is CloudflareBridgeError_Transport&&(identical(other.message, message) || other.message == message));
}


@override
int get hashCode {
    return Object.hash(runtimeType,message);
}

@override
String toString() {
    return 'CloudflareBridgeError.transport(message: $message)';
}


}

/// @nodoc
abstract mixin class $CloudflareBridgeError_TransportCopyWith<$Res> implements $CloudflareBridgeErrorCopyWith<$Res> {
  factory $CloudflareBridgeError_TransportCopyWith(CloudflareBridgeError_Transport value, $Res Function(CloudflareBridgeError_Transport) _then) = _$CloudflareBridgeError_TransportCopyWithImpl;
@useResult
$Res call({
 String message
});




}
/// @nodoc
class _$CloudflareBridgeError_TransportCopyWithImpl<$Res>
    implements $CloudflareBridgeError_TransportCopyWith<$Res> {
  _$CloudflareBridgeError_TransportCopyWithImpl(this._self, this._then);

  final CloudflareBridgeError_Transport _self;
  final $Res Function(CloudflareBridgeError_Transport) _then;

/// Create a copy of CloudflareBridgeError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? message = null,}) {
  return _then(CloudflareBridgeError_Transport(
message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class CloudflareBridgeError_Cancelled extends CloudflareBridgeError {
  const CloudflareBridgeError_Cancelled(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is CloudflareBridgeError_Cancelled);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'CloudflareBridgeError.cancelled()';
}


}




/// @nodoc


class CloudflareBridgeError_Closed extends CloudflareBridgeError {
  const CloudflareBridgeError_Closed(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is CloudflareBridgeError_Closed);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'CloudflareBridgeError.closed()';
}


}




// dart format on
