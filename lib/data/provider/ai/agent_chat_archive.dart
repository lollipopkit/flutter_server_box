import 'dart:convert';

import 'package:fl_pi_llm_ui/fl_pi_llm_ui.dart';
import 'package:server_box/data/provider/ai/agent_scope.dart';

/// An import that failed part-way, with what landed before it did.
///
/// Chats already written stay written — each chat's rollback is its own — so
/// the failure is not a reset, and the caller says how far it got rather than
/// leaving the user to find out by re-importing (which skips what landed,
/// making every count after that a mystery).
final class AgentChatImportPartial implements Exception {
  const AgentChatImportPartial(
    this.imported,
    this.skipped,
    this.cause,
    this.stackTrace,
  );

  /// Chats written and published before the one that failed.
  final int imported;

  /// Chats the plan had skipped as already here or duplicated.
  final int skipped;

  /// The failure the chat that did not land threw.
  final Object cause;

  /// The stack trace from [cause], before this wrapper was thrown.
  final StackTrace stackTrace;

  @override
  String toString() => 'AgentChatImportPartial(imported: $imported, '
      'skipped: $skipped, cause: $cause)';
}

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

  static const _validEntryTypes = {'message', 'custom', 'compaction'};

  static AgentChatDump? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final map = raw.cast<String, Object?>();
    final metaRaw = map['meta'];
    if (metaRaw is! Map) return null;
    final entriesRaw = map['entries'];
    if (entriesRaw is! List) return null;
    try {
      final meta = ChatMeta.fromJson(metaRaw.cast<String, Object?>());
      if (meta.id.trim().isEmpty) return null;
      if (meta.scope != null &&
          meta.scope!.startsWith('terminal:') &&
          AgentScope.terminalServerOf(meta) == null) {
        return null;
      }
      final entries = <Map<String, Object?>>[];
      for (final e in entriesRaw) {
        if (e is! Map) return null;
        final entry = e.cast<String, Object?>();
        final uid = entry['uid'];
        final type = entry['type'];
        if (uid is! String || uid.trim().isEmpty) return null;
        if (type is! String || !_validEntryTypes.contains(type)) return null;
        entries.add(entry);
      }
      final tip = map['tip'];
      if (tip != null && (tip is! String || tip.trim().isEmpty)) return null;
      return AgentChatDump(
        meta: meta,
        entries: entries,
        tip: tip as String?,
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
  static Future<List<AgentChatDump>> dump(
    Iterable<ChatMeta> chats, {
    Future<ChatExport> Function(String id)? exportSession,
  }) async {
    final readSession = exportSession ?? Chats.exportChat;
    final out = <AgentChatDump>[];
    for (final meta in chats) {
      final exported = await readSession(meta.id);
      out.add(AgentChatDump(meta: meta, entries: exported.entries, tip: exported.tip));
    }
    return out;
  }

  /// Renders a chat's active branch to Markdown from its persisted session
  /// export, without opening an LLM session or requiring a configured model.
  static Future<String> markdownOf(
    String id, {
    Future<ChatExport> Function(String id)? exportSession,
  }) async {
    final readSession = exportSession ?? Chats.exportChat;
    return markdownOfExport(await readSession(id));
  }

  /// Renders [exported]'s active branch (ending at [ChatExport.tip], or the
  /// last entry when no tip is set) using [Chats.toMarkdown].
  static String markdownOfExport(ChatExport exported) {
    final entries = exported.entries;
    if (entries.isEmpty) return '';
    final byUid = <String, Map<String, Object?>>{
      for (final e in entries)
        if (e['uid'] case final String uid when uid.isNotEmpty) uid: e,
    };
    final startUid = switch (exported.tip) {
      final tip? when byUid.containsKey(tip) => tip,
      _ => entries.last['uid'] as String?,
    };
    final branch = <LlmEntry>[];
    if (startUid != null && byUid.containsKey(startUid)) {
      final visited = <String>{};
      String? cursor = startUid;
      while (cursor != null && visited.add(cursor)) {
        final node = byUid[cursor];
        if (node == null) break;
        branch.add(LlmEntry(node));
        cursor = node['parent'] as String?;
      }
      return Chats.toMarkdown(branch.reversed.toList());
    }
    return Chats.toMarkdown([for (final e in entries) LlmEntry(e)]);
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

  /// Chats to write, and those whose id is already here (or duplicated earlier
  /// in the same archive).
  ///
  /// Existing and duplicate ids are skipped so an import does not merge into
  /// or replace a conversation.
  static AgentChatImportPlan plan(
    Iterable<AgentChatDump> chats, {
    required bool Function(String id) exists,
  }) {
    final seen = <String>{};
    final toImport = <AgentChatDump>[];
    final skipped = <AgentChatDump>[];
    for (final chat in chats) {
      final id = chat.meta.id;
      if (exists(id) || !seen.add(id)) {
        skipped.add(chat);
      } else {
        toImport.add(chat);
      }
    }
    return AgentChatImportPlan(toImport: toImport, skipped: skipped);
  }

  /// Writes each new chat's session before publishing its metadata, cleaning
  /// up the session database if import fails or produces orphan entries.
  /// Returns how many were imported and how many were skipped.
  static Future<({int imported, int skipped})> import(
    Iterable<AgentChatDump> chats, {
    bool Function(String id)? exists,
    void Function(ChatMeta meta)? putMeta,
    Future<({int added, Set<String> orphans})> Function(
      String id,
      List<Map<String, Object?>> entries, {
      String? tip,
    })?
    importSession,
    Future<void> Function(String id)? deleteSession,
  }) async {
    final decided = plan(
      chats,
      exists: exists ?? (id) => LlmStores.chat.fetch(id) != null,
    );
    final writeMeta = putMeta ?? LlmStores.chat.put;
    final writeSession = importSession ?? Chats.importChat;
    final removeSession =
        deleteSession ?? (id) async => (await Llm.runtime()).deleteSession(id);
    var imported = 0;
    for (final chat in decided.toImport) {
      // Not trashed: a file is something the user wants in the list.
      final meta = chat.meta.trashed ? chat.meta.copyWith(restore: true) : chat.meta;
      try {
        final result = await writeSession(meta.id, chat.entries, tip: chat.tip);
        if (result.orphans.isNotEmpty ||
            (chat.entries.isNotEmpty && result.added == 0)) {
          throw const FormatException('This file is not an Agent conversation export.');
        }
        writeMeta(meta);
        imported++;
      } catch (e, s) {
        try {
          await removeSession(meta.id);
        } catch (_) {}
        // Nothing had landed: the failure is the whole answer, as before.
        // Something had: it stays written, and the caller says how far the
        // import got instead of leaving the counts to be re-derived.
        if (imported == 0 && decided.skipped.isEmpty) rethrow;
        throw AgentChatImportPartial(imported, decided.skipped.length, e, s);
      }
    }
    return (imported: imported, skipped: decided.skipped.length);
  }
}
