import 'package:server_box/src/rust/api/plugin.dart' as ffi;

/// Formats a typed [ffi.PluginBridgeError] exhaustively without string matching.
String formatPluginBridgeError(ffi.PluginBridgeError error) => switch (error) {
  ffi.PluginBridgeError_NotInitialized() => 'Plugin runtime not initialized',
  ffi.PluginBridgeError_PackageTooLarge() => 'Package exceeds size limit',
  ffi.PluginBridgeError_InvalidArchive(:final detail) =>
    'Invalid archive: $detail',
  ffi.PluginBridgeError_UnsafePath(:final path) => 'Unsafe path: $path',
  ffi.PluginBridgeError_DuplicateEntry(:final path) =>
    'Duplicate archive entry: $path',
  ffi.PluginBridgeError_MissingFile(:final name) => 'Missing file: $name',
  ffi.PluginBridgeError_InvalidManifest(:final detail) =>
    'Invalid manifest: $detail',
  ffi.PluginBridgeError_UnsupportedKind(:final kind) =>
    'Unsupported kind: $kind',
  ffi.PluginBridgeError_UnsupportedApi(:final version) =>
    'Unsupported API version: $version',
  ffi.PluginBridgeError_BadSignature() => 'Invalid package signature',
  ffi.PluginBridgeError_ReservedPublisher() =>
    'Reserved publisher requires first-party signature',
  ffi.PluginBridgeError_PublisherChanged() =>
    'Signed plugin cannot be replaced by a different publisher',
  ffi.PluginBridgeError_IdMismatch(:final expected, :final actual) =>
    'Manifest id `$actual` does not match `$expected`',
  ffi.PluginBridgeError_CompileFailed(:final detail) =>
    'Compile failed: $detail',
  ffi.PluginBridgeError_NotFound(:final id) => 'Plugin not found: $id',
  ffi.PluginBridgeError_Disabled(:final id) => 'Plugin is disabled: $id',
  ffi.PluginBridgeError_UnknownMethod(:final method) =>
    'Unknown method: $method',
  ffi.PluginBridgeError_InvalidArguments(:final detail) =>
    'Invalid arguments: $detail',
  ffi.PluginBridgeError_PermissionDenied(:final permission) =>
    'Permission denied: $permission',
  ffi.PluginBridgeError_AppError(:final code, :final message) =>
    message.isEmpty ? code : '$code: $message',
  ffi.PluginBridgeError_Trap(:final detail) => 'Plugin trap: $detail',
  ffi.PluginBridgeError_DeadlineExceeded() => 'Execution timed out',
  ffi.PluginBridgeError_Cancelled() => 'Execution cancelled',
  ffi.PluginBridgeError_InvalidUiTree(:final detail) =>
    'Invalid UI tree: $detail',
  ffi.PluginBridgeError_PermissionsChanged() =>
    'Plugin permissions changed during review; please review again',
  ffi.PluginBridgeError_Superseded(:final id) =>
    'Plugin update was superseded by a newer change: $id',
  ffi.PluginBridgeError_Io(:final detail) => 'I/O error: $detail',
};
