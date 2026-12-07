import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/virt/virt.dart';
import 'package:server_box/data/model/virt/virt_manage.dart';
import 'package:server_box/data/model/virt/virt_resources.dart';
import 'package:server_box/view/page/virt/edit_pane.dart';

const _unset = Object();

final class _NetEditState {
  const _NetEditState({
    this.seedGen,
    this.mode,
    this.dhcp,
    this.vlanAware,
    this.autostart,
    this.restartOnSave = true,
    this.saving = false,
    this.rev = 0,
  });

  final int? seedGen;
  final String? mode;
  final bool? dhcp;
  final bool? vlanAware;
  final bool? autostart;
  final bool restartOnSave;
  final bool saving;
  final int rev;

  _NetEditState copyWith({
    Object? seedGen = _unset,
    Object? mode = _unset,
    Object? dhcp = _unset,
    Object? vlanAware = _unset,
    Object? autostart = _unset,
    bool? restartOnSave,
    bool? saving,
    int? rev,
  }) => _NetEditState(
    seedGen: identical(seedGen, _unset) ? this.seedGen : seedGen as int?,
    mode: identical(mode, _unset) ? this.mode : mode as String?,
    dhcp: identical(dhcp, _unset) ? this.dhcp : dhcp as bool?,
    vlanAware: identical(vlanAware, _unset)
        ? this.vlanAware
        : vlanAware as bool?,
    autostart: identical(autostart, _unset)
        ? this.autostart
        : autostart as bool?,
    restartOnSave: restartOnSave ?? this.restartOnSave,
    saving: saving ?? this.saving,
    rev: rev ?? this.rev,
  );
}

final _netEditProvider = NotifierProvider.autoDispose
    .family<_NetEditNotifier, _NetEditState, Object>(_NetEditNotifier.new);

final class _NetEditNotifier extends Notifier<_NetEditState> {
  _NetEditNotifier(this.key);

  final Object key;

  @override
  _NetEditState build() => const _NetEditState();

  _NetEditState _forGen(int gen) => state.seedGen == gen
      ? state
      : _NetEditState(seedGen: gen, saving: state.saving, rev: state.rev);

  void touch(int gen) {
    final base = _forGen(gen);
    state = base.copyWith(rev: base.rev + 1);
  }

  void setMode(int gen, String value) =>
      state = _forGen(gen).copyWith(mode: value);

  void setDhcp(int gen, bool value) =>
      state = _forGen(gen).copyWith(dhcp: value);

  void setVlanAware(int gen, bool value) =>
      state = _forGen(gen).copyWith(vlanAware: value);

  void setAutostart(int gen, bool value) =>
      state = _forGen(gen).copyWith(autostart: value);

  void setRestartOnSave(int gen, bool value) =>
      state = _forGen(gen).copyWith(restartOnSave: value);

  void clearDraft() => state = _NetEditState(
    saving: state.saving,
    rev: state.rev + 1,
  );

  void setSaving(bool value) => state = state.copyWith(saving: value);

  void finishSave({required bool clearDraft}) => state = clearDraft
      ? _NetEditState(saving: false, rev: state.rev + 1)
      : state.copyWith(saving: false);
}

