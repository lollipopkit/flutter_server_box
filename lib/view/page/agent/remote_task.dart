import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:fl_pi_llm_ui/fl_pi_llm_ui.dart'
    show LlmEntry, StreamingReply, StreamingView, ThreadBlock, ThreadBlockView, ReplyBlock, SummaryBlock, UserBlock, threadBlocks;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/app/error.dart';
import 'package:server_box/data/model/server/monitor/monitor_agent.dart';
import 'package:server_box/data/provider/ai/agent_scope.dart';
import 'package:server_box/data/provider/ai/remote_agent.dart';
import 'package:server_box/view/page/agent/remote_composer.dart';

const _unset = Object();

final _remoteTaskProvider = NotifierProvider.autoDispose
    .family<_RemoteTaskNotifier, _RemoteTaskState, RemoteTaskRef>(
      _RemoteTaskNotifier.new,
    );

final class _RemoteTaskState {
  const _RemoteTaskState({
    this.flow,
    this.entries = const [],
    this.pending,
    this.streaming,
    this.output = const [],
    this.error,
    this.loading = true,
    this.agentEndpoints,
  });

  final MonitorAgentFlow? flow;
  final List<LlmEntry> entries;
  final MonitorAgentPending? pending;
  final StreamingReply? streaming;

  /// The running command's last lines.
  final List<String> output;
  final Object? error;
  final bool loading;

  /// Normalized endpoint identities of the Monitor agent that supplied this
  /// task, used to prevent replies or control actions from going to a
  /// replacement agent after an in-place route edit.
  final Set<String>? agentEndpoints;

  _RemoteTaskState copyWith({
    Object? flow = _unset,
    List<LlmEntry>? entries,
    Object? pending = _unset,
    Object? streaming = _unset,
    List<String>? output,
    Object? error = _unset,
    bool? loading,
    Object? agentEndpoints = _unset,
  }) => _RemoteTaskState(
    flow: identical(flow, _unset) ? this.flow : flow as MonitorAgentFlow?,
    entries: entries ?? this.entries,
    pending: identical(pending, _unset)
        ? this.pending
        : pending as MonitorAgentPending?,
    streaming: identical(streaming, _unset)
        ? this.streaming
        : streaming as StreamingReply?,
    output: output ?? this.output,
    error: identical(error, _unset) ? this.error : error,
    loading: loading ?? this.loading,
    agentEndpoints: identical(agentEndpoints, _unset)
        ? this.agentEndpoints
        : agentEndpoints as Set<String>?,
  );
}

final class _RemoteTaskNotifier extends Notifier<_RemoteTaskState> {
  _RemoteTaskNotifier(this.task);

  final RemoteTaskRef task;
  StreamSubscription<MonitorAgentEvent>? _events;
  int _loadSeq = 0;
  int _eventSeq = 0;
  int _pendingSeq = 0;

  static const _outputLines = 40;

  @override
  _RemoteTaskState build() {
    RemoteAgentTasks.follow();
    _events = RemoteAgentTasks.events(task.serverId).listen(_onEvent);
    ref.onDispose(() {
      unawaited(_events?.cancel());
      _events = null;
      RemoteAgentTasks.unfollow();
    });
    final initialAgentEndpoints =
        RemoteAgentTasks.selectedAgentEndpointsFor(task) ??
        RemoteAgentTasks.agentEndpointsOf(task.serverId);
    Future.microtask(load);
    return _RemoteTaskState(agentEndpoints: initialAgentEndpoints);
  }

  Future<void> load() async {
    if (!RemoteAgentTasks.hasServer(task.serverId)) return;
    final loadSeq = ++_loadSeq;
    final eventSeq = _eventSeq;
    final pendingSeq = _pendingSeq;
    final expectedEndpoints = state.agentEndpoints;
    Set<String>? answeredEndpoints;
    try {
      final d = await RemoteAgentTasks.run(
        task.serverId,
        (client) => client.agentFlow(task.flowId),
        expectedAgentEndpoints: expectedEndpoints,
        onAgentEndpoints: (eps) => answeredEndpoints = eps,
        throwOnAgentSwitch: expectedEndpoints != null,
      );
      if (d == null || !ref.mounted || loadSeq != _loadSeq) return;
      if (_eventSeq != eventSeq && !state.loading) return;
      state = state.copyWith(
        flow: d.flow,
        entries: d.entries,
        pending: _pendingSeq == pendingSeq ? d.pending : _unset,
        output: d.output?.lines ?? const [],
        error: null,
        loading: false,
        agentEndpoints: state.agentEndpoints ?? answeredEndpoints,
      );
    } catch (e) {
      if (!ref.mounted || loadSeq != _loadSeq) return;
      state = state.copyWith(error: e, loading: false);
    }
  }

