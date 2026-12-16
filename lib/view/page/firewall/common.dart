import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/ssh/auth.dart';
import 'package:server_box/core/ssh/exec.dart';
import 'package:server_box/core/utils/privileged_exec.dart';
import 'package:server_box/core/utils/sudo_password.dart';
import 'package:server_box/data/model/server/firewall/firewalld.dart';
import 'package:server_box/data/model/server/firewall/ufw.dart';
import 'package:server_box/data/model/server/server_exec.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/server/single.dart';
import 'package:server_box/view/widget/pullable_issue.dart';

/// What [FirewallPage] hands the page of one firewall.
final class FirewallHost {
  const FirewallHost({
    required this.spi,
    required this.probe,
    required this.accesses,
    required this.onSwitch,
  });

  final Spi spi;
  final FirewallProbeResult probe;

  /// What every change is checked against.
  final List<FirewallAccess> accesses;

  /// Shows the other firewall, where the server has both.
  final ValueChanged<FirewallKind> onSwitch;
}

const _unset = Object();

final class _FirewallViewState {
  const _FirewallViewState({
    this.busy = false,
    this.needsRoot = false,
    this.failure,
  });

  final bool busy;
  final bool needsRoot;
  final String? failure;

  _FirewallViewState copyWith({
    bool? busy,
    bool? needsRoot,
    Object? failure = _unset,
  }) => _FirewallViewState(
    busy: busy ?? this.busy,
    needsRoot: needsRoot ?? this.needsRoot,
    failure: identical(failure, _unset) ? this.failure : failure as String?,
  );
}

final class _FirewallViewNotifier extends Notifier<_FirewallViewState> {
  _FirewallViewNotifier(this._key);

  // ignore: unused_field
  final Object _key;

  @override
  _FirewallViewState build() => const _FirewallViewState();

  void beginRead() => state = const _FirewallViewState(busy: true);
  void setBusy(bool value) => state = state.copyWith(busy: value);
  void setNeedsRoot(bool value) => state = state.copyWith(needsRoot: value);
  void setFailure(String? value) => state = state.copyWith(failure: value);
}

final _firewallViewProvider = NotifierProvider.autoDispose
    .family<_FirewallViewNotifier, _FirewallViewState, Object>(
      _FirewallViewNotifier.new,
    );

final class _ConfirmKeepOpenNotifier extends Notifier<bool> {
  _ConfirmKeepOpenNotifier(this._arg);

  final ({Object key, bool initial}) _arg;

  @override
  bool build() => _arg.initial;

  void set(bool value) => state = value;
}

final _confirmKeepOpenProvider = NotifierProvider.autoDispose
    .family<_ConfirmKeepOpenNotifier, bool, ({Object key, bool initial})>(
      _ConfirmKeepOpenNotifier.new,
    );

