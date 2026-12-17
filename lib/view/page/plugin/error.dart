import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/src/rust/api/plugin.dart' as ffi;

/// Formats a typed [ffi.PluginBridgeError] exhaustively without string matching.
String formatPluginBridgeError(ffi.PluginBridgeError error) => switch (error) {
  ffi.PluginBridgeError_NotInitialized() => l10n.pluginErrNotInitialized,
  ffi.PluginBridgeError_PackageTooLarge() => l10n.pluginErrPackageTooLarge,
  ffi.PluginBridgeError_InvalidArchive(:final detail) =>
    l10n.pluginErrInvalidArchive(detail),
  ffi.PluginBridgeError_UnsafePath(:final path) =>
    l10n.pluginErrUnsafePath(path),
  ffi.PluginBridgeError_DuplicateEntry(:final path) =>
    l10n.pluginErrDuplicateEntry(path),
  ffi.PluginBridgeError_MissingFile(:final name) =>
    l10n.pluginErrMissingFile(name),
  ffi.PluginBridgeError_InvalidManifest(:final detail) =>
    l10n.pluginErrInvalidManifest(detail),
  ffi.PluginBridgeError_UnsupportedKind(:final kind) =>
    l10n.pluginErrUnsupportedKind(kind),
  ffi.PluginBridgeError_UnsupportedApi(:final version) =>
    l10n.pluginErrUnsupportedApi(version.toString()),
  ffi.PluginBridgeError_BadSignature() => l10n.pluginErrBadSignature,
  ffi.PluginBridgeError_ReservedPublisher() => l10n.pluginErrReservedPublisher,
  ffi.PluginBridgeError_PublisherChanged() => l10n.pluginErrPublisherChanged,
  ffi.PluginBridgeError_IdMismatch(:final expected, :final actual) =>
    l10n.pluginErrIdMismatch(actual, expected),
  ffi.PluginBridgeError_CompileFailed(:final detail) =>
    l10n.pluginErrCompileFailed(detail),
  ffi.PluginBridgeError_NotFound(:final id) => l10n.pluginErrNotFound(id),
  ffi.PluginBridgeError_Disabled(:final id) => l10n.pluginErrDisabled(id),
  ffi.PluginBridgeError_UnknownMethod(:final method) =>
    l10n.pluginErrUnknownMethod(method),
  ffi.PluginBridgeError_InvalidArguments(:final detail) =>
    l10n.pluginErrInvalidArguments(detail),
  ffi.PluginBridgeError_PermissionDenied(:final permission) =>
    l10n.pluginErrPermissionDenied(permission),
  ffi.PluginBridgeError_AppError(:final code, :final message) =>
    message.isEmpty ? code : '$code: $message',
  ffi.PluginBridgeError_Trap(:final detail) => l10n.pluginErrTrap(detail),
  ffi.PluginBridgeError_DeadlineExceeded() => l10n.pluginErrDeadlineExceeded,
  ffi.PluginBridgeError_Cancelled() => l10n.pluginErrCancelled,
  ffi.PluginBridgeError_InvalidUiTree(:final detail) =>
    l10n.pluginErrInvalidUiTree(detail),
  ffi.PluginBridgeError_PermissionsChanged() =>
    l10n.pluginErrPermissionsChanged,
  ffi.PluginBridgeError_Superseded(:final id) => l10n.pluginErrSuperseded(id),
  ffi.PluginBridgeError_Io(:final detail) => l10n.pluginErrIo(detail),
};
