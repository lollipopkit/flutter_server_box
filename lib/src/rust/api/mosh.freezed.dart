// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'mosh.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$MoshBridgeError {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is MoshBridgeError);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'MoshBridgeError()';
}


}

/// @nodoc
class $MoshBridgeErrorCopyWith<$Res>  {
$MoshBridgeErrorCopyWith(MoshBridgeError _, $Res Function(MoshBridgeError) __);
}


/// Adds pattern-matching-related methods to [MoshBridgeError].
extension MoshBridgeErrorPatterns on MoshBridgeError {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( MoshBridgeError_SessionClosed value)?  sessionClosed,TResult Function( MoshBridgeError_SendBufferFull value)?  sendBufferFull,TResult Function( MoshBridgeError_HandshakeTimeout value)?  handshakeTimeout,TResult Function( MoshBridgeError_InvalidConfig value)?  invalidConfig,TResult Function( MoshBridgeError_Other value)?  other,required TResult orElse(),}){
final _that = this;
switch (_that) {
case MoshBridgeError_SessionClosed() when sessionClosed != null:
return sessionClosed(_that);case MoshBridgeError_SendBufferFull() when sendBufferFull != null:
return sendBufferFull(_that);case MoshBridgeError_HandshakeTimeout() when handshakeTimeout != null:
return handshakeTimeout(_that);case MoshBridgeError_InvalidConfig() when invalidConfig != null:
return invalidConfig(_that);case MoshBridgeError_Other() when other != null:
return other(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( MoshBridgeError_SessionClosed value)  sessionClosed,required TResult Function( MoshBridgeError_SendBufferFull value)  sendBufferFull,required TResult Function( MoshBridgeError_HandshakeTimeout value)  handshakeTimeout,required TResult Function( MoshBridgeError_InvalidConfig value)  invalidConfig,required TResult Function( MoshBridgeError_Other value)  other,}){
final _that = this;
switch (_that) {
case MoshBridgeError_SessionClosed():
return sessionClosed(_that);case MoshBridgeError_SendBufferFull():
return sendBufferFull(_that);case MoshBridgeError_HandshakeTimeout():
return handshakeTimeout(_that);case MoshBridgeError_InvalidConfig():
return invalidConfig(_that);case MoshBridgeError_Other():
return other(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( MoshBridgeError_SessionClosed value)?  sessionClosed,TResult? Function( MoshBridgeError_SendBufferFull value)?  sendBufferFull,TResult? Function( MoshBridgeError_HandshakeTimeout value)?  handshakeTimeout,TResult? Function( MoshBridgeError_InvalidConfig value)?  invalidConfig,TResult? Function( MoshBridgeError_Other value)?  other,}){
final _that = this;
switch (_that) {
case MoshBridgeError_SessionClosed() when sessionClosed != null:
return sessionClosed(_that);case MoshBridgeError_SendBufferFull() when sendBufferFull != null:
return sendBufferFull(_that);case MoshBridgeError_HandshakeTimeout() when handshakeTimeout != null:
return handshakeTimeout(_that);case MoshBridgeError_InvalidConfig() when invalidConfig != null:
return invalidConfig(_that);case MoshBridgeError_Other() when other != null:
return other(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function()?  sessionClosed,TResult Function( String message)?  sendBufferFull,TResult Function( String message)?  handshakeTimeout,TResult Function( String message)?  invalidConfig,TResult Function( String message)?  other,required TResult orElse(),}) {final _that = this;
switch (_that) {
case MoshBridgeError_SessionClosed() when sessionClosed != null:
return sessionClosed();case MoshBridgeError_SendBufferFull() when sendBufferFull != null:
return sendBufferFull(_that.message);case MoshBridgeError_HandshakeTimeout() when handshakeTimeout != null:
return handshakeTimeout(_that.message);case MoshBridgeError_InvalidConfig() when invalidConfig != null:
return invalidConfig(_that.message);case MoshBridgeError_Other() when other != null:
return other(_that.message);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function()  sessionClosed,required TResult Function( String message)  sendBufferFull,required TResult Function( String message)  handshakeTimeout,required TResult Function( String message)  invalidConfig,required TResult Function( String message)  other,}) {final _that = this;
switch (_that) {
case MoshBridgeError_SessionClosed():
return sessionClosed();case MoshBridgeError_SendBufferFull():
return sendBufferFull(_that.message);case MoshBridgeError_HandshakeTimeout():
return handshakeTimeout(_that.message);case MoshBridgeError_InvalidConfig():
return invalidConfig(_that.message);case MoshBridgeError_Other():
return other(_that.message);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function()?  sessionClosed,TResult? Function( String message)?  sendBufferFull,TResult? Function( String message)?  handshakeTimeout,TResult? Function( String message)?  invalidConfig,TResult? Function( String message)?  other,}) {final _that = this;
switch (_that) {
case MoshBridgeError_SessionClosed() when sessionClosed != null:
return sessionClosed();case MoshBridgeError_SendBufferFull() when sendBufferFull != null:
return sendBufferFull(_that.message);case MoshBridgeError_HandshakeTimeout() when handshakeTimeout != null:
return handshakeTimeout(_that.message);case MoshBridgeError_InvalidConfig() when invalidConfig != null:
return invalidConfig(_that.message);case MoshBridgeError_Other() when other != null:
return other(_that.message);case _:
  return null;

}
}

}

/// @nodoc


class MoshBridgeError_SessionClosed extends MoshBridgeError {
  const MoshBridgeError_SessionClosed(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is MoshBridgeError_SessionClosed);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'MoshBridgeError.sessionClosed()';
}


}




/// @nodoc


class MoshBridgeError_SendBufferFull extends MoshBridgeError {
  const MoshBridgeError_SendBufferFull({required this.message}): super._();
  