/// Configuration draft and editor rows for [VirtNetworkView].
mixin VirtNetworkEditMixin<W extends ConsumerStatefulWidget>
    on ConsumerState<W>, VirtPaneRows<W> {
  String get netServerId;
  Future<bool> manageNet(VirtResourceChange change);

  final _netEditKey = Object();

  _NetEditNotifier get _netEditNotifier =>
      ref.read(_netEditProvider(_netEditKey).notifier);

  /// The read the rows were filled from: what the draft is compared with,
  /// and the base Save sends unless a newer read has the same definition
  /// ([_save]). Null until a build fills the rows.
  VirtNetwork? _seeded;
  int _seedGen = 0;

  final _bridge = TextEditingController();
  final _cidr = TextEditingController();
  final _ports = TextEditingController();
  final _dhcpStart = TextEditingController();
  final _dhcpEnd = TextEditingController();

  /// The static hosts, as drafts of their own: a MAC, an address, a name.
  /// Kept through bridge mode, which does not send them, for switching
  /// back.
  var _hosts = <_HostDraft>[];

  bool get netSaving =>
      ref.watch(_netEditProvider(_netEditKey).select((s) => s.saving));

  void disposeNetDraft() {
    for (final c in [_bridge, _cidr, _ports, _dhcpStart, _dhcpEnd]) {
      c.dispose();
    }
    for (final h in _hosts) {
      h.dispose();
    }
  }

  /// Syncs the draft when switching networks or when a fresh read arrives
  /// without local edits.
  void syncNetDraft(VirtNetwork? net) {
    if (net != null &&
        (_seeded?.id != net.id || (_seeded != net && !_isDirty(ref.read(_netEditProvider(_netEditKey)))))) {
      _seed(net);
    }
  }

  /// Fills the rows from [net], leaving no draft.
  void _seed(VirtNetwork net) {
    _seedGen++;
    _seeded = net;
    _bridge.text = net.bridge ?? '';
    // The IPv4 address the rows edit; an IPv6 one is left to the host.
    _cidr.text = net.ipv4Cidr ?? '';
    _ports.text = net.ports.join(' ');
    _dhcpStart.text = net.dhcpRange?.$1 ?? '';
    _dhcpEnd.text = net.dhcpRange?.$2 ?? '';
    for (final h in _hosts) {
      h.dispose();
    }
    _hosts = [for (final h in net.hosts) _HostDraft(h.mac, h.ip, h.name)];
  }

  String _modeOf(_NetEditState s) =>
      s.seedGen == _seedGen && s.mode != null ? s.mode! : (_seeded?.mode ?? '');

  bool _dhcpOf(_NetEditState s) => s.seedGen == _seedGen && s.dhcp != null
      ? s.dhcp!
      : (_seeded?.dhcpRange != null);

  bool _vlanAwareOf(_NetEditState s) =>
      s.seedGen == _seedGen && s.vlanAware != null
      ? s.vlanAware!
      : (_seeded?.vlanAware ?? false);

  bool _autostartOf(_NetEditState s) =>
      s.seedGen == _seedGen && s.autostart != null
      ? s.autostart!
      : (_seeded?.autostart ?? true);

  bool _restartOnSaveOf(_NetEditState s) =>
      s.seedGen == _seedGen ? s.restartOnSave : true;

  /// Whether the rows say something other than [_seeded]: a draft to save
  /// or revert.
  bool _isDirty(_NetEditState s) {
    final n = _seeded;
    if (n == null) return false;
    final cidr = _cidr.text.trim() != (n.ipv4Cidr ?? '');
    if (n.node != null) {
      return cidr ||
          _ports.text.trim() != n.ports.join(' ') ||
          _vlanAwareOf(s) != (n.vlanAware ?? false) ||
          _autostartOf(s) != (n.autostart ?? true);
    }
    return cidr ||
        _modeOf(s) != n.mode ||
        _bridge.text.trim() != (n.bridge ?? '') ||
        _dhcpOf(s) != (n.dhcpRange != null) ||
        _dhcpStart.text.trim() != (n.dhcpRange?.$1 ?? '') ||
        _dhcpEnd.text.trim() != (n.dhcpRange?.$2 ?? '') ||
        !listEquals(
          [for (final h in _hosts) h.entry],
          [for (final h in n.hosts) (h.mac, h.ip, h.name ?? '')],
        );
  }

  /// What Save sends, made from [base].
  VirtResourceChange _change(VirtNetwork base, _NetEditState s) {
    final cidr = _cidr.text.trim();
    if (base.node != null) {
      final seeded = _seeded ?? base;
      final ports = _ports.text.trim();
      final vlanAware = _vlanAwareOf(s);
      final autostart = _autostartOf(s);
      return VirtNetworkEditBridge(
        base,
        ports: ports == seeded.ports.join(' ') ? null : ports,
        cidr: cidr == (seeded.ipv4Cidr ?? '') ? null : cidr,
        vlanAware: vlanAware == (seeded.vlanAware ?? false) ? null : vlanAware,
        autostart: autostart == (seeded.autostart ?? true) ? null : autostart,
      );
    }
    final mode = _modeOf(s);
    final dhcp = _dhcpOf(s);
    final bridged = mode == 'bridge';
    // One row for the address and its prefix, as the design has it; the
    // host takes them apart. A missing or unreadable prefix is null, which
    // [virtResourceIssue] refuses as the CIDR it is not.
    final at = cidr.indexOf('/');
    final address = at < 0 ? cidr : cidr.substring(0, at);
    return VirtNetworkEdit(
      base,
      mode: mode,
      bridge: bridged ? _bridge.text.trim() : null,
      address: bridged ? null : address,
      prefix: bridged || address.isEmpty || at < 0
          ? null
          : int.tryParse(cidr.substring(at + 1)),
      dhcpStart: dhcp && !bridged ? _dhcpStart.text.trim() : null,
      dhcpEnd: dhcp && !bridged ? _dhcpEnd.text.trim() : null,
      hosts: [
        // A row left wholly empty is no host; one with anything in it is,
        // and is checked as one rather than dropped.
        // Bridge mode serves no DHCP: the drafts stay for switching back,
        // and are not sent.
        for (final h in _hosts)
          if (!bridged && h.entry != ('', '', ''))
            VirtNetHost(
              mac: h.entry.$1.toLowerCase(),
              ip: h.entry.$2,
              name: h.entry.$3.isEmpty ? null : h.entry.$3,
            ),
      ],
      restart: _restartOnSaveOf(s),
    );
  }

  /// Whether the running network has to be restarted for [change] to
  /// apply — the same question `VirtNetEdit::needs_restart` answers on the
  /// host. The static hosts never do: `net-update` takes them live. A field
  /// the rows do not show (`bridge` in another mode) is compared against
  /// what the network is, so a row that is not there is never a restart.
  bool _needsRestart(VirtResourceChange change) {
    final n = _seeded;
    if (n == null || change is! VirtNetworkEdit) return false;
    final address = change.address?.trim() ?? '';
    return change.mode != n.mode ||
        (change.mode == 'bridge' && change.bridge != n.bridge) ||
        address != (n.address ?? '') ||
        (address.isNotEmpty && change.prefix != n.prefix) ||
        (change.dhcpStart ?? '') != (n.dhcpRange?.$1 ?? '') ||
        (change.dhcpEnd ?? '') != (n.dhcpRange?.$2 ?? '');
  }

  /// libvirt's autostart: marked on the network itself, at once, outside the
  /// definition the draft edits.
  Widget autostartRow(VirtNetwork net, VirtCapabilities caps, bool busy) {
    if (caps.networkStart) {
      return paneToggle(
        Icons.power_settings_new,
        l10n.virtHwAutostart,
        net.autostart ?? false,
        key: 'net:autostart',
        onChanged: busy
            ? null
            : (on) => unawaited(manageNet(VirtNetworkSetAutostart(net, on: on))),
      );
    }
    return paneField(
      Icons.power_settings_new,
      l10n.virtHwAutostart,
      (net.autostart ?? false) ? libL10n.enabled : libL10n.disabled,
    );
  }

  /// libvirt's rows, as the design's: the mode, the address or the host
  /// bridge, DHCP and its range, autostart — and the static hosts, which
  /// the design leaves out and the host takes.
  List<Widget> libvirtEditRows(
    VirtNetwork net,
    List<VirtNetwork> all,
    VirtCapabilities caps,
    bool busy,
  ) {
    final s = ref.watch(_netEditProvider(_netEditKey));
    final mode = _modeOf(s);
    final dhcp = _dhcpOf(s);
    final bridged = mode == 'bridge';
    final dirty = _isDirty(s);
    final (issue, text) = _issue(net, all, s);
    String? on(Set<VirtResIssue> which) => which.contains(issue) ? text : null;
    final change = _change(_seeded ?? net, s);
    return [
      paneChoice([
        for (final (m, icon, label, sub) in [
          ('nat', Icons.router_outlined, 'NAT', l10n.virtNetNatTip),
          ('route', Icons.alt_route, l10n.virtNetRouted, l10n.virtNetRoutedTip),
          ('isolated', Icons.link_off, l10n.virtNetIsolated, l10n.virtNetIsolatedTip),
          ('bridge', Icons.lan_outlined, l10n.virtNetBridged, l10n.virtNetBridgedTip),
        ])
          VirtPaneChoice(
            key: 'net:edit:mode:$m',
            icon: icon,
            label: label,
            sub: sub,
            selected: m == mode,
            onTap: busy ? null : () => _netEditNotifier.setMode(_seedGen, m),
          ),
      ]),
      if (bridged)
        paneInputRow([Input(
          key: const ValueKey('net:edit:bridge'),
          controller: _bridge,
          label: l10n.virtNetHostBridge,
          icon: Icons.settings_ethernet,
          hint: 'br0',
          noWrap: true,
          suggestion: false,
          enabled: !busy,
          errorText: on(const {VirtResIssue.bridgeInvalid}),
          onChanged: (_) => _netEditNotifier.touch(_seedGen),
        )])
      else ...[
        _cidrInput(busy, hint: '192.168.150.1/24', errorText: on(const {
          VirtResIssue.cidrInvalid,
          VirtResIssue.subnetTaken,
        })),
        // The device libvirt makes for it: not edited here.
        if (net.bridge case final b?)
          paneField(Icons.settings_ethernet, l10n.virtBridge, b, mono: true),
        paneToggle(
          Icons.dns_outlined,
          'DHCP',
          dhcp,
          key: 'net:edit:dhcp',
          note: l10n.virtNetDhcpTip,
          onChanged: busy ? null : (v) => _netEditNotifier.setDhcp(_seedGen, v),
        ),
        if (dhcp)
          paneInputRow([
            Input(
              key: const ValueKey('net:edit:dhcp:start'),
              controller: _dhcpStart,
              label: l10n.virtNetDhcpRange,
              icon: Icons.format_list_numbered,
              noWrap: true,
              suggestion: false,
              enabled: !busy,
              errorText: on(const {VirtResIssue.dhcpInvalid}),
              onChanged: (_) => _netEditNotifier.touch(_seedGen),
            ),
            Input(
              key: const ValueKey('net:edit:dhcp:end'),
              controller: _dhcpEnd,
              label: '–',
              noWrap: true,
              suggestion: false,
              enabled: !busy,
              onChanged: (_) => _netEditNotifier.touch(_seedGen),
            ),
          ]),
      ],
      autostartRow(net, caps, busy),
      if (!bridged) ...[
        paneText(l10n.virtNetHosts),
        for (final (i, h) in _hosts.indexed)
          _hostRow(i, h, busy, bad: issue == VirtResIssue.hostInvalid),
        paneEmpty(
          _hosts.isEmpty ? l10n.virtNetHostEmpty : l10n.virtNetHostOthers,
          l10n.virtNetHostAdd,
          key: 'net:edit:host:add',
          onTap: busy
              ? null
              : () {
                  _hosts.add(_HostDraft());
                  _netEditNotifier.touch(_seedGen);
                },
        ),
      ],
      // Only where the change waits for one: a static host alone applies
      // live, and a switch that did nothing would be a lie.
      if (dirty && net.active && _needsRestart(change)) ...[
        paneCallout(
          libL10n.attention,
          net.users.isEmpty
              ? l10n.virtNetEditAskNoGuest
              : l10n.virtNetEditAsk(net.users.length),
        ),
        paneToggle(
          Icons.restart_alt,
          l10n.virtNetEditRestart,
          _restartOnSaveOf(s),
          key: 'net:edit:restart',
          note: l10n.virtNetEditRestartNote,
          onChanged: busy
              ? null
              : (v) => _netEditNotifier.setRestartOnSave(_seedGen, v),
        ),
      ],
      ..._draftRows(net, s, busy, issue, text),
    ];
  }

  /// A PVE bridge's rows, as the design's: its ports, its address, VLAN
  /// awareness and autostart, and that they wait for the configuration to
  /// be applied.
  List<Widget> pveEditRows(VirtNetwork net, List<VirtNetwork> all, bool busy) {
    final s = ref.watch(_netEditProvider(_netEditKey));
    final (issue, text) = _issue(net, all, s);
    String? on(Set<VirtResIssue> which) => which.contains(issue) ? text : null;
    final ipv4 = net.ipv4Cidr;
    final others = [for (final c in net.cidrs) if (c != ipv4) c];
    return [
      paneField(Icons.dns_outlined, libL10n.node, net.node!),
      paneInputRow([Input(
        key: const ValueKey('net:edit:ports'),
        controller: _ports,
        label: l10n.virtNetBridgePorts,
        icon: Icons.settings_ethernet,
        hint: l10n.virtNetPortsHint,
        noWrap: true,
        suggestion: false,
        enabled: !busy,
        errorText: on(const {VirtResIssue.bridgeInvalid}),
        onChanged: (_) => _netEditNotifier.touch(_seedGen),
      )]),
      _cidrInput(busy, hint: '10.20.0.1/24', errorText: on(const {VirtResIssue.cidrInvalid})),
      // Sent back as they are: the rows edit IPv4 only.
      if (others.isNotEmpty)
        paneField(Icons.language, 'IPv6', others.join('\n'), mono: true),
      if (net.gateway case final g?)
        paneField(Icons.alt_route, libL10n.gateway, g, mono: true),
      paneToggle(
        Icons.segment,
        l10n.virtNetVlanAware,
        _vlanAwareOf(s),
        key: 'net:edit:vlan',
        note: l10n.virtNetVlanTip,
        onChanged: busy
            ? null
            : (v) => _netEditNotifier.setVlanAware(_seedGen, v),
      ),
      paneToggle(
        Icons.power_settings_new,
        l10n.virtHwAutostart,
        _autostartOf(s),
        key: 'net:edit:autostart',
        onChanged: busy
            ? null
            : (v) => _netEditNotifier.setAutostart(_seedGen, v),
      ),
      if (net.comment case final c? when c.isNotEmpty)
        paneField(Icons.notes, libL10n.note, c),
      paneText(l10n.virtNetPveApplyNote),
      ..._draftRows(net, s, busy, issue, text),
    ];
  }

  Widget _cidrInput(bool busy, {required String hint, String? errorText}) {
    return paneInputRow([Input(
      key: const ValueKey('net:edit:cidr'),
      controller: _cidr,
      label: 'IPv4 / CIDR',
      icon: Icons.language,
      hint: hint,
      noWrap: true,
      suggestion: false,
      enabled: !busy,
      errorText: errorText,
      onChanged: (_) => _netEditNotifier.touch(_seedGen),
    )]);
  }

  /// Why the draft cannot be saved, and that said for the rows; nothing
  /// while there is no draft — the network as the host has it is not the
  /// user's to fix.
  (VirtResIssue?, String?) _issue(
    VirtNetwork net,
    List<VirtNetwork> all,
    _NetEditState s,
  ) {
    if (!_isDirty(s)) return (null, null);
    final pve = net.node != null;
    final issue = virtResourceIssue(
      _change(_seeded ?? net, s),
      host: pve ? VirtHostKind.pve : VirtHostKind.libvirt,
      networks: all,
    );
    return (issue, issue == null ? null : virtResIssueText(issue));
  }

  /// Save and Revert, with why Save is held back; nothing without a draft.
  List<Widget> _draftRows(
    VirtNetwork net,
    _NetEditState s,
    bool busy,
    VirtResIssue? issue,
    String? text,
  ) {
    if (!_isDirty(s)) return const [];
    return [
      if (issue != null) paneText(text ?? libL10n.fail, error: true),
      paneActions([
        VirtPaneAction(
          l10n.virtHwRevert,
          key: 'net:edit:revert',
          icon: Icons.undo,
          onTap: s.saving
              ? null
              : () {
                  _seed(net);
                  _netEditNotifier.clearDraft();
                },
        ),
        VirtPaneAction(
          libL10n.save,
          key: 'net:edit:save',
          primary: true,
          onTap: busy || issue != null ? null : () => unawaited(_save(net)),
        ),
      ]),
    ];
  }

  /// One static host: its MAC, its address and its name, with Remove — one
  /// box, since the two lines of fields are one entry.
  Widget _hostRow(int i, _HostDraft h, bool busy, {required bool bad}) {
    return paneBox(
      key: ValueKey('net:edit:host:$i'),
      padding: const EdgeInsets.fromLTRB(13, 2, 7, 2),
      child: Column(
        children: [
          Input(
            key: ValueKey('net:edit:host:$i:mac'),
            controller: h.mac,
            label: l10n.virtNetHostMac,
            icon: Icons.tag,
            hint: '52:54:00:00:00:01',
            noWrap: true,
            suggestion: false,
            enabled: !busy,
            errorText: bad ? l10n.virtNetHostInvalid : null,
            onChanged: (_) => _netEditNotifier.touch(_seedGen),
          ),
          paneInputLine(
            [
              Expanded(
                flex: 3,
                child: Input(
                  key: ValueKey('net:edit:host:$i:ip'),
                  controller: h.ip,
                  label: l10n.virtNetHostIp,
                  icon: Icons.language,
                  noWrap: true,
                  suggestion: false,
                  enabled: !busy,
                  onChanged: (_) => _netEditNotifier.touch(_seedGen),
                ),
              ),
              Expanded(
                flex: 4,
                child: Input(
                  key: ValueKey('net:edit:host:$i:name'),
                  controller: h.name,
                  label: l10n.virtNetHostName,
                  icon: Icons.label_outline,
                  noWrap: true,
                  suggestion: false,
                  enabled: !busy,
                  onChanged: (_) => _netEditNotifier.touch(_seedGen),
                ),
              ),
            ],
            trailing: Btn.icon(
              key: ValueKey('net:edit:host:$i:remove'),
              text: l10n.virtHwRemove,
              icon: const Icon(Icons.delete_outline, size: 18),
              onTap: busy
                  ? null
                  : () {
                      _hosts.removeAt(i).dispose();
                      _netEditNotifier.touch(_seedGen);
                    },
            ),
          ),
        ],
      ),
    );
  }

  /// Saves the draft.
  ///
  /// Made from the read the rows were filled from, unless a newer one has
  /// the same definition: nothing the draft edits changed under it. Where
  /// it did change, libvirt refuses the old one as a conflict, which drops
  /// the draft — its base is gone. Any other failure keeps it, to be saved
  /// again. PVE's pending configuration has no revision to send; it is
  /// made from the newest read.
  Future<void> _save(VirtNetwork net) async {
    final seeded = _seeded;
    if (seeded == null) return;
    final base = seeded.xml == net.xml ? net : seeded;
    final change = _change(base, ref.read(_netEditProvider(_netEditKey)));
    _netEditNotifier.setSaving(true);
    final applied = await virtManageFor(ref, netServerId, change);
    if (!mounted) return;
    final clear = applied == VirtApplied.done || applied == VirtApplied.conflict;
    if (clear) _seeded = null;
    _netEditNotifier.finishSave(clearDraft: clear);
  }
}

/// A static DHCP entry being typed.
class _HostDraft {
  _HostDraft([String mac = '', String ip = '', String? name])
    : mac = TextEditingController(text: mac),
      ip = TextEditingController(text: ip),
      name = TextEditingController(text: name ?? '');

  final TextEditingController mac;
  final TextEditingController ip;
  final TextEditingController name;

  /// What it says, trimmed: the MAC, the address, the name.
  (String, String, String) get entry =>
      (mac.text.trim(), ip.text.trim(), name.text.trim());

  void dispose() {
    mac.dispose();
    ip.dispose();
    name.dispose();
  }
}
