import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/data/model/bmc/bmc_cfg.dart';
import 'package:server_box/data/model/bmc/bmc_target.dart';
import 'package:server_box/data/model/route/credential.dart' as rc;
import 'package:server_box/data/model/route/node.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/pve_config.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/wol_cfg.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/stores.dart';
import 'package:server_box/data/store/tailscale_account.dart';
import 'package:server_box/view/page/server/edit/route_draft.dart';

/// Typed validation outcome for an optional server-edit form section.
sealed class SectionResult<T, E> {
  const SectionResult();
}

final class SectionValid<T, E> extends SectionResult<T, E> {
  final T value;
  const SectionValid(this.value);
}

final class SectionInvalid<T, E> extends SectionResult<T, E> {
  final E error;
  const SectionInvalid(this.error);
}

enum PveValidationError {
  missingSshUser,
  invalidTokenId,
  missingTokenSecret,
}

enum BmcValidationError {
  invalidAddr,
  missingAccount,
}

enum MonitorValidationError {
  missingAddr,
}

/// Form state for the Proxmox VE section in [ServerEditPage].
final class PveSectionState {
  /// Key for scrolling to the PVE section when opened directly.
  final key = GlobalKey();
  final addrCtrl = TextEditingController();
  final pwdCtrl = TextEditingController();
  final tokenIdCtrl = TextEditingController();
  final tokenSecretCtrl = TextEditingController();

  /// Whether PVE logs in with an API token (true) or a password.
  final useToken = ValueNotifier(true);

  /// The confirmed PVE certificate fingerprint, shown and forgettable here.
  final cert = ValueNotifier<String?>(null);

  bool _certForgot = false;

  Iterable<TextEditingController> get secretControllers => [
    pwdCtrl,
    tokenSecretCtrl,
  ];

  void init(PveConfig? pve) {
    _certForgot = false;
    if (pve == null) return;
    addrCtrl.text = pve.addr;
    useToken.value = pve.auth == PveAuth.token;
    pwdCtrl.text = pve.pwd ?? '';
    tokenIdCtrl.text = pve.tokenId ?? '';
    tokenSecretCtrl.text = pve.tokenSecret ?? '';
    cert.value = pve.certSha256;
  }

  void ensureLocalAddr() {
    if (addrCtrl.text.trim().isEmpty) {
      addrCtrl.text = PveConfig.localAddr;
    }
  }

  void forgetCert() {
    cert.value = null;
    _certForgot = true;
  }

  /// Validates and builds the PVE configuration from the form fields.
  ///
  /// [stored] is read at save time rather than open time so a certificate
  /// confirmed in the Virtualization tab while this page was open is preserved.
  SectionResult<PveConfig?, PveValidationError> validate({
    required bool hasSshUser,
    required String? sshKeyId,
    required PveConfig? stored,
  }) {
    final addr = addrCtrl.text.trim();
    if (addr.isEmpty) return const SectionValid(null);

    final isToken = useToken.value;
    final tokenId = tokenIdCtrl.text.trim().selfNotEmptyOrNull;
    final tokenSecret = tokenSecretCtrl.text.trim().selfNotEmptyOrNull;

    if (!isToken && !hasSshUser) {
      return const SectionInvalid(PveValidationError.missingSshUser);
    }
    if (isToken) {
      if (tokenId == null || !PveConfig.tokenIdPattern.hasMatch(tokenId)) {
        return const SectionInvalid(PveValidationError.invalidTokenId);
      }
      if (tokenSecret == null) {
        return const SectionInvalid(PveValidationError.missingTokenSecret);
      }
    }

    final pinnedCert =
        stored != null && stored.addr.trim() == addr && !_certForgot
        ? stored.certSha256
        : null;
    final ownsPwd = !isToken && PveConfig.ownsPassword(sshKeyId: sshKeyId);

    return SectionValid(
      PveConfig(
        addr: addr,
        auth: isToken ? PveAuth.token : PveAuth.password,
        pwd: ownsPwd ? pwdCtrl.text.selfNotEmptyOrNull : null,
        tokenId: isToken ? tokenId : null,
        tokenSecret: isToken ? tokenSecret : null,
        certSha256: pinnedCert,
      ),
    );
  }