 final  String message;

/// Create a copy of MoshBridgeError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MoshBridgeError_SendBufferFullCopyWith<MoshBridgeError_SendBufferFull> get copyWith => _$MoshBridgeError_SendBufferFullCopyWithImpl<MoshBridgeError_SendBufferFull>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is MoshBridgeError_SendBufferFull&&(identical(other.message, message) || other.message == message));
}


@override
int get hashCode {
    return Object.hash(runtimeType,message);
}

@override
String toString() {
    return 'MoshBridgeError.sendBufferFull(message: $message)';
}


}

/// @nodoc
abstract mixin class $MoshBridgeError_SendBufferFullCopyWith<$Res> implements $MoshBridgeErrorCopyWith<$Res> {
  factory $MoshBridgeError_SendBufferFullCopyWith(MoshBridgeError_SendBufferFull value, $Res Function(MoshBridgeError_SendBufferFull) _then) = _$MoshBridgeError_SendBufferFullCopyWithImpl;
@useResult
$Res call({
 String message
});




}
/// @nodoc
class _$MoshBridgeError_SendBufferFullCopyWithImpl<$Res>
    implements $MoshBridgeError_SendBufferFullCopyWith<$Res> {
  _$MoshBridgeError_SendBufferFullCopyWithImpl(this._self, this._then);

  final MoshBridgeError_SendBufferFull _self;
  final $Res Function(MoshBridgeError_SendBufferFull) _then;

/// Create a copy of MoshBridgeError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? message = null,}) {
  return _then(MoshBridgeError_SendBufferFull(
message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class MoshBridgeError_HandshakeTimeout extends MoshBridgeError {
  const MoshBridgeError_HandshakeTimeout({required this.message}): super._();
  

 final  String message;

/// Create a copy of MoshBridgeError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MoshBridgeError_HandshakeTimeoutCopyWith<MoshBridgeError_HandshakeTimeout> get copyWith => _$MoshBridgeError_HandshakeTimeoutCopyWithImpl<MoshBridgeError_HandshakeTimeout>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is MoshBridgeError_HandshakeTimeout&&(identical(other.message, message) || other.message == message));
}


@override
int get hashCode {
    return Object.hash(runtimeType,message);
}

@override
String toString() {
    return 'MoshBridgeError.handshakeTimeout(message: $message)';
}


}

/// @nodoc
abstract mixin class $MoshBridgeError_HandshakeTimeoutCopyWith<$Res> implements $MoshBridgeErrorCopyWith<$Res> {
  factory $MoshBridgeError_HandshakeTimeoutCopyWith(MoshBridgeError_HandshakeTimeout value, $Res Function(MoshBridgeError_HandshakeTimeout) _then) = _$MoshBridgeError_HandshakeTimeoutCopyWithImpl;
@useResult
$Res call({
 String message
});




}
/// @nodoc
class _$MoshBridgeError_HandshakeTimeoutCopyWithImpl<$Res>
    implements $MoshBridgeError_HandshakeTimeoutCopyWith<$Res> {
  _$MoshBridgeError_HandshakeTimeoutCopyWithImpl(this._self, this._then);

  final MoshBridgeError_HandshakeTimeout _self;
  final $Res Function(MoshBridgeError_HandshakeTimeout) _then;

/// Create a copy of MoshBridgeError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? message = null,}) {
  return _then(MoshBridgeError_HandshakeTimeout(
message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class MoshBridgeError_InvalidConfig extends MoshBridgeError {
  const MoshBridgeError_InvalidConfig({required this.message}): super._();
  

 final  String message;

/// Create a copy of MoshBridgeError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MoshBridgeError_InvalidConfigCopyWith<MoshBridgeError_InvalidConfig> get copyWith => _$MoshBridgeError_InvalidConfigCopyWithImpl<MoshBridgeError_InvalidConfig>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is MoshBridgeError_InvalidConfig&&(identical(other.message, message) || other.message == message));
}


@override
int get hashCode {
    return Object.hash(runtimeType,message);
}

@override
String toString() {
    return 'MoshBridgeError.invalidConfig(message: $message)';
}


}

/// @nodoc
abstract mixin class $MoshBridgeError_InvalidConfigCopyWith<$Res> implements $MoshBridgeErrorCopyWith<$Res> {
  factory $MoshBridgeError_InvalidConfigCopyWith(MoshBridgeError_InvalidConfig value, $Res Function(MoshBridgeError_InvalidConfig) _then) = _$MoshBridgeError_InvalidConfigCopyWithImpl;
@useResult
$Res call({
 String message
});




}
/// @nodoc
class _$MoshBridgeError_InvalidConfigCopyWithImpl<$Res>
    implements $MoshBridgeError_InvalidConfigCopyWith<$Res> {
  _$MoshBridgeError_InvalidConfigCopyWithImpl(this._self, this._then);

  final MoshBridgeError_InvalidConfig _self;
  final $Res Function(MoshBridgeError_InvalidConfig) _then;

/// Create a copy of MoshBridgeError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? message = null,}) {
  return _then(MoshBridgeError_InvalidConfig(
message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class MoshBridgeError_Other extends MoshBridgeError {
  const MoshBridgeError_Other({required this.message}): super._();
  

 final  String message;

/// Create a copy of MoshBridgeError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MoshBridgeError_OtherCopyWith<MoshBridgeError_Other> get copyWith => _$MoshBridgeError_OtherCopyWithImpl<MoshBridgeError_Other>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is MoshBridgeError_Other&&(identical(other.message, message) || other.message == message));
}


@override
int get hashCode {
    return Object.hash(runtimeType,message);
}

@override
String toString() {
    return 'MoshBridgeError.other(message: $message)';
}


}

/// @nodoc
abstract mixin class $MoshBridgeError_OtherCopyWith<$Res> implements $MoshBridgeErrorCopyWith<$Res> {
  factory $MoshBridgeError_OtherCopyWith(MoshBridgeError_Other value, $Res Function(MoshBridgeError_Other) _then) = _$MoshBridgeError_OtherCopyWithImpl;
@useResult
$Res call({
 String message
});




}
/// @nodoc
class _$MoshBridgeError_OtherCopyWithImpl<$Res>
    implements $MoshBridgeError_OtherCopyWith<$Res> {
  _$MoshBridgeError_OtherCopyWithImpl(this._self, this._then);

  final MoshBridgeError_Other _self;
  final $Res Function(MoshBridgeError_Other) _then;

/// Create a copy of MoshBridgeError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? message = null,}) {
  return _then(MoshBridgeError_Other(
message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc
mixin _$MoshBridgeEvent {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is MoshBridgeEvent);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'MoshBridgeEvent()';
}


}

/// @nodoc
class $MoshBridgeEventCopyWith<$Res>  {
$MoshBridgeEventCopyWith(MoshBridgeEvent _, $Res Function(MoshBridgeEvent) __);
}


/// Adds pattern-matching-related methods to [MoshBridgeEvent].
extension MoshBridgeEventPatterns on MoshBridgeEvent {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( MoshBridgeEvent_Output value)?  output,TResult Function( MoshBridgeEvent_Resize value)?  resize,TResult Function( MoshBridgeEvent_Prediction value)?  prediction,TResult Function( MoshBridgeEvent_Status value)?  status,TResult Function( MoshBridgeEvent_Closed value)?  closed,required TResult orElse(),}){
final _that = this;
switch (_that) {
case MoshBridgeEvent_Output() when output != null:
return output(_that);case MoshBridgeEvent_Resize() when resize != null:
return resize(_that);case MoshBridgeEvent_Prediction() when prediction != null:
return prediction(_that);case MoshBridgeEvent_Status() when status != null:
return status(_that);case MoshBridgeEvent_Closed() when closed != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( MoshBridgeEvent_Output value)  output,required TResult Function( MoshBridgeEvent_Resize value)  resize,required TResult Function( MoshBridgeEvent_Prediction value)  prediction,required TResult Function( MoshBridgeEvent_Status value)  status,required TResult Function( MoshBridgeEvent_Closed value)  closed,}){
final _that = this;
switch (_that) {
case MoshBridgeEvent_Output():
return output(_that);case MoshBridgeEvent_Resize():
return resize(_that);case MoshBridgeEvent_Prediction():
return prediction(_that);case MoshBridgeEvent_Status():
return status(_that);case MoshBridgeEvent_Closed():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( MoshBridgeEvent_Output value)?  output,TResult? Function( MoshBridgeEvent_Resize value)?  resize,TResult? Function( MoshBridgeEvent_Prediction value)?  prediction,TResult? Function( MoshBridgeEvent_Status value)?  status,TResult? Function( MoshBridgeEvent_Closed value)?  closed,}){
final _that = this;
switch (_that) {
case MoshBridgeEvent_Output() when output != null:
return output(_that);case MoshBridgeEvent_Resize() when resize != null:
return resize(_that);case MoshBridgeEvent_Prediction() when prediction != null:
return prediction(_that);case MoshBridgeEvent_Status() when status != null:
return status(_that);case MoshBridgeEvent_Closed() when closed != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( Uint8List data)?  output,TResult Function( int cols,  int rows)?  resize,TResult Function( MoshPredictionOverlay overlay)?  prediction,TResult Function( bool connected,  int? srttMs,  BigInt lastContactMs)?  status,TResult Function( bool remoteExit,  String? error)?  closed,required TResult orElse(),}) {final _that = this;
switch (_that) {
case MoshBridgeEvent_Output() when output != null:
return output(_that.data);case MoshBridgeEvent_Resize() when resize != null:
return resize(_that.cols,_that.rows);case MoshBridgeEvent_Prediction() when prediction != null:
return prediction(_that.overlay);case MoshBridgeEvent_Status() when status != null:
return status(_that.connected,_that.srttMs,_that.lastContactMs);case MoshBridgeEvent_Closed() when closed != null:
return closed(_that.remoteExit,_that.error);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( Uint8List data)  output,required TResult Function( int cols,  int rows)  resize,required TResult Function( MoshPredictionOverlay overlay)  prediction,required TResult Function( bool connected,  int? srttMs,  BigInt lastContactMs)  status,required TResult Function( bool remoteExit,  String? error)  closed,}) {final _that = this;
switch (_that) {
case MoshBridgeEvent_Output():
return output(_that.data);case MoshBridgeEvent_Resize():
return resize(_that.cols,_that.rows);case MoshBridgeEvent_Prediction():
return prediction(_that.overlay);case MoshBridgeEvent_Status():
return status(_that.connected,_that.srttMs,_that.lastContactMs);case MoshBridgeEvent_Closed():
return closed(_that.remoteExit,_that.error);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( Uint8List data)?  output,TResult? Function( int cols,  int rows)?  resize,TResult? Function( MoshPredictionOverlay overlay)?  prediction,TResult? Function( bool connected,  int? srttMs,  BigInt lastContactMs)?  status,TResult? Function( bool remoteExit,  String? error)?  closed,}) {final _that = this;
switch (_that) {
case MoshBridgeEvent_Output() when output != null:
return output(_that.data);case MoshBridgeEvent_Resize() when resize != null:
return resize(_that.cols,_that.rows);case MoshBridgeEvent_Prediction() when prediction != null:
return prediction(_that.overlay);case MoshBridgeEvent_Status() when status != null:
return status(_that.connected,_that.srttMs,_that.lastContactMs);case MoshBridgeEvent_Closed() when closed != null:
return closed(_that.remoteExit,_that.error);case _:
  return null;

}
}

}

/// @nodoc


class MoshBridgeEvent_Output extends MoshBridgeEvent {
  const MoshBridgeEvent_Output({required this.data}): super._();
  

 final  Uint8List data;

/// Create a copy of MoshBridgeEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MoshBridgeEvent_OutputCopyWith<MoshBridgeEvent_Output> get copyWith => _$MoshBridgeEvent_OutputCopyWithImpl<MoshBridgeEvent_Output>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is MoshBridgeEvent_Output&&const DeepCollectionEquality().equals(other.data, data));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(data));
}

@override
String toString() {
    return 'MoshBridgeEvent.output(data: $data)';
}


}

/// @nodoc
abstract mixin class $MoshBridgeEvent_OutputCopyWith<$Res> implements $MoshBridgeEventCopyWith<$Res> {
  factory $MoshBridgeEvent_OutputCopyWith(MoshBridgeEvent_Output value, $Res Function(MoshBridgeEvent_Output) _then) = _$MoshBridgeEvent_OutputCopyWithImpl;
@useResult
$Res call({
 Uint8List data
});




}
/// @nodoc
class _$MoshBridgeEvent_OutputCopyWithImpl<$Res>
    implements $MoshBridgeEvent_OutputCopyWith<$Res> {
  _$MoshBridgeEvent_OutputCopyWithImpl(this._self, this._then);

  final MoshBridgeEvent_Output _self;
  final $Res Function(MoshBridgeEvent_Output) _then;

/// Create a copy of MoshBridgeEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? data = null,}) {
  return _then(MoshBridgeEvent_Output(
data: null == data ? _self.data : data // ignore: cast_nullable_to_non_nullable
as Uint8List,
  ));
}


}

/// @nodoc


class MoshBridgeEvent_Resize extends MoshBridgeEvent {
  const MoshBridgeEvent_Resize({required this.cols, required this.rows}): super._();
  

 final  int cols;
 final  int rows;

/// Create a copy of MoshBridgeEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MoshBridgeEvent_ResizeCopyWith<MoshBridgeEvent_Resize> get copyWith => _$MoshBridgeEvent_ResizeCopyWithImpl<MoshBridgeEvent_Resize>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is MoshBridgeEvent_Resize&&(identical(other.cols, cols) || other.cols == cols)&&(identical(other.rows, rows) || other.rows == rows));
}


@override
int get hashCode {
    return Object.hash(runtimeType,cols,rows);
}

@override
String toString() {
    return 'MoshBridgeEvent.resize(cols: $cols, rows: $rows)';
}


}

/// @nodoc
abstract mixin class $MoshBridgeEvent_ResizeCopyWith<$Res> implements $MoshBridgeEventCopyWith<$Res> {
  factory $MoshBridgeEvent_ResizeCopyWith(MoshBridgeEvent_Resize value, $Res Function(MoshBridgeEvent_Resize) _then) = _$MoshBridgeEvent_ResizeCopyWithImpl;
@useResult
$Res call({
 int cols, int rows
});




}
/// @nodoc
class _$MoshBridgeEvent_ResizeCopyWithImpl<$Res>
    implements $MoshBridgeEvent_ResizeCopyWith<$Res> {
  _$MoshBridgeEvent_ResizeCopyWithImpl(this._self, this._then);

  final MoshBridgeEvent_Resize _self;
  final $Res Function(MoshBridgeEvent_Resize) _then;

/// Create a copy of MoshBridgeEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? cols = null,Object? rows = null,}) {
  return _then(MoshBridgeEvent_Resize(
cols: null == cols ? _self.cols : cols // ignore: cast_nullable_to_non_nullable
as int,rows: null == rows ? _self.rows : rows // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc


class MoshBridgeEvent_Prediction extends MoshBridgeEvent {
  const MoshBridgeEvent_Prediction({required this.overlay}): super._();
  

 final  MoshPredictionOverlay overlay;

/// Create a copy of MoshBridgeEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MoshBridgeEvent_PredictionCopyWith<MoshBridgeEvent_Prediction> get copyWith => _$MoshBridgeEvent_PredictionCopyWithImpl<MoshBridgeEvent_Prediction>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is MoshBridgeEvent_Prediction&&(identical(other.overlay, overlay) || other.overlay == overlay));
}


@override
int get hashCode {
    return Object.hash(runtimeType,overlay);
}

@override
String toString() {
    return 'MoshBridgeEvent.prediction(overlay: $overlay)';
}


}

/// @nodoc
abstract mixin class $MoshBridgeEvent_PredictionCopyWith<$Res> implements $MoshBridgeEventCopyWith<$Res> {
  factory $MoshBridgeEvent_PredictionCopyWith(MoshBridgeEvent_Prediction value, $Res Function(MoshBridgeEvent_Prediction) _then) = _$MoshBridgeEvent_PredictionCopyWithImpl;
@useResult
$Res call({
 MoshPredictionOverlay overlay
});




}
/// @nodoc
class _$MoshBridgeEvent_PredictionCopyWithImpl<$Res>
    implements $MoshBridgeEvent_PredictionCopyWith<$Res> {
  _$MoshBridgeEvent_PredictionCopyWithImpl(this._self, this._then);

  final MoshBridgeEvent_Prediction _self;
  final $Res Function(MoshBridgeEvent_Prediction) _then;

/// Create a copy of MoshBridgeEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? overlay = null,}) {
  return _then(MoshBridgeEvent_Prediction(
overlay: null == overlay ? _self.overlay : overlay // ignore: cast_nullable_to_non_nullable
as MoshPredictionOverlay,
  ));
}


}

/// @nodoc


class MoshBridgeEvent_Status extends MoshBridgeEvent {
  const MoshBridgeEvent_Status({required this.connected, this.srttMs, required this.lastContactMs}): super._();
  

 final  bool connected;
 final  int? srttMs;
 final  BigInt lastContactMs;

/// Create a copy of MoshBridgeEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MoshBridgeEvent_StatusCopyWith<MoshBridgeEvent_Status> get copyWith => _$MoshBridgeEvent_StatusCopyWithImpl<MoshBridgeEvent_Status>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is MoshBridgeEvent_Status&&(identical(other.connected, connected) || other.connected == connected)&&(identical(other.srttMs, srttMs) || other.srttMs == srttMs)&&(identical(other.lastContactMs, lastContactMs) || other.lastContactMs == lastContactMs));
}


@override
int get hashCode {
    return Object.hash(runtimeType,connected,srttMs,lastContactMs);
}

@override
String toString() {
    return 'MoshBridgeEvent.status(connected: $connected, srttMs: $srttMs, lastContactMs: $lastContactMs)';
}


}

/// @nodoc
abstract mixin class $MoshBridgeEvent_StatusCopyWith<$Res> implements $MoshBridgeEventCopyWith<$Res> {
  factory $MoshBridgeEvent_StatusCopyWith(MoshBridgeEvent_Status value, $Res Function(MoshBridgeEvent_Status) _then) = _$MoshBridgeEvent_StatusCopyWithImpl;
@useResult
$Res call({
 bool connected, int? srttMs, BigInt lastContactMs
});




}
/// @nodoc
class _$MoshBridgeEvent_StatusCopyWithImpl<$Res>
    implements $MoshBridgeEvent_StatusCopyWith<$Res> {
  _$MoshBridgeEvent_StatusCopyWithImpl(this._self, this._then);

  final MoshBridgeEvent_Status _self;
  final $Res Function(MoshBridgeEvent_Status) _then;

/// Create a copy of MoshBridgeEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? connected = null,Object? srttMs = freezed,Object? lastContactMs = null,}) {
  return _then(MoshBridgeEvent_Status(
connected: null == connected ? _self.connected : connected // ignore: cast_nullable_to_non_nullable
as bool,srttMs: freezed == srttMs ? _self.srttMs : srttMs // ignore: cast_nullable_to_non_nullable
as int?,lastContactMs: null == lastContactMs ? _self.lastContactMs : lastContactMs // ignore: cast_nullable_to_non_nullable
as BigInt,
  ));
}


}

/// @nodoc


class MoshBridgeEvent_Closed extends MoshBridgeEvent {
  const MoshBridgeEvent_Closed({required this.remoteExit, this.error}): super._();
  

 final  bool remoteExit;
 final  String? error;

/// Create a copy of MoshBridgeEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MoshBridgeEvent_ClosedCopyWith<MoshBridgeEvent_Closed> get copyWith => _$MoshBridgeEvent_ClosedCopyWithImpl<MoshBridgeEvent_Closed>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is MoshBridgeEvent_Closed&&(identical(other.remoteExit, remoteExit) || other.remoteExit == remoteExit)&&(identical(other.error, error) || other.error == error));
}


@override
int get hashCode {
    return Object.hash(runtimeType,remoteExit,error);
}

@override
String toString() {
    return 'MoshBridgeEvent.closed(remoteExit: $remoteExit, error: $error)';
}


}

/// @nodoc
abstract mixin class $MoshBridgeEvent_ClosedCopyWith<$Res> implements $MoshBridgeEventCopyWith<$Res> {
  factory $MoshBridgeEvent_ClosedCopyWith(MoshBridgeEvent_Closed value, $Res Function(MoshBridgeEvent_Closed) _then) = _$MoshBridgeEvent_ClosedCopyWithImpl;
@useResult
$Res call({
 bool remoteExit, String? error
});




}
/// @nodoc
class _$MoshBridgeEvent_ClosedCopyWithImpl<$Res>
    implements $MoshBridgeEvent_ClosedCopyWith<$Res> {
  _$MoshBridgeEvent_ClosedCopyWithImpl(this._self, this._then);

  final MoshBridgeEvent_Closed _self;
  final $Res Function(MoshBridgeEvent_Closed) _then;

/// Create a copy of MoshBridgeEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? remoteExit = null,Object? error = freezed,}) {
  return _then(MoshBridgeEvent_Closed(
remoteExit: null == remoteExit ? _self.remoteExit : remoteExit // ignore: cast_nullable_to_non_nullable
as bool,error: freezed == error ? _self.error : error // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

// dart format on
