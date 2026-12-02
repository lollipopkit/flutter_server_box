import 'dart:convert';

import 'package:fl_pi_llm_ui/fl_pi_llm_ui.dart';

/// One chat in an Agent conversation file: its [ChatMeta] (including [ChatMeta.scope])
/// and the session [Chats.exportChat] returns.
final class AgentChatDump {
  const AgentChatDump({
    required this.meta,
    required this.entries,
    this.tip,
  });

  final ChatMeta meta;
  final List<Map<String, Object?>> entries;
  final String? tip;

  Map<String, Object?> toJson() => {
    'meta': meta.toJson(),
    'entries': entries,
    'tip': ?tip,
  };

  static AgentChatDump? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final map = raw.cast<String, Object?>();
    final metaRaw = map['meta'];
    if (metaRaw is! Map) return null;
    try {
      return AgentChatDump(
        meta: ChatMeta.fromJson(metaRaw.cast<String, Object?>()),
        entries: [
          for (final e in map['entries'] as List? ?? const [])
            if (e is Map) e.cast<String, Object?>(),
        ],
        tip: map['tip'] as String?,
      );
    } catch (_) {
      return null;
    }
  }
}

/// What [plan] decided for a file: chats this device does not have, and
/// those whose id is already here and are left alone.
final class AgentChatImportPlan {
  const AgentChatImportPlan({required this.toImport, required this.skipped});

  final List<AgentChatDump> toImport;
  final List<AgentChatDump> skipped;
}

/// A file of this device's Agent chats, in the shape [Chats.exportChat] uses
/// for one session, plus each chat's metadata so an import keeps its scope.
///
/// The format is `serverbox.agent.chats` version 1. A chat whose id already
/// exists is skipped — nothing is merged or overwritten.
abstract final class AgentChatArchive {
  static const format = 'serverbox.agent.chats';
  static const version = 1;

  /// Every local chat, every scope, as [Chats.exportChat] plus its metadata.
  static Future<List<AgentChatDump>> dump(Iterable<ChatMeta> chats) async {
    final out = <AgentChatDump>[];
    for (final meta in chats) {
      final exported = await Chats.exportChat(meta.id);
      out.add(AgentChatDump(meta: meta, entries: exported.entries, tip: exported.tip));
    }
    return out;
  }

  static Map<String, Object?> encode(List<AgentChatDump> chats) => {
    'format': format,
    'version': version,
    'chats': [for (final c in chats) c.toJson()],
  };

  static String encodePretty(List<AgentChatDump> chats) =>
      const JsonEncoder.withIndent('  ').convert(encode(chats));

  /// The chats in [raw], or a [FormatException] if it is not this file.
  static List<AgentChatDump> decode(Object? raw) {
    if (raw is String) {
      try {
        raw = jsonDecode(raw);
      } on FormatException {
        throw const FormatException('This file is not an Agent conversation export.');
      }
    }
    if (raw is! Map) {
      throw const FormatException('This file is not an Agent conversation export.');
    }
    final map = raw.cast<String, Object?>();
    if (map['format'] != format) {
      throw const FormatException('This file is not an Agent conversation export.');
    }
    final ver = map['version'];
    if (ver is! int || ver != version) {
      throw const FormatException('This file is not an Agent conversation export.');
    }
    final chats = map['chats'];
    if (chats is! List) {
      throw const FormatException('This file is not an Agent conversation export.');
    }
    final out = <AgentChatDump>[];
    for (final item in chats) {
      final dump = AgentChatDump.fromJson(item);
      if (dump == null) {
        throw const FormatException('This file is not an Agent conversation export.');
      }
      out.add(dump);
    }
    return out;
  }

  /// Chats to write, and those whose id is already here.
  ///
  /// Existing ids are skipped so an import does not merge into or replace a
  /// conversation the user already has.
  static AgentChatImportPlan plan(
    Iterable<AgentChatDump> chats, {
    required bool Function(String id) exists,
  }) {
    final toImport = <AgentChatDump>[];
    final skipped = <AgentChatDump>[];
    for (final chat in chats) {
      if (exists(chat.meta.id)) {
        skipped.add(chat);
      } else {
        toImport.add(chat);
      }
    }
    return AgentChatImportPlan(toImport: toImport, skipped: skipped);
  }

  /// Writes each new chat's metadata and session. Returns how many were
  /// imported and how many already existed.
  static Future<({int imported, int skipped})> import(
    Iterable<AgentChatDump> chats, {
    bool Function(String id)? exists,
  }) async {
    final decided = plan(
      chats,
      exists: exists ?? (id) => LlmStores.chat.fetch(id) != null,
    );
    for (final chat in decided.toImport) {
      // Not trashed: a file is something the user wants in the list.
      final meta = chat.meta.trashed ? chat.meta.copyWith(restore: true) : chat.meta;
      LlmStores.chat.put(meta);
      await Chats.importChat(meta.id, chat.entries, tip: chat.tip);
    }
    return (imported: decided.toImport.length, skipped: decided.skipped.length);
  }
}