  /// Keeps [cfg]'s certificate pin only when the far end of the transport did
  /// not change.
  static PveConfig? keepPinFor(
    PveConfig? cfg, {
    required Spi? oldSpi,
    required Spi nextSpi,
    Map<String, Node>? oldNodes,
    Map<String, Node>? nextNodes,
  }) {
    if (cfg == null || cfg.certSha256 == null) return cfg;
    if (oldSpi != null &&
        _farEnd(oldSpi, oldNodes) == _farEnd(nextSpi, nextNodes)) {
      return cfg;
    }
    return cfg.copyWith(certSha256: null);
  }

  static String _farEnd(Spi s, Map<String, Node>? nodesById) {
    final List<ServerRoute> routes;
    final Map<String, Node> nodes;
    if (s.routes.isNotEmpty) {
      routes = s.routes;
      nodes = nodesById ?? const <String, Node>{};
    } else if (s.hasLegacyConnectionFields) {
      final draft = RouteDraftState.fromStored(
        s,
        allNodes: nodesById ?? const <String, Node>{},
        allCreds: const <String, rc.Credential>{},
        tailscaleAccounts: getIt.isRegistered<TailscaleAccountStore>()
            ? {for (final a in Stores.tailscaleAccount.fetch()) a.id: a}
            : const {},
        resolveJumpNodes: getIt.isRegistered<ServerStore>()
            ? Stores.server.dialableSshNodeIdsOf
            : null,
      );
      routes = draft.routes;
      nodes = {
        ...?nodesById,
        ...draft.pendingTailscaleNodes,
        ...draft.ownedNodes,
      };
    } else {
      return '';
    }
    final parts = <String>[];
    for (final r in routes) {
      if (!r.enabled) continue;
      parts.add(_serializeNode(r.nodeId, nodes, <String>{}));
    }
    return parts.join('\u0000');
  }

  static String _serializeNode(
    String nodeId,
    Map<String, Node> nodesById,
    Set<String> visited,
  ) {
    if (!visited.add(nodeId)) return 'cycle:$nodeId';
    final n = nodesById[nodeId];
    if (n == null) return 'missing:$nodeId';
    final viaPart = n.via == null
        ? ''
        : '>${_serializeNode(n.via!, nodesById, Set<String>.from(visited))}';
    return switch (n) {
      LocalNode() => 'local',
      SshNode(:final host, :final port, :final controlPath) =>
        'ssh:${host.trim()}:$port:${controlPath?.trim() ?? ''}$viaPart',
      MonitorNode(:final url) => 'mon:${url.toString().trim()}$viaPart',
      ProxyNode(:final type, :final host, :final port) =>
        'proxy:${type.name}:${host.trim()}:$port$viaPart',
      TailscaleNode(:final accountId) => 'ts:${accountId.trim()}',
      TailcatNode(:final address, :final derpMapUrl) =>
        'tc:${address.trim()}:${derpMapUrl?.trim() ?? ''}',
      CommandNode(:final command) => 'cmd:${command.trim()}',
    };
  }

  void dispose() {
    addrCtrl.dispose();
    pwdCtrl.dispose();
    tokenIdCtrl.dispose();
    tokenSecretCtrl.dispose();
    useToken.dispose();
    cert.dispose();
  }
}

/// Form state for the linked BMC section in [ServerEditPage].
final class BmcSectionState {
  final addrCtrl = TextEditingController();
  final credId = ValueNotifier<String?>(null);
  final cert = ValueNotifier<String?>(null);
  String? _certAddr;

  String? get pinnedCertForCurrentAddr =>
      _certAddr?.trim() == addrCtrl.text.trim() ? cert.value : null;

  void init(BmcTarget? bmc) {
    if (bmc == null) return;
    addrCtrl.text = bmc.addr;
    credId.value = bmc.credId;
    cert.value = bmc.certSha256;
    _certAddr = bmc.certSha256 != null ? bmc.addr.trim() : null;
  }

  void setPinnedCert({required String addr, required String pin}) {
    _certAddr = addr;
    cert.value = pin;
  }

