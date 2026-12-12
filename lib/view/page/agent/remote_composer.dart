import 'dart:async';
import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:fl_pi_llm_ui/fl_pi_llm_ui.dart'
    show AttachButton, ComposerBox, ComposerButton, ComposerModelChip, ComposerThinkingChip, LlmPermissionMode, PermissionModeChip, llmL10n;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/server/monitor/monitor_agent.dart';
import 'package:server_box/data/provider/ai/remote_agent.dart';

const _unset = Object();

final _remoteComposerProvider = NotifierProvider.autoDispose
    .family<_RemoteComposerNotifier, _RemoteComposerStateData, Object>(
      _RemoteComposerNotifier.new,
    );

final class _RemoteComposerStateData {
  const _RemoteComposerStateData({
    this.sending = false,
    this.choices,
    this.files = const [],
    this.model,
    this.thinking,
    this.savingMode = false,
  });

  final bool sending;

  /// What the agent lets a task run with; null until read, or when it
  /// cannot say (an older agent).
  final MonitorAgentChoices? choices;

  /// Picked for the next message: files (paths), a model, a thinking level.
  final List<String> files;
  final MonitorAgentModel? model;
  final String? thinking;

  /// A mode is being saved: the next waits for it, so two picks cannot
  /// write over each other.
  final bool savingMode;

  _RemoteComposerStateData copyWith({
    bool? sending,
    Object? choices = _unset,
    List<String>? files,
    Object? model = _unset,
    Object? thinking = _unset,
    bool? savingMode,
  }) => _RemoteComposerStateData(
    sending: sending ?? this.sending,
    choices: identical(choices, _unset)
        ? this.choices
        : choices as MonitorAgentChoices?,
    files: files ?? this.files,
    model: identical(model, _unset) ? this.model : model as MonitorAgentModel?,
    thinking: identical(thinking, _unset) ? this.thinking : thinking as String?,
    savingMode: savingMode ?? this.savingMode,
  );
}

final class _RemoteComposerNotifier extends Notifier<_RemoteComposerStateData> {
  _RemoteComposerNotifier(this.key);

  final Object key;
  String? _activeServerId;
  var _choicesSeq = 0;

  @override
  _RemoteComposerStateData build() => const _RemoteComposerStateData();

  Future<void> loadChoices(String serverId, {bool reset = false}) async {
    _activeServerId = serverId;
    final seq = ++_choicesSeq;
    if (reset) {
      state = state.copyWith(choices: null, model: null, thinking: null);
    }
    try {
      final c = await RemoteAgentTasks.run(
        serverId,
        (client) => client.agentChoices(),
      );
      if (!ref.mounted || seq != _choicesSeq || _activeServerId != serverId) {
        return;
      }
      if (c != null) state = state.copyWith(choices: c);
    } catch (e) {
      Loggers.app.warning('Agent choices of $serverId', e);
    }
  }

  void setSavingMode(bool saving) => state = state.copyWith(savingMode: saving);
  void setModel(MonitorAgentModel model) => state = state.copyWith(model: model);
  void setSending(bool sending) => state = state.copyWith(sending: sending);
  void setThinking(String thinking) =>
      state = state.copyWith(thinking: thinking);

  void clearAfterSend() {
    state = state.copyWith(files: const [], model: null, thinking: null);
  }

  void removeFile(String file) {
    state = state.copyWith(files: [...state.files]..remove(file));
  }

  void addFiles(List<String> paths, int maxFiles) {
    state = state.copyWith(
      files: [...state.files, ...paths].take(maxFiles).toList(),
    );
  }
}

/// What [RemoteComposer] hands on: the words, the uploads made for them, a
/// model and thinking level when they were changed, and for a new task the
/// permission mode it runs in.
typedef RemoteMessage = ({
  String text,
  List<String> files,
  MonitorAgentModel? model,
  String? thinkingLevel,
  Set<String>? agentEndpoints,
});

/// The box a message to a server's Agent mode is written in — a reply to a
/// task, or the start of one: the chat composer's look, with the server's
/// models and thinking levels, and files uploaded to it as the message goes.
class RemoteComposer extends ConsumerStatefulWidget {
  const RemoteComposer({
    super.key,
    required this.serverId,
    required this.hint,
    required this.onSend,
    this.flow,
    this.blocked = false,
    this.onStop,
    this.expectedAgentEndpoints,
  });