  void clearPending() {
    _eventSeq++;
    _pendingSeq++;
    state = state.copyWith(pending: null);
  }

  void setFlow(MonitorAgentFlow flow) {
    _eventSeq++;
    state = state.copyWith(flow: flow);
  }

  void _onEvent(MonitorAgentEvent e) {
    if (!ref.mounted) return;
    if (e is MonitorAgentResyncEvent) {
      unawaited(load());
      return;
    }
    final id = switch (e) {
      MonitorAgentFlowEvent(:final flow) => flow.id,
      MonitorAgentRemovedEvent(:final id) => id,
      MonitorAgentPendingEvent(:final id) => id,
      MonitorAgentOutputEvent(:final id) => id,
      MonitorAgentPiEvent(:final id) => id,
      MonitorAgentResyncEvent() => null,
    };
    if (id != task.flowId) return;
    switch (e) {
      case MonitorAgentFlowEvent(:final flow):
        _eventSeq++;
        state = state.copyWith(
          flow: flow,
          streaming: !flow.status.active ? null : _unset,
        );
      case MonitorAgentPendingEvent(:final pending):
        _eventSeq++;
        _pendingSeq++;
        state = state.copyWith(pending: pending);
      case MonitorAgentOutputEvent(:final lines):
        _eventSeq++;
        final merged = [...state.output, ...lines];
        state = state.copyWith(
          output: merged.length > _outputLines
              ? merged.sublist(merged.length - _outputLines)
              : merged,
        );
      case MonitorAgentPiEvent(:final event):
        _eventSeq++;
        _onPiEvent(event);
      case MonitorAgentRemovedEvent() || MonitorAgentResyncEvent():
        break;
    }
  }

  static Object? _roleOf(Object? message) => message is Map ? message['role'] : null;

  /// The session's events, as `fl_pi_llm` reports them.
  void _onPiEvent(Map<String, dynamic> e) {
    switch (e['type']) {
      case 'message_start' when _roleOf(e['message']) == 'assistant':
        state = state.copyWith(streaming: const StreamingReply());
      case 'message_update':
        final rawUpdate = e['event'];
        final u = rawUpdate is Map ? rawUpdate : const <Object?, Object?>{};
        final rawDelta = u['delta'];
        final delta = rawDelta is String ? rawDelta : '';
        final s = state.streaming ?? const StreamingReply();
        final next = switch (u['type']) {
          'text_delta' => s.copyWith(text: s.text + delta),
          'thinking_delta' => s.copyWith(thinking: s.thinking + delta),
          _ => s,
        };
        state = state.copyWith(streaming: next);
      case 'message_end':
        state = state.copyWith(streaming: null);
      case 'entry_added':
        if (e['entry'] case final Map<String, dynamic> raw when raw['id'] is String) {
          final entry = LlmEntry(raw);
          final entries = [...state.entries.where((x) => x.id != entry.id), entry]
            ..sort((a, b) => a.seq.compareTo(b.seq));
          // A command's result is in: its live output is done with.
          state = state.copyWith(
            entries: entries,
            output: entry.message?.role == 'toolResult' ? const [] : null,
          );
        }
    }
  }
}

/// A task of a server's monitor agent, opened in the Agent's pane: its
/// conversation as the agent keeps it, followed live, what it waits on, and a
/// line to say more. It runs on that server; nothing of it is kept here.
class RemoteTaskView extends ConsumerWidget {
  const RemoteTaskView({super.key, required this.task, this.header});

  final RemoteTaskRef task;

  /// The pane's header for [title] with these actions; null for none.
  final Widget Function(String title, List<BarAction> actions)? header;

  String _say(BuildContext context, Object e) => switch (e) {
    MonitorHttpErr(type: MonitorHttpErrType.notFound) ||
    RemoteAgentSwitchedException() => context.l10n.agentRemoteGone,
    _ => '$e',
  };

  Future<void> _guard(
    BuildContext context,
    WidgetRef ref,
    Future<void> Function() fn,
  ) async {
    try {
      await fn();
    } on MonitorHttpErr catch (e) {
      // Answered meanwhile, elsewhere: what it waits on now is the thing to show.
      if (e.type == MonitorHttpErrType.conflict && context.mounted) {
        unawaited(ref.read(_remoteTaskProvider(task).notifier).load());
      }
      if (context.mounted) Toast.show(_say(context, e));
    } catch (e) {
      if (context.mounted) Toast.show(_say(context, e));
    }
  }