  BmcCfg? build() {
    final addr = addrCtrl.text.trim();
    if (addr.isEmpty) return null;
    return BmcCfg(
      addr: addr,
      credId: credId.value,
      certSha256: _certAddr?.trim() == addr ? cert.value : null,
    );
  }

  SectionResult<BmcCfg?, BmcValidationError> validate() {
    final bmc = build();
    if (bmc != null && !bmc.isComplete) {
      return SectionInvalid(
        bmc.uri == null
            ? BmcValidationError.invalidAddr
            : BmcValidationError.missingAccount,
      );
    }
    return SectionValid(bmc);
  }

  void dispose() {
    addrCtrl.dispose();
    credId.dispose();
    cert.dispose();
  }
}

/// Form state for the Monitor HTTP section in [ServerEditPage] (Simple mode).
final class MonitorSectionState {
  final addrCtrl = TextEditingController();
  final pwdCtrl = TextEditingController();
  final cert = ValueNotifier<String?>(null);
  final _certRouteNotifier = ValueNotifier<int>(0);
  String? _certAddr;
  final allowInsecure = ValueNotifier(false);

  Listenable get certListenable => _certRouteNotifier;

  Iterable<TextEditingController> get secretControllers => [pwdCtrl];

  /// The Monitor URL when it uses `https://`.
  String? get tlsAddr {
    final addr = addrCtrl.text.trim();
    final uri = Uri.tryParse(addr);
    if (uri == null || !uri.isScheme('https') || uri.host.isEmpty) return null;
    return addr;
  }

  String? get pinnedCertForCurrentAddr {
    final addr = tlsAddr;
    if (addr == null) return null;
    return _certAddr?.trim() == addr ? cert.value : null;
  }

  void initFromNode(MonitorNode node, rc.MonitorCredential? cred) {
    addrCtrl.text = node.url.toString();
    pwdCtrl.text = cred?.pwd ?? '';
    cert.value = node.certSha256;
    _certAddr = node.url.isScheme('https') ? node.url.toString() : null;
    allowInsecure.value = node.allowInsecure;
    _certRouteNotifier.value++;
  }

  void init(MonitorHttpCredential? monitorHttp) {
    if (monitorHttp == null) return;
    addrCtrl.text = monitorHttp.addr;
    pwdCtrl.text = monitorHttp.pwd ?? '';
    cert.value = monitorHttp.certSha256;
    _certAddr = monitorHttp.tlsAddr;
    _certRouteNotifier.value++;
    allowInsecure.value = monitorHttp.allowInsecure;
  }

  void setPinnedCert({
    required String addr,
    required String pin,
  }) {
    _certAddr = addr;
    cert.value = pin;
    _certRouteNotifier.value++;
  }

  void clearCert() {
    cert.value = null;
    _certAddr = null;
    _certRouteNotifier.value++;
  }

  void dispose() {
    addrCtrl.dispose();
    pwdCtrl.dispose();
    cert.dispose();
    _certRouteNotifier.dispose();
    allowInsecure.dispose();
  }
}

/// Form state for the Wake-on-LAN section in [ServerEditPage].
final class WolSectionState {
  final macCtrl = TextEditingController();
  final ipCtrl = TextEditingController();
  final pwdCtrl = TextEditingController();

  Iterable<TextEditingController> get secretControllers => [pwdCtrl];

  void init(WakeOnLanCfg? wol) {
    if (wol == null) return;
    macCtrl.text = wol.mac;
    ipCtrl.text = wol.ip;
    pwdCtrl.text = wol.pwd ?? '';
  }

  WakeOnLanCfg? build() {
    if (macCtrl.text.isEmpty && ipCtrl.text.isEmpty && pwdCtrl.text.isEmpty) {
      return null;
    }
    return WakeOnLanCfg(
      mac: macCtrl.text,
      ip: ipCtrl.text,
      pwd: pwdCtrl.text.selfNotEmptyOrNull,
    );
  }

  SectionResult<WakeOnLanCfg?, Object?> validate() {
    final wol = build();
    if (wol == null) return const SectionValid(null);
    final (err, ok) = wol.validate();
    if (!ok) return SectionInvalid(err);
    return SectionValid(wol);
  }

  void dispose() {
    macCtrl.dispose();
    ipCtrl.dispose();
    pwdCtrl.dispose();
  }
}