  final String serverId;
  final String hint;

  /// The task replied to; null for a new one. Its model and thinking level
  /// are what is shown until others are picked.
  final MonitorAgentFlow? flow;

  /// Nothing can be written: what the task waits on is answered elsewhere.
  final bool blocked;

  /// Sends [RemoteMessage]; true when it went, and the box empties.
  final Future<bool> Function(RemoteMessage message) onSend;

  /// Where set, an empty box's button stops the task instead.
  final VoidCallback? onStop;

  /// Optional Monitor agent identity that owns [flow], preventing attachment
  /// uploads from landing on a replacement agent after a route edit.
  final Set<String>? expectedAgentEndpoints;

  @override
  ConsumerState<RemoteComposer> createState() => _RemoteComposerState();
}

class _RemoteComposerState extends ConsumerState<RemoteComposer> {
  final _stateKey = Object();
  final _text = TextEditingController();

  _RemoteComposerStateData get _st =>
      ref.read(_remoteComposerProvider(_stateKey));
  _RemoteComposerNotifier get _notifier =>
      ref.read(_remoteComposerProvider(_stateKey).notifier);

  /// A new task waits for the mode being saved: it starts in the one shown.
  bool _holdNewTask(_RemoteComposerStateData st) =>
      widget.flow == null && st.savingMode;

