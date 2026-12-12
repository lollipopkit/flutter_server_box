import 'dart:convert';

import 'package:fl_lib/fl_lib.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:server_box/data/model/route/legacy_spi.dart';
import 'package:server_box/data/model/server/private_key_info.dart';
import 'package:server_box/data/model/server/snippet.dart';

part 'backup.g.dart';

/// The first backup format, kept for reading only.
///
/// The app writes [BackupV2]; this exists so a file from a build old enough to
/// have written it can still be restored. It carries one timestamp for the
/// whole file rather than one per record, which is why a merge here can only
/// take or leave each store whole.
///
/// TODO: remove with [_diyDecrypt], the v1 branch of `BackupReader`,
/// `BackupV1Restore`, and `test/fixtures/backup/`'s v1 file once no supported
/// install can still hold a v1 backup.
@JsonSerializable()
class BackupV1 {
  // backup format version
  final int version;
  final String date;
  final List<LegacySpiData> spis;
  final List<Snippet> snippets;
  final List<PrivateKeyInfo> keys;
  final Map<String, dynamic> container;
  final Map<String, dynamic> history;
  final int? lastModTime;
  final Map<String, dynamic>? settings;

  const BackupV1({
    required this.version,
    required this.date,
    required this.spis,
    required this.snippets,
    required this.keys,
    required this.container,
    required this.history,
    required this.settings,
    this.lastModTime,
  });

  factory BackupV1.fromJson(Map<String, dynamic> json) =>
      _$BackupV1FromJson(json);

  Map<String, dynamic> toJson() => _$BackupV1ToJson(this);

  factory BackupV1.fromJsonString(String raw) => BackupV1.fromJson(
    Map<String, dynamic>.from(json.decode(_diyDecrypt(raw)) as Map),
  );
}

String _diyDecrypt(String raw) {
  try {
    final list = json.decode(raw) as List;
    final sb = StringBuffer();
    for (final e in list) {
      sb.writeCharCode(((e as num).toInt() - 1) ~/ 2);
    }
    return sb.toString();
  } catch (e, trace) {
    Loggers.app.warning('Backup decrypt failed', e, trace);
    rethrow;
  }
}