/// What both firewalls' pages share: running as root, asking before a
/// change, and the pieces they are drawn with.
mixin FirewallView<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  FirewallHost get host;

  final _viewKey = Object();

  _FirewallViewNotifier get _viewNotifier =>
      ref.read(_firewallViewProvider(_viewKey).notifier);

  void watchFirewallView() => ref.watch(_firewallViewProvider(_viewKey));

  bool get busy => ref.read(_firewallViewProvider(_viewKey)).busy;

  /// The user declined to give the sudo password the read needs.
  bool get needsRoot => ref.read(_firewallViewProvider(_viewKey)).needsRoot;
  set needsRoot(bool value) => _viewNotifier.setNeedsRoot(value);

  String? get failure => ref.read(_firewallViewProvider(_viewKey)).failure;
  set failure(String? value) => _viewNotifier.setFailure(value);

  /// Reads the firewall again.
  Future<void> refresh();

  ServerNotifier get server => ref.read(serverProvider(host.spi.id).notifier);

  /// [script] as root, asking for the sudo password where it is needed.
  /// Null when the user declined to give one.
  Future<ExecResult?> privileged(CommandExec exec, String script) {
    final liveUser = exec is SshExec
        ? (sshClientUsername(exec.client) ??
              SpiRouteQuery.primarySshUserOf(host.spi))
        : SpiRouteQuery.primarySshUserOf(host.spi);
    return SudoPassword.retry(
      context,
      host.spi.id,
      label: liveUser,
      attempt: (password) => PrivilegedExec.run(
        exec,
        script,
        isRoot: password == null && host.probe.root,
        password: password,
      ),
      rejected: (r) => r.sudoRejected,
    );
  }

  /// Reads with [script] as root, into what [parse] makes of it. Null where
  /// that failed; [needsRoot] or [failure] then says why.
  Future<S?> read<S>(String script, S Function(String stdout) parse) async {
    if (!mounted || busy) return null;
    _viewNotifier.beginRead();
    try {
      final exec = await server.ensureExec();
      if (!mounted) return null;
      final result = await privileged(exec, script);
      if (!mounted) return null;
      if (result == null) {
        _viewNotifier.setNeedsRoot(true);
        return null;
      }
      if (!result.succeeded) {
        final detail = result.combined.trim();
        _viewNotifier.setFailure(detail.isEmpty ? libL10n.fail : detail);
        return null;
      }
      return parse(result.stdout);
    } catch (e, s) {
      Loggers.app.warning('Read firewall on ${host.spi.id}', e, s);
      if (mounted) _viewNotifier.setFailure('$e');
      return null;
    } finally {
      if (mounted) _viewNotifier.setBusy(false);
    }
  }

  /// Runs [commands] as root, then reads the firewall again.
  Future<bool> run(List<String> commands) async {
    if (busy) return false;
    _viewNotifier.setBusy(true);
    var ok = false;
    try {
      final exec = await server.ensureExec();
      if (!mounted) return false;
      final result = await privileged(exec, firewallScript(commands: commands));
      if (result == null) return false;
      if (!result.succeeded) {
        if (mounted) {
          final detail = result.combined.trim();
          Toast.error(libL10n.fail, body: detail.isEmpty ? null : detail);
        }
      } else {
        ok = true;
      }
    } catch (e, s) {
      Loggers.app.warning('Change firewall on ${host.spi.id}', e, s);
      if (mounted) Toast.error('$e');
    } finally {
      if (mounted) _viewNotifier.setBusy(false);
    }
    // Read again after a failure too: a script stopped part way through has
    // still changed what it got to.
    await refresh();
    if (ok && mounted) Toast.success(libL10n.success);
    return ok;
  }

  /// Runs what [plan] says, asking first where it says to: showing its
  /// commands unless there is a [message] to say instead, and which way in
  /// the change would shut or narrow.
  ///
  /// Its keep-open rules are offered, ticked where it says, when there are
  /// any. A change that still shuts a way in asks with a countdown, not a
  /// tap.
  Future<void> apply(Plan plan, {String? message}) async {
    final commands = plan.confirm
        ? await _confirm(plan, message: message)
        : plan.commands;
    if (commands != null) await run(commands);
  }

  /// [plan], or the change it is for refused where it cannot be made.
  Plan? planOf(Plan Function() plan) {
    try {
      return plan();
    } on ChangeError catch (e) {
      // Nothing to do: the list was already as asked.
      if (e is! ChangeError_Unchanged) Toast.error(changeErrorText(e));
      return null;
    }
  }

  String changeErrorText(ChangeError e) => switch (e) {
    ChangeError_Unchanged() => libL10n.empty,
    ChangeError_Draft(:final field0) => draftIssueText(field0),
    ChangeError_Input(:final field0) => inputIssueText(field0),
    ChangeError_NoSuchRule() => libL10n.notExistFmt(l10n.firewallRule),
    ChangeError_NoSuchZone() => libL10n.notExistFmt(l10n.firewallZone),
  };

  String draftIssueText(UfwDraftIssue issue) => switch (issue) {
    UfwDraftIssue.nothingMatched => l10n.firewallNothingMatched,
    UfwDraftIssue.invalidPort => l10n.firewallInvalidPort,
    UfwDraftIssue.tooManyPorts => l10n.firewallTooManyPorts,
    UfwDraftIssue.portsNeedProtocol => l10n.firewallPortsNeedProtocol,
    UfwDraftIssue.invalidAddress => l10n.firewallInvalidAddress,
    UfwDraftIssue.mixedIpVersions => l10n.firewallMixedIpVersions,
    UfwDraftIssue.invalidInterface => l10n.firewallInvalidInterface,
    UfwDraftIssue.invalidComment => l10n.firewallInvalidComment,
    UfwDraftIssue.invalidProtocol => l10n.firewallInvalidProtocol,
  };

  String inputIssueText(FirewalldInputIssue issue) => switch (issue) {
    FirewalldInputIssue.invalidPort => l10n.firewallInvalidPort,
    FirewalldInputIssue.invalidSource => l10n.firewallInvalidSource,
    FirewalldInputIssue.invalidInterface => l10n.firewallInvalidInterface,
    FirewalldInputIssue.invalidRichRule => l10n.firewallInvalidRichRule,
    FirewalldInputIssue.invalidForwardPort => l10n.firewallInvalidForwardPort,
  };

  /// What to run once the user has agreed to [plan], or null.
  Future<List<String>?> _confirm(Plan plan, {String? message}) async {
    final worse = [
      for (final e in plan.effects)
        if (e.worse) e,
    ];
    final rescue = plan.keepOpen.isEmpty ? null : plan.keepOpen;
    final keepKey = (key: Object(), initial: plan.keepOpenDefault);
    final keepSub = ref.listenManual(
      _confirmKeepOpenProvider(keepKey),
      (_, _) {},
    );
    try {
      final sure = await context.showSheet<bool>(
        title: libL10n.attention,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (message != null)
                Text(message)
              else
                SimpleMarkdown(
                  data: '```shell\n${plan.commands.join('\n')}\n```',
                ),
              for (final note in plan.notes) ...[
                UIs.height7,
                Text(switch (note) {
                  PlanNote.reloadLoses => l10n.firewallReloadLoses,
                }, style: UIs.text12Grey),
              ],
              for (final e in worse) ...[
                UIs.height13,
                Text(
                  _reachWarning(e.access, e.after, later: e.later),
                  style: e.after == FirewallReach.blocked
                      ? UIs.textRed
                      : TextStyle(color: Colors.orange.shade800),
                ),
              ],
              if (rescue != null) ...[
                UIs.height7,
                Consumer(
                  builder: (_, sheetRef, _) => CheckboxListTile(
                    value: sheetRef.watch(_confirmKeepOpenProvider(keepKey)),
                    title: Text(l10n.firewallKeepAccess),
                    subtitle: Text(
                      rescue.join('\n'),
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11,
                      ),
                    ),
                    contentPadding: EdgeInsets.zero,
                    onChanged: (value) => sheetRef
                        .read(_confirmKeepOpenProvider(keepKey).notifier)
                        .set(value ?? false),
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          Btn.cancel(),
          if (plan.countdown)
            CountDownBtn(
              onTap: () => context.popSheet(true),
              text: libL10n.ok,
              afterColor: Colors.red,
            )
          else if (plan.destructive)
            Btnx.okRed
          else
            Btn.ok(onTap: () => context.popSheet(true)),
        ],
      );
      if (sure != true || !mounted) return null;
      return firewallPlanCommands(plan: plan, keepOpen: keepSub.read());
    } finally {
      keepSub.close();
    }
  }

  String _reachWarning(
    FirewallAccess access,
    FirewallReach reach, {
    bool later = false,
  }) {
    final name = firewallAccessName(access);
    return switch (reach) {
      FirewallReach.blocked when later => l10n.firewallDriftLockoutFmt(name),
      FirewallReach.blocked => l10n.firewallWillRefuseFmt(name),
      FirewallReach.unknown => l10n.firewallMayRefuseFmt(name),
      FirewallReach.limited => l10n.firewallRateLimitedFmt(name),
      FirewallReach.open => '',
    };
  }

  /// The backends this server has, as a bar button to switch between them.
  List<Widget> switchAction(FirewallKind current) {
    final kinds = host.probe.installed.keys.toList();
    if (kinds.length < 2) return const [];
    return [
      ContextMenuButton(
        tooltip: l10n.firewall,
        enabled: !busy,
        actions: () => [
          for (final kind in kinds)
            ContextMenuAction(
              text: kind.name,
              checked: kind == current,
              onTap: () => host.onSwitch(kind),
            ),
        ],
        child: ContextMenuButton.value(Text(current.name)),
      ),
    ];
  }

  List<Widget> desktopRefreshAction() {
    if (!isDesktop) return const [];
    return [
      Btn.icon(
        text: libL10n.refresh,
        icon: const Icon(Icons.refresh, size: 18),
        onTap: busy ? null : refresh,
      ),
    ];
  }

  Widget firewallScaffold({
    required List<Widget> actions,
    required Widget body,
    Widget? floatingActionButton,
  }) => Scaffold(
    appBar: CustomAppBar(
      title: TwoLineText(up: l10n.firewall, down: host.spi.name),
      actions: actions,
    ),
    body: RefreshIndicator(onRefresh: refresh, child: body),
    floatingActionButton: floatingActionButton,
  );

  Widget statusHeader({
    required bool active,
    required String title,
    required String subtitle,
    required ValueChanged<bool>? onToggle,
  }) => Padding(
    padding: const EdgeInsets.fromLTRB(13, 11, 7, 11),
    child: Row(
      children: [
        Icon(
          active ? Icons.shield : Icons.shield_outlined,
          size: 26,
          color: active ? Colors.green : UIs.textGrey.color,
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
              Text(subtitle, style: UIs.text12Grey),
            ],
          ),
        ),
        SwitchX(value: active, onChanged: onToggle),
      ],
    ),
  );

  /// Said above everything else while both firewalls are on: [self] as
  /// it was just read — it may have been switched on or off here since the
  /// probe — and the other as the probe found it.
  Widget? conflictBanner(FirewallKind self, {required bool on}) {
    final others = host.probe.installed.entries.where((e) => e.key != self);
    if (!on || !others.any((e) => e.value)) return null;
    return banner(Icons.warning_amber, l10n.firewallConflict, danger: true);
  }

  Widget banner(
    IconData icon,
    String text, {
    bool danger = false,
    List<Widget> actions = const [],
  }) {
    final scheme = Theme.of(context).colorScheme;
    final fg = danger ? scheme.onErrorContainer : scheme.onTertiaryContainer;
    return Container(
      margin: const EdgeInsets.fromLTRB(13, 8, 13, 2),
      padding: const EdgeInsets.fromLTRB(13, 10, 13, 10),
      decoration: BoxDecoration(
        color: danger ? scheme.errorContainer : scheme.tertiaryContainer,
        borderRadius: const BorderRadius.all(Radius.circular(13)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 18, color: fg),
              const SizedBox(width: 9),
              Expanded(child: Text(text, style: TextStyle(color: fg))),
            ],
          ),
          if (actions.isNotEmpty)
            Align(
              alignment: Alignment.centerRight,
              child: Wrap(spacing: 7, children: actions),
            ),
        ],
      ),
    );
  }

  Widget card(Widget child) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(13, 8, 13, 2),
      decoration: BoxDecoration(
        color: theme.cardTheme.color ?? theme.colorScheme.surfaceContainerLow,
        borderRadius: const BorderRadius.all(Radius.circular(13)),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }

  /// A card's band: what it lists, and how many.
  Widget sectionHeader(String title, {int? count, VoidCallback? onAdd}) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      color: scheme.surfaceContainer,
      padding: EdgeInsets.fromLTRB(13, onAdd == null ? 7 : 0, 4, onAdd == null ? 7 : 0),
      child: Row(
        children: [
          Expanded(
            child: Text(
              count == null ? title : '$title · $count',
              style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
            ),
          ),
          if (onAdd != null)
            Btn.icon(
              text: libL10n.add,
              icon: const Icon(Icons.add, size: 18),
              onTap: busy ? null : onAdd,
            ),
        ],
      ),
    );
  }

  Widget row(Widget title, Widget? trailing, {bool last = false}) {
    return Container(
      constraints: const BoxConstraints(minHeight: 40),
      padding: const EdgeInsets.fromLTRB(13, 4, 7, 4),
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: hairline)),
      ),
      child: Row(
        children: [
          Expanded(child: title),
          ?trailing,
        ],
      ),
    );
  }

  Widget tag(String text, Color foreground, Color background) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(text, style: TextStyle(fontSize: 11, color: foreground)),
    );
  }

  Widget greyTag(String text) {
    final scheme = Theme.of(context).colorScheme;
    return tag(text, scheme.onSurfaceVariant, scheme.surfaceContainerHighest);
  }

  TextStyle get monoStyle => TextStyle(
    fontFamily: 'monospace',
    fontSize: 11,
    color: UIs.textGrey.color,
  );

  Color get hairline =>
      Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.35);

  /// Every way the page can be when it is not drawing the firewall itself,
  /// or null when it is.
  Widget? issue() {
    if (needsRoot) {
      return PullableIssueView(
        title: libL10n.fail,
        explain: l10n.firewallNeedsRoot,
        icon: Icons.lock_outline,
        onRetry: refresh,
      );
    }
    if (failure case final failure?) {
      return PullableIssueView(
        title: libL10n.fail,
        detail: failure,
        icon: Icons.error_outline,
        onRetry: refresh,
      );
    }
    return null;
  }

  Widget loading() => ListView(
    physics: const AlwaysScrollableScrollPhysics(),
    children: const [SizedBox(height: 280, child: UIs.centerLoading)],
  );

  /// One line of input, asked in a dialog; null when cancelled.
  Future<String?> askText({
    required String title,
    required String label,
    String? hint,
    IconData? icon,
    String initial = '',
  }) async {
    final ctrl = TextEditingController(text: initial);
    final ok = await context.showSheet<bool>(
      title: title,
      child: DisposeWith(
        notifiers: [ctrl],
        child: Input(
          controller: ctrl,
          label: label,
          hint: hint,
          icon: icon,
          autoFocus: true,
          suggestion: false,
          onSubmitted: (_) => context.popSheet(true),
        ),
      ),
      actions: Btnx.cancelOk,
    );
    final text = ctrl.text.trim();
    if (ok != true || text.isEmpty) return null;
    return text;
  }
}

/// `SSH 22`, `Monitor 3770`: a way in, as a warning names it.
String firewallAccessName(FirewallAccess access) => switch (access.via) {
  FirewallAccessVia.ssh => 'SSH (TCP ${access.port})',
  FirewallAccessVia.monitor => 'Monitor (TCP ${access.port})',
};
