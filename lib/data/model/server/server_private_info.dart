import 'dart:convert';

import 'package:fl_lib/fl_lib.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:server_box/data/model/route/server_route.dart';
import 'package:server_box/data/model/server/custom.dart';
import 'package:server_box/data/model/server/system.dart';
import 'package:server_box/data/model/server/wol_cfg.dart';

export 'package:server_box/data/model/route/server_route.dart';
export 'package:server_box/data/model/server/transport.dart';

part 'server_private_info.freezed.dart';
part 'server_private_info.g.dart';

/// Server identity, metadata, and ordered connection [routes] (#2107).
///
/// Originally named `ServerPrivateInfo`; kept as `Spi` across the codebase.
@freezed
abstract class Spi with _$Spi {
  const Spi._();

  @JsonSerializable(includeIfNull: false, explicitToJson: true)
  const factory Spi({
    required String name,
    List<String>? tags,
    @Default(true) bool autoConnect,
    ServerCustom? custom,
    WakeOnLanCfg? wolCfg,

    /// It only applies to SSH terminal.
    Map<String, String>? envs,
    @Default('') @JsonKey(fromJson: Spi.parseId) String id,

    /// Custom system type (unix or windows). If set, skip auto-detection.
    @JsonKey(includeIfNull: false) SystemType? customSystemType,

    /// Disabled command types for this server.
    @JsonKey(includeIfNull: false) List<String>? disabledCmdTypes,

    /// Ordered destination nodes used to reach this server (#2107).
    @Default(<ServerRoute>[]) List<ServerRoute> routes,

    /// Per-server dial strategy override; null defers to the global setting.
    @JsonKey(
      includeIfNull: false,
      unknownEnumValue: JsonKey.nullForUndefinedEnumValue,
    )
    DialMode? dialMode,

    /// SSH session preferences independent of how the connection is routed
    /// (file transport and Mosh settings).
    @JsonKey(includeIfNull: false) SshUsage? sshUsage,
  }) = _Spi;

  factory Spi.fromJson(Map<String, dynamic> json) => _$SpiFromJson(json);

  /// Says *which* server without saying where it is or who logs into it.
  ///
  /// **This string ends up in places nobody chose.** Riverpod names a family
  /// provider by its argument's `toString`, and four providers are keyed by a
  /// whole [Spi] — so `Spi<user@host:port>` was quoted verbatim into an
  /// `UnmountedRefException` and uploaded with it, address, account and all.
  /// A `toString` is not a display string; `SpiRouteQuery.displayAddrOf` is,
  /// and the pages that want an address call it directly.
  ///
  /// [Redact.id] rather than the raw [id] so this reads as the same token the
  /// crumbs carry under `server` — a report can still be followed through one
  /// machine, which is all an identifier here is for.
  @override
  String toString() => 'Spi<${Redact.id(id)}>';

  /// Returns [id] when valid, or generates one when it is null or empty.
  static String parseId(Object? id) {
    if (id == null || id is! String || id.isEmpty) return ShortId.generate();
    return id;
  }
}

extension Spix on Spi {
  /// Json encode to string.
  String toJsonString() => json.encode(toJson());
}
