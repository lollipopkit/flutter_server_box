import 'dart:async';
import 'dart:convert';

import 'package:fl_pi_llm_ui/fl_pi_llm_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/provider/app_container.dart';
import 'package:server_box/data/provider/plugin/plugins.dart';
import 'package:server_box/src/rust/api/digest.dart' as digest_ffi;
import 'package:server_box/src/rust/api/plugin.dart' as ffi;
import 'package:server_box/view/agent/tools.dart';
import 'package:server_box/view/page/plugin/error.dart';

/// Dynamically exposes enabled Wasm plugins' `api` exports as AI Agent tools.
///
/// Re-evaluated whenever [Chats.reconfigureSoon] runs (triggered on plugin
/// install, hot reload, toggle, or removal).
abstract final class PluginAgentTools {
  static const groupName = 'plugins';

  static List<ToolFunc> get all {
    final container = AppContainer.maybeContainer;
    if (container == null) return const [];
    final plugins = container.read(pluginsProvider).asData?.value.plugins;
    if (plugins == null || plugins.isEmpty) return const [];
    return buildForPlugins(plugins);
  }

  /// Pure builder for unit testing and live lookup.
  static List<ToolFunc> buildForPlugins(List<ffi.PluginInfo> plugins) {
    final tools = <ToolFunc>[];
    final seenNames = <String>{};
    for (final plugin in plugins) {
      if (!plugin.enabled) continue;
      for (final method in plugin.methods) {
        if (method.kind != ffi.PluginExportKind.api) continue;
        final toolName = makeToolName(plugin.id, method.name);
        if (!seenNames.add(toolName)) continue;
        tools.add(PluginAgentTool(
          plugin: plugin,
          method: method,
          toolName: toolName,
        ));
      }
    }
    return tools;
  }

  /// Produces a collision-resistant valid LLM tool identifier
  /// (`^[a-zA-Z0-9_-]{1,64}$`), preserving the publisher/name boundary with `__`
  /// so `pub_a.b` and `pub.a_b` never collide.
  static String makeToolName(String pluginId, String method) {
    final parts = pluginId.split('.');
    final idPart = parts.join('__');
    final raw = 'plugin_${idPart}__$method'
        .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    if (raw.length <= 64) return raw;
    final tag = _shortHash('$pluginId::$method');
    return '${raw.substring(0, 55)}_$tag';
  }

  static String _shortHash(String input) {
    final utf8Bytes = utf8.encode(input);
    try {
      return digest_ffi.blake3Hex(data: utf8Bytes).substring(0, 8);
    } catch (_) {
      var h = 0x811c9dc5;
      for (final b in utf8Bytes) {
        h ^= b;
        h = (h * 0x01000193) & 0xffffffff;
      }
      return h.toRadixString(16).padLeft(8, '0');
    }
  }
}

final class PluginAgentTool extends ToolFunc {
  final ffi.PluginInfo plugin;
  final ffi.PluginMethodInfo method;

  PluginAgentTool({
    required this.plugin,
    required this.method,
    required String toolName,
  }) : super(
         name: toolName,
         parametersSchema: _buildSchema(method),
       );

  /// Every property declares an explicit JSON Schema `type` so strict model
  /// APIs (Gemini, Vertex AI, OpenAI) accept the tool definition without 400s.
  static Map<String, Object?> _buildSchema(ffi.PluginMethodInfo method) => {
    'type': 'object',
    'properties': {
      'server_id': const {
        'type': 'string',
        'description':
            'Optional ServerBox server ID to bind host calls (status/exec) to. '
            'Omit when not targeting a specific server.',
      },
      for (final param in method.params)
        param: {
          'type': 'string',
          'description':
              'Plugin parameter `$param` (string, or JSON literal for numbers/booleans/objects).',
        },
    },
  };

  @override
  String get description {
    final perms = plugin.approvedPermissions.isEmpty
        ? 'none'
        : plugin.approvedPermissions.join(', ');
    return 'Invoke `${method.name}` on installed plugin "${plugin.title}" '
        '(${plugin.id} v${plugin.version}, approved permissions: $perms).';
  }

  @override
  String get l10nName => '${plugin.title} · ${method.name}';

  @override
  String get group => PluginAgentTools.groupName;

  @override
  String get groupLabel => l10n.plugins;

  @override
  IconData get groupIcon => Icons.extension_outlined;

  @override
  IconData get icon => Icons.extension_outlined;

  @override
  bool get allowAlways => false;

  /// Plugins with `root` or `process` can run arbitrary scripts outside the
  /// Agent's static shell command classifier, so they require explicit danger
  /// approval. All other plugin calls may write persistent KV or reach network
  /// and therefore default to [LlmEffect.change].
  @override
  LlmEffect effect(Map<String, Object?> args) {
    final perms = plugin.approvedPermissions;
    if (perms.contains('root') || perms.contains('process')) {
      return LlmEffect.danger;
    }
    return LlmEffect.change;
  }

  @override
  String summary(Map<String, Object?> args) {
    final server = args['server_id'];
    final target = server is String && server.isNotEmpty
        ? '${plugin.title}.${method.name} @ $server'
        : '${plugin.title}.${method.name}';
    final paramPairs = <String>[
      for (final p in method.params)
        if (args.containsKey(p)) '$p=${_clipValue(args[p])}',
    ];
    if (paramPairs.isEmpty) return target;
    return '$target (${paramPairs.join(', ')})';
  }

  static String _clipValue(Object? v) {
    final s = v is String ? v : jsonEncode(v);
    return s.length <= 48 ? s : '${s.substring(0, 45)}...';
  }

  static Object? _coerceArg(Object? raw) {
    if (raw is! String) return raw;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return raw;
    // Allow callers passing typed JSON literals through the string schema.
    if (trimmed == 'true' ||
        trimmed == 'false' ||
        trimmed == 'null' ||
        trimmed.startsWith('{') ||
        trimmed.startsWith('[') ||
        num.tryParse(trimmed) != null) {
      try {
        return jsonDecode(trimmed);
      } catch (_) {}
    }
    return raw;
  }

  @override
  Future<LlmToolResult> run(Map<String, Object?> args, ToolCtx ctx) {
    final container = AppContainer.container;
    final svc = container.read(pluginServiceProvider);
    final rawServer = args['server_id'];
    final serverId = rawServer is String && rawServer.trim().isNotEmpty
        ? rawServer.trim()
        : null;
    final callArgs = <String, Object?>{
      for (final param in method.params)
        if (args.containsKey(param)) param: _coerceArg(args[param]),
    };

    return AgentTools.cancellable(ctx.cancel, () async {
      try {
        final raw = await svc.invoke(
          container: container,
          pluginId: plugin.id,
          kind: ffi.PluginExportKind.api,
          method: method.name,
          args: callArgs,
          serverId: serverId,
        );
        return LlmToolResult.text(raw, details: {'plugin': plugin.id});
      } on ffi.PluginBridgeError catch (e) {
        throw LlmException(formatPluginBridgeError(e));
      }
    });
  }
}
