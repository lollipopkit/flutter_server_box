import 'dart:collection';

/// Redacts common credential assignments and bearer tokens before storing
/// shell commands inside the local in-memory audit buffer.
String redactAuditCommand(String raw, {int maxChars = 240}) {
  const quotedOrToken = r'(?:"(?:\\.|[^"\\])*"|\x27[^\x27]*\x27|[^\s]+)';
  const authVal =
      r'(?:\\"(?:\\.|[^"\\])*\\"|"(?:\\.|[^"\\])*"|\x27[^\x27]*\x27|[^\s"\x27]+)';
  final curlSegmentRe = RegExp(
    r'\bcurl\b(?:[^;|&"\x27\n]|"(?:\\.|[^"\\])*"|\x27[^\x27]*\x27)*',
    caseSensitive: false,
  );
  final curlCredRe = RegExp(
    r'((?:^|\s)(?:--user(?:\s+|=)|-[a-zA-Z]*u(?:\s+|=)?))' + quotedOrToken,
    caseSensitive: false,
  );
  var s = raw
      .trim()
      .replaceAllMapped(
        RegExp(
          r'(Authorization\s*:\s*(?:Bearer|Basic)\s+)' + authVal,
          caseSensitive: false,
        ),
        (m) => '${m[1]}<redacted>',
      )
      .replaceAllMapped(
        RegExp(r'([a-zA-Z][a-zA-Z0-9+.-]*://(?:[^:/\s@]+:)?)[^/\s]+(@)'),
        (m) => '${m[1]}<redacted>${m[2]}',
      )
      .replaceAllMapped(
        RegExp(r'(sshpass\s+-p\s*)' + quotedOrToken, caseSensitive: false),
        (m) => '${m[1]}<redacted>',
      )
      .replaceAllMapped(
        curlSegmentRe,
        (m) => m[0]!.replaceAllMapped(
          curlCredRe,
          (cm) => '${cm[1]}<redacted>',
        ),
      )
      .replaceAllMapped(
        RegExp(
          r'((?:password|passwd|passphrase|secret|token|api[_-]?key|signing[_-]?key)\s*[=:]\s*)' +
              quotedOrToken,
          caseSensitive: false,
        ),
        (m) => '${m[1]}<redacted>',
      )
      .replaceAllMapped(
        RegExp(
          r'(--(?:password|passphrase|token|secret|api-key)(?:\s+|=))' +
              quotedOrToken,
          caseSensitive: false,
        ),
        (m) => '${m[1]}<redacted>',
      )
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (s.length > maxChars) {
    s = '${s.substring(0, maxChars)}…';
  }
  return s;
}

/// Single remote or local command execution recorded for local audit review.
final class PluginExecAuditEntry {
  final DateTime timestamp;
  final String pluginId;
  final String serverId;
  final String kind;
  final String command;
  final int durationMs;
  final int? exitCode;
  final String? errorKind;

  const PluginExecAuditEntry({
    required this.timestamp,
    required this.pluginId,
    required this.serverId,
    required this.kind,
    required this.command,
    required this.durationMs,
    this.exitCode,
    this.errorKind,
  });

  Map<String, Object?> toJson() => {
    'ts': timestamp.toUtc().toIso8601String(),
    'pluginId': pluginId,
    'serverId': serverId,
    'kind': kind,
    'command': command,
    'durationMs': durationMs,
    'exitCode': ?exitCode,
    'errorKind': ?errorKind,
  };
}

/// Single plugin invocation summary recorded for runtime diagnostics.
final class PluginCallRecord {
  final DateTime timestamp;
  final String pluginId;
  final String? serverId;
  final String entryPoint;
  final int durationMs;
  final String? errorKind;
  final Map<String, int> hostCalls;

  const PluginCallRecord({
    required this.timestamp,
    required this.pluginId,
    required this.serverId,
    required this.entryPoint,
    required this.durationMs,
    this.errorKind,
    this.hostCalls = const {},
  });

  int get totalHostCalls => hostCalls.values.fold(0, (a, b) => a + b);

  Map<String, Object?> toJson() => {
    'ts': timestamp.toUtc().toIso8601String(),
    'pluginId': pluginId,
    'serverId': ?serverId,
    'entryPoint': entryPoint,
    'durationMs': durationMs,
    'errorKind': ?errorKind,
    if (hostCalls.isNotEmpty) 'hostCalls': hostCalls,
  };
}

/// Fixed-capacity per-plugin ring buffers backing both the command execution
/// audit view and the runtime diagnostics panel.
final class PluginDiagnostics {
  static const maxExecEntries = 100;
  static const maxCallEntries = 50;

  final Map<String, Queue<PluginExecAuditEntry>> _execByPlugin = {};
  final Map<String, Queue<PluginCallRecord>> _callsByPlugin = {};

  void recordExec({
    required String pluginId,
    required String serverId,
    required String kind,
    required String command,
    required int durationMs,
    int? exitCode,
    String? errorKind,
    DateTime? timestamp,
  }) {
    final queue = _execByPlugin.putIfAbsent(pluginId, Queue.new);
    if (queue.length >= maxExecEntries) {
      queue.removeFirst();
    }
    queue.addLast(
      PluginExecAuditEntry(
        timestamp: timestamp ?? DateTime.now(),
        pluginId: pluginId,
        serverId: serverId,
        kind: kind,
        command: redactAuditCommand(command),
        durationMs: durationMs < 0 ? 0 : durationMs,
        exitCode: exitCode,
        errorKind: errorKind,
      ),
    );
  }

  void recordCall({
    required String pluginId,
    required String? serverId,
    required String entryPoint,
    required int durationMs,
    String? errorKind,
    Map<String, int> hostCalls = const {},
    DateTime? timestamp,
  }) {
    final queue = _callsByPlugin.putIfAbsent(pluginId, Queue.new);
    if (queue.length >= maxCallEntries) {
      queue.removeFirst();
    }
    queue.addLast(
      PluginCallRecord(
        timestamp: timestamp ?? DateTime.now(),
        pluginId: pluginId,
        serverId: serverId,
        entryPoint: entryPoint,
        durationMs: durationMs < 0 ? 0 : durationMs,
        errorKind: errorKind,
        hostCalls: Map.unmodifiable(hostCalls),
      ),
    );
  }

  /// Most recent entries first.
  List<PluginExecAuditEntry> execAuditFor(String pluginId) {
    final q = _execByPlugin[pluginId];
    if (q == null || q.isEmpty) return const [];
    return q.toList(growable: false).reversed.toList(growable: false);
  }

  /// Most recent entries first.
  List<PluginCallRecord> callsFor(String pluginId) {
    final q = _callsByPlugin[pluginId];
    if (q == null || q.isEmpty) return const [];
    return q.toList(growable: false).reversed.toList(growable: false);
  }

  void clearFor(String pluginId) {
    _execByPlugin.remove(pluginId);
    _callsByPlugin.remove(pluginId);
  }
}