  Future<void> _answer(
    BuildContext context,
    WidgetRef ref,
    MonitorAgentAnswer answer,
  ) async {
    final st = ref.read(_remoteTaskProvider(task));
    final pending = st.pending;
    final expectedAgent = st.agentEndpoints;
    if (pending == null || !RemoteAgentTasks.hasServer(task.serverId)) return;
    if (expectedAgent == null) {
      if (context.mounted) Toast.show(context.l10n.agentRemoteGone);
      return;
    }
    await _guard(context, ref, () async {
      final answered = await RemoteAgentTasks.run(
        task.serverId,
        (client) async {
          await client.agentAnswer(task.flowId, pending.id, answer);
          return true;
        },
        expectedAgentEndpoints: expectedAgent,
        throwOnAgentSwitch: true,
      );
      if (answered == true && context.mounted) {
        ref.read(_remoteTaskProvider(task).notifier).clearPending();
      }
    });
  }

  String get _server => RemoteAgentTasks.servers().firstWhereOrNull((s) => s.id == task.serverId)?.name ?? '';

  // -------------------------------------------------------------------- build

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final st = ref.watch(_remoteTaskProvider(task));
    final flow = st.flow;
    final actions = [
      BarAction(
        icon: Icons.add,
        label: context.l10n.askAiNewConversation,
        onTap: () => AgentChats.startNew(null),
      ),
    ];
    final title = switch (flow?.title) {
      final t? when t.isNotEmpty => t,
      _ => context.l10n.askAiUntitledConversation,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?header?.call(title, actions),
        Expanded(child: _buildBody(context, ref, st)),
        _buildReply(context, ref, st),
      ],
    );
  }

  Widget _buildBody(BuildContext context, WidgetRef ref, _RemoteTaskState st) {
    if (st.loading) return const Center(child: SizedLoading(25, padding: 3, builder: SizedLoading.circularBuilder));
    if (st.error case final e?) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_say(context, e), textAlign: TextAlign.center, style: UIs.textGrey),
        ),
      );
    }
    final flow = st.flow;
    final blocks = threadBlocks(st.entries);
    final active = flow?.status.active ?? false;
    final lastIsReply = blocks.lastOrNull is ReplyBlock;
    Widget view(int i, ThreadBlock b, [StreamingReply? s]) => ThreadBlockView(
      key: ValueKey(switch (b) {
        UserBlock(:final entry) || SummaryBlock(:final entry) => entry.id,
        ReplyBlock(:final entries) => entries.first.id,
      }),
      chat: null,
      block: b,
      streaming: s,
      live: active && i == blocks.length - 1,
    );
    final streaming = st.streaming ?? (active && st.pending == null ? const StreamingReply() : null);
    final trailingCount =
        (streaming != null && !lastIsReply ? 1 : 0) +
        (st.output.isNotEmpty ? 1 : 0) +
        (st.pending != null ? 1 : 0) +
        (flow?.status == MonitorAgentStatus.failed && flow!.line.isNotEmpty ? 1 : 0);
    final totalCount = 1 + blocks.length + trailingCount;

    Widget buildItem(int index) {
      if (index == 0) return _RunsOn(server: _server, flow: flow);
      final blockIdx = index - 1;
      if (blockIdx < blocks.length) {
        return view(
          blockIdx,
          blocks[blockIdx],
          blockIdx == blocks.length - 1 && lastIsReply ? streaming : null,
        );
      }
      var tailIdx = blockIdx - blocks.length;
      if (streaming != null && !lastIsReply) {
        if (tailIdx == 0) return StreamingView(reply: streaming);
        tailIdx--;
      }
      if (st.output.isNotEmpty) {
        if (tailIdx == 0) return _Output(lines: st.output);
        tailIdx--;
      }
      if (st.pending case final p?) {
        if (tailIdx == 0) {
          return _PendingCard(
            key: ValueKey(p.id),
            pending: p,
            onAnswer: (a) => _answer(context, ref, a),
          );
        }
        tailIdx--;
      }
      return Text(flow!.line, style: TextStyle(color: Theme.of(context).colorScheme.error));
    }

    return LayoutBuilder(
      builder: (context, cons) {
        final side = (cons.maxWidth * 0.04).clamp(13.0, 26.0);
        return ListView.separated(
          padding: EdgeInsets.fromLTRB(side, 17, side, 26),
          itemCount: totalCount,
          separatorBuilder: (_, _) => const SizedBox(height: 20),
          itemBuilder: (_, i) => Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: SizedBox(width: double.infinity, child: buildItem(i)),
            ),
          ),
        );
      },
    );
  }

  Widget _buildReply(BuildContext context, WidgetRef ref, _RemoteTaskState st) {
    final flow = st.flow;
    // A sudo password is answered in its card, never as a reply. Also keep the
    // composer blocked until the task's owning agent identity is verified.
    final blocked =
        st.pending?.kind == MonitorAgentAsk.sudo ||
        flow == null ||
        st.agentEndpoints == null;
    // Running, and not waiting on the person: an empty box stops it.
    final running = (flow?.status.active ?? false) && st.pending == null;
    // Inset and as wide as the messages above it, as a chat's composer is.
    return LayoutBuilder(
      builder: (context, cons) {
        final side = (cons.maxWidth * 0.03).clamp(9.0, 20.0);
        return SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(side, 0, side, 13),
            child: Center(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: RemoteComposer(
                  serverId: task.serverId,
                  flow: flow,
                  blocked: blocked,
                  hint: context.l10n.agentRemoteReplyHint(_server),
                  expectedAgentEndpoints: st.agentEndpoints,
                  onStop: running && st.agentEndpoints != null
                      ? () => _guard(
                          context,
                          ref,
                          () => RemoteAgentTasks.run(
                            task.serverId,
                            (client) => client.agentStop(task.flowId),
                            expectedAgentEndpoints: st.agentEndpoints,
                            throwOnAgentSwitch: true,
                          ),
                        )
                      : null,
                  onSend: (m) => _reply(context, ref, m),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<bool> _reply(
    BuildContext context,
    WidgetRef ref,
    RemoteMessage m,
  ) async {
    final expectedAgent = ref.read(_remoteTaskProvider(task)).agentEndpoints;
    if (!RemoteAgentTasks.hasServer(task.serverId)) return false;
    if (expectedAgent == null) {
      if (context.mounted) Toast.show(context.l10n.agentRemoteGone);
      return false;
    }
    var sent = false;
    await _guard(context, ref, () async {
      final flow = await RemoteAgentTasks.run(
        task.serverId,
        (client) => client.agentReply(
          task.flowId,
          m.text,
          files: m.files,
          model: m.model,
          thinkingLevel: m.thinkingLevel,
        ),
        expectedAgentEndpoints: expectedAgent,
        throwOnAgentSwitch: true,
      );
      if (flow == null) return;
      sent = true;
      if (context.mounted) {
        ref.read(_remoteTaskProvider(task).notifier).setFlow(flow);
      }
    });
    return sent;
  }
}

/// Where the task runs and how it stands.
class _RunsOn extends StatelessWidget {
  const _RunsOn({required this.server, required this.flow});

  final String server;
  final MonitorAgentFlow? flow;

  @override
  Widget build(BuildContext context) {
    final status = flow?.status.name ?? '';
    return Text(
      context.l10n.agentRemoteStatus(server, status),
      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
    );
  }
}

/// The running command's last lines.
class _Output extends StatelessWidget {
  const _Output({required this.lines});

  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(color: scheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(9)),
      child: SelectableText(
        lines.join('\n'),
        style: const TextStyle(fontFamily: 'monospace', fontSize: 12, height: 1.35),
      ),
    );
  }
}

final _pendingCardProvider = NotifierProvider.autoDispose
    .family<_PendingCardNotifier, _PendingCardStateData, Object>(
      _PendingCardNotifier.new,
    );

final class _PendingCardStateData {
  const _PendingCardStateData({
    this.remember = false,
    this.busy = false,
    this.typed = '',
  });

  final bool remember;
  final bool busy;
  final String typed;

  _PendingCardStateData copyWith({
    bool? remember,
    bool? busy,
    String? typed,
  }) => _PendingCardStateData(
    remember: remember ?? this.remember,
    busy: busy ?? this.busy,
    typed: typed ?? this.typed,
  );
}

final class _PendingCardNotifier extends Notifier<_PendingCardStateData> {
  _PendingCardNotifier(this.key);

  final Object key;

  @override
  _PendingCardStateData build() => const _PendingCardStateData();

  void setRemember(bool value) => state = state.copyWith(remember: value);
  void setBusy(bool value) => state = state.copyWith(busy: value);
  void setTyped(String value) => state = state.copyWith(typed: value);
}

/// What the task waits on, and the answers it takes (`answer` bodies of
/// `/agent/flows/{id}/answer`).
class _PendingCard extends ConsumerStatefulWidget {
  const _PendingCard({super.key, required this.pending, required this.onAnswer});

  final MonitorAgentPending pending;
  final Future<void> Function(MonitorAgentAnswer answer) onAnswer;

  @override
  ConsumerState<_PendingCard> createState() => _PendingCardState();
}

class _PendingCardState extends ConsumerState<_PendingCard> {
  final _stateKey = Object();
  final _typed = TextEditingController();

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  Future<void> _go(MonitorAgentAnswer answer) async {
    if (ref.read(_pendingCardProvider(_stateKey)).busy) return;
    ref.read(_pendingCardProvider(_stateKey).notifier).setBusy(true);
    await widget.onAnswer(answer);
    if (mounted) {
      ref.read(_pendingCardProvider(_stateKey).notifier).setBusy(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(_pendingCardProvider(_stateKey));
    final notifier = ref.read(_pendingCardProvider(_stateKey).notifier);
    final p = widget.pending;
    final scheme = Theme.of(context).colorScheme;
    final mono = TextStyle(fontFamily: 'monospace', fontSize: 13, color: scheme.onSurface);
    final cancel = TextButton(onPressed: st.busy ? null : () => _go(const MonitorAgentCancelAnswer()), child: Text(libL10n.cancel));
    final children = <Widget>[
      Text(p.title, style: const TextStyle(fontWeight: FontWeight.w600)),
      if (p.summary case final s? when s.isNotEmpty) Text(s),
    ];
    switch (p.kind) {
      case MonitorAgentAsk.confirm:
        children.addAll([
          if (p.command case final c?)
            SelectableText(c, style: mono)
          else
            for (final s in p.steps)
              Text('• ${s.text}${s.command == null ? '' : '\n  ${s.command}'}', style: mono),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              FilledButton(onPressed: st.busy ? null : () => _go(const MonitorAgentRunAnswer()), child: Text(libL10n.run)),
              if (p.allowRule != null)
                OutlinedButton(
                  onPressed: st.busy ? null : () => _go(const MonitorAgentAlwaysAnswer()),
                  child: Text(context.l10n.agentRemoteAlways(p.allowRule!)),
                ),
              cancel,
            ],
          ),
        ]);
      case MonitorAgentAsk.danger:
        final confirm = p.confirmText ?? '';
        children.addAll([
          if (p.command case final c?) SelectableText(c, style: mono),
          for (final (i, a) in p.alternatives.indexed)
            OutlinedButton(
              onPressed: st.busy ? null : () => _go(MonitorAgentAlternativeAnswer(i)),
              child: Text(a, style: mono),
            ),
          TextField(
            controller: _typed,
            decoration: InputDecoration(labelText: context.l10n.agentRemoteTypeToRun(confirm), isDense: true),
            onChanged: notifier.setTyped,
          ),
          Wrap(
            spacing: 7,
            children: [
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: scheme.error, foregroundColor: scheme.onError),
                onPressed: st.busy || st.typed.trim() != confirm
                    ? null
                    : () => _go(MonitorAgentRunAnswer(confirm: st.typed.trim())),
                child: Text(context.l10n.agentRemoteRunAnyway),
              ),
              cancel,
            ],
          ),
        ]);
      case MonitorAgentAsk.sudo:
        children.addAll([
          if (p.command case final c?) SelectableText(c, style: mono),
          TextField(
            controller: _typed,
            obscureText: true,
            enableSuggestions: false,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: context.l10n.agentRemoteSudoFor(p.user ?? 'root'),
              errorText: p.error == 'wrongPassword' ? context.l10n.agentRemoteSudoWrong : null,
              isDense: true,
            ),
            onSubmitted: (v) => v.isEmpty ? null : _go(MonitorAgentPasswordAnswer(v, remember: st.remember)),
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: st.remember,
            onChanged: (v) => notifier.setRemember(v ?? false),
            title: Text(context.l10n.agentRemoteSudoRemember),
          ),
          Wrap(
            spacing: 7,
            children: [
              FilledButton(
                onPressed: st.busy
                    ? null
                    : () => _typed.text.isEmpty ? null : _go(MonitorAgentPasswordAnswer(_typed.text, remember: st.remember)),
                child: Text(libL10n.ok),
              ),
              cancel,
            ],
          ),
        ]);
      case MonitorAgentAsk.clarify:
        children.addAll([
          for (final (i, o) in p.options.indexed)
            OutlinedButton(
              onPressed: st.busy ? null : () => _go(MonitorAgentPickAnswer(i)),
              child: Text(o.hint == null ? o.label : '${o.label} — ${o.hint}'),
            ),
          // Anything else is a reply, typed below.
          cancel,
        ]);
      case MonitorAgentAsk.unknown:
        children.add(cancel);
    }
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        border: Border.all(color: p.kind == MonitorAgentAsk.danger ? scheme.error : scheme.primary),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 9,
        children: children,
      ),
    );
  }
}