  /// As many files as one task takes at once (the agent's `MAX_PER_TASK`).
  static const _maxFiles = 10;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) unawaited(_notifier.loadChoices(widget.serverId));
    });
  }

  @override
  void didUpdateWidget(RemoteComposer old) {
    super.didUpdateWidget(old);
    if (old.serverId != widget.serverId) {
      Future.microtask(() {
        if (mounted) {
          unawaited(_notifier.loadChoices(widget.serverId, reset: true));
        }
      });
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  /// The model the next message goes to: picked, the task's, the machine's.
  MonitorAgentModel? _effectiveModel(_RemoteComposerStateData st) =>
      st.choices?.find(st.model ?? widget.flow?.model ?? st.choices?.model);

  String _effectiveThinking(_RemoteComposerStateData st) =>
      st.thinking ?? widget.flow?.thinkingLevel ?? st.choices?.thinkingLevel ?? 'off';

  /// The mode the server's new tasks start in: `bypass` only where the
  /// server allows it.
  static LlmPermissionMode _effectiveMode(({LlmPermissionMode defaultMode, bool bypassAllowed}) server) =>
      server.defaultMode == LlmPermissionMode.bypass && !server.bypassAllowed ? LlmPermissionMode.manual : server.defaultMode;

  /// Makes [mode] the one the server's new tasks start in, as its
  /// permissions page does.
  Future<void> _pickMode(LlmPermissionMode mode) async {
    final serverId = widget.serverId;
    if (!RemoteAgentTasks.hasServer(serverId) || _st.savingMode) return;
    _notifier.setSavingMode(true);
    try {
      await RemoteAgentTasks.run(serverId, (client) async {
        final view = await client.agentPermissions();
        final saved = await client.saveAgentPermissions(
          view.permissions.copyWith(defaultMode: mode),
        );
        RemoteAgentTasks.setDefaultMode(serverId, saved.permissions.mode);
      });
    } catch (e) {
      if (mounted) context.showErrSheet(e);
    } finally {
      if (mounted) _notifier.setSavingMode(false);
    }
  }

  Future<void> _pickModel() async {
    final st = _st;
    final choices = st.choices;
    if (choices == null || choices.models.isEmpty) return;
    final current = _effectiveModel(st);
    final picked = await context.showSheet<MonitorAgentModel>(
      title: llmL10n.model,
      childBuilder: (dialogContext) => SizedBox(
        width: 360,
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final m in choices.models)
              ListTile(
                dense: true,
                title: Text(m.label),
                subtitle: Text(m.provider),
                trailing: m.same(current) ? const Icon(Icons.check, size: 18) : null,
                onTap: () => dialogContext.pop(m),
              ),
          ],
        ),
      ),
    );
    if (picked != null && mounted) _notifier.setModel(picked);
  }

  Future<void> _send() async {
    final st = _st;
    final text = _text.text.trim();
    if ((text.isEmpty && st.files.isEmpty) ||
        !RemoteAgentTasks.hasServer(widget.serverId) ||
        st.sending ||
        widget.blocked ||
        _holdNewTask(st)) {
      return;
    }
    final files = st.files;
    final model = st.model;
    final thinking = st.thinking;
    _notifier.setSending(true);
    try {
      Set<String>? uploadAgentEndpoints;
      final List<String> ids;
      if (files.isEmpty) {
        ids = const <String>[];
      } else {
        final uploaded = await RemoteAgentTasks.run(
          widget.serverId,
          (client) async => [
            for (final f in files) await client.agentUpload(File(f)),
          ],
          expectedAgentEndpoints: widget.expectedAgentEndpoints,
          onAgentEndpoints: (eps) => uploadAgentEndpoints = eps,
          throwOnAgentSwitch: true,
        );
        if (uploaded == null) return;
        ids = uploaded;
      }
      final sent = await widget.onSend((
        text: text,
        files: ids,
        model: model != null && !model.same(widget.flow?.model) ? model : null,
        thinkingLevel: thinking,
        agentEndpoints: uploadAgentEndpoints ?? widget.expectedAgentEndpoints,
      ));
      if (sent && mounted) {
        _text.clear();
        _notifier.clearAfterSend();
      }
    } on RemoteAgentSwitchedException {
      if (mounted) Toast.show(context.l10n.agentRemoteGone);
    } catch (e) {
      Toast.show('$e');
    } finally {
      if (mounted) _notifier.setSending(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(_remoteComposerProvider(_stateKey));
    final scheme = Theme.of(context).colorScheme;
    final blocked = widget.blocked;
    final holdNewTask = _holdNewTask(st);
    final effectiveModel = _effectiveModel(st);
    final effectiveThinking = _effectiveThinking(st);
    return ListenableBuilder(
      listenable: Listenable.merge([_text, RemoteAgentTasks.modes]),
      builder: (context, _) {
        final empty = _text.text.isEmpty && st.files.isEmpty;
        // Only a new task takes a mode: a task keeps the one it began in.
        final server = widget.flow == null ? RemoteAgentTasks.modes.value[widget.serverId] : null;
        final mode = server == null ? null : _effectiveMode(server);
        return ComposerBox(
          controller: _text,
          enabled: !blocked,
          hint: widget.hint,
          onSubmit: () => unawaited(_send()),
          top: st.files.isEmpty && mode != LlmPermissionMode.bypass
              ? null
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (mode == LlmPermissionMode.bypass)
                      Padding(
                        padding: const EdgeInsets.only(left: 5, bottom: 5),
                        child: Row(
                          children: [
                            Icon(Icons.warning_amber_rounded, size: 15, color: scheme.error),
                            UIs.width7,
                            Expanded(
                              child: Text(
                                context.l10n.agentModeBypassWarn,
                                style: TextStyle(fontSize: 12, color: scheme.error),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (st.files.isNotEmpty)
                      Wrap(
                        spacing: 5,
                        children: [
                          for (final f in st.files)
                            InputChip(
                              label: Text(f.split(RegExp(r'[/\\]')).last, style: UIs.text12),
                              onDeleted: () => _notifier.removeFile(f),
                            ),
                        ],
                      ),
                  ],
                ),
          actions: [
            if (!blocked)
              AttachButton(onPicked: (paths) => _notifier.addFiles(paths, _maxFiles)),
            if (server != null && mode != null)
              PermissionModeChip(mode: mode, bypassAllowed: server.bypassAllowed, onPick: blocked || st.savingMode ? null : _pickMode),
            if (effectiveModel case final m?) Flexible(child: ComposerModelChip(name: m.label, onTap: blocked ? null : _pickModel)),
            if (effectiveModel?.reasoning ?? false)
              ComposerThinkingChip(
                level: effectiveThinking,
                levels: st.choices?.thinkingLevels ?? const [],
                onPick: _notifier.setThinking,
              ),
          ],
          button: st.sending
              ? const SizedBox(width: 32, height: 32, child: SizedLoading(20, padding: 6, builder: SizedLoading.circularBuilder))
              : widget.onStop != null && empty
              ? ComposerButton.stop(scheme, onTap: widget.onStop)
              : ComposerButton.send(scheme, onTap: blocked || holdNewTask ? null : () => unawaited(_send())),
        );
      },
    );
  }
}

