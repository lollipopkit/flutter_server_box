import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/data/model/bmc/bmc_cfg.dart';
import 'package:server_box/data/model/bmc/bmc_target.dart';
import 'package:server_box/data/model/server/monitor/monitor_http_credential.dart';
import 'package:server_box/data/model/server/pve_config.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/server/wol_cfg.dart';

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
  }) {
    if (cfg == null || cfg.certSha256 == null) return cfg;
    if (oldSpi != null && _farEnd(oldSpi) == _farEnd(nextSpi)) return cfg;
    return cfg.copyWith(certSha256: null);
  }

  static String _farEnd(Spi s) {
    final ssh = s.sshOn;
    return [
      s.local,
      ssh?.ip.trim(),
      ssh?.port,
      ssh?.alterUrl?.trim(),
      ssh?.resolvedJumpIds.join(','),
      ssh?.proxyId?.trim(),
      ssh?.tailscaleAccountId?.trim(),
      ssh?.proxyCommand?.trim(),
      ssh?.tailcatAddress?.trim(),
      s.monitorOn?.addr.trim(),
      s.monitorOn?.tailscaleAccountId?.trim(),
    ].join('\u0000');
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

/// Form state for the Monitor HTTP section in [ServerEditPage].
final class MonitorSectionState {
  final addrCtrl = TextEditingController();
  final fallbackCtrl = TextEditingController();
  final pwdCtrl = TextEditingController();
  final cert = ValueNotifier<String?>(null);
  final _certRouteNotifier = ValueNotifier<int>(0);
  String? _certAddr;
  String? _certTailscaleAccountId;
  final allowInsecure = ValueNotifier(false);

  Listenable get certListenable => _certRouteNotifier;

  Iterable<TextEditingController> get secretControllers => [pwdCtrl];

  /// The first of URL and fallback on `https://`, as `MonitorHttpCredential.tlsAddr`.
  String? get tlsAddr => MonitorHttpCredential(
    addr: addrCtrl.text,
    fallbackAddr: fallbackCtrl.text,
  ).tlsAddr?.trim();

  String? get pinnedCertForCurrentAddr => pinnedCertFor();

  String? pinnedCertFor({String? tailscaleAccountId}) =>
      _certAddr?.trim() == tlsAddr &&
          _certTailscaleAccountId == tailscaleAccountId?.selfNotEmptyOrNull
      ? cert.value
      : null;

  void init(MonitorHttpCredential? monitorHttp) {
    if (monitorHttp == null) return;
    addrCtrl.text = monitorHttp.addr;
    fallbackCtrl.text = monitorHttp.fallbackAddr ?? '';
    pwdCtrl.text = monitorHttp.pwd ?? '';
    cert.value = monitorHttp.certSha256;
    _certAddr = monitorHttp.tlsAddr;
    _certTailscaleAccountId = monitorHttp.tailscaleAccountId?.selfNotEmptyOrNull;
    _certRouteNotifier.value++;
    allowInsecure.value = monitorHttp.allowInsecure;
  }

  void setPinnedCert({
    required String addr,
    required String pin,
    String? tailscaleAccountId,
  }) {
    _certAddr = addr;
    _certTailscaleAccountId = tailscaleAccountId?.selfNotEmptyOrNull;
    cert.value = pin;
    _certRouteNotifier.value++;
  }

  void clearCert() {
    cert.value = null;
    _certAddr = null;
    _certTailscaleAccountId = null;
    _certRouteNotifier.value++;
  }

  SectionResult<MonitorHttpCredential?, MonitorValidationError> validate({
    required bool enabled,
    required MonitorHttpCredential? previous,
    String? tailscaleAccountId,
  }) {
    final addr = addrCtrl.text.selfNotEmptyOrNull;
    if (enabled && addr == null) {
      return const SectionInvalid(MonitorValidationError.missingAddr);
    }
    if (addr == null) return const SectionValid(null);
    return SectionValid(
      MonitorHttpCredential(
        addr: addr,
        fallbackAddr: fallbackCtrl.text.selfNotEmptyOrNull,
        pwd: pwdCtrl.text.selfNotEmptyOrNull,
        // Not edited here: kept for the same agent only.
        // TODO: remove with `MonitorHttpCredential.legacyUser`.
        legacyUser: previous?.addr == addr ? previous?.legacyUser : null,
        certSha256: pinnedCertFor(tailscaleAccountId: tailscaleAccountId),
        allowInsecure: allowInsecure.value,
        tailscaleAccountId: tailscaleAccountId,
      ),
    );
  }

  void dispose() {
    addrCtrl.dispose();
    fallbackCtrl.dispose();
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
